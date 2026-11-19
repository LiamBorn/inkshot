--!strict
--[[
	CrateService — skin crates on the server (skin crates build, helper B, 2026-10-12; reference/skin_crates/build/
	CONTRACT.md §0, §3, §4; PLAN.md §6.1). Crates open only in the lobby and every lobby player watches the show; for
	now only admin commands give (`crate`) and open (`opencrate`) them: no player request, no new remote.

	Public API (CONTRACT §4):
	  :Give(player, crateId, count) -> (ok, newCount | err, added?)   adds to profile.Crates (clamped to MaxOwned), saves
	  :Count(player, crateId) -> number
	  :Open(player, crateId, count) -> (ok, data | err)   yields (the save); data = the CrateShow Data (§3)
	  :Rig(player, tier, count) -> (ok, err?)              session only, the player's own next rolls (admin craterig)
	Additive: :GetRig(player), :IsBusy(player), :State(), :GetCore() (specs).

	The rules live in CrateService/CrateCore (validation order, the one atomic save through
	InventoryService:GrantCopiesAsync, duplicates, the broadcast, late join), the rolls in CrateService/CrateRoll and
	the landing spots in CrateService/CratePlacement. This module wires them to the game:
	  * Notify: Net.Server.FireAll("Notify", { Kind = "CrateShow", Text = "", Data }) per opening, plus "CrateFeed" for
	    Legendary and up; late joiners get Net.Server.Fire("Notify", player, CrateShow) (CrateCore.Replay).
	  * Place: "Plate" while Workspace.<LobbyPlateConfig.FolderName>.<WalkersName>.<UserId> exists: Origin = that
	    walker's feet on the floor, Yaw = its facing, slots raycast onto the plate (walkers excluded) and pulled toward
	    the opener off ledges / stairs / pillars / the edge. Else "Pedestal" (no Origin, no Pos: each client uses its
	    own Workspace.InkLobbyStage.PedestalTop and plays it only for the opener).
	  * Late join: Player attribute Deployed turning false (client ready) or CharacterService.ClientReady in the lobby.
	  * Lobby only: Keys.PlayerAttributes.Deployed ~= true.
	Studio only: a DevBridge BindableFunction child: "State", "Give" { UserId?, CrateId, Count }, "Open" { UserId?,
	CrateId, Count }, "Rig" { UserId?, Tier, Count }, "FakeShow" { UserId?, CrateId, Count, Rarities?, NoFeed? }
	(a CrateShow with no data change). UserId defaults to the first player.
	Owner: skin crates build, helper B, 2026-10-12.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerUtil = require(ReplicatedStorage.Shared.Utilities.PlayerUtil)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)

local CharacterService = require(script.Parent.CharacterService)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)

local CrateCore = require(script.CrateCore)
local CratePlacement = require(script.CratePlacement)

local log = Log.new("CrateService")

local DEPLOYED = Keys.PlayerAttributes.Deployed
local PLATE = LobbyPlateConfig
local FEET_DROP = PLATE.Walker.RootSize.Y / 2 + PLATE.Walker.HipHeight

local CrateService = {
	Name = "CrateService",
	-- CharacterService: ClientReady (late join). DataService / InventoryService: the profile and the atomic grant.
	Dependencies = { "DataService", "InventoryService", "CharacterService" },
}

local core: CrateCore.CrateCore? = nil
local connections: { any } = {}
local playerConnections: { [Player]: RBXScriptConnection } = {}

local function isDeployed(player: any): boolean
	return typeof(player) == "Instance" and player:GetAttribute(DEPLOYED) == true
end

-- The opener's walker root on the lobby plate, or nil (plate off / not built / no walker).
local function walkerRoot(player: Player): (BasePart?, Instance?)
	if not PLATE.Enabled then
		return nil, nil
	end
	local plate = Workspace:FindFirstChild(PLATE.FolderName)
	local walkers = if plate ~= nil then plate:FindFirstChild(PLATE.WalkersName) else nil
	local walker = if walkers ~= nil then walkers:FindFirstChild(tostring(player.UserId)) else nil
	if walker == nil or not walker:IsA("Model") then
		return nil, plate
	end
	local root = walker.PrimaryPart or walker:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil, plate
end

-- (Koi Crate, helper KA, 2026-10-12) crateId: the crate's own layout and spacing (CrateMath.layout / footprint).
local function place(player: any, count: number, crateId: string?): CrateCore.Placement
	local root, plate = walkerRoot(player)
	if root == nil or plate == nil then
		return { Place = "Pedestal", Yaw = 0 }
	end
	local world = CratePlacement.plateWorld(plate, {
		WalkersName = PLATE.WalkersName,
		Center = PLATE.Origin,
		Radius = PLATE.Radius,
	})
	local origin = CratePlacement.feet(root.Position, world, FEET_DROP)
	local yaw = CratePlacement.yawOf(root.CFrame.LookVector)
	local positions = CratePlacement.place(origin, yaw, count, world, crateId)
	return { Place = "Plate", Origin = origin, Yaw = yaw, Positions = positions }
end

local function fireAll(payload: any)
	Net.Server.FireAll("Notify", payload)
end

