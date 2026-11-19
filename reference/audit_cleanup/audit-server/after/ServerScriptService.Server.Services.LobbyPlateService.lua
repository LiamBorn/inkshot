--!strict
--[[
	LobbyPlateService — the walkable lobby plate (2026-10-12, user: "Create a lobby for when a player loads into the
	game they will have a little base plate for them to walk around in"; the user chose a SHARED plate, the lobby menu
	staying on screen and plain walking / running / jumping).

	* Boot: builds Workspace.<LobbyPlateConfig.FolderName> (PlateBuilder: a round floating plate far past every
	  arena, streamed to every client) and marks it ready (attribute LobbyPlateReady).
	* Walkers: every player in the lobby (Player attribute Deployed == false: RotationService holds them out of the
	  world until they deploy) gets a Walker in <plate>.Walkers, named by UserId, at a random spot of the spawn pad.
	  Their own client runs its physics (network owner) and steers it; every client draws the player's avatar on it
	  (LobbyController.LobbyWalk). It goes when they deploy or leave and comes back (at the spawn pad) when they are
	  back in the lobby. It is NOT the player's Character and never a combatant's body: the match, damage, paint,
	  bots and movement validation never see it.
	* Safety: the walker collides with the plate only (collision groups: Walker <-> Plate, never Default or another
	  walker), so a client moving its walker anywhere cannot block or push anyone. A walker off the plate (fallen,
	  flung, moved by its client) is put back on the pad (Walker.inBounds, every Bounds.CheckInterval).
	* LobbyPlateConfig.Enabled = false: no plate, no walkers; clients show the old pedestal shot by themselves.
	Studio only: a DevBridge BindableFunction child: "State", "PutBack" { UserId? }.
	Owner: lobby plate (2026-10-12; reference/lobby_plate/CHANGES.md).
]]

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)

local PlateBuilder = require(script.PlateBuilder)
-- (matchmaking 2026-10-20) pure: QueueConfig + the DataModel (no service dependency)
local Deployment = require(script.Parent.PartyService.SocialKit.Deployment)
local Walker = require(script.Walker)

local log = Log.new("LobbyPlateService")

local CONFIG = LobbyPlateConfig
local DEPLOYED = Keys.PlayerAttributes.Deployed
local COMBATANT_ID = Keys.PlayerAttributes.CombatantId

local LobbyPlateService = {
	Name = "LobbyPlateService",
	Dependencies = {},
}

local plate: Model? = nil
local walkersFolder: Folder? = nil
local walkers: { [Player]: Model } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local connections: { any } = {}
local rng = Random.new()
local putBacks = 0

-- Walker <-> Plate only (registered once; Studio keeps groups registered between play sessions).
local function registerGroups()
	local groups = CONFIG.CollisionGroups
	for _, name in { groups.Walker, groups.Plate } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	for _, other in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(groups.Walker, other.name, other.name == groups.Plate)
	end
end

local function spawnFrame(): CFrame
	return Walker.spawnFrame(CONFIG, rng:NextNumber(), rng:NextNumber())
end

local function rootOf(model: Model): BasePart?
	local root = model.PrimaryPart
	return if root ~= nil and root.Parent == model then root else nil
end

local function putBack(model: Model)
	local root = rootOf(model)
	if root == nil then
		return
	end
	putBacks += 1
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	model:PivotTo(spawnFrame())
end

local function removeWalker(player: Player)
	local model = walkers[player]
	if model ~= nil then
		walkers[player] = nil
		model:Destroy()
	end
end

local function combatantOf(player: Player): number?
	local id = player:GetAttribute(COMBATANT_ID)
	return if type(id) == "number" then id else nil
end

local function addWalker(player: Player)
	local folder = walkersFolder
	if folder == nil or walkers[player] ~= nil then
		return
	end
	local model = Walker.build(CONFIG, {
		UserId = player.UserId,
		DisplayName = player.DisplayName,
		CombatantId = combatantOf(player),
	}, spawnFrame())
	model.Parent = folder
	walkers[player] = model
	local root = rootOf(model)
	if root ~= nil then
		local ok, problem = pcall(function()
			root:SetNetworkOwner(player)
		end)
		if not ok then
			log:Warn("walker of %s: SetNetworkOwner failed: %s", player.Name, tostring(problem))
		end
	end
end

-- A walker exactly while the player is in the lobby (Deployed == false), with their CombatantId once known.
local function sync(player: Player)
	if player.Parent ~= Players then
		removeWalker(player)
		return
	end
	if player:GetAttribute(DEPLOYED) == false then
		addWalker(player)
		local model = walkers[player]
		local id = combatantOf(player)
		if model ~= nil and id ~= nil and model:GetAttribute(CONFIG.Attributes.CombatantId) ~= id then
			model:SetAttribute(CONFIG.Attributes.CombatantId, id)
		end
	else
		removeWalker(player)
	end
