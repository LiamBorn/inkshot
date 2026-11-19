--!strict
--[[
	EmoteService — the match emotes on the server (2026-10-14, GameplayNew HUD build, emote session;
	reference/gameplay_new/PLAN.md D9 ★A: a 6-emote wheel, Shared/Config/EmoteConfig).

	Remote: RequestEmote { Index } (Networking/Remotes, burst 4, 2 per s): 1..6 plays that emote, 0 stops it. The
	validator is local (EMOTE_VALIDATOR: Index an integer 0..#Emotes, nothing else), so RequestSchemas and the
	UIKit/Contracts validator count stay as they are. The rules live in EmoteService/EmoteCore:
	  * a start needs Player attribute Deployed, a living combatant record in kid form on the ground (State
	    KidGround), a live match phase (Intro / Playing / FinalPhase) and MinInterval (1 s) since this player's last
	    start; refusals are silent (the client checks the same rules before it sends);
	  * replication: Player attributes Emote (name) and EmoteAt (workspace:GetServerTimeNow()); every client plays
	    it on that player's puppet (EmoteController -> CharacterVisualController:SetEmote);
	  * it ends after its Duration, on a stop request, and as soon as the player's record shows a death, squid form
	    (or any state but KidGround / KidAir / KidEnemyInk), lower HP (a hit), or Deployed turns false. Moving and
	    firing are cancelled by the emoting client, which sends the stop.
	Purely cosmetic: nothing here touches damage, movement, ink or rewards.
	Attribute Enabled on this module: false = every request is ignored and playing emotes are cleared (rollback;
	EmoteController has its own).
	Public: :Play(player, index) -> Result   :StopEmote(player, reason?) -> boolean   :Playing(player) -> (name?, at?)
	        :GetCore() (specs)   :State()
	Studio only: DevBridge BindableFunction child: "State", "Play" { UserId?, Index }, "Stop" { UserId? }.
	Owner: GameplayNew emote session, 2026-10-14 (reference/gameplay_new_live/emote/CHANGES.md).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EmoteConfig = require(ReplicatedStorage.Shared.Config.EmoteConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)

local EmoteCore = require(script.EmoteCore)

export type Result = EmoteCore.Result

local log = Log.new("EmoteService")

local REQUEST = EmoteConfig.Request
local ATTR = EmoteConfig.Attributes
local PLAYER: any = Keys.PlayerAttributes
local COMBATANT: any = Keys.CombatantAttributes
local MATCH: any = Keys.MatchAttributes
local COMBATANTS_FOLDER: string = (Keys.Instances :: any).CombatantsFolder or "Combatants"

local EMOTE_VALIDATOR = Schema.table({
	Index = Schema.number({ min = EmoteConfig.StopIndex, max = #EmoteConfig.Emotes, integer = true }),
})

local EmoteService = {
	Name = "EmoteService",
	Dependencies = {} :: { string },
}

EmoteService.Validator = EMOTE_VALIDATOR -- (specs) the request's shape

local core: EmoteCore.EmoteCore? = nil
local connections: { any } = {}
local watches: { [Player]: { RBXScriptConnection } } = {}

local function enabled(): boolean
	return script:GetAttribute("Enabled") ~= false
end

local function recordOf(player: Player): Instance?
	local id = player:GetAttribute(PLAYER.CombatantId)
	if type(id) ~= "number" then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(COMBATANTS_FOLDER)
	return if folder ~= nil then folder:FindFirstChild(tostring(id)) else nil
end

local function read(player: any): EmoteCore.Snapshot
	local record = if typeof(player) == "Instance" and player:IsA("Player") then recordOf(player) else nil
	local hp = if record ~= nil then record:GetAttribute(COMBATANT.HP) else nil
	local state = if record ~= nil then record:GetAttribute(COMBATANT.State) else nil
	local phase = ReplicatedStorage:GetAttribute(MATCH.MatchPhase)
	-- Deployed: the rotation's attribute; without one (no RotationService) a player with a combatant record counts
	-- (TeamOutline.shown's rule)
	local deployed = if typeof(player) == "Instance" then player:GetAttribute(PLAYER.Deployed) else nil
	return {
		Deployed = deployed == true or (deployed == nil and record ~= nil),
		Alive = record ~= nil and record:GetAttribute(COMBATANT.Alive) == true,
		State = if type(state) == "number" then state else nil,
		Phase = if type(phase) == "string" then phase else nil,
		Hp = if type(hp) == "number" then hp else nil,
	}
end

local function write(player: any, name: string?, at: number?)
	if typeof(player) ~= "Instance" or player.Parent == nil then
		return
	end
	player:SetAttribute(ATTR.Emote, name)
	player:SetAttribute(ATTR.EmoteAt, at)
end

local function unwatch(player: any)
	local list = watches[player]
	if list ~= nil then
		for _, connection in list do
			connection:Disconnect()
		end
		watches[player] = nil
	end
end

-- While `player` emotes: their record (State, Alive, HP) and Deployed decide when it must end (EmoteCore:Check).
local function watch(player: any)
	unwatch(player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	local list: { RBXScriptConnection } = {}
	local function check()
		local current = core
		if current ~= nil then
			current:Check(player)
		end
	end
	table.insert(list, player:GetAttributeChangedSignal(PLAYER.Deployed):Connect(check))
	table.insert(list, player:GetAttributeChangedSignal(PLAYER.CombatantId):Connect(check))
	local record = recordOf(player)
	if record ~= nil then
		table.insert(list, record.AttributeChanged:Connect(function(name: string)
			if name == COMBATANT.State or name == COMBATANT.Alive or name == COMBATANT.HP then
				check()
			end
		end))
		table.insert(list, record.AncestryChanged:Connect(function()
			if record.Parent == nil then
				local current = core
				if current ~= nil then
					current:Stop(player, "Dead")
				end
			end
		end))
	end
	watches[player] = list
end

------------------------------------------------------------------------------------------------
-- DevBridge (Studio only)
------------------------------------------------------------------------------------------------

local function devPlayer(opts: { [string]: any }): Player?
	if type(opts.UserId) == "number" then
		return Players:GetPlayerByUserId(opts.UserId)
	end
	return Players:GetPlayers()[1]
end

local function devCommand(command: string, options: any): any
	local current = core
	if current == nil then
		return { Ok = false, Reason = "NotReady" }
	end
	local opts: { [string]: any } = if type(options) == "table" then options else {}
	if command == "State" then
		local state = current:State()
		state.Enabled = enabled()
		state.Request = (Remotes :: any)[REQUEST] ~= nil
		return state
	end
	local player = devPlayer(opts)
	if player == nil then
		return { Ok = false, Reason = "NoPlayer" }
	end
	if command == "Play" then
		return EmoteService:Play(player, opts.Index)
	elseif command == "Stop" then
		return { Ok = EmoteService:StopEmote(player, "Dev") }
	end
	error("EmoteService DevBridge: unknown command " .. tostring(command), 2)
end

local function createDevBridge()
	local old = script:FindFirstChild(Keys.Instances.DevBridge)
	if old ~= nil then
		old:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.Archivable = false
	bridge.OnInvoke = devCommand
	bridge.Parent = script
	table.insert(connections, bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function EmoteService:Init()
	local current = EmoteCore.new({
		Now = function(): number
			return Workspace:GetServerTimeNow()
		end,
		Read = read,
		Write = write,
		Schedule = function(seconds: number, callback: () -> ())
			task.delay(seconds, callback)
		end,
		Started = watch,
		Ended = function(player: any)
			unwatch(player)
		end,
	})
	core = current

	if (Remotes :: any)[REQUEST] ~= nil then
		Net.Server.SetValidator(REQUEST, EMOTE_VALIDATOR)
		table.insert(
			connections,
			Net.Server.On(REQUEST, function(player: Player, payload: any)
				if not enabled() then
					current:Stop(player, "Disabled")
					return
				end
				current:Handle(player, payload)
			end)
		)
	else
		log:Info("%s is not declared in Networking/Remotes yet: emotes only play through the DevBridge", REQUEST)
	end
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		unwatch(player)
		current:Forget(player)
	end))
	-- (rollback) turning Enabled off clears every emote that plays
	table.insert(connections, script:GetAttributeChangedSignal("Enabled"):Connect(function()
		if not enabled() then
			for _, player in Players:GetPlayers() do
				current:Stop(player, "Disabled")
			end
		end
	end))
	if RunService:IsStudio() then
		createDevBridge()
	end
end

function EmoteService:Start() end

function EmoteService:Stop()
	for player in watches do
		unwatch(player)
	end
	for _, connection in connections do
		if typeof(connection) == "Instance" then
			connection:Destroy()
		else
			connection:Disconnect()
		end
	end
	table.clear(connections)
end

------------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------------

-- Plays emote `index` (1..6) for `player` under the same rules as a request; 0 stops it.
function EmoteService:Play(player: Player, index: number): Result
	local current = core
	if current == nil or not enabled() then
		return { Ok = false, Reason = "Disabled" }
	end
	return current:Handle(player, { Index = index })
end

-- (not `Stop`: that name is the Loader's shutdown hook above)
function EmoteService:StopEmote(player: Player, reason: string?): boolean
	local current = core
	return current ~= nil and current:Stop(player, reason or "Server")
end

function EmoteService:Playing(player: Player): (string?, number?)
	local current = core
	if current == nil then
		return nil, nil
	end
	return current:Playing(player)
end

function EmoteService:State(): { [string]: any }
	local current = core
	return if current ~= nil then current:State() else {}
end

function EmoteService:GetCore(): EmoteCore.EmoteCore?
	return core
end

return EmoteService
