--!strict
--[[
	PaintTransport — the ONE place the paint units touch the network: a thin adapter over
	Shared/Networking/Net (CONTRACTS.md §3) for PaintSplatBatch / PaintSnapshot / PaintReset
	(server -> client, reliable) and RequestPaintSnapshot (client -> server, validated by Schema).
	Tests inject fake transports with the same shape (PaintService:_SetTransport,
	PaintController:_SetTransport).

	`Available` is false when Net has not been initialised in this VM (Edit-mode tools and specs);
	sends are then dropped instead of raising. (audit 2026-11-12, shared#12) In a running game that is a boot-order
	bug (the client would never get paint): Client() warns once then.
	Owner: Chat 04.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Core = require(ReplicatedStorage.Shared.Types.Core)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)

type Connection = Core.Connection

export type ServerHandler = (player: Player, payload: any) -> ()
export type ClientHandler = (payload: any) -> ()
export type Validator = (payload: any) -> (boolean, string?)

export type ServerTransport = {
	Available: boolean,
	On: (name: string, handler: ServerHandler) -> Connection?,
	SetValidator: ((name: string, validator: Validator) -> ())?,
	Fire: (name: string, player: Player, payload: any) -> (),
	FireAll: (name: string, payload: any) -> (),
}

export type ClientTransport = {
	Available: boolean,
	On: (name: string, handler: ClientHandler) -> Connection?,
	Fire: (name: string, payload: any) -> (),
}

local PaintTransport = {}

local MESSAGES: { [string]: string } = {
	SplatBatch = "PaintSplatBatch",
	Snapshot = "PaintSnapshot",
	Reset = "PaintReset",
	RequestSnapshot = "RequestPaintSnapshot",
}

-- (audit 2026-11-13, Round 5, shared#21) checked by the first live transport, not at require time: a name missing from
-- Remotes still fails loudly, without taking PaintService / PaintController's require down with it
local messagesChecked = false
local function checkMessages()
	if messagesChecked then
		return
	end
	for _, name in MESSAGES do
		assert(Remotes[name] ~= nil, "PaintTransport: message " .. name .. " is missing from Remotes")
	end
	messagesChecked = true
end

PaintTransport.Messages = table.freeze(MESSAGES)

-- RequestPaintSnapshot carries an empty payload (Types/Net Empty since audit shared#20; the client sends {}); an optional
-- ClientVersion is still accepted, as before.
PaintTransport.RequestSnapshotValidator = Schema.table({
	ClientVersion = Schema.optional(Schema.string({ maxLength = NetworkConfig.MaxStringLength })),
}) :: Validator

local function noConnection(): Connection?
	return nil
end

local warnedInactive = false -- (audit 2026-11-12, shared#12)

-- A transport that sends nothing (placeholder before Init, tools).
function PaintTransport.InactiveServer(): ServerTransport
	return { Available = false, On = noConnection, SetValidator = nil, Fire = function() end, FireAll = function() end }
end

function PaintTransport.InactiveClient(): ClientTransport
	return { Available = false, On = noConnection, Fire = function() end }
end

-- The live server transport (Net.Server).
function PaintTransport.Server(): ServerTransport
	checkMessages()
	local server = Net.Server
	return {
		Available = server.IsInitialized(),
		On = function(name: string, handler: ServerHandler): Connection?
			return server.On(name, handler)
		end,
		SetValidator = function(name: string, validator: Validator)
			server.SetValidator(name, validator)
		end,
		Fire = function(name: string, player: Player, payload: any)
			if server.IsInitialized() then
				server.Fire(name, player, payload)
			end
		end,
		FireAll = function(name: string, payload: any)
			if server.IsInitialized() then
				server.FireAll(name, payload)
			end
		end,
	}
end

-- The live client transport (Net.Client). Inactive when Net.Client has not been initialised.
function PaintTransport.Client(): ClientTransport
	checkMessages()
	local client = Net.Client
	if not client.IsInitialized() then
		if RunService:IsRunning() and not warnedInactive then
			warnedInactive = true
			warn("[PaintTransport] Net.Client is not initialised yet: this client gets no paint (Client() asked too early)")
		end
		return PaintTransport.InactiveClient()
	end
	return {
		Available = true,
		On = function(name: string, handler: ClientHandler): Connection?
			return client.On(name, handler)
		end,
		Fire = function(name: string, payload: any)
			client.Fire(name, payload)
		end,
	}
end

return PaintTransport
