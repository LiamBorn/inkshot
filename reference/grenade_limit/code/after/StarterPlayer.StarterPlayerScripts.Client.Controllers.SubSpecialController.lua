--!strict
--[[
	SubSpecialController — the local player's sub weapon and special input, plus the visuals of every
	bomb and special in the world.

	Sub weapon (Ink Grenade, INKWAVE weapons.js:96-113): hold SubWeapon to aim (kid form only; the arc
	preview + landing ring use the bomb's own simulation, grey when ink < cost; the body faces the
	aim), release to throw: RequestThrowBomb { Seq, SubWeaponId, Origin = feet + SpawnHeight,
	Direction = camera aim, ClientTime } and a predicted bomb drawn at once (adopted by the server's
	BombEvent "Thrown"). Squid form, death, a menu or a locked phase cancel the aim. Touch: the BOMB
	button is the same SubWeapon action (hold, drag to aim, release).
	Special: SpecialPressed while the record's SpecialReady is true -> RequestUseSpecial { Seq,
	SpecialId, ClientTime, AimDirection = camera aim }. During a Tidal Slam rise the move stick steers
	(RequestSpecialAction "Steer", AimDirection = world move vector, <= 8/s).
	Remote: BombEvent -> BombVisuals (every bomb, the throw pose of remote throwers, explosions with
	camera shake); SpecialEvent -> SpecialVisuals (slam shockwave, tempest canister/cloud/rain) and
	throw poses. The server decides everything; nothing here paints or damages.

	Public API: GrenadeRefused: Signal<()> (grenade limit, 2026-10-10). Studio only: SubSpecialController.DevBridge
	(BindableFunction):
		:Invoke("State") -> aim, sequences, visuals stats, GrenadesLeft
		:Invoke("Aim", held) -> holds / releases the bomb aim without input (release throws)
		:Invoke("Throw", direction?) -> sends a throw like a release (true if sent)
		:Invoke("UseSpecial") -> sends RequestUseSpecial now (true if sent)
		:Invoke("Refuse") -> fires GrenadeRefused (HUD previews)
	(grenade limit, 2026-10-10, user request) A life has SubWeaponConfig PerLife throws (the record's GrenadesLeft,
	minus a throw the server has not counted yet). With none left the aim never starts (no arc, no wind-up) and
	pressing the sub button, or Fire with the grenade slot in hand, fires GrenadeRefused once per press: the HUD
	shows "OUT OF GRENADES" at the grenade key (MatchHud) or above the BOMB button (MobileController).
	Wave H (Chat 32): the Ink Grenade is the utility slot's throwable. With that slot active and in hand
	(WeaponController:IsThrowableReady), holding Fire aims and releasing it throws, then the weapon goes
	back to the slot it came from (WeaponController:ReturnFromThrow). The SubWeapon button (G since 2026-10-07,
	was E / RMB; pad B / touch BOMB) stays a quick throw from any slot; with an Ink RPG utility it selects slot 3.
	Owner: Chat 11 (wave H slot throw: Chat 32).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local CameraController = require(script.Parent.CameraController)
local CharacterController = require(script.Parent.CharacterController)
local CharacterVisualController = require(script.Parent.CharacterVisualController)
local InputController = require(script.Parent.InputController)
local MovementController = require(script.Parent.MovementController)
local WeaponController = require(script.Parent.WeaponController)
local ProjectileRenderer = require(script.Parent.Parent.Rendering.ProjectileRenderer)
local ArcPreview = require(script.ArcPreview)
local BombVisuals = require(script.BombVisuals)
local SpecialVisuals = require(script.SpecialVisuals)

local ATTRIBUTES = Keys.CombatantAttributes
local SUBS = SubWeaponConfig.Subs :: any
local SUB_FRAMEWORK = SubWeaponConfig.Framework
local SPECIALS = SpecialConfig.Specials :: any
local SPECIAL_FRAMEWORK = SpecialConfig.Framework
local STEP = SUB_FRAMEWORK.SimulationStep
local RENDER_STEP_NAME = "InkwaveSubSpecial"
local VISUAL_FOLDER = "InkwaveSubSpecial"
local MESSAGE_THROW = "RequestThrowBomb"
local MESSAGE_USE = "RequestUseSpecial"
local MESSAGE_ACTION = "RequestSpecialAction"
local DEFAULT_COLOR = Color3.fromRGB(255, 255, 255)
local LOW_INK_COLOR = Color3.fromRGB(150, 150, 150)
local PENDING_INK_TIMEOUT = 1.5
local USE_RETRY_GUARD = 0.4
local QUERY_REFRESH_INTERVAL = 1

local log = Log.new("SubSpecialController")

local SubSpecialController = {
	Name = "SubSpecialController",
	Dependencies = {
		"InputController",
		"CameraController",
		"CharacterController",
		"MovementController",
		"CharacterVisualController",
		"ProjectileRenderer",
		"WeaponController", -- wave H (Chat 32): the utility slot's grenade
	},

	-- (grenade limit, 2026-10-10) a throw was asked for with no grenades left this life (once per press)
	GrenadeRefused = Signal.new() :: Signal.Signal<()>,
}

local UTILITY_SLOT = 3

local maid = Maid.new()
local folder: Folder? = nil
local query: WorldQuery.Query? = nil
local queryAge = 0
local arc: ArcPreview.ArcPreview? = nil
local bombs: BombVisuals.BombVisuals? = nil
local specials: SpecialVisuals.SpecialVisuals? = nil

local aimHeld = false
local slotAimHeld = false -- wave H: Fire held with the utility grenade slot in hand
local devAimHold = false -- Studio DevBridge "Aim": keeps the aim held without input (screenshots)
local aiming = false
local throwSeq = 0
local useSeq = 0
local actionSeq = 0
local pendingSpend = 0
local pendingSince = 0
local pendingInkBase = 0
-- (grenade limit, 2026-10-10) throws sent that the record's GrenadesLeft does not show yet, and its value then
local pendingThrows = 0
local pendingThrowsBase = 0
local pendingThrowsSince = 0
local lastUseSent = -math.huge
local steering: string? = nil -- SpecialId while the local Tidal Slam rise accepts steering
local steerLastSent = -math.huge
local steerLast = Vector3.zero
local stats = { Throws = 0, Uses = 0, Steers = 0, BombEvents = 0, SpecialEvents = 0, LowInkReleases = 0, Refused = 0 }

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function getQuery(): WorldQuery.Query
	local current = query
	if current == nil then
		local excluded: { Instance } = {}
		if folder ~= nil then
			table.insert(excluded, folder)
		end
		local created = WorldQuery.new(excluded)
		query = created
		return created
	end
	return current
end

local world: BombSim.World = {
	Raycast = function(origin: Vector3, displacement: Vector3): BombSim.Hit?
		return getQuery():Cast(origin, displacement)
	end,
}

local function recordOf(combatantId: number): Instance?
	local combatants = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	return if combatants ~= nil then combatants:FindFirstChild(tostring(combatantId)) else nil
end

local function inkColorOf(combatantId: number?): Color3
	if combatantId == nil then
		return DEFAULT_COLOR
	end
	local record = recordOf(combatantId)
	local ownerId = if record ~= nil then record:GetAttribute(ATTRIBUTES.PaintOwnerId) else nil
	local owners = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local value = if owners ~= nil and ownerId ~= nil then owners:FindFirstChild(tostring(ownerId)) else nil
	if value ~= nil and value:IsA("Color3Value") then
		return value.Value
	end
	return DEFAULT_COLOR
end

local function gameplayAllowed(): boolean
	return InputController:GetContext() == "Gameplay" and not InputController:IsControlsLocked() and CharacterController:IsAlive()
end

local function subDefinition(): any
	local subId = CharacterController:GetRecordAttribute(ATTRIBUTES.SubWeaponId)
	if type(subId) ~= "string" then
		return nil
	end
	local definition = SUBS[subId]
	return if type(definition) == "table" then definition else nil
end

-- Server ink minus a throw the server has not charged yet.
local function availableInk(): number
	local ink = CharacterController:GetRecordAttribute(ATTRIBUTES.Ink)
	local value = if type(ink) == "number" then ink else 0
	if pendingSpend > 0 then
		if os.clock() - pendingSince > PENDING_INK_TIMEOUT or value <= pendingInkBase - pendingSpend * 0.8 then
			pendingSpend = 0
		else
			return value - pendingSpend
		end
	end
	return value
end

-- (grenade limit, 2026-10-10) Throws left this life: the record's GrenadesLeft minus a throw the server has not
-- counted yet; nil = no limit.
local function grenadesLeft(): number?
	local value = CharacterController:GetRecordAttribute(ATTRIBUTES.GrenadesLeft)
	if type(value) ~= "number" then
		pendingThrows = 0
		return nil
	end
	if pendingThrows > 0 then
		if value < pendingThrowsBase then
			-- the server counted them
			pendingThrows = math.max(0, pendingThrows - (pendingThrowsBase - value))
			pendingThrowsBase = value
		elseif value > pendingThrowsBase or os.clock() - pendingThrowsSince > PENDING_INK_TIMEOUT then
			pendingThrows = 0 -- a new life refilled it, or the server never counted them (refused)
		end
	end
	return math.max(0, value - pendingThrows)
end

local function outOfGrenades(): boolean
	local left = grenadesLeft()
	return left ~= nil and left <= 0
end

local function refuseGrenade()
	stats.Refused += 1
	SubSpecialController.GrenadeRefused:Fire()
end

local function canAimBomb(): boolean
	if not (aimHeld or slotAimHeld) or not gameplayAllowed() or subDefinition() == nil then
		return false
	end
	if outOfGrenades() then
		return false -- (grenade limit) none left this life: no arc, no wind-up
	end
	if MovementController:GetForm() ~= "Kid" then
		return false
	end
	local info = CharacterState.GetInfo(MovementController:GetState())
	return info.CanThrowBomb
end

local function aimDirection(): Vector3
	local direction = CameraController:GetAimRay().Direction
	return if direction.Magnitude > 1e-6 then direction.Unit else Vector3.new(0, 0, -1)
end

local function localId(): number?
	return CharacterController:GetCombatantId()
end

local function setAiming(active: boolean)
	if aiming == active then
		return
	end
	aiming = active
	local id = localId()
	if id ~= nil then
		CharacterVisualController:PlayAction(id, if active then "ThrowWindup" else "ThrowCancel")
	end
	if not active and arc ~= nil then
		arc:Hide()
	end
end

-- Sends a throw exactly like a release (also the DevBridge "Throw"). Returns true when sent.
local function throwBomb(directionOverride: Vector3?): boolean
	local definition = subDefinition()
	local root = CharacterController:GetRootPart()
	local id = localId()
	if definition == nil or root == nil or id == nil then
		return false
	end
	if outOfGrenades() then
		return false -- (grenade limit) the server would refuse it (NoGrenades)
	end
	local ink = availableInk()
	if ink < definition.InkCost then
		stats.LowInkReleases += 1
		CharacterVisualController:PlayAction(id, "ThrowCancel")
		return false
	end
	local direction = if directionOverride ~= nil and directionOverride.Magnitude > 1e-6
		then directionOverride.Unit
		else aimDirection()
	local feet = ShotMath.GetFeet(root.Position)
	local origin = ThrowMath.SpawnOrigin(feet, definition.Throw)
	local velocity = ThrowMath.LaunchVelocity(
		direction,
		definition.Throw,
		MovementController:GetVelocity(),
		SUB_FRAMEWORK.MaxInheritSpeed,
		root.CFrame.LookVector
	)
	local time = now()
	throwSeq += 1
	local request: NetTypes.BombThrowRequest = {
		Seq = throwSeq,
		SubWeaponId = definition.Id,
		Origin = origin,
		Direction = direction,
		ClientTime = time,
	}
	Net.Client.Fire(MESSAGE_THROW, request)
	stats.Throws += 1
	pendingInkBase = ink + pendingSpend
	pendingSpend += definition.InkCost
	pendingSince = os.clock()
	-- (grenade limit) counted here until GrenadesLeft drops on the server
	local left = CharacterController:GetRecordAttribute(ATTRIBUTES.GrenadesLeft)
	if type(left) == "number" then
		if pendingThrows == 0 then
			pendingThrowsBase = left
		end
		pendingThrows += 1
		pendingThrowsSince = os.clock()
	end
	if bombs ~= nil then
		bombs:SpawnPredicted(id, definition.Id, origin, velocity, inkColorOf(id), time)
	end
	CharacterVisualController:PlayAction(id, "Throw")
	return true
end

-- The sub button went up: an active aim throws (a release while not aiming does nothing).
local function releaseAim(): boolean
	local wasAiming = aiming
	aimHeld = false
	slotAimHeld = false
	devAimHold = false
	if not wasAiming then
		return false
	end
	aiming = false
	if arc ~= nil then
		arc:Hide()
	end
	return throwBomb(nil)
end

--[[
	Wave H (Chat 32): Fire held while the utility grenade slot is in hand aims it; releasing Fire throws
	and goes back to the previous slot. Switching away (or the slot leaving the hand) cancels the aim.
]]
local function updateSlotAim()
	local ready = gameplayAllowed() and WeaponController:IsThrowableReady()
	local fireDown = InputController:IsDown("Fire") and InputController:GetContext() == "Gameplay"
	if slotAimHeld then
		if not ready then
			slotAimHeld = false -- switched away: no throw
		elseif not fireDown then
			if releaseAim() then
				WeaponController:ReturnFromThrow()
			end
		end
	elseif ready and fireDown then
		slotAimHeld = true
		-- (grenade limit) the grenade in hand with none left: no aim (canAimBomb); the HUD says so once per press
		if outOfGrenades() then
			refuseGrenade()
		end
	end
end

local function useSpecial(): boolean
	if not gameplayAllowed() then
		return false
	end
	if CharacterController:GetRecordAttribute(ATTRIBUTES.SpecialReady) ~= true then
		return false
	end
	local specialId = CharacterController:GetRecordAttribute(ATTRIBUTES.SpecialId)
	if type(specialId) ~= "string" or SPECIALS[specialId] == nil then
		return false
	end
	if os.clock() - lastUseSent < USE_RETRY_GUARD then
		return false
	end
	lastUseSent = os.clock()
	useSeq += 1
	local request: NetTypes.SpecialUseRequest = {
		Seq = useSeq,
		SpecialId = specialId,
		ClientTime = now(),
		AimDirection = aimDirection(),
	}
	Net.Client.Fire(MESSAGE_USE, request)
	stats.Uses += 1
	return true
end

-- The camera-relative move vector in world space (horizontal, magnitude <= 1).
local function worldMove(): Vector3
	local move = InputController:GetMoveVector()
	local look = CameraController:GetAimRay().Direction
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 1e-4 then
		return Vector3.zero
	end
	forward = forward.Unit
	local right = forward:Cross(Vector3.yAxis)
	local vector = right * move.X + forward * move.Y
	return if vector.Magnitude > 1 then vector.Unit else vector
end

local function stepSteering()
	local specialId = steering
	if specialId == nil then
		return
	end
	local move = worldMove()
	local clock = os.clock()
	if (move - steerLast).Magnitude < SPECIAL_FRAMEWORK.SteerMinDelta or clock - steerLastSent < SPECIAL_FRAMEWORK.SteerSendInterval then
		return
	end
	steerLast = move
	steerLastSent = clock
	actionSeq += 1
	local request: NetTypes.SpecialActionRequest = {
		Seq = actionSeq,
		SpecialId = specialId,
		Action = "Steer",
		ClientTime = now(),
		AimDirection = move,
	}
	Net.Client.Fire(MESSAGE_ACTION, request)
	stats.Steers += 1
end

local function updateAim()
	aimHeld = (aimHeld and InputController:IsDown("SubWeapon")) or devAimHold
	updateSlotAim()
	local wanted = canAimBomb()
	setAiming(wanted)
	if not wanted then
		return
	end
	local definition = subDefinition()
	local root = CharacterController:GetRootPart()
	local id = localId()
	local preview = arc
	if definition == nil or root == nil or id == nil or preview == nil then
		return
	end
	MovementController:SetFireFacing(0.3)
	local direction = aimDirection()
	local origin = ThrowMath.SpawnOrigin(ShotMath.GetFeet(root.Position), definition.Throw)
	local velocity = ThrowMath.LaunchVelocity(
		direction,
		definition.Throw,
		MovementController:GetVelocity(),
		SUB_FRAMEWORK.MaxInheritSpeed,
		root.CFrame.LookVector
	)
	local visual = definition.Visual
	local points, landing = BombSim.PredictArc(origin, velocity, definition.Gravity, world, STEP, visual.ArcMaxBeads, visual.ArcBeadEvery)
	local color = if availableInk() >= definition.InkCost then inkColorOf(id) else LOW_INK_COLOR
	preview:Show(points, landing, color, 1 + math.sin(os.clock() * 8) * 0.06)
end

local function onRenderStep(dt: number)
	queryAge += dt
	if queryAge >= QUERY_REFRESH_INTERVAL and query ~= nil then
		queryAge = 0;
		(query :: WorldQuery.Query):Refresh()
	end
	local ok, err = pcall(function(): boolean
		updateAim()
		return true
	end)
	if not ok then
		log:Warn("aim update failed: %s", tostring(err))
	end
	stepSteering()
	local time = now()
	if bombs ~= nil then
		bombs:Step(time, dt)
	end
	if specials ~= nil then
		specials:Step(time, dt)
	end
end

local function onBombEvent(payload: any)
	if type(payload) ~= "table" or type(payload.Kind) ~= "string" or type(payload.OwnerId) ~= "number" then
		return
	end
	if typeof(payload.Position) ~= "Vector3" or type(payload.BombId) ~= "number" or type(payload.ServerTime) ~= "number" then
		return
	end
	local event = payload :: NetTypes.BombEvent
	stats.BombEvents += 1
	local color = inkColorOf(event.OwnerId)
	local me = localId()
	if event.Kind == "Thrown" and event.OwnerId ~= me then
		CharacterVisualController:PlayAction(event.OwnerId, "Throw")
	end
	local visuals = bombs
	if visuals == nil then
		return
	end
	local blast = visuals:OnEvent(event, color, me, now())
	if blast ~= nil then
		local definition = SUBS[event.SubWeaponId]
		local radius = if type(definition) == "table" then definition.Blast.Radius else 12.4
		ProjectileRenderer:PlayImpact(blast, Vector3.yAxis, color, radius * 0.8)
		local shake = if type(definition) == "table" then definition.Camera.Shake else 0.6
		CameraController:AddShake(shake, blast)
	end
end

local function onSpecialEvent(payload: any)
	if type(payload) ~= "table" or type(payload.CombatantId) ~= "number" or type(payload.Phase) ~= "string" then
		return
	end
	if type(payload.SpecialId) ~= "string" or type(payload.ServerTime) ~= "number" then
		return
	end
	local event = payload :: NetTypes.SpecialEvent
	stats.SpecialEvents += 1
	local me = localId()
	local phase = event.Phase
	if event.CombatantId == me then
		if phase == "Rise" then
			steering = event.SpecialId
			steerLast = Vector3.zero
			steerLastSent = -math.huge
		elseif phase == "Hang" or phase == "Slam" or phase == "End" or phase == "Cancel" or phase == "Impact" then
			steering = nil
		end
		if phase == "Activate" then
			setAiming(false)
			aimHeld = false
		end
	end
	if phase == "Throw" then
		CharacterVisualController:PlayAction(event.CombatantId, "Throw")
	elseif phase == "Rise" then
		CharacterVisualController:PlayAction(event.CombatantId, "SpecialLeap") -- (Chat 28) Tidal Slam poses
	elseif phase == "Slam" then
		CharacterVisualController:PlayAction(event.CombatantId, "SpecialSlam")
	end
	local color = inkColorOf(event.CombatantId)
	if specials ~= nil then
		specials:OnEvent(event, color, now())
	end
	if phase == "Impact" and event.Position ~= nil then
		local definition = SPECIALS[event.SpecialId]
		local shake = if type(definition) == "table" and definition.Camera ~= nil then definition.Camera.Shake else 1
		CameraController:AddShake(shake, event.Position)
		ProjectileRenderer:PlayImpact(event.Position, Vector3.yAxis, color, 12)
	end
end

------------------------------------------------------------------------------------------------
-- Studio bridge
------------------------------------------------------------------------------------------------

local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(command: any, a: any): any
		if command == "Ping" then
			return "pong"
		elseif command == "State" then
			return {
				Aiming = aiming,
				AimHeld = aimHeld,
				ThrowSeq = throwSeq,
				UseSeq = useSeq,
				ActionSeq = actionSeq,
				Steering = steering,
				AvailableInk = availableInk(),
				GrenadesLeft = grenadesLeft(), -- (grenade limit, 2026-10-10)
				ArcVisible = if arc ~= nil then arc:IsVisible() else false,
				Bombs = if bombs ~= nil then bombs:GetStats() else nil,
				Specials = if specials ~= nil then specials:GetStats() else nil,
				Stats = table.clone(stats),
			}
		elseif command == "Aim" then
			if a == true then
				devAimHold = true
				aimHeld = true
				return true
			end
			return releaseAim()
		elseif command == "Throw" then
			return throwBomb(if typeof(a) == "Vector3" then a else nil)
		elseif command == "UseSpecial" then
			lastUseSent = -math.huge
			return useSpecial()
		elseif command == "Refuse" then
			refuseGrenade() -- (grenade limit) the HUD's "OUT OF GRENADES" without running out
			return true
		end
		error("SubSpecialController.DevBridge: unknown command " .. tostring(command), 2)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

------------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------------

function SubSpecialController:Init()
	maid:Add(InputController.SubWeaponPressed:Connect(function()
		if subDefinition() == nil then
			-- Wave H: no throwable (an Ink RPG utility): the sub button picks the utility slot — (Chat 39)
			-- only on a real press: G / B still held when a deploy (or a closing menu) re-enables
			-- gameplay input is pressed again by InputController, and a new life must start on slot 1
			-- unless the player switches during it (seen once by Chat 37: a fresh deploy on the Ink RPG).
			if InputController:IsPhysicalPress("SubWeapon") then
				WeaponController:SelectSlot(UTILITY_SLOT)
			end
			return
		end
		-- (grenade limit, 2026-10-10) none left this life: no aim; a real press tells the HUD (not the re-press
		-- InputController sends when gameplay input comes back with G still held)
		if outOfGrenades() then
			if gameplayAllowed() and InputController:IsPhysicalPress("SubWeapon") then
				refuseGrenade()
			end
			return
		end
		aimHeld = true
	end))
	maid:Add(InputController.SubWeaponReleased:Connect(function()
		if aimHeld or devAimHold then
			releaseAim()
		end
	end))
	maid:Add(InputController.SpecialPressed:Connect(function()
		useSpecial()
	end))
	maid:Add(CharacterController.CharacterRemoving:Connect(function()
		aimHeld = false
		slotAimHeld = false
		setAiming(false)
		steering = nil
	end))
	maid:Add(Net.Client.On("BombEvent", onBombEvent))
	maid:Add(Net.Client.On("SpecialEvent", onSpecialEvent))
end

function SubSpecialController:Start()
	local created = Instance.new("Folder")
	created.Name = VISUAL_FOLDER
	created.Parent = Workspace
	folder = created
	maid:Add(created)
	local beads = (SUBS.InkGrenade :: any).Visual
	arc = ArcPreview.new(created, beads.ArcMaxBeads, beads.ArcBeadSize)
	-- (ink VFX, 2026-10-08) grenades and specials draw ink through ProjectileRenderer's ink API
	local inkEffects: BombVisuals.Effects = {
		Carry = function(key: string, position: Vector3, color: Color3, preset: string)
			ProjectileRenderer:CarryInk(key, position, color, preset)
		end,
		Drop = function(key: string)
			ProjectileRenderer:DropInk(key)
		end,
		Drip = function(position: Vector3, velocity: Vector3, color: Color3)
			ProjectileRenderer:DripInk(position, velocity, color)
		end,
		Splat = function(position: Vector3, normal: Vector3, color: Color3, size: number)
			ProjectileRenderer:PlayImpact(position, normal, color, size)
		end,
		Ring = function(center: Vector3, radius: number, color: Color3)
			ProjectileRenderer:PlayInkRing(center, radius, color)
		end,
		-- (VFX audit, 2026-10-09) the slam's swirl ripple
		Spray = function(position: Vector3, direction: Vector3, color: Color3, set: string, scale: number, range: number?)
			ProjectileRenderer:PlayInkSet(position, direction, color, set, scale, range)
		end,
	}
	bombs = BombVisuals.new(created, world, inkEffects)
	specials = SpecialVisuals.new(created, world, inkEffects)
	maid:Add(function()
		if arc ~= nil then
			arc:Destroy()
		end
		if bombs ~= nil then
			bombs:Destroy()
		end
		if specials ~= nil then
			specials:Destroy()
		end
	end)
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 3, PerfProbe.Wrap("SubSpecialController", onRenderStep))
	maid:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
	installDevBridge()
end

return SubSpecialController
