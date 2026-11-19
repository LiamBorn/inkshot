--!strict
--[[
	Net — the only code that touches RemoteEvents. Every message is declared in Networking/Remotes.

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §3.

	Server (Bootstrap calls Net.Server.Init() before booting services):
		Net.Server.Init()                               -- creates ReplicatedStorage.Remotes/*; idempotent
		Net.Server.On(name, function(player, payload) ... end)   -- one handler per ClientToServer message
		Net.Server.SetValidator(name, Schema.table({ ... }))
		Net.Server.Fire(name, player, payload) / FireAll / FireList / FireExcept
		Net.Server.SetViolationHandler(function(player, name, reason, detail) ... end)  -- SecurityService

	Both sides (Chat 25, profiling): Net.SetMeter(meter?) / Net.GetMeter() — an optional traffic meter
	told about every message sent and received (see Meter; Shared/Diagnostics/NetStats is the one the
	perf tools use). Off by default.

	Client (Bootstrap calls Net.Client.Init() (yields) before booting controllers):
		Net.Client.Init()                               -- waits for every remote
		Net.Client.Fire(name, payload)
		local connection = Net.Client.On(name, function(payload) ... end)

	Server pipeline for every incoming message (the first failing step drops the message and calls
	the violation handler with a reason from Net.Violation):
		1. the message exists and is ClientToServer        else "Direction" (or "Malformed")
		2. exactly one argument, and it is a table         else "Malformed"
		3. per-player token bucket from its RateLimit      else "RateLimit"
		4. the validator (if set) accepts it               else "Schema"
		5. the handler runs as handler(player, payload). No handler yet: dropped with a warning.
		(audit 2026-11-12, shared#18 / #19) A handled message with no validator, or a failing admission filter (still
		fail open), warns (throttled); Net.Server.MissingValidators() lists the unvalidated names for a start check.
	Handlers must still validate game state (alive? weapon equipped? cooldown? sequence?).

	Remotes: one RemoteEvent (Reliable) or UnreliableRemoteEvent (Unreliable) per Remotes entry,
	built completely before the folder is parented, so clients see the whole set at once. The
	server also listens on ServerToClient remotes so a client firing them is reported and never
	queued.
	Unreliable size guard: payloads whose estimated size exceeds NetworkConfig.UnreliableMaxBytes
	are not sent (Fire returns false and a throttled warning is logged); Roblox would drop them.
	Programming errors (unknown message, wrong direction, non-table payload, Fire before Init)
	raise immediately with a clear message.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local RateLimiter = require(ReplicatedStorage.Shared.Utilities.RateLimiter)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Remotes = require(script.Parent.Remotes)

type Connection = CoreTypes.Connection
type RemoteDefinition = Remotes.RemoteDefinition
type Direction = Remotes.Direction
type Definitions = { [string]: RemoteDefinition }

export type ServerHandler = (player: Player, payload: any) -> ()
export type ClientHandler = (payload: any) -> ()
export type Validator = (payload: any) -> (boolean, string?)
export type ViolationReason = "Direction" | "Malformed" | "RateLimit" | "Schema"
-- reason is one of Net.Violation; detail explains the specific failure.
export type ViolationHandler = (player: Player, name: string, reason: string, detail: string?) -> ()

--[[
	Optional traffic meter (Chat 25 profiling, Documentation/PERFORMANCE.md). While one is set, Net
	reports every message it sends (after the size guard; `recipients` = how many players get a copy,
	1 for Net.Client.Fire) and every message it receives (`seconds` = the CPU time of the whole
	receive: server dispatch = rate limit + validator + handler; client = its handlers). No meter
	(the default) costs one nil check per message.
]]
export type Meter = {
	OnSend: (name: string, payload: any, recipients: number) -> (),
	OnReceive: (name: string, payload: any, seconds: number) -> (),
}

-- How remotes are fired. Tests substitute a recorder; game code always uses the default.
export type Transport = {
	FireClient: (remote: Instance, player: Player, payload: any) -> (),
	FireAllClients: (remote: Instance, payload: any) -> (),
	FireServer: (remote: Instance, payload: any) -> (),
}

export type ServerOptions = {
	Parent: Instance?, -- where the Remotes folder lives (default ReplicatedStorage)
	Definitions: Definitions?, -- default Networking/Remotes
	Clock: (() -> number)?, -- rate limiter clock (default os.clock)
	GetPlayers: (() -> { Player })?, -- FireExcept recipients (default Players:GetPlayers())
	Transport: Transport?,
	RequireRunningServer: boolean?, -- Init refuses to run outside a running server (the default endpoint)
	Meter: Meter?, -- this endpoint's own meter (tests); otherwise the one from Net.SetMeter
}

export type ClientOptions = {
	Parent: Instance?,
	Definitions: Definitions?,
	Transport: Transport?,
	RequireRunningClient: boolean?,
	Meter: Meter?,
}

export type ServerApi = {
	Init: () -> (),
	IsInitialized: () -> boolean,
	On: (name: string, handler: ServerHandler) -> Connection,
	SetValidator: (name: string, validator: Validator?) -> (),
	SetViolationHandler: (handler: ViolationHandler?) -> (),
	SetAdmissionFilter: (filter: ((player: Player, name: string) -> boolean)?) -> (),
	MissingValidators: () -> { string }, -- (audit 2026-11-12, shared#18)
	Fire: (name: string, player: Player, payload: any) -> boolean,
	FireAll: (name: string, payload: any) -> boolean,
	FireList: (name: string, players: { Player }, payload: any) -> boolean,
	FireExcept: (name: string, except: Player?, payload: any) -> boolean,
	-- Internals exposed for integration tests and tooling (not for game code).
	_Dispatch: (player: Player, name: string, ...any) -> (),
	_RemovePlayer: (player: Player) -> (),
	_GetFolder: () -> Folder?,
	_Destroy: () -> (),
}

export type ClientApi = {
	Init: (timeoutSeconds: number?) -> (),
	IsInitialized: () -> boolean,
	Fire: (name: string, payload: any) -> boolean,
	On: (name: string, handler: ClientHandler) -> Connection,
	-- Internals exposed for tests (not for game code).
	_Receive: (name: string, payload: any) -> (),
	_Destroy: () -> (),
}

local DEFAULT_CLIENT_TIMEOUT = 60 -- seconds Net.Client.Init waits for the server's remotes
local WARN_INTERVAL = 5 -- seconds between repeated warnings with the same key
local MAX_ESTIMATE_DEPTH = 32

local VIOLATION = table.freeze({
	Direction = "Direction" :: ViolationReason, -- a client fired a ServerToClient message
	Malformed = "Malformed" :: ViolationReason, -- wrong argument count, non-table payload, unknown message
	RateLimit = "RateLimit" :: ViolationReason, -- over the message's token bucket
	Schema = "Schema" :: ViolationReason, -- rejected by the message's validator
})

local Net = {}

-- Reasons passed to the violation handler (SecurityService reports them as "Net.<Reason>").
Net.Violation = VIOLATION

-- Suggested SecurityService severities per reason (policy belongs to SecurityService / Chat 24).
local VIOLATION_SEVERITY: { [string]: "Info" | "Low" | "Medium" | "High" } = {
	Direction = "High", -- only a modified client can do this
	Malformed = "Medium",
	RateLimit = "Low", -- lag bursts can trip it legitimately
	Schema = "Medium",
}
Net.ViolationSeverity = table.freeze(VIOLATION_SEVERITY)

local log = Log.new("Net")

-- The process-wide traffic meter (see Meter); endpoints created with options.Meter use their own.
local globalMeter: Meter? = nil

function Net.SetMeter(meter: Meter?)
	if meter ~= nil and (type(meter) ~= "table" or type(meter.OnSend) ~= "function" or type(meter.OnReceive) ~= "function") then
		error("Net.SetMeter: meter must be nil or a table with OnSend and OnReceive functions", 2)
	end
	globalMeter = meter
end

function Net.GetMeter(): Meter?
	return globalMeter
end

local function classFor(definition: RemoteDefinition): string
	return if definition.Reliability == "Unreliable" then "UnreliableRemoteEvent" else "RemoteEvent"
end

local function sortedNames(definitions: Definitions): { string }
	local names = {}
	for name in definitions do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

local function describePlayer(player: any): string
	if typeof(player) == "Instance" then
		return string.format("%s (%s)", player.Name, tostring((player :: any).UserId))
	end
	return tostring(player)
end

--[[
	Conservative estimate of a value's size on the wire in bytes (type tags, lengths, payload).
	Used by the unreliable size guard; exposed as Net.EstimatePayloadBytes for budgeting.
]]
local function estimateBytes(value: any, depth: number): number
	local kind = typeof(value)
	if kind == "nil" or kind == "boolean" then
		return 1
	elseif kind == "number" then
		return 9
	elseif kind == "string" then
		return #value + 3
	elseif kind == "buffer" then
		return buffer.len(value) + 5
	elseif kind == "Vector3" or kind == "Color3" then
		return 13
	elseif kind == "Vector2" then
		return 9
	elseif kind == "CFrame" then
		return 49
	elseif kind == "EnumItem" then
		return 5
	elseif kind == "Instance" then
		return 9
	elseif kind == "table" then
		if depth >= MAX_ESTIMATE_DEPTH then
			return math.huge
		end
		local total = 3
		for key, item in value do
			total += (if type(key) == "string" then #key + 2 else 1) + estimateBytes(item, depth + 1)
		end
		return total
	end
	return 17
end

function Net.EstimatePayloadBytes(payload: any): number
	return estimateBytes(payload, 0)
end

local defaultTransport: Transport = {
	FireClient = function(remote: Instance, player: Player, payload: any)
		-- A player who already left has no replicator; there is nobody to send to.
		if player.Parent == nil then
			return
		end
		(remote :: any):FireClient(player, payload)
	end,
	FireAllClients = function(remote: Instance, payload: any)
		(remote :: any):FireAllClients(payload)
	end,
	FireServer = function(remote: Instance, payload: any)
		(remote :: any):FireServer(payload)
	end,
}

local function newThrottle(): (key: string, format: string, ...any) -> ()
	local lastWarned: { [string]: number } = {}
	return function(key: string, format: string, ...: any)
		local now = os.clock()
		local last = lastWarned[key]
		if last == nil or now - last >= WARN_INTERVAL then
			lastWarned[key] = now
			log:Warn(format, ...)
		end
	end
end

--[[
	Programming-error checks for the public API. They RETURN the problem instead of raising: each public
	function raises with error(problem, 2) itself, because error levels counted through small local
	helpers are unreliable once the compiler inlines them.
]]
local function lookupDefinition(
	definitions: Definitions,
	name: any,
	direction: Direction,
	fnName: string
): (RemoteDefinition?, string?)
	if type(name) ~= "string" then
		return nil, string.format("%s: message name must be a string (got %s)", fnName, typeof(name))
	end
	local definition = definitions[name]
	if definition == nil then
		return nil, string.format("%s: unknown message %q (declare it in Networking/Remotes)", fnName, name)
	end
	if definition.Direction ~= direction then
		return nil, string.format("%s: %q is a %s message", fnName, name, definition.Direction)
	end
	return definition, nil
end

local function payloadProblem(payload: any, fnName: string, name: string): string?
	if type(payload) ~= "table" then
		return string.format("%s: payload for %q must be a table (got %s)", fnName, name, typeof(payload))
	end
	return nil
end

local function validateDefinitions(definitions: Definitions)
	for name, definition in definitions do
		if definition.Direction ~= "ClientToServer" and definition.Direction ~= "ServerToClient" then
			error(string.format("Net: Remotes.%s has an invalid Direction", name), 0)
		end
		if definition.Reliability ~= "Reliable" and definition.Reliability ~= "Unreliable" then
			error(string.format("Net: Remotes.%s has an invalid Reliability", name), 0)
		end
		local limit = definition.RateLimit
		if definition.Direction == "ClientToServer" then
			if limit == nil or not (limit.Burst > 0) or not (limit.PerSecond >= 0) then
				error(string.format("Net: Remotes.%s (ClientToServer) needs a RateLimit", name), 0)
			end
		end
	end
end

-- True (and a throttled warning) when an unreliable payload is too large to send.
local function oversized(definition: RemoteDefinition, name: string, payload: any, warn: (string, string, ...any) -> ()): boolean
	if definition.Reliability ~= "Unreliable" then
		return false
	end
	local bytes = estimateBytes(payload, 0)
	if bytes > NetworkConfig.UnreliableMaxBytes then
		warn(
			"size:" .. name,
			"dropped unreliable %s: ~%s bytes exceeds NetworkConfig.UnreliableMaxBytes (%d)",
			name,
			tostring(bytes),
			NetworkConfig.UnreliableMaxBytes
		)
		return true
	end
	return false
end

------------------------------------------------------------------------------------------------
-- Server
------------------------------------------------------------------------------------------------

--[[
	Creates a server endpoint. Net.Server is the default one (ReplicatedStorage, real remotes);
	tests create isolated endpoints on a detached folder with a recording Transport.
]]
function Net._createServer(options: ServerOptions?): ServerApi
	local opts: ServerOptions = options or {}
	local definitions: Definitions = opts.Definitions or Remotes
	local parent: Instance = opts.Parent or ReplicatedStorage
	local transport: Transport = opts.Transport or defaultTransport
	local clock: () -> number = opts.Clock or os.clock
	local getPlayers: () -> { Player } = opts.GetPlayers or function(): { Player }
		return Players:GetPlayers()
	end
	local folderName = Keys.Instances.RemotesFolder
	local warnThrottled = newThrottle()
	local ownMeter: Meter? = opts.Meter

	local folder: Folder? = nil
	local remotes: { [string]: Instance? } = {}
	local handlers: { [string]: ServerHandler? } = {}
	local validators: { [string]: Validator? } = {}
	local limiters: { [string]: RateLimiter.RateLimiter } = {}
	local limitDetails: { [string]: string } = {} -- precomputed so spam does not allocate per message
	local connections: { RBXScriptConnection } = {}
	local violationHandler: ViolationHandler? = nil
	-- Security policy hook (Chat 24): runs after validation, before the handler; false drops the message.
	local admissionFilter: ((player: Player, name: string) -> boolean)? = nil
	local initialized = false

	local api = {} :: ServerApi

	local function violation(player: Player, name: string, reason: ViolationReason, detail: string)
		local handler = violationHandler
		if handler ~= nil then
			handler(player, name, reason, detail)
			return
		end
		warnThrottled(
			"violation:" .. reason .. ":" .. name,
			"%s violation on %s from %s: %s (no violation handler set)",
			reason,
			name,
			describePlayer(player),
			detail
		)
	end

	local function dispatch(player: Player, name: string, ...: any)
		local definition = definitions[name]
		if definition == nil then
			violation(player, name, VIOLATION.Malformed, "unknown message")
			return
		end
		if definition.Direction ~= "ClientToServer" then
			violation(player, name, VIOLATION.Direction, "client fired a server-to-client message")
			return
		end
		local argumentCount = select("#", ...)
		if argumentCount ~= 1 then
			violation(player, name, VIOLATION.Malformed, string.format("expected 1 argument, got %d", argumentCount))
			return
		end
		local payload = ...
		if type(payload) ~= "table" then
			violation(player, name, VIOLATION.Malformed, "payload must be a table, got " .. typeof(payload))
			return
		end
		local limiter = limiters[name]
		if limiter ~= nil and not limiter:Consume(player) then
			violation(player, name, VIOLATION.RateLimit, limitDetails[name])
			return
		end
		local validator = validators[name]
		if validator ~= nil then
			local ran, valid, reason = pcall(validator, payload)
			if not ran then
				log:Error("validator for %s raised: %s", name, tostring(valid))
				violation(player, name, VIOLATION.Schema, "validator error")
				return
			end
			if valid ~= true then
				violation(player, name, VIOLATION.Schema, if type(reason) == "string" then reason else "rejected")
				return
			end
		end
		local handler = handlers[name]
		if handler == nil then
			warnThrottled("nohandler:" .. name, "dropped %s: no handler registered (Net.Server.On)", name)
			return
		end
		-- After validation (the Net layer keeps producing evidence), before the handler (throttled or
		-- ignored messages have no effect). A failing filter admits (fail open).
		local admit = admissionFilter
		if admit ~= nil then
			local ran, admitted = pcall(admit, player, name)
			if ran and admitted == false then
				return -- dropped by the security policy (SecurityService); not reported again
			end
			if not ran then
				-- (audit 2026-11-12, shared#19) still fail open, never silently: throttle / ignore are off meanwhile
				warnThrottled("admission:" .. name, "admission filter failed on %s (admitted): %s", name, tostring(admitted))
			end
		end
		if validators[name] == nil then
			-- (audit 2026-11-12, shared#18) every client-to-server message should have a validator
			warnThrottled("novalidator:" .. name, "%s reaches its handler unvalidated (no Net.Server.SetValidator)", name)
		end
		handler(player, payload)
	end

	-- dispatch, timed for the traffic meter when one is set.
	local function receive(player: Player, name: string, ...: any)
		local meter = ownMeter or globalMeter
		if meter == nil then
			dispatch(player, name, ...)
			return
		end
		local started = os.clock()
		dispatch(player, name, ...)
		meter.OnReceive(name, (...), os.clock() - started)
	end

	local function ensureLimiters()
		for name, definition in definitions do
			local limit = definition.RateLimit
			if definition.Direction == "ClientToServer" and limit ~= nil and limiters[name] == nil then
				limiters[name] = RateLimiter.new(limit.Burst, limit.PerSecond, clock)
				limitDetails[name] = string.format("over %s/s (burst %s)", tostring(limit.PerSecond), tostring(limit.Burst))
			end
		end
	end

	function api.Init()
		if initialized then
			return
		end
		if opts.RequireRunningServer and not (RunService:IsRunning() and RunService:IsServer()) then
			error("Net.Server.Init: must run on a running server (tests use Net._createServer)", 2)
		end
		validateDefinitions(definitions)
		ensureLimiters()

		local existing = parent:FindFirstChild(folderName)
		if existing ~= nil and not existing:IsA("Folder") then
			existing:Destroy()
			existing = nil
		end
		local remotesFolder: Folder
		local isNew = existing == nil
		if existing == nil then
			remotesFolder = Instance.new("Folder")
			remotesFolder.Name = folderName
		else
			remotesFolder = existing :: Folder
		end

		-- Keep exactly one remote of the right class per definition; remove anything else.
		for _, child in remotesFolder:GetChildren() do
			local definition = definitions[child.Name]
			if definition == nil or child.ClassName ~= classFor(definition) or remotes[child.Name] ~= nil then
				child:Destroy()
			else
				remotes[child.Name] = child
			end
		end
		for _, name in sortedNames(definitions) do
			local remote = remotes[name]
			if remote == nil then
				local created = Instance.new(classFor(definitions[name]) :: any)
				created.Name = name
				created.Parent = remotesFolder
				remote = created
				remotes[name] = created
			end
			local messageName = name
			table.insert(
				connections,
				((remote :: any).OnServerEvent :: RBXScriptSignal):Connect(function(player: Player, ...: any)
					receive(player, messageName, ...)
				end)
			)
		end
		if isNew then
			remotesFolder.Parent = parent
		end
		folder = remotesFolder

		table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
			api._RemovePlayer(player)
		end))
		initialized = true
	end

	function api.IsInitialized(): boolean
		return initialized
	end

	function api.On(name: string, handler: ServerHandler): Connection
		local _, problem = lookupDefinition(definitions, name, "ClientToServer", "Net.Server.On")
		if problem ~= nil then
			error(problem, 2)
		end
		if type(handler) ~= "function" then
			error(string.format("Net.Server.On: handler for %q must be a function", name), 2)
		end
		if handlers[name] ~= nil then
			error(string.format("Net.Server.On: %q already has a handler (one handler per message)", name), 2)
		end
		handlers[name] = handler
		local connection = { Connected = true }
		function connection.Disconnect(self: any)
			if self.Connected then
				self.Connected = false
				if handlers[name] == handler then
					handlers[name] = nil
				end
			end
		end
		return connection :: any
	end

	function api.SetValidator(name: string, validator: Validator?)
		local _, problem = lookupDefinition(definitions, name, "ClientToServer", "Net.Server.SetValidator")
		if problem ~= nil then
			error(problem, 2)
		end
		if validator ~= nil and type(validator) ~= "function" then
			error(string.format("Net.Server.SetValidator: validator for %q must be a function or nil", name), 2)
		end
		validators[name] = validator
	end

	function api.SetViolationHandler(handler: ViolationHandler?)
		if handler ~= nil and type(handler) ~= "function" then
			error("Net.Server.SetViolationHandler: handler must be a function or nil", 2)
		end
		violationHandler = handler
	end

	-- Security policy (Chat 24): `filter(player, name) == false` drops a validated message before its
	-- handler runs. nil removes the filter.
	function api.SetAdmissionFilter(filter: ((player: Player, name: string) -> boolean)?)
		if filter ~= nil and type(filter) ~= "function" then
			error("Net.Server.SetAdmissionFilter: filter must be a function or nil", 2)
		end
		admissionFilter = filter
	end

	-- (audit 2026-11-12, shared#18) client-to-server names with a handler and no validator (a start check)
	function api.MissingValidators(): { string }
		local missing: { string } = {}
		for name, handler in handlers do
			local definition = definitions[name]
			if handler ~= nil and validators[name] == nil and definition ~= nil and definition.Direction == "ClientToServer" then
				table.insert(missing, name)
			end
		end
		table.sort(missing)
		return missing
	end

	-- Resolves the remote for a server->client send, or returns the programming error to raise.
	local function outgoing(name: string, payload: any, fnName: string): (RemoteDefinition?, Instance?, string?)
		local definition, problem = lookupDefinition(definitions, name, "ServerToClient", fnName)
		if problem ~= nil then
			return nil, nil, problem
		end
		problem = payloadProblem(payload, fnName, name)
		if problem ~= nil then
			return nil, nil, problem
		end
		local remote = remotes[name]
		if not initialized or remote == nil then
			return nil, nil, string.format("%s: call Net.Server.Init() first", fnName)
		end
		return definition, remote, nil
	end

	-- Reports a completed send to the traffic meter (if any).
	local function sent(name: string, payload: any, recipients: number)
		local meter = ownMeter or globalMeter
		if meter ~= nil and recipients > 0 then
			meter.OnSend(name, payload, recipients)
		end
	end

	function api.Fire(name: string, player: Player, payload: any): boolean
		local definition, remote, problem = outgoing(name, payload, "Net.Server.Fire")
		if problem ~= nil then
			error(problem, 2)
		end
		if (player :: any) == nil then
			error("Net.Server.Fire: player is required", 2)
		end
		if oversized(definition :: RemoteDefinition, name, payload, warnThrottled) then
			return false
		end
		transport.FireClient(remote :: Instance, player, payload)
		sent(name, payload, 1)
		return true
	end

	function api.FireAll(name: string, payload: any): boolean
		local definition, remote, problem = outgoing(name, payload, "Net.Server.FireAll")
		if problem ~= nil then
			error(problem, 2)
		end
		if oversized(definition :: RemoteDefinition, name, payload, warnThrottled) then
			return false
		end
		transport.FireAllClients(remote :: Instance, payload)
		if ownMeter ~= nil or globalMeter ~= nil then
			sent(name, payload, #getPlayers())
		end
		return true
	end

	function api.FireList(name: string, players: { Player }, payload: any): boolean
		local definition, remote, problem = outgoing(name, payload, "Net.Server.FireList")
		if problem ~= nil then
			error(problem, 2)
		end
		if type(players) ~= "table" then
			error(string.format("Net.Server.FireList: players must be an array (got %s)", typeof(players)), 2)
		end
		if oversized(definition :: RemoteDefinition, name, payload, warnThrottled) then
			return false
		end
		for _, player in players do
			transport.FireClient(remote :: Instance, player, payload)
		end
		sent(name, payload, #players)
		return true
	end

	function api.FireExcept(name: string, except: Player?, payload: any): boolean
		local definition, remote, problem = outgoing(name, payload, "Net.Server.FireExcept")
		if problem ~= nil then
			error(problem, 2)
		end
		if oversized(definition :: RemoteDefinition, name, payload, warnThrottled) then
			return false
		end
		local recipients = 0
		for _, player in getPlayers() do
			if player ~= except then
				transport.FireClient(remote :: Instance, player, payload)
				recipients += 1
			end
		end
		sent(name, payload, recipients)
		return true
	end

	function api._Dispatch(player: Player, name: string, ...: any)
		ensureLimiters()
		receive(player, name, ...)
	end

	function api._RemovePlayer(player: Player)
		for _, limiter in limiters do
			limiter:Reset(player)
		end
	end

	function api._GetFolder(): Folder?
		return folder
	end

	function api._Destroy()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if folder ~= nil and folder.Parent == parent and parent ~= ReplicatedStorage then
			folder:Destroy()
		end
		folder = nil
		table.clear(remotes)
		table.clear(handlers)
		table.clear(validators)
		table.clear(limiters)
		table.clear(limitDetails)
		violationHandler = nil
		initialized = false
	end

	return api
end

------------------------------------------------------------------------------------------------
-- Client
------------------------------------------------------------------------------------------------

function Net._createClient(options: ClientOptions?): ClientApi
	local opts: ClientOptions = options or {}
	local definitions: Definitions = opts.Definitions or Remotes
	local parent: Instance = opts.Parent or ReplicatedStorage
	local transport: Transport = opts.Transport or defaultTransport
	local folderName = Keys.Instances.RemotesFolder
	local warnThrottled = newThrottle()
	local ownMeter: Meter? = opts.Meter

	local remotes: { [string]: Instance? } = {}
	local signals: { [string]: Signal.Signal<any>? } = {}
	local connections: { RBXScriptConnection } = {}
	local initialized = false

	local api = {} :: ClientApi

	local function missingList(remotesFolder: Instance?): string
		local missing = {}
		for _, name in sortedNames(definitions) do
			if remotesFolder == nil or remotesFolder:FindFirstChild(name) == nil then
				table.insert(missing, name)
			end
		end
		return table.concat(missing, ", ")
	end

	local function timeoutError(remotesFolder: Instance?)
		local bootState = ReplicatedStorage:GetAttribute(Keys.BootAttributes.ServerBootState)
		error(
			string.format(
				"Net.Client.Init: timed out waiting for %s.%s (missing: %s; server boot state: %s)",
				parent:GetFullName(),
				folderName,
				missingList(remotesFolder),
				tostring(bootState)
			),
			0
		)
	end

	function api.Init(timeoutSeconds: number?)
		if initialized then
			return
		end
		if opts.RequireRunningClient and not (RunService:IsRunning() and RunService:IsClient()) then
			error("Net.Client.Init: must run on a running client (tests use Net._createClient)", 2)
		end
		local timeout = if timeoutSeconds == nil then DEFAULT_CLIENT_TIMEOUT else timeoutSeconds
		if type(timeout) ~= "number" or not (timeout >= 0) then
			error("Net.Client.Init: timeoutSeconds must be a number >= 0", 2)
		end
		local deadline = os.clock() + timeout
		local function remaining(): number
			return math.max(0, deadline - os.clock())
		end

		local remotesFolder = parent:FindFirstChild(folderName)
		if remotesFolder == nil and timeout > 0 then
			remotesFolder = parent:WaitForChild(folderName, remaining())
		end
		if remotesFolder == nil then
			timeoutError(nil)
		end
		local found: { [string]: Instance? } = {}
		for _, name in sortedNames(definitions) do
			local remote = (remotesFolder :: Instance):FindFirstChild(name)
			if remote == nil and remaining() > 0 then
				remote = (remotesFolder :: Instance):WaitForChild(name, remaining())
			end
			if remote == nil then
				timeoutError(remotesFolder)
			end
			local expected = classFor(definitions[name])
			if (remote :: Instance).ClassName ~= expected then
				error(
					string.format(
						"Net.Client.Init: %s is a %s, expected %s",
						(remote :: Instance):GetFullName(),
						(remote :: Instance).ClassName,
						expected
					),
					0
				)
			end
			found[name] = remote :: Instance
		end
		remotes = found
		initialized = true
	end

	function api.IsInitialized(): boolean
		return initialized
	end

	function api.Fire(name: string, payload: any): boolean
		local definition, problem = lookupDefinition(definitions, name, "ClientToServer", "Net.Client.Fire")
		if problem == nil then
			problem = payloadProblem(payload, "Net.Client.Fire", name)
		end
		if problem ~= nil then
			error(problem, 2)
		end
		local remote = remotes[name]
		if not initialized or remote == nil then
			error("Net.Client.Fire: call Net.Client.Init() first", 2)
		end
		if oversized(definition :: RemoteDefinition, name, payload, warnThrottled) then
			return false
		end
		transport.FireServer(remote, payload)
		local meter = ownMeter or globalMeter
		if meter ~= nil then
			meter.OnSend(name, payload, 1)
		end
		return true
	end

	-- Runs a message's handlers, timed for the traffic meter when one is set.
	local function deliver(name: string, signal: Signal.Signal<any>, payload: any)
		local meter = ownMeter or globalMeter
		if meter == nil then
			signal:Fire(payload)
			return
		end
		local started = os.clock()
		signal:Fire(payload)
		meter.OnReceive(name, payload, os.clock() - started)
	end

	function api._Receive(name: string, payload: any)
		local signal = signals[name]
		if signal ~= nil then
			deliver(name, signal, payload)
		end
	end

	function api.On(name: string, handler: ClientHandler): Connection
		local _, problem = lookupDefinition(definitions, name, "ServerToClient", "Net.Client.On")
		if problem ~= nil then
			error(problem, 2)
		end
		if type(handler) ~= "function" then
			error(string.format("Net.Client.On: handler for %q must be a function", name), 2)
		end
		local remote = remotes[name]
		if not initialized or remote == nil then
			error("Net.Client.On: call Net.Client.Init() first", 2)
		end
		local signal = signals[name]
		if signal == nil then
			local created = Signal.new() :: Signal.Signal<any>
			signal = created
			signals[name] = created
			-- Connect lazily: until the first handler exists Roblox keeps queueing the message.
			local messageName = name
			table.insert(
				connections,
				((remote :: any).OnClientEvent :: RBXScriptSignal):Connect(function(payload: any)
					deliver(messageName, created, payload)
				end)
			)
		end
		return (signal :: Signal.Signal<any>):Connect(handler)
	end

	function api._Destroy()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, signal in signals do
			(signal :: Signal.Signal<any>):Destroy()
		end
		table.clear(signals)
		remotes = {}
		initialized = false
	end

	return api
end

------------------------------------------------------------------------------------------------
-- Default endpoints
------------------------------------------------------------------------------------------------

Net.Server = Net._createServer({ RequireRunningServer = true })
Net.Client = Net._createClient({ RequireRunningClient = true })

return Net