local function fire(player: any, payload: any)
	if typeof(player) == "Instance" and player.Parent ~= nil then
		Net.Server.Fire("Notify", player, payload)
	end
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
		local counts = {}
		for _, player in Players:GetPlayers() do
			local mine = {}
			for _, crate in CrateConfig.List do
				mine[crate.Id] = current:Count(player, crate.Id)
			end
			counts[tostring(player.UserId)] = mine
		end
		state.Counts = counts
		return state
	elseif command == "FakeShow" then
		local player = if opts.UserId == 0 then nil else devPlayer(opts)
		local ok, result = current:FakeShow(player, opts.CrateId, opts.Count or 1, opts.Rarities, { NoFeed = opts.NoFeed == true })
		return { Ok = ok, Data = if ok then result else nil, Reason = if ok then nil else result }
	end
	local player = devPlayer(opts)
	if player == nil then
		return { Ok = false, Reason = "NoPlayer" }
	end
	if command == "Give" then
		local ok, result, added = current:Give(player, opts.CrateId, opts.Count or 1)
		return { Ok = ok, Count = if ok then result else nil, Added = added, Reason = if ok then nil else result }
	elseif command == "Open" then
		local ok, result = current:Open(player, opts.CrateId, opts.Count or 1)
		return { Ok = ok, Data = if ok then result else nil, Reason = if ok then nil else result }
	elseif command == "Rig" then
		local ok, why = current:Rig(player, opts.Tier, opts.Count or 1)
		return { Ok = ok, Reason = why, Rig = current:GetRig(player) }
	end
	error("CrateService DevBridge: unknown command " .. tostring(command), 2)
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

local function watch(player: Player)
	local current = core
	if current == nil or playerConnections[player] ~= nil then
		return
	end
	playerConnections[player] = player:GetAttributeChangedSignal(DEPLOYED):Connect(function()
		current:OnDeployed(player)
	end)
end

local function unwatch(player: Player)
	local connection = playerConnections[player]
	if connection ~= nil then
		connection:Disconnect()
		playerConnections[player] = nil
	end
	local current = core
	if current ~= nil then
		current:Forget(player)
	end
end

function CrateService:Init()
	core = CrateCore.new({
		Data = {
			GetData = function(player: any): any
				return DataService:GetProfileData(player)
			end,
			Update = function(player: any, mutator: (profile: any) -> ()): (boolean, string?)
				return DataService:Update(player, mutator)
			end,
			RequestSave = function(player: any)
				DataService:RequestSave(player)
			end,
		},
		Inventory = {
			Owns = function(player: any, id: string): boolean
				return InventoryService:Owns(player, id)
			end,
			GrantCopiesAsync = function(player: any, grants: { any }, apply: (profile: any) -> boolean): (boolean, string?, any)
				return InventoryService:GrantCopiesAsync(player, grants, apply)
			end,
		},
		FireAll = fireAll,
		Fire = fire,
		Now = function(): number
			return Workspace:GetServerTimeNow()
		end,
		Clock = os.time,
		NewRandom = function(): Random
			return Random.new()
		end,
		NewId = function(): string
			return HttpService:GenerateGUID(false)
		end,
		Place = place,
		IsDeployed = isDeployed,
		Players = function(): { any }
			return Players:GetPlayers()
		end,
		CurrencyMax = ProgressionConfig.CurrencyMax,
		Log = log,
	})
	if RunService:IsStudio() then
		createDevBridge()
	end
end

function CrateService:Start()
	local current = core :: CrateCore.CrateCore
	table.insert(connections, PlayerUtil.onPlayerAdded(watch))
	table.insert(connections, PlayerUtil.onPlayerRemoving(unwatch))
	local ready = (CharacterService :: any).ClientReady
	if type(ready) == "table" and type(ready.Connect) == "function" then
		table.insert(
			connections,
			ready:Connect(function(combatant: any)
				local player = if type(combatant) == "table" then combatant.Player else nil
				if typeof(player) == "Instance" and player:IsA("Player") then
					current:OnReady(player)
				end
			end)
		)
	else
		-- no ready signal: treat every player as ready when they join
		table.insert(connections, PlayerUtil.onPlayerAdded(function(player: Player)
			current:OnReady(player)
		end))
	end
end

function CrateService:Stop()
	for _, connection in connections do
		if typeof(connection) == "Instance" then
			connection:Destroy()
		else
			connection:Disconnect()
		end
	end
	table.clear(connections)
	for player in playerConnections do
		unwatch(player)
	end
end

------------------------------------------------------------------------------------------------
-- Public API (CONTRACT §4)
------------------------------------------------------------------------------------------------

function CrateService:Give(player: Player, crateId: string, count: number): (boolean, any, number?)
	local current = core
	if current == nil then
		return false, "Crates aren't ready yet"
	end
	return current:Give(player, crateId, count)
end

function CrateService:Count(player: Player, crateId: string): number
	local current = core
	return if current ~= nil then current:Count(player, crateId) else 0
end

function CrateService:Open(player: Player, crateId: string, count: number): (boolean, any)
	local current = core
	if current == nil then
		return false, "Crates aren't ready yet"
	end
	return current:Open(player, crateId, count)
end

function CrateService:Rig(player: Player, tier: string, count: number): (boolean, string?)
	local current = core
	if current == nil then
		return false, "Crates aren't ready yet"
	end
	return current:Rig(player, tier, count)
end

function CrateService:GetRig(player: Player): { Tier: string, Left: number }?
	local current = core
	return if current ~= nil then current:GetRig(player) else nil
end

function CrateService:IsBusy(player: Player): boolean
	local current = core
	return current ~= nil and current:IsBusy(player)
end

function CrateService:State(): { [string]: any }
	local current = core
	return if current ~= nil then current:State() else {}
end

function CrateService:GetCore(): CrateCore.CrateCore?
	return core
end

return CrateService
