--!strict
--[[
	Bindings — the ONE adapter between the game's replicated data and the match HUD's Store.

	  * combatant records  <Root>.Combatants.<Id> attributes (Keys.CombatantAttributes)
	  * teams / inks        <Root>.Teams.<TeamId> (DisplayName, Color), <Root>.PaintOwners.<OwnerId> Color3Values
	  * match               Keys.MatchAttributes on the match host
	  * the local player    Keys.PlayerAttributes (CombatantId, Deployed, LoadoutIndex) on the player host
	  * server messages     Bindings.Events (Net.Client.On); state messages update the Store, then every
	                        valid message goes to `onEvent(name, payload)` (the HUD's presenters)
	A Source says where those live: the live game (Bindings.live) or a preview folder with the same layout
	plus an Events BindableEvent fired as (messageName, payload) (Bindings.preview, DevBridge fake data).
	Both go through exactly this code. Payloads are shape-checked; a malformed one is dropped with a warning.
	(2026-10-22, map voting B11 / D19) Notify Kind "MapVote" (the server's answer to RequestMapVote) is a state message
	too: store:OnVoteAnswer keeps it, and the sanitised answer is the event's `extra` (MatchHud hands it to the vote
	screen's OnVoteAnswer).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoreTypes = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Store = require(script.Parent.Store)

type Store = Store.Store

local ATTR = Keys.CombatantAttributes
local MATCH = Keys.MatchAttributes
local TEAM = Keys.TeamAttributes
local PLAYER = Keys.PlayerAttributes
local INSTANCES = Keys.Instances

export type Source = {
	Kind: "Live" | "Preview",
	Root: Instance, -- where the Combatants / Teams / PaintOwners folders live (or will appear)
	MatchHost: Instance, -- carries Keys.MatchAttributes
	PlayerHost: Instance, -- carries Keys.PlayerAttributes of the viewer
	Subscribe: ((name: string, handler: (payload: any) -> ()) -> CoreTypes.Connection?)?,
}

export type Binding = {
	Destroy: (self: Binding) -> (),
	IsBound: (self: Binding) -> boolean,
}

local Bindings = {}

Bindings.PREVIEW_FOLDER = "MatchHudPreview"

-- Every server -> client message the HUD listens to (CONTRACTS §3, WAVE_H §4.2).
Bindings.Events = table.freeze({
	"MatchStateChanged",
	"MatchScoreUpdated",
	"MatchResults",
	"CombatFeedback",
	"CombatantEliminated",
	"SplatPayout", -- (2026-11-13, audit client_ui_hud#13) the server's coins of a splat, to each earner
	"DamageTaken",
	"RewardGranted",
	"PlayerDataSync",
	"RotationStateChanged",
	"Notify",
})

local function num(value: any): number?
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return nil
end

-- Minimal shape checks: the server is trusted, but a malformed payload must never break the HUD.
local VALIDATORS: { [string]: (any) -> boolean } = {
	MatchStateChanged = function(p)
		return type(p.Phase) == "string" and type(p.MatchId) == "string"
	end,
	MatchScoreUpdated = function(p)
		return type(p.Teams) == "table"
	end,
	MatchResults = function(p)
		return type(p.MatchId) == "string"
			and type(p.Teams) == "table"
			and type(p.Combatants) == "table"
			and type(p.Winner) == "table"
	end,
	CombatFeedback = function(p)
		return num(p.VictimId) ~= nil and num(p.Amount) ~= nil
	end,
	CombatantEliminated = function(p)
		return num(p.VictimId) ~= nil
	end,
	DamageTaken = function(p)
		return num(p.Amount) ~= nil
	end,
	RewardGranted = function(p)
		return num(p.Xp) ~= nil
	end,
	SplatPayout = function(p)
		return num(p.VictimId) ~= nil and type(p.Lines) == "table" and (p.Role == "Killer" or p.Role == "Assist")
	end,
	PlayerDataSync = function(p)
		return num(p.Level) ~= nil
	end,
	RotationStateChanged = function(p)
		return type(p.Phase) == "string"
	end,
	Notify = function(p)
		-- (2026-10-22, map voting) a vote answer carries its Data { Ok, Reason?, OptionId?, MapId? }
		return type(p.Kind) == "string" and (p.Kind ~= "MapVote" or type(p.Data) == "table")
	end,
}

Bindings.validate = function(name: string, payload: any): boolean
	if type(payload) ~= "table" then
		return false
	end
	local validator = VALIDATORS[name]
	return validator == nil or validator(payload)
end

function Bindings.recordId(record: Instance): number?
	return num(record:GetAttribute(ATTR.Id)) or tonumber(record.Name)
end

function Bindings.live(net: { On: (name: string, handler: (payload: any) -> ()) -> CoreTypes.Connection }?): Source
	return {
		Kind = "Live",
		Root = ReplicatedStorage,
		MatchHost = ReplicatedStorage,
		PlayerHost = Players.LocalPlayer,
		Subscribe = if net ~= nil
			then function(name: string, handler: (payload: any) -> ()): CoreTypes.Connection?
				local ok, connection = pcall(net.On, name, handler)
				if ok then
					return connection
				end
				warn(string.format("[MatchHud] cannot listen to %s: %s", name, tostring(connection)))
				return nil
			end
			else nil,
	}
end

local function child(folder: Instance, name: string, className: string): Instance
	local existing = folder:FindFirstChild(name)
	if existing ~= nil then
		return existing
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = folder
	return created
end

-- Creates (or reuses) the preview folder layout under `parent`.
function Bindings.ensurePreviewFolder(parent: Instance): Folder
	local folder = child(parent, Bindings.PREVIEW_FOLDER, "Folder") :: Folder
	child(folder, INSTANCES.CombatantsFolder, "Folder")
	child(folder, INSTANCES.TeamsFolder, "Folder")
	child(folder, INSTANCES.PaintOwnersFolder, "Folder")
	child(folder, "Match", "Folder")
	child(folder, "Player", "Folder")
	child(folder, "Events", "BindableEvent")
	return folder
end

function Bindings.preview(folder: Instance): Source
	local events = folder:FindFirstChild("Events")
	return {
		Kind = "Preview",
		Root = folder,
		MatchHost = folder:FindFirstChild("Match") or folder,
		PlayerHost = folder:FindFirstChild("Player") or folder,
		Subscribe = if events ~= nil and events:IsA("BindableEvent")
			then function(name: string, handler: (payload: any) -> ()): CoreTypes.Connection?
				local connection = events.Event:Connect(function(messageName: any, payload: any)
					if messageName == name then
						handler(payload)
					end
				end)
				return {
					Connected = true,
					Disconnect = function(self: any)
						self.Connected = false
						connection:Disconnect()
					end,
				} :: any
			end
			else nil,
	}
end

-- Applies a state message to the store; returns extra data for the presenters (score gains).
local function applyState(store: Store, name: string, payload: any, clock: number): any
	if name == "MatchStateChanged" then
		store:OnMatchState(payload)
	elseif name == "MatchScoreUpdated" then
		return store:OnScores(payload)
	elseif name == "MatchResults" then
		store.Results = payload
		store.Version += 1
	elseif name == "RewardGranted" then
		store.Reward = payload
		store.Version += 1
	elseif name == "PlayerDataSync" then
		store.Profile = payload
		store.Version += 1
	elseif name == "RotationStateChanged" then
		store:OnRotation(payload, clock)
	elseif name == "Notify" and payload.Kind == "MapVote" then
		-- (2026-10-22, map voting B11) the server's answer to RequestMapVote; the sanitised answer goes to the presenters
		return store:OnVoteAnswer(payload.Data, clock)
	end
	return nil
end

Bindings.applyState = applyState

--[[
	Binds `source` to `store`. `onEvent(name, payload, extra)` receives every valid server message after
	the store took it (extra: MatchScoreUpdated -> { [CombatantId]: score gain }; (2026-10-22) Notify MapVote -> the
	Store.VoteAnswer).
]]
function Bindings.bind(store: Store, source: Source, onEvent: (name: string, payload: any, extra: any) -> ()): Binding
	local maid = Maid.new()
	local recordConnections: { [Instance]: RBXScriptConnection } = {}
	local bound = true

	-- The viewer's attributes.
	local function readPlayer(name: string)
		store:SetPlayerAttribute(name, source.PlayerHost:GetAttribute(name))
	end
	for _, name in { PLAYER.CombatantId, PLAYER.Deployed, PLAYER.LoadoutIndex } do
		readPlayer(name)
		maid:Add(source.PlayerHost:GetAttributeChangedSignal(name):Connect(function()
			readPlayer(name)
		end))
	end

	-- Combatant records.
	local function watchRecord(record: Instance)
		local id = Bindings.recordId(record)
		local existing: RBXScriptConnection? = recordConnections[record]
		if id == nil or existing ~= nil then
			return
		end
		store:Ensure(id)
		for name, value in record:GetAttributes() do
			store:ApplyAttribute(id, name, value)
		end
		recordConnections[record] = record.AttributeChanged:Connect(function(name: string)
			store:ApplyAttribute(id, name, record:GetAttribute(name))
		end)
	end
	local function unwatchRecord(record: Instance)
		local connection: RBXScriptConnection? = recordConnections[record]
		if connection ~= nil then
			connection:Disconnect()
			recordConnections[record] = nil
		end
		local id = Bindings.recordId(record)
		if id ~= nil then
			store:MarkRemoved(id)
		end
	end
	local function watchCombatants(folder: Instance)
		for _, record in folder:GetChildren() do
			watchRecord(record)
		end
		maid:Add(folder.ChildAdded:Connect(watchRecord))
		maid:Add(folder.ChildRemoved:Connect(unwatchRecord))
	end

	-- Teams and inks.
	local function readTeam(team: Instance)
		local teamId = num(team:GetAttribute(TEAM.TeamId)) or tonumber(team.Name)
		if teamId == nil then
			return
		end
		local name = team:GetAttribute(TEAM.DisplayName)
		local color = team:GetAttribute(TEAM.Color)
		store:SetTeam(teamId, if type(name) == "string" then name else nil, if typeof(color) == "Color3" then color else nil)
	end
	local function watchTeams(folder: Instance)
		local function add(team: Instance)
			readTeam(team)
			maid:Add(team.AttributeChanged:Connect(function()
				readTeam(team)
			end))
		end
		for _, team in folder:GetChildren() do
			add(team)
		end
		maid:Add(folder.ChildAdded:Connect(add))
	end
	local function readOwner(value: Instance)
		local ownerId = tonumber(value.Name)
		if ownerId ~= nil and value:IsA("Color3Value") then
			store:SetOwnerColor(ownerId, value.Value)
		end
	end
	local function watchOwners(folder: Instance)
		local function add(value: Instance)
			readOwner(value)
			if value:IsA("Color3Value") then
				maid:Add(value.Changed:Connect(function()
					readOwner(value)
				end))
			end
		end
		for _, value in folder:GetChildren() do
			add(value)
		end
		maid:Add(folder.ChildAdded:Connect(add))
		maid:Add(folder.ChildRemoved:Connect(function(value: Instance)
			local ownerId = tonumber(value.Name)
			if ownerId ~= nil then
				store:SetOwnerColor(ownerId, nil)
			end
		end))
	end

	local watched: { [string]: boolean } = {}
	local function tryFolder(folder: Instance)
		if watched[folder.Name] then
			return
		end
		if folder.Name == INSTANCES.TeamsFolder then
			watched[folder.Name] = true
			watchTeams(folder)
		elseif folder.Name == INSTANCES.PaintOwnersFolder then
			watched[folder.Name] = true
			watchOwners(folder)
		elseif folder.Name == INSTANCES.CombatantsFolder then
			watched[folder.Name] = true
			watchCombatants(folder)
		end
	end
	-- Teams and inks first so the first records already have their colours.
	for _, name in { INSTANCES.TeamsFolder, INSTANCES.PaintOwnersFolder, INSTANCES.CombatantsFolder } do
		local folder = source.Root:FindFirstChild(name)
		if folder ~= nil then
			tryFolder(folder)
		end
	end
	maid:Add(source.Root.ChildAdded:Connect(tryFolder))

	-- Match attributes.
	for _, name in MATCH :: { [string]: string } do
		store:SetMatchAttribute(name, source.MatchHost:GetAttribute(name))
	end
	maid:Add(source.MatchHost.AttributeChanged:Connect(function(name: string)
		if (MATCH :: any)[name] ~= nil and store:SetMatchAttribute(name, source.MatchHost:GetAttribute(name)) then
			store.Version += 1
		end
	end))

	-- Server messages.
	local subscribe = source.Subscribe
	if subscribe ~= nil then
		for _, name in Bindings.Events do
			local connection = subscribe(name, function(payload: any)
				if not bound then
					return
				end
				if not Bindings.validate(name, payload) then
					warn(string.format("[MatchHud] ignored malformed %s payload", name))
					return
				end
				local extra = applyState(store, name, payload, os.clock())
				onEvent(name, payload, extra)
			end)
			if connection ~= nil then
				maid:Add(connection)
			end
		end
	end

	maid:Add(function()
		for _, connection in recordConnections do
			connection:Disconnect()
		end
		table.clear(recordConnections)
	end)

	return {
		Destroy = function(_self: Binding)
			bound = false
			maid:Destroy()
		end,
		IsBound = function(_self: Binding): boolean
			return bound
		end,
	}
end

return Bindings
