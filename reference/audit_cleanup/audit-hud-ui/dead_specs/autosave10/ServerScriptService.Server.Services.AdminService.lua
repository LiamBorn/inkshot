--!strict
--[[
	AdminService — the admin panel's server framework (Loader unit): who is an admin, the command
	registry and catalog, the request pipeline, hooks, guards and the audit log.
	Owner: server helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §3-§4
	(plan: reference/admin_panel/PLAN.md §5-§7b).

	Transport: every module in AdminService.Commands is registered in Init as the debug command
	"Admin.<Name>" (SecurityService:RegisterDebugCommand, exact names only), plus "Admin.catalog" (the
	client's catalog pull). Commands parented later are picked up too. SecurityService already checked
	the schema, the rate limit and the authoriser (SetDebugAuthorizer: the admin list), and reports
	non-admins on live servers. In Studio (AllowInStudio) anyone reaches the handler: the dispatcher
	refuses anyone off the list with AdminResult "You're not an admin" and no report.

	Replies go out as Notify (effects Fire / FireAll):
		{ Kind = "AdminCatalog", Data = { Version, Commands = { CatalogEntry } } }      to admins only
		{ Kind = "AdminResult", Text, Data = { Command, Ok, Lines?, Arg? } }           per request
		  (Arg: the 1-based active-arg index a refusal is about: a parse failure, a missing or
		  bodiless arg, or a guard / hook that names its arg; left out otherwise)
	Admins get the Player attribute IsAdmin = true on join (never set for anyone else), and their
	catalog is pushed right after.

	Public API (the live runtime; specs build isolated ones with AdminService.new):
		AdminService.new(options?) -> Runtime          (see Options below)
		:RegisterHook("BeforeRun" | "AfterRun", fn(ctx) -> string?, priority?) -> unregister
		:SetEffects(overrides?)   keys: IsStudio, Now, Kick, Ban, Unban, FilterBroadcast, FilterForUser,
		                          GetUserIdFromName, Fire, FireAll, GetEnv (additive); nil restores
		:SetServices(overrides?) / :SetActions(actions?)   specs swap ctx.Services / ctx.Actions
		:Dispatch(player, name, args) -> Result     runs the pipeline and replies (name without prefix)
		:SendCatalog(player) -> boolean, :GetCatalog() -> CatalogData
		:IsAdmin(userId) -> boolean, :GetAudit() -> Audit.Buffer, :GetCommand(name) -> Definition?
		:AddCommand(def | ModuleScript) -> (ok, problem?), :RemoveCommand(name)
	Effects (defaults): IsStudio() RunService:IsStudio; Now() os.time; Kick(player, message) (refuses in
	Studio); Ban(config) -> (ok, problem?) pcall Players:BanAsync (refuses in Studio); Unban(config) ->
	(ok, problem?) pcall Players:UnbanAsync (refuses in Studio); FilterBroadcast(text, fromUserId) ->
	(ok, text | problem); FilterForUser(text, fromUserId, toUserId) -> (ok, text | problem);
	GetUserIdFromName(name) -> number?; Fire(player, payload) Net.Server.Fire("Notify", ...);
	FireAll(payload) Net.Server.FireAll("Notify", ...); GetEnv(caller) -> the CONTRACT §5 server env.

	Admin powers (admin dashboard 2026-10-14, commands helper; reference/admin_dashboard/build/CONTRACT.md §2-§3):
	Start starts AdminService.Powers (tracks each player's CombatantId), then AdminService.PowerEffects (God's
	modifier, the Speed / Jump movement exemptions, the Weapon re-equip, bots' cleanup, the last admin leaving),
	each in its own pcall (review fix 2026-10-14). A missing or broken module warns [Admin] and never breaks the boot.
	Safety: nothing here yields in require, Init or Start, and requiring has no side effects (the
	live runtime is plain tables until Init). Command modules are required without letting them
	yield; a broken one is skipped with an [Admin] warning instead of breaking the boot. Logs are Info.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local AdminConfig = require(script.AdminConfig)
local Admins = require(script.Admins)
local Audit = require(script.Audit)
local Context = require(script.Context)
local Dispatcher = require(script.Dispatcher)
local Guards = require(script.Guards)
local Hooks = require(script.Hooks)
local Registry = require(script.Registry)

type Result = Context.Result

local log = Log.new("Admin")

local IS_ADMIN = Keys.PlayerAttributes.IsAdmin
local DEPLOYED = Keys.PlayerAttributes.Deployed
local COMBATANT_ID = Keys.PlayerAttributes.CombatantId
local PROTECTED_COMMANDS: { [string]: boolean } = { kick = true, ban = true }

-- The shared admin modules (ReplicatedStorage.Shared.Admin, the shared helper's), loaded without
-- letting a missing or broken one break the server boot. Commands with args refuse until they load.
local function sharedModule(name: string): any
	local folder = ReplicatedStorage:FindFirstChild("Shared")
	local admin = if folder then folder:FindFirstChild("Admin") else nil
	local module = if admin then admin:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local status, value = Hooks.callNoYield(function(): any
		return (require :: any)(module)
	end)
	if status ~= "ok" then
		warn(string.format("[Admin] Shared.Admin.%s did not load (%s): %s", name, status, tostring(value)))
		return nil
	end
	return value
end

local Protocol = sharedModule("AdminProtocol")
local PREFIX: string = if Protocol and type(Protocol.CommandPrefix) == "string" then Protocol.CommandPrefix else "Admin."
local CATALOG_COMMAND: string = if Protocol and type(Protocol.CatalogCommand) == "string"
	then Protocol.CatalogCommand
	else PREFIX .. "catalog"
local KIND_CATALOG: string = if Protocol and Protocol.Notify then Protocol.Notify.Catalog else "AdminCatalog"
local KIND_RESULT: string = if Protocol and Protocol.Notify then Protocol.Notify.Result else "AdminResult"
local VERSION: number = if Protocol and type(Protocol.Version) == "number" then Protocol.Version else 1
local MAX_ARGS: number = if Protocol and type(Protocol.MaxArgs) == "number" then Protocol.MaxArgs else 8

export type Effects = {
	IsStudio: () -> boolean,
	Now: () -> number,
	Kick: (player: Player, message: string) -> (),
	Ban: (config: { [string]: any }) -> (boolean, string?),
	Unban: (config: { [string]: any }) -> (boolean, string?),
	FilterBroadcast: (text: string, fromUserId: number) -> (boolean, string),
	FilterForUser: (text: string, fromUserId: number, toUserId: number) -> (boolean, string),
	GetUserIdFromName: (name: string) -> number?,
	Fire: (player: Player, payload: { [string]: any }) -> (),
	FireAll: (payload: { [string]: any }) -> (),
	GetEnv: (caller: Player) -> { [string]: any },
}

export type Options = {
	Admins: { number }?, -- default AdminConfig.Admins
	Commands: { any }?, -- definitions or ModuleScripts added at once (specs)
	Effects: { [string]: any }?,
	Services: { [string]: any }?,
	Actions: any?,
	ArgTypes: any?, -- default Shared.Admin.ArgTypes
	ArgWalk: any?, -- default Shared.Admin.ArgWalk
	Limits: { [string]: any }?, -- default AdminConfig.Limits
	Register: ((name: string, handler: (player: Player, args: { any }) -> ()) -> any)?, -- debug command sink
	Warn: ((message: string) -> ())?, -- bug reports (default warn)
	Logger: any?, -- Info lines (default Log "Admin")
}

------------------------------------------------------------------------------------------------
-- Live lookups (default effects and env)
------------------------------------------------------------------------------------------------

local function servicesFolder(): Instance?
	return script.Parent
end

-- Lazy table of the game's service modules: ctx.Services.DamageService requires it on first use.
local function newServices(overrides: { [string]: any }?): any
	local cache: { [string]: any } = {}
	return setmetatable({}, {
		__index = function(_, name: string): any
			if overrides ~= nil and overrides[name] ~= nil then
				return overrides[name]
			end
			local cached = cache[name]
			if cached ~= nil then
				return cached
			end
			local folder = servicesFolder()
			local module = if folder and type(name) == "string" then folder:FindFirstChild(name) else nil
			if module == nil or not module:IsA("ModuleScript") then
				return nil
			end
			local value = (require :: any)(module)
			cache[name] = value
			return value
		end,
	})
end

local function attributeOf(instance: Instance?, name: string): any
	if instance == nil then
		return nil
	end
	local ok, value = pcall(function(): any
		return (instance :: any):GetAttribute(name)
	end)
	return if ok then value else nil
end

local function liveTeams(): { { Id: number, Name: string } }
	local teams = {}
	local folder = ReplicatedStorage:FindFirstChild(Keys.Instances.TeamsFolder)
	if folder then
		for _, child in folder:GetChildren() do
			local id = attributeOf(child, Keys.TeamAttributes.TeamId) or tonumber(child.Name)
			if type(id) == "number" then
				local name = attributeOf(child, Keys.TeamAttributes.DisplayName)
				table.insert(teams, { Id = id, Name = if type(name) == "string" then name else "Team " .. id })
			end
		end
	end
	table.sort(teams, function(a, b)
		return a.Id < b.Id
	end)
	return teams
end

local function combatantRecords(): Instance?
	return ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
end

local function liveBots(): { { Id: number, Name: string, TeamId: number? } }
	local bots = {}
	local folder = combatantRecords()
	if folder then
		for _, record in folder:GetChildren() do
			if attributeOf(record, Keys.CombatantAttributes.Kind) == "Bot" then
				local id = attributeOf(record, Keys.CombatantAttributes.Id) or tonumber(record.Name)
				if type(id) == "number" then
					local name = attributeOf(record, Keys.CombatantAttributes.DisplayName)
					local teamId = attributeOf(record, Keys.CombatantAttributes.TeamId)
					table.insert(bots, {
						Id = id,
						Name = if type(name) == "string" then name else "Bot " .. id,
						TeamId = if type(teamId) == "number" then teamId else nil,
					})
				end
			end
		end
	end
	table.sort(bots, function(a, b)
		return a.Id < b.Id
	end)
	return bots
end

local function liveTeamOf(player: any): number?
	local id = attributeOf(player, COMBATANT_ID)
	local folder = combatantRecords()
	if type(id) ~= "number" or folder == nil then
		return nil
	end
	local record = folder:FindFirstChild(tostring(id))
	local teamId = attributeOf(record, Keys.CombatantAttributes.TeamId)
	return if type(teamId) == "number" then teamId else nil
end

local itemCatalog: any = nil
local modeCatalog: any = nil
local function sharedConfig(): (any, any)
	if itemCatalog == nil then
		local ok, value = pcall(function(): any
			return (require :: any)((ReplicatedStorage :: any).Shared.Config.ItemCatalog)
		end)
		itemCatalog = if ok then value else false
	end
	if modeCatalog == nil then
		local ok, value = pcall(function(): any
			return (require :: any)((ReplicatedStorage :: any).Shared.Modes.ModeCatalog)
		end)
		modeCatalog = if ok then value else false
	end
	return (itemCatalog or nil), (modeCatalog or nil)
end

local function liveMaps(services: any): { any }
	local maps = {}
	pcall(function()
		local mapService = services.MapService
		for _, id in mapService:GetMapIds() do
			local info = mapService:GetMapInfo(id)
			if info ~= nil then
				table.insert(maps, info)
			end
		end
	end)
	return maps
end

local function defaultEffects(getServices: () -> any): Effects
	return {
		IsStudio = function(): boolean
			return RunService:IsStudio()
		end,
		Now = function(): number
			return os.time()
		end,
		Kick = function(player: Player, message: string)
			if RunService:IsStudio() then
				log:Info("Studio never kicks: would kick %s (%s)", player.Name, message)
				return
			end
			player:Kick(message)
		end,
		Ban = function(config: { [string]: any }): (boolean, string?)
			if RunService:IsStudio() then
				return false, "Studio never bans"
			end
			local ok, problem = pcall(function()
				(Players :: any):BanAsync(config)
			end)
			return ok, if ok then nil else tostring(problem)
		end,
		Unban = function(config: { [string]: any }): (boolean, string?)
			if RunService:IsStudio() then
				return false, "Studio never unbans"
			end
			local ok, problem = pcall(function()
				(Players :: any):UnbanAsync(config)
			end)
			return ok, if ok then nil else tostring(problem)
		end,
		FilterBroadcast = function(text: string, fromUserId: number): (boolean, string)
			local ok, filtered = pcall(function(): string
				return TextService:FilterStringAsync(text, fromUserId):GetNonChatStringForBroadcastAsync()
			end)
			if ok and type(filtered) == "string" then
				return true, filtered
			end
			return false, "Couldn't filter the text"
		end,
		FilterForUser = function(text: string, fromUserId: number, toUserId: number): (boolean, string)
			local ok, filtered = pcall(function(): string
				return TextService:FilterStringAsync(text, fromUserId):GetNonChatStringForUserAsync(toUserId)
			end)
			if ok and type(filtered) == "string" then
				return true, filtered
			end
			return false, "Couldn't filter the text"
		end,
		GetUserIdFromName = function(name: string): number?
			local ok, userId = pcall(function(): number
				return Players:GetUserIdFromNameAsync(name)
			end)
			return if ok and type(userId) == "number" then userId else nil
		end,
		Fire = function(player: Player, payload: { [string]: any })
			local Net = (require :: any)((ReplicatedStorage :: any).Shared.Networking.Net)
			Net.Server.Fire("Notify", player, payload)
		end,
		FireAll = function(payload: { [string]: any })
			local Net = (require :: any)((ReplicatedStorage :: any).Shared.Networking.Net)
			Net.Server.FireAll("Notify", payload)
		end,
		GetEnv = function(caller: Player): { [string]: any }
			local items, modes = sharedConfig()
			return {
				Caller = caller,
				Players = Players:GetPlayers(),
				Teams = liveTeams(),
				Bots = liveBots(),
				IsDeployed = function(player: any): boolean
					return attributeOf(player, DEPLOYED) == true
				end,
				TeamOf = liveTeamOf,
				ItemCatalog = items,
				MapInfo = liveMaps(getServices()),
				ModeCatalog = modes,
			}
		end,
	}
end

------------------------------------------------------------------------------------------------
-- Runtime
------------------------------------------------------------------------------------------------

local function describeArgs(raw: { any }): { string }
	local out = {}
	for _, value in raw do
		table.insert(out, if type(value) == "string" then value else tostring(value))
	end
	return out
end

local function nameOf(player: any): string
	local ok, name = pcall(function(): any
		return player.Name
	end)
	return if ok and type(name) == "string" then name else "?"
end

local AdminService = {
	Name = "AdminService",
	Dependencies = {
		"SecurityService",
		"CharacterService",
		"DamageService",
		"MovementValidationService",
		"DataService",
		"InventoryService",
		"MatchService",
		"RotationService",
		"TeamService",
		"BotService",
		"WeaponService",
		"SpecialService",
		"SuperJumpService",
		"PaintService",
		"TurfGridService",
		"RespawnService",
		"MapService",
	},
	Prefix = PREFIX,
	CatalogCommand = CATALOG_COMMAND,
	NotAdminText = Dispatcher.NotAdmin,
}

function AdminService.new(options: Options?): any
	local opts: Options = options or {}
	local limits = opts.Limits or AdminConfig.Limits
	local logger = opts.Logger or log
	local report: (message: string) -> () = opts.Warn or function(message: string)
		warn(message)
	end
	local argTypes: any = opts.ArgTypes
	local argWalk: any = opts.ArgWalk

	local runtime: any = {}
	runtime.Admins = Admins.new(opts.Admins or AdminConfig.Admins)
	runtime.Audit = Audit.new(limits.AuditSize)
	runtime.Hooks = Hooks.new(report)
	runtime.Registry = nil :: any

	local services = newServices(opts.Services)
	local actionsOverride: any = opts.Actions
	local actionsLoaded: any = nil
	local function getServices(): any
		return services
	end
	local effects: Effects = defaultEffects(getServices)
	local unregisters: { [string]: any } = {}

	local function getArgTypes(): any
		if argTypes == nil then
			argTypes = sharedModule("ArgTypes")
		end
		return argTypes
	end

	local function getArgWalk(): any
		if argWalk == nil then
			argWalk = sharedModule("ArgWalk")
		end
		return argWalk
	end

	local registry: any = nil
	local function getRegistry(): any
		if registry == nil then
			registry = Registry.new({ ArgTypes = getArgTypes(), MaxArgs = MAX_ARGS, Prefix = PREFIX, Version = VERSION })
			runtime.Registry = registry
		end
		return registry
	end

	local function getActions(): any
		if actionsOverride ~= nil then
			return if actionsOverride == false then nil else actionsOverride
		end
		if actionsLoaded == nil then
			local module = script:FindFirstChild("Actions")
			if module ~= nil and module:IsA("ModuleScript") then
				local value, problem = Registry.loadModule(module)
				if value == nil then
					report("[Admin] AdminService.Actions did not load: " .. tostring(problem))
					actionsLoaded = false
				else
					actionsLoaded = value
				end
			end
		end
		return if actionsLoaded then actionsLoaded else nil
	end
	runtime.GetActions = getActions

	local function buildEnv(caller: any): { [string]: any }
		local ok, env = pcall(effects.GetEnv, caller)
		local result: { [string]: any } = if ok and type(env) == "table" then table.clone(env) else {}
		if not ok then
			report("[Admin] GetEnv failed: " .. tostring(env))
		end
		result.Caller = caller
		result.IsAdmin = function(userId: number): boolean
			return runtime.Admins:Is(userId)
		end
		return result
	end

	local function getCatalog(): any
		return getRegistry():Catalog()
	end

	local deps = {
		Admins = runtime.Admins,
		Hooks = runtime.Hooks,
		Audit = runtime.Audit,
		Limits = limits,
		Logger = logger,
		Warn = report,
		GetEffects = function(): Effects
			return effects
		end,
		GetArgTypes = getArgTypes,
		GetArgWalk = getArgWalk,
		GetServices = getServices,
		GetActions = getActions,
		GetCatalog = getCatalog,
		BuildEnv = buildEnv,
	}
	setmetatable(deps, {
		__index = function(_, key: string): any
			if key == "Registry" then
				return getRegistry()
			end
			return nil
		end,
	})

	local function fire(player: any, payload: { [string]: any }): boolean
		local ok, problem = pcall(effects.Fire, player, payload)
		if not ok then
			report("[Admin] Notify to " .. nameOf(player) .. " failed: " .. tostring(problem))
		end
		return ok
	end

	local function reply(player: any, name: string, result: Result)
		local data: { [string]: any } = { Command = name, Ok = result.Ok }
		if result.Lines ~= nil then
			data.Lines = result.Lines
		end
		if not result.Ok and type(result.Arg) == "number" then
			data.Arg = result.Arg -- the prompt the panel reopens
		end
		fire(player, { Kind = KIND_RESULT, Text = result.Text, Data = data })
	end

	-- Built-in hooks: the admin list (-100), kick / ban never on an admin (-90), the audit (-100).
	runtime.Hooks:Register("BeforeRun", function(ctx: any): string?
		if not runtime.Admins:IsPlayer(ctx.Caller) then
			return Dispatcher.NotAdmin
		end
		return nil
	end, -100)
	runtime.Hooks:Register("BeforeRun", function(ctx: any): (string?, number?)
		local command = ctx.Command
		if type(command) ~= "table" or not PROTECTED_COMMANDS[command.Name] then
			return nil
		end
		for index, value in ctx.Args do
			for _, target in Guards.targetsOf(value) do
				if Guards.isAdminTarget(runtime.Admins, target) then
					return string.format("You can't %s an admin", command.Name), index
				end
			end
		end
		return nil
	end, -90)
	runtime.Hooks:Register("AfterRun", function(ctx: any): string?
		local result = ctx.Result or { Ok = false, Text = "?" }
		local now = 0
		pcall(function()
			now = effects.Now()
		end)
		local args = describeArgs(ctx.Raw or {})
		runtime.Audit:Add({
			At = now,
			UserId = Admins.userIdOf(ctx.Caller) or 0,
			Name = nameOf(ctx.Caller),
			Command = ctx.Command.Name,
			Args = args,
			Ok = result.Ok == true,
			Text = tostring(result.Text),
			DryRun = ctx.DryRun == true,
		})
		logger:Info(
			"%s ran %s%s%s: %s %s",
			nameOf(ctx.Caller),
			ctx.Command.Name,
			if #args > 0 then " " .. table.concat(args, " ") else "",
			if ctx.DryRun then " (dry run)" else "",
			if result.Ok then "ok," else "failed,",
			tostring(result.Text)
		)
		return nil
	end, -100)

	function runtime.IsAdmin(_self: any, userId: any): boolean
		return runtime.Admins:Is(userId)
	end

	function runtime.GetAudit(_self: any): any
		return runtime.Audit
	end

	function runtime.GetCatalog(_self: any): any
		return getCatalog()
	end

	function runtime.GetCommand(_self: any, name: string): any
		return getRegistry():Get(name)
	end

	function runtime.RegisterHook(_self: any, kind: any, fn: any, priority: number?): () -> ()
		return runtime.Hooks:Register(kind, fn, priority)
	end

	function runtime.SetEffects(_self: any, overrides: { [string]: any }?)
		local base = defaultEffects(getServices)
		if overrides ~= nil then
			for key, value in overrides do
				if (base :: any)[key] == nil then
					error("AdminService:SetEffects: unknown effect " .. tostring(key), 2)
				end
				if type(value) ~= "function" then
					error("AdminService:SetEffects: " .. tostring(key) .. " must be a function", 2)
				end
				(base :: any)[key] = value
			end
		end
		effects = base
	end

	function runtime.GetEffects(_self: any): Effects
		return effects
	end

	function runtime.SetServices(_self: any, overrides: { [string]: any }?)
		services = newServices(overrides)
	end

	function runtime.SetActions(_self: any, actions: any?)
		actionsOverride = actions
	end

	-- Runs the pipeline for `name` (no prefix) and replies with Notify AdminResult. May yield (Run may).
	function runtime.Dispatch(_self: any, player: any, name: any, args: any): Result
		local result, def, ran = Dispatcher.run(deps, player, name, args)
		local commandName = if def ~= nil then def.Name else tostring(name)
		if not ran then
			logger:Info("refused %s from %s: %s", commandName, nameOf(player), result.Text)
		end
		reply(player, commandName, result)
		return result
	end

	function runtime.SendCatalog(_self: any, player: any): boolean
		if not runtime.Admins:IsPlayer(player) then
			return false
		end
		return fire(player, { Kind = KIND_CATALOG, Data = getCatalog() })
	end

	-- The Admin.catalog pull: admins get their catalog; anyone else (Studio only) a refusal.
	function runtime.HandleCatalog(self: any, player: any, args: any)
		if not runtime.Admins:IsPlayer(player) then
			logger:Info("refused catalog for %s: not an admin", nameOf(player))
			reply(player, "catalog", Context.result(false, Dispatcher.NotAdmin, nil))
			return
		end
		if type(args) == "table" and #args > 0 then
			reply(player, "catalog", Context.result(false, "The catalog takes no arguments", nil))
			return
		end
		self:SendCatalog(player)
	end

	local sink = opts.Register
	local catalogPulled = false

	local function register(name: string)
		if sink == nil or unregisters[name] ~= nil then
			return
		end
		local ok, unregister = pcall(sink, PREFIX .. name, function(player: Player, args: { any })
			runtime:Dispatch(player, name, args)
		end)
		if ok then
			unregisters[name] = if type(unregister) == "function" then unregister else true
		else
			report("[Admin] could not register " .. PREFIX .. name .. ": " .. tostring(unregister))
		end
	end

	function runtime.AddCommand(_self: any, source: any): (boolean, string?)
		local def = source
		if typeof(source) == "Instance" then
			local value, problem = Registry.loadModule(source)
			if value == nil then
				return false, problem
			end
			def = value
			if type(def) == "table" and def.Name ~= source.Name then
				return false, string.format("%s: Name is %s but the module is named %s", source:GetFullName(), tostring(def.Name), source.Name)
			end
		end
		local ok, problem = getRegistry():Add(def)
		if not ok then
			return false, problem
		end
		register(def.Name)
		return true, nil
	end

	function runtime.RemoveCommand(_self: any, name: string)
		getRegistry():Remove(name)
		local unregister = unregisters[name]
		unregisters[name] = nil
		if type(unregister) == "function" then
			pcall(unregister)
		end
	end

	-- Connects the debug command sink (SecurityService:RegisterDebugCommand in the live unit):
	-- registers the internal catalog pull (Admin.catalog) and every command added so far. Commands
	-- added later register as they are added.
	function runtime.Attach(self: any, newSink: (name: string, handler: (player: Player, args: { any }) -> ()) -> any)
		sink = newSink
		if not catalogPulled then
			local ok, unregister = pcall(newSink, CATALOG_COMMAND, function(player: Player, args: { any })
				self:HandleCatalog(player, args)
			end)
			if ok then
				catalogPulled = true
				unregisters[" catalog"] = unregister
			else
				report("[Admin] could not register " .. CATALOG_COMMAND .. ": " .. tostring(unregister))
			end
		end
		for _, def in getRegistry():List() do
			register(def.Name)
		end
	end

	-- IsAdmin = true for admins (never written for anyone else), then their catalog.
	function runtime.MarkPlayer(self: any, player: Player)
		if not runtime.Admins:IsPlayer(player) then
			return
		end
		local ok = pcall(function()
			player:SetAttribute(IS_ADMIN, true)
		end)
		if ok then
			logger:Info("%s is an admin", nameOf(player))
			self:SendCatalog(player)
		end
	end

	function runtime.UnregisterAll(_self: any)
		for key, unregister in unregisters do
			if type(unregister) == "function" then
				pcall(unregister)
			end
			unregisters[key] = nil
		end
	end

	if opts.Effects ~= nil then
		runtime:SetEffects(opts.Effects)
	end
	for _, source in opts.Commands or {} do
		local ok, problem = runtime:AddCommand(source)
		if not ok then
			report("[Admin] command skipped: " .. tostring(problem))
		end
	end
	if sink ~= nil then
		runtime:Attach(sink)
	end
	return runtime
end

------------------------------------------------------------------------------------------------
-- The live unit
------------------------------------------------------------------------------------------------

local live: any = nil
local connections: { RBXScriptConnection } = {}

local function liveRuntime(): any
	if live == nil then
		live = AdminService.new()
	end
	return live
end

local function loadCommand(module: Instance)
	if not module:IsA("ModuleScript") then
		return
	end
	local ok, problem = liveRuntime():AddCommand(module)
	if not ok then
		warn("[Admin] command " .. module:GetFullName() .. " skipped: " .. tostring(problem))
	end
end

function AdminService:Init()
	assert(RunService:IsServer(), "AdminService runs on the server only")
	local SecurityService = (require :: any)(script.Parent.SecurityService)
	local runtime = liveRuntime()
	SecurityService:SetDebugAuthorizer(function(player: Player): boolean
		return runtime.Admins:IsPlayer(player)
	end)
	runtime:Attach(function(name: string, handler: (player: Player, args: { any }) -> ()): any
		return SecurityService:RegisterDebugCommand(name, handler)
	end)

	local commands = script:FindFirstChild("Commands")
	if commands ~= nil then
		for _, child in commands:GetChildren() do
			loadCommand(child)
		end
		-- A command module parented later (e.g. pushed after the boot) is picked up too.
		table.insert(connections, commands.ChildAdded:Connect(function(child: Instance)
			task.defer(function()
				if child.Parent == commands and runtime:GetCommand(child.Name) == nil then
					loadCommand(child)
				end
			end)
		end))
		table.insert(connections, commands.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("ModuleScript") then
				local def = runtime:GetCommand(child.Name)
				if def ~= nil then
					runtime:RemoveCommand(child.Name)
				end
			end
		end))
	end
	log:Info("%d admin commands registered", runtime.Registry and runtime.Registry:Count() or 0)
end

-- (admin dashboard 2026-10-14) Powers.Start tracks every player's CombatantId, then PowerEffects listens.
-- (review fix 2026-10-14) Each in its own pcall, Powers first: a broken PowerEffects never leaves the store unstarted.
local function startPowers()
	local powersModule = script:FindFirstChild("Powers")
	if powersModule == nil or not powersModule:IsA("ModuleScript") then
		return
	end
	local ok, problem = pcall(function()
		local Powers = (require :: any)(powersModule)
		Powers.Start()
	end)
	if not ok then
		warn("[Admin] the admin power store did not start: " .. tostring(problem))
	end
	local effectsModule = script:FindFirstChild("PowerEffects")
	if effectsModule == nil or not effectsModule:IsA("ModuleScript") then
		return
	end
	local started, why = pcall(function()
		local PowerEffects = (require :: any)(effectsModule)
		PowerEffects.Start()
	end)
	if not started then
		warn("[Admin] the admin power effects did not start: " .. tostring(why))
	end
end

function AdminService:Start()
	local runtime = liveRuntime()
	runtime.GetActions() -- load AdminService.Actions now (its listeners), if it exists
	startPowers()
	table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
		runtime:MarkPlayer(player)
	end))
	for _, player in Players:GetPlayers() do
		runtime:MarkPlayer(player)
	end
end

function AdminService:Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

function AdminService:RegisterHook(kind: any, fn: (ctx: any) -> string?, priority: number?): () -> ()
	return liveRuntime():RegisterHook(kind, fn, priority)
end

function AdminService:SetEffects(overrides: { [string]: any }?)
	liveRuntime():SetEffects(overrides)
end

function AdminService:SetServices(overrides: { [string]: any }?)
	liveRuntime():SetServices(overrides)
end

function AdminService:SetActions(actions: any?)
	liveRuntime():SetActions(actions)
end

function AdminService:Dispatch(player: Player, name: string, args: { any }?): Result
	return liveRuntime():Dispatch(player, name, args)
end

function AdminService:SendCatalog(player: Player): boolean
	return liveRuntime():SendCatalog(player)
end

function AdminService:GetCatalog(): any
	return liveRuntime():GetCatalog()
end

function AdminService:IsAdmin(userId: number): boolean
	return liveRuntime():IsAdmin(userId)
end

function AdminService:GetAudit(): any
	return liveRuntime():GetAudit()
end

function AdminService:GetCommand(name: string): any
	return liveRuntime():GetCommand(name)
end

return AdminService
