--!strict
--[[
	CharacterService — combatant registry (players AND bots), replicated combatant records, character
	models, the authoritative CharacterState + timed modifiers, and the ink tank.

	Public API: Documentation/CONTRACTS.md §6 CharacterService (all methods implemented), plus the
	additive members documented in Documentation/handoffs/03-character-movement.md:
	  ModifierChanged: Signal<(Combatant, name, active)>, ClientReady: Signal<(Combatant)>,
	  :SetStateRequestValidator(fn?), :IsClientReady(id), :GetCharacter(id), :IsStarted().

	Wiring (this module): Players -> registry; CharacterAdded -> CharacterRig (the physical rig,
	ARCHITECTURE §9) -> AttachCharacter; RequestCharacterState / ClientReady through Net (Schema
	validators, corrections with Net.Server.Fire); a Heartbeat tick for modifier expiry, ink refill and
	throttled ink attributes. The logic lives in the private CombatantStore so specs can exercise it
	without Players or remotes.

	Until Chat 08 lands, player characters load the Roblox default way (CharacterAutoLoads) and are
	registered from Player.CharacterAdded; RespawnService will call SpawnCharacter/DespawnCharacter.
	Lighter gameplay characters (Chat 06B, requested by Chat 18B): the gameplay character is hidden
	(everyone sees the client puppet; AvatarService builds the visible avatar from the player's real
	HumanoidDescription), so players' characters load with a blank HumanoidDescription (no
	accessories, clothing or packages to download and replicate) and CharacterRig removes Roblox's
	default Animate script from them (no animation work, no replicated animation tracks).
	(2026-10-12, live fix "streaming pop"; reference/live_fix_streaming) Every character model is ModelStreamingMode
	Persistent (KeepStreamed): a bot rig before it is parented, a player's character one deferred step after it is in the
	Workspace (RespawnService.ClientArea's ChildAdded listener must not take it for a new round's map).
	(2026-10-14, admin dashboard N1; reference/admin_dashboard/PLAN.md §5.2) The store's InfiniteInk is the admin InfInk
	power (AdminService.Powers): TryConsumeInk succeeds without spending, drains do nothing, the tank stays full.
	Additive: :HasInfiniteInk(id).
	Owner: Chat 03 (ink/squid rules extended by Chat 06; lighter characters: Chat 06B).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local SecurityService = require(script.Parent.SecurityService)
local CombatantStore = require(script.CombatantStore)
local KeepStreamed = require(script.KeepStreamed) -- (2026-10-12, live fix "streaming pop")
local Powers = require(script.Parent.AdminService.Powers) -- (2026-10-14, admin dashboard N1) pure: requires only Players

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type Signal<T...> = Core.Signal<T...>
type StateId = CharacterState.StateId

local MESSAGE_STATE_REQUEST = "RequestCharacterState"
local MESSAGE_CORRECTION = "CharacterStateCorrection"
local MESSAGE_CLIENT_READY = "ClientReady"
local MAX_CLIENT_VERSION_LENGTH = 32

local log = Log.new("CharacterService")

-- Wire shapes (game-state checks happen in CombatantStore:HandleStateRequest).
local validateStateRequest = Schema.table({
	Seq = Schema.number({ min = 1, integer = true }),
	State = Schema.number({ min = 0, max = CharacterState.MaxId, integer = true }),
	ClientTime = Schema.number(),
})
local validateClientReady = Schema.table({
	ClientVersion = Schema.optional(Schema.string({ maxLength = MAX_CLIENT_VERSION_LENGTH })),
})

local CharacterService = {
	Name = "CharacterService",
	Dependencies = { "SecurityService" },

	-- Signals (created in Init, before any dependent's Init).
	CombatantAdded = (nil :: any) :: Signal<Combatant>,
	CombatantRemoving = (nil :: any) :: Signal<Combatant>,
	CharacterSpawned = (nil :: any) :: Signal<Combatant, Model>,
	CharacterRemoving = (nil :: any) :: Signal<Combatant, Model>,
	StateChanged = (nil :: any) :: Signal<Combatant, StateId, StateId>,
	ModifierChanged = (nil :: any) :: Signal<Combatant, string, boolean>,
	ClientReady = (nil :: any) :: Signal<Combatant>,
}

local store: CombatantStore.Store = nil :: any
local started = false

-- Connections per player and per character model, released on leave / removal.
local playerMaids: { [Player]: Maid.Maid } = {}
local characterMaids: { [Model]: Maid.Maid } = {}
local pendingSpawns: { [CombatantId]: CFrame } = {}
-- (audit 2026-11-13, decision 8, server_match#23) players whose loading character belongs to a spawn RespawnService
-- abandoned (CancelSpawn): it is removed when it arrives instead of attaching; a newer SpawnCharacter clears the mark
local cancelledSpawns: { [CombatantId]: boolean } = {}

local function getBotFolder(): Folder
	local existing = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = Keys.Instances.BotCharacters
	folder.Parent = Workspace
	return folder
end

--------------------------------------------------------------------------------------------------
-- Characters
--------------------------------------------------------------------------------------------------

local function releaseCharacter(model: Model)
	local maid = characterMaids[model]
	if maid ~= nil then
		characterMaids[model] = nil
		maid:Destroy()
	end
end

--[[
	(yields) Loads a player's hidden gameplay character without appearance: a blank
	HumanoidDescription (default body, no accessories or clothing). The visible avatar is the client
	puppet built from AvatarService's template of the player's real description.
]]
local function loadGameplayCharacter(player: Player): (boolean, string?)
	local ok, err = pcall(function(): string?
		-- (audit 2026-11-13, Lows: server_match#24) the current (Async) name of this yielding call
		player:LoadCharacterWithHumanoidDescriptionAsync(Instance.new("HumanoidDescription"))
		return nil
	end)
	return ok, if ok then nil else tostring(err)
end

-- Interim (until RespawnService, Chat 08): a character whose root left the world (fell below
-- FallenPartsDestroyHeight) is reloaded like Roblox's default respawn, because the neutralised
-- Humanoid never dies on its own.
local function scheduleInterimReload(player: Player, model: Model)
	if not Players.CharacterAutoLoads then
		return
	end
	task.delay(Players.RespawnTime, function()
		if player.Parent ~= nil and player.Character == model then
			local ok, err = loadGameplayCharacter(player)
			if not ok then
				log:Warn("interim reload of %s failed: %s", player.Name, tostring(err))
			end
		end
	end)
end

local function attachCharacter(combatant: Combatant, model: Model, root: BasePart)
	local pending: CFrame? = pendingSpawns[combatant.Id]
	if pending ~= nil then
		pendingSpawns[combatant.Id] = nil
		model:PivotTo(pending)
	end
	releaseCharacter(model)
	local maid = Maid.new()
	characterMaids[model] = maid
	maid:Add(model.DescendantAdded:Connect(function(descendant)
		CharacterRig.ConfigureDescendant(root, descendant)
	end))
	maid:Add(root.AncestryChanged:Connect(function()
		if root:IsDescendantOf(Workspace) or combatant.Character ~= model then
			return
		end
		if model.Parent == nil then
			return -- the whole character is being removed; CharacterRemoving handles it
		end
		store:DetachCharacter(combatant.Id, model)
		local player = combatant.Player
		if player ~= nil then
			scheduleInterimReload(player, model) -- players: LoadCharacter replaces the model
			return
		end
		-- A bot rig without its root (it fell below FallenPartsDestroyHeight) is dead weight in
		-- Workspace.BotCharacters: release it and remove it (RespawnService builds a fresh rig).
		releaseCharacter(model)
		task.defer(function()
			model:Destroy() -- idempotent
		end)
	end))
	store:AttachCharacter(combatant.Id, model, root)
end

local function onCharacterAdded(player: Player, model: Model)
	local combatant = store:GetCombatantByPlayer(player)
	if combatant == nil then
		return
	end
	if cancelledSpawns[combatant.Id] then
		-- (audit 2026-11-13, decision 8, server_match#23) the late character of a cancelled spawn: removed, never attached
		-- (the player stays Dead until the respawn RespawnService scheduled)
		cancelledSpawns[combatant.Id] = nil
		log:Info("combatant %d: the character of a cancelled spawn arrived; removed", combatant.Id)
		task.defer(function()
			if player.Character == model then
				player.Character = nil
			end
			model:Destroy()
		end)
		return
	end
	-- (2026-10-12, live fix "streaming pop") never streamed out: Persistent one deferred step after it is in the Workspace
	KeepStreamed.applyInWorld(model, function(): boolean
		return player.Character == model
	end)
	local root = CharacterRig.ConfigureCharacter(model)
	if root ~= nil then
		attachCharacter(combatant, model, root)
		return
	end
	-- Rare: the root is not there yet. Wait for it off the event thread.
	task.spawn(function()
		local found = model:WaitForChild(CharacterRig.RootName, 10)
		if found == nil or player.Character ~= model then
			return
		end
		local configured = CharacterRig.ConfigureCharacter(model)
		local current = store:GetCombatantByPlayer(player)
		if configured ~= nil and current ~= nil then
			attachCharacter(current, model, configured)
		end
	end)
end

local function onCharacterRemoving(player: Player, model: Model)
	local combatant = store:GetCombatantByPlayer(player)
	if combatant ~= nil then
		store:DetachCharacter(combatant.Id, model)
	end
	releaseCharacter(model)
end

--------------------------------------------------------------------------------------------------
-- Players
--------------------------------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	if playerMaids[player] ~= nil then
		return
	end
	store:RegisterPlayer(player)
	local maid = Maid.new()
	playerMaids[player] = maid
	maid:Add(player.CharacterAdded:Connect(function(model)
		onCharacterAdded(player, model)
	end))
	maid:Add(player.CharacterRemoving:Connect(function(model)
		onCharacterRemoving(player, model)
	end))
	local character = player.Character
	if character ~= nil then
		onCharacterAdded(player, character)
	end
end

local function onPlayerRemoving(player: Player)
	local maid = playerMaids[player]
	if maid ~= nil then
		playerMaids[player] = nil
		maid:Destroy()
	end
	local combatant = store:GetCombatantByPlayer(player)
	if combatant ~= nil then
		pendingSpawns[combatant.Id] = nil
		cancelledSpawns[combatant.Id] = nil -- (audit 2026-11-13, decision 8, server_match#23)
		local character = combatant.Character
		if character ~= nil then
			releaseCharacter(character)
		end
	end
	store:UnregisterPlayer(player)
end

--------------------------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------------------------

function CharacterService:Init()
	local records = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if records == nil then
		local folder = Instance.new("Folder")
		folder.Name = Keys.Instances.CombatantsFolder
		folder.Parent = ReplicatedStorage
		records = folder
	end

	store = CombatantStore.new({
		RecordsFolder = records :: Instance,
		Report = function(player: Player?, category: string, severity: CombatantStore.Severity, detail: string?)
			SecurityService:ReportViolation(player, category, severity, detail)
		end,
		-- (2026-10-14, admin dashboard N1) the admin InfInk power
		InfiniteInk = function(id: CombatantId): boolean
			return CharacterService:HasInfiniteInk(id)
		end,
	})
	self.CombatantAdded = store.CombatantAdded
	self.CombatantRemoving = store.CombatantRemoving
	self.CharacterSpawned = store.CharacterSpawned
	self.CharacterRemoving = store.CharacterRemoving
	self.StateChanged = store.StateChanged
	self.ModifierChanged = store.ModifierChanged
	self.ClientReady = store.ClientReady

	CharacterRig.EnsureCollisionGroups()

	-- Replicate spawn protection so clients (HUD shield ring, puppet flash, aim assist) match the
	-- server exactly (integrator, GAMEPLAY Q5). Other modifiers stay server-side.
	store.ModifierChanged:Connect(function(combatant, name: string, active: boolean)
		if name == CharacterState.Modifier.SpawnProtected and combatant.Record.Parent ~= nil then
			combatant.Record:SetAttribute(Keys.CombatantAttributes.SpawnProtected, active)
		end
	end)

	Net.Server.SetValidator(MESSAGE_STATE_REQUEST, validateStateRequest)
	Net.Server.On(MESSAGE_STATE_REQUEST, function(player: Player, payload: any)
		local _, correction = store:HandleStateRequest(player, payload)
		if correction ~= nil then
			Net.Server.Fire(MESSAGE_CORRECTION, player, correction)
		end
	end)
	Net.Server.SetValidator(MESSAGE_CLIENT_READY, validateClientReady)
	Net.Server.On(MESSAGE_CLIENT_READY, function(player: Player, _payload: any)
		store:MarkClientReady(player)
	end)
end

function CharacterService:Start()
	started = true
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	RunService.Heartbeat:Connect(PerfProbe.Wrap("CharacterService", function(dt: number)
		store:Tick(dt)
	end))
end

--------------------------------------------------------------------------------------------------
-- Public API (CONTRACTS §6)
--------------------------------------------------------------------------------------------------

function CharacterService:GetCombatant(id: CombatantId): Combatant?
	return store:GetCombatant(id)
end

function CharacterService:GetCombatantByPlayer(player: Player): Combatant?
	return store:GetCombatantByPlayer(player)
end

function CharacterService:GetCombatantByInstance(instance: Instance): Combatant?
	return store:GetCombatantByInstance(instance)
end

-- Ordered by Id.
function CharacterService:GetCombatants(): { Combatant }
	return store:GetCombatants()
end

-- BotService only.
function CharacterService:RegisterBot(displayName: string): Combatant
	return store:RegisterBot(displayName)
end

function CharacterService:UnregisterBot(id: CombatantId)
	local combatant = store:GetCombatant(id)
	if combatant ~= nil and combatant.Kind == "Bot" then
		self:DespawnCharacter(id)
	end
	store:UnregisterBot(id)
end

-- TeamService only.
function CharacterService:SetTeam(id: CombatantId, teamId: number, paintOwnerId: number)
	store:SetTeam(id, teamId, paintOwnerId)
end

--[[
	RespawnService only. Bots: builds the rig at `cframe` in Workspace.BotCharacters (server-owned
	physics) and returns it. Players: loads a new character asynchronously (a blank
	HumanoidDescription, LoadCharacterWithHumanoidDescriptionAsync yields),
	places it at `cframe` when it arrives and returns nil; CharacterSpawned fires when it is ready.
]]
function CharacterService:SpawnCharacter(id: CombatantId, cframe: CFrame): Model?
	if typeof(cframe) ~= "CFrame" then
		error("CharacterService:SpawnCharacter: cframe must be a CFrame", 2)
	end
	local combatant = store:GetCombatant(id)
	if combatant == nil then
		error(string.format("CharacterService:SpawnCharacter: unknown combatant %s", tostring(id)), 2)
	end
	local player = combatant.Player
	if player ~= nil then
		pendingSpawns[id] = cframe
		cancelledSpawns[id] = nil -- (audit 2026-11-13, decision 8, server_match#23) this newer spawn is wanted
		task.spawn(function()
			local ok, err = loadGameplayCharacter(player)
			if not ok then
				pendingSpawns[id] = nil
				log:Warn("SpawnCharacter(%d): LoadCharacterWithHumanoidDescriptionAsync failed: %s", id, tostring(err))
			end
		end)
		return nil
	end

	self:DespawnCharacter(id)
	local model = CharacterRig.BuildBotCharacter(combatant.Name)
	local root = CharacterRig.ConfigureCharacter(model) :: BasePart
	model:PivotTo(cframe)
	KeepStreamed.apply(model) -- (2026-10-12, live fix "streaming pop") never streamed out; set before it is parented
	model.Parent = getBotFolder()
	root:SetNetworkOwner(nil)
	attachCharacter(combatant, model, root)
	return model
end

--[[
	(audit 2026-11-13, decision 8, server_match#23) RespawnService only: the spawn flight of `id` was abandoned (the life
	it was for ended while its character loaded). A player's character still loading is removed when it arrives instead
	of attaching (a newer SpawnCharacter wins); nothing pending (a bot's rig, an attached character): no effect.
]]
function CharacterService:CancelSpawn(id: CombatantId)
	if pendingSpawns[id] ~= nil then
		pendingSpawns[id] = nil
		cancelledSpawns[id] = true
	end
end

function CharacterService:DespawnCharacter(id: CombatantId)
	local combatant = store:GetCombatant(id)
	if combatant == nil then
		return
	end
	pendingSpawns[id] = nil
	local model = combatant.Character
	if model == nil then
		return
	end
	releaseCharacter(model)
	store:DetachCharacter(id, model)
	local player = combatant.Player
	if player ~= nil and player.Character == model then
		player.Character = nil
	end
	model:Destroy()
end

function CharacterService:GetCharacter(id: CombatantId): Model?
	return store:GetCharacter(id)
end

function CharacterService:GetRootPart(id: CombatantId): BasePart?
	return store:GetRootPart(id)
end

function CharacterService:GetPosition(id: CombatantId): Vector3?
	return store:GetPosition(id)
end

function CharacterService:GetState(id: CombatantId): StateId
	return store:GetState(id)
end

-- Server authority; false if structurally illegal (CharacterState.CanTransition).
function CharacterService:SetState(id: CombatantId, state: StateId, reason: string): boolean
	return store:SetState(id, state, reason)
end

function CharacterService:AddModifier(id: CombatantId, name: string, duration: number, value: number?)
	store:AddModifier(id, name, duration, value)
end

function CharacterService:RemoveModifier(id: CombatantId, name: string)
	store:RemoveModifier(id, name)
end

function CharacterService:HasModifier(id: CombatantId, name: string): boolean
	return store:HasModifier(id, name)
end

function CharacterService:GetModifierValue(id: CombatantId, name: string): number?
	return store:GetModifierValue(id, name)
end

function CharacterService:GetInk(id: CombatantId): number
	return store:GetInk(id)
end

-- Spends only if enough; restarts the kid refill delay.
function CharacterService:TryConsumeInk(id: CombatantId, amount: number): boolean
	return store:TryConsumeInk(id, amount)
end

function CharacterService:AddInk(id: CombatantId, amount: number)
	store:AddInk(id, amount)
end

-- Restarts the refill delay without spending.
function CharacterService:MarkInkUse(id: CombatantId)
	store:MarkInkUse(id)
end

-- (2026-10-14, admin dashboard N1, additive) true while the combatant has the admin InfInk power (Powers.Has).
function CharacterService:HasInfiniteInk(id: CombatantId): boolean
	return Powers.Has(id, "InfInk")
end

-- Additive: MovementValidationService registers the physical plausibility check here.
function CharacterService:SetStateRequestValidator(validator: CombatantStore.StateRequestValidator?)
	store:SetStateRequestValidator(validator)
end

-- Additive: true once the combatant's client sent ClientReady (players only).
function CharacterService:IsClientReady(id: CombatantId): boolean
	return store:IsClientReady(id)
end

-- Additive (tests): whether Start has run in this VM (false for fresh copies outside the game VM).
function CharacterService:IsStarted(): boolean
	return started
end

return CharacterService