end

local function watch(player: Player)
	if playerConnections[player] ~= nil then
		return
	end
	local function resync()
		sync(player)
	end
	playerConnections[player] = {
		player:GetAttributeChangedSignal(DEPLOYED):Connect(resync),
		player:GetAttributeChangedSignal(COMBATANT_ID):Connect(resync),
	}
	sync(player)
end

local function unwatch(player: Player)
	local list = playerConnections[player]
	if list ~= nil then
		for _, connection in list do
			connection:Disconnect()
		end
		playerConnections[player] = nil
	end
	removeWalker(player)
end

local function checkBounds()
	local broken: { Player } = {}
	for player, model in walkers do
		local root = rootOf(model)
		if root == nil or model.Parent == nil then
			table.insert(broken, player) -- something removed its root or the model: a fresh one (after the loop)
		elseif not Walker.inBounds(CONFIG, root.Position) then
			putBack(model)
		end
	end
	for _, player in broken do
		removeWalker(player)
		sync(player)
	end
end

local function ownerName(root: BasePart): string?
	local ok, owner = pcall(function(): Player?
		return root:GetNetworkOwner()
	end)
	return if ok and owner ~= nil then owner.Name else nil
end

function LobbyPlateService:Describe(): { [string]: any }
	local list = {}
	for player, model in walkers do
		local root = rootOf(model)
		table.insert(list, {
			Name = player.Name,
			UserId = player.UserId,
			CombatantId = model:GetAttribute(CONFIG.Attributes.CombatantId),
			Position = if root ~= nil then tostring(root.Position - CONFIG.Origin) else nil,
			Owner = if root ~= nil then ownerName(root) else nil,
		})
	end
	return {
		Enabled = CONFIG.Enabled,
		Plate = plate ~= nil and plate.Parent ~= nil,
		Walkers = list,
		PutBacks = putBacks,
	}
end

-- The walker of `player`, if they are in the lobby (specs, dev tools).
function LobbyPlateService:GetWalker(player: Player): Model?
	return walkers[player]
end

local function createDevBridge()
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: string, options: any): any
		local opts: { [string]: any } = if type(options) == "table" then options else {}
		if command == "State" then
			return LobbyPlateService:Describe()
		elseif command == "PutBack" then
			local player = if type(opts.UserId) == "number" then Players:GetPlayerByUserId(opts.UserId) else Players:GetPlayers()[1]
			local model = if player ~= nil then walkers[player] else nil
			if model ~= nil then
				putBack(model)
			end
			return LobbyPlateService:Describe()
		end
		error("LobbyPlateService DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	table.insert(connections, bridge)
end

function LobbyPlateService:Init()
	if not CONFIG.Enabled then
		return
	end
	registerGroups()
	if RunService:IsStudio() then
		createDevBridge()
	end
end

function LobbyPlateService:Start()
	if not CONFIG.Enabled then
		log:Info("lobby plate off (LobbyPlateConfig.Enabled)")
		return
	end
	-- (matchmaking 2026-10-20, reference/matchmaking/build/CONTRACT.md) a reserved match server has no lobby
	if Deployment.IsMatchServer() then
		log:Info("lobby plate off (match server)")
		return
	end
	-- (audit 2026-11-13, Lows: server_meta#44) the same loop again: a collision group another unit registered after this
	-- unit's Init (no Dependencies, so the boot order is free; every Init runs before any Start) must not collide with
	-- walkers either. PhysicsService fires no event when a group is registered, so Start is the last point to catch one
	registerGroups()
	local old = Workspace:FindFirstChild(CONFIG.FolderName)
	if old ~= nil then
		old:Destroy()
	end
	local built = PlateBuilder.build(CONFIG)
	local folder = Instance.new("Folder")
	folder.Name = CONFIG.WalkersName
	folder.Parent = built
	built.Parent = Workspace
	built:SetAttribute(CONFIG.ReadyAttribute, true)
	plate = built
	walkersFolder = folder

	table.insert(connections, Players.PlayerAdded:Connect(watch))
	table.insert(connections, Players.PlayerRemoving:Connect(unwatch))
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	local elapsed = 0
	table.insert(connections, RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= CONFIG.Bounds.CheckInterval then
			elapsed = 0
			checkBounds()
		end
	end))
	log:Info("lobby plate ready at %s", tostring(CONFIG.Origin))
end

function LobbyPlateService:Stop()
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

return LobbyPlateService
