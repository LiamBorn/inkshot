--!strict
--[[
	Actions — the server movement helpers the admin commands share (ctx.Actions).
	Owner: movement helper, admin panel 2026-10-08 (reference/admin_panel/CONTRACT.md §6, PLAN §6).

	Targets are CONTRACT §5 Targets ({ Kind = "Player", Player, UserId, Name } or { Kind = "Bot",
	CombatantId, Name }); a Player (ctx.Caller) is accepted too.

		Teleport(target, cframe) -> (boolean, string?)   cframe: the FEET position and the facing
		FeetOf(target) -> CFrame?                         the feet and the body's yaw
		BesideOf(target, index?, count?) -> CFrame?      2.5 studs behind it, facing the same way;
		                                                  index / count spread a group in rows of 5
		SetFly(target, on) -> (boolean, string?)          IsFlying(target) -> boolean
		Freeze(target) / Unfreeze(target) -> (boolean, string?)   IsFrozen(target) -> boolean
		CombatantOf(target) -> number?
	The module is the live instance (the real services, required on first use). Specs build their own
	with Actions.new(fakeServices): separate bookkeeping, so a spec never touches live fly / freeze
	state; instance:Reset() drops its bookkeeping and signal connections.

	Teleport (the tested Tests/Squid/Playtest "Place" pattern): a Super Jump or special is cancelled ->
	MovementValidationService:GrantGrace(1.5) -> player:RequestStreamAroundAsync (StreamingEnabled;
	yields) -> grace again (the stream may have taken a while) -> zero velocity ->
	model:PivotTo(feet + CharacterRig.GetFeetOffset(), yaw). A bare CFrame write would be pulled back
	and reported as Movement.Teleport.
	Fly: the Player attribute AdminFly (MovementController flies) + SetExempt(id, true, "AdminFly").
	Cleared on death, respawn, despawn, leaving the round (RotationService.DeployedChanged) or the game.
	Turning it off grants HandBackGrace plus the round trip (the client lands once the attribute
	reaches it). Bots cannot fly.
	Freeze: CheckNow (a teleport made just before is still judged) -> SetState(AdminLocked,
	"AdminFreeze") -> SpecialService.Motion.Begin (anchors the root on the server) + the AdminFrozen
	attribute. AdminLocked (CharacterState, 2026-10-08) is the dedicated server-owned hold: Locked profile
	(passive driver, no movement checks), no actions, a neutral standing pose, normal ink refill, and the
	client's in-flight requests are corrected without a report (CombatantStore quiet hold).
	Unfreeze: Motion.End(handle, zero) -> SetState(KidAir) -> GrantGrace(HandBackGrace).
	Cleared (Motion.End) on death, respawn, despawn or when another system ends the AdminLocked state.
	Bots (2026-10-08, live check: bring / freeze on bots drew Movement.Flight noise): a bot that Teleport
	moved or Unfreeze released gets the same grace as a player plus a settle exemption (SetExempt reason
	"AdminSettle", SETTLE seconds). Bots are server-simulated and never pulled back, so the exemption costs
	nothing; ending it resets the validator's history (the hover clock too) wherever the bot is by then.
	The lifecycle signals are connected on the first SetFly / Freeze (nothing happens at require).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)

export type Target = {
	Kind: string,
	Player: any?,
	UserId: number?,
	CombatantId: number?,
	Name: string?,
}

-- The services Actions uses (specs pass fakes with the same members).
export type Services = {
	CharacterService: any,
	MovementValidationService: any,
	SuperJumpService: any,
	SpecialService: any,
	RotationService: any?,
	Motion: any, -- SpecialService.Motion: Begin(root, player?) -> handle, End(handle, velocity?)
	RequestStream: (player: any, position: Vector3) -> (), -- may yield
	CastBody: (origin: Vector3, direction: Vector3) -> number?, -- how far the body ball travels (nil: free)
	Ping: (player: any) -> number, -- one-way seconds
	Delay: ((seconds: number, callback: () -> ()) -> ())?, -- default task.delay (specs run callbacks by hand)
}

type Resolved = { Target: Target, Id: number, Name: string, Root: BasePart, Player: any? }
type FlyEntry = { Player: any? }
type FreezeEntry = { Handle: any, Player: any? }

local Id = CharacterState.Id
local FEET_OFFSET = CharacterRig.GetFeetOffset()
local BODY_RADIUS = PlayerConfig.Body.Radius
local HAND_BACK_GRACE = SecurityConfig.Validation.Movement.HandBackGrace
local TELEPORT_GRACE = 1.5 -- seconds without movement checks around a teleport (PLAN §6)
local STREAM_TIMEOUT = 2 -- seconds RequestStreamAroundAsync may wait
local MAX_LATENCY_GRACE = 1 -- the round trip added to the fly hand-back grace, at most
local BEHIND = 2.5 -- studs behind the destination (PLAN §6)
local SPACING = 3.5 -- studs between bodies of a group (body diameter 3.04)
local ROW_SIZE = 5
local SKIN = 0.1
local FLY_REASON = "AdminFly"
local SETTLE_REASON = "AdminSettle"
local SETTLE = TELEPORT_GRACE -- seconds a moved / released bot is exempt
local FLY_ATTRIBUTE = Keys.PlayerAttributes.AdminFly
local FROZEN_ATTRIBUTE = Keys.PlayerAttributes.AdminFrozen

local function castBody(origin: Vector3, direction: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local excluded: { Instance } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil then
			table.insert(excluded, character)
		end
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		table.insert(excluded, bots)
	end
	params.FilterDescendantsInstances = excluded
	if CharacterRig.IsGroupRegistered(Keys.CollisionGroups.CharacterBody) then
		params.CollisionGroup = Keys.CollisionGroups.CharacterBody
	end
	local ok, hit = pcall(Workspace.Spherecast, Workspace, origin, BODY_RADIUS - SKIN, direction, params)
	if ok and hit ~= nil then
		return hit.Distance
	end
	return nil
end

local real: Services? = nil

-- The real services (required on first use: nothing happens at require).
local function realServices(): Services
	local cached = real
	if cached == nil then
		local folder: any = (script.Parent :: Instance).Parent -- ServerScriptService.Server.Services
		local created: Services = {
			CharacterService = require(folder.CharacterService) :: any,
			MovementValidationService = require(folder.MovementValidationService) :: any,
			SuperJumpService = require(folder.SuperJumpService) :: any,
			SpecialService = require(folder.SpecialService) :: any,
			RotationService = require(folder.RotationService) :: any,
			Motion = require(folder.SpecialService.Motion) :: any,
			RequestStream = function(player: any, position: Vector3)
				if typeof(player) == "Instance" and player:IsA("Player") then
					pcall(function()
						(player :: Player):RequestStreamAroundAsync(position, STREAM_TIMEOUT)
					end)
				end
			end,
			CastBody = castBody,
			Ping = function(player: any): number
				if typeof(player) ~= "Instance" or not player:IsA("Player") then
					return 0
				end
				local ok, ping = pcall(function()
					return (player :: Player):GetNetworkPing()
				end)
				return if ok and type(ping) == "number" and ping == ping then ping else 0
			end,
		}
		real = created
		cached = created
	end
	return cached :: Services
end

-- One Actions instance over `getServices` (the module: the real services; Actions.new: fakes).
local function build(getServices: () -> Services): any
	local actions: any = {}
	local flying: { [number]: FlyEntry } = {}
	local frozen: { [number]: FreezeEntry } = {}
	local settling: { [number]: number } = {} -- bot id -> token of its latest settle exemption
	local settleCount = 0
	local connections: { any } = {}
	local watching = false

	local function services(): Services
		return getServices()
	end

	--------------------------------------------------------------------------------------------------
	-- Targets and bodies
	--------------------------------------------------------------------------------------------------

	-- A Target, or a Player (ctx.Caller; plain-table fake players in specs) wrapped as one.
	local function toTarget(value: any): Target?
		if type(value) == "table" and (value.Kind == "Player" or value.Kind == "Bot") then
			return value :: Target
		end
		local isPlayer = (typeof(value) == "Instance" and value:IsA("Player")) or (type(value) == "table" and value.UserId ~= nil)
		if not isPlayer then
			return nil
		end
		local name = value.DisplayName
		if type(name) ~= "string" or name == "" then
			name = value.Name
		end
		return { Kind = "Player", Player = value, UserId = value.UserId, Name = if type(name) == "string" then name else "?" }
	end

	local function nameOf(target: Target): string
		local name = target.Name
		return if type(name) == "string" and name ~= "" then name else "?"
	end

	local function isAlive(id: number): boolean
		local state = services().CharacterService:GetState(id)
		return CharacterState.IsValidId(state) and CharacterState.GetInfo(state).Alive
	end

	function actions.CombatantOf(value: any): number?
		local target = toTarget(value)
		if target == nil then
			return nil
		end
		local characters = services().CharacterService
		if target.Kind == "Bot" then
			local id = target.CombatantId
			if type(id) ~= "number" then
				return nil
			end
			local combatant = characters:GetCombatant(id)
			return if combatant ~= nil and combatant.Player == nil then combatant.Id else nil
		end
		local player = target.Player
		if player == nil then
			return nil
		end
		local combatant = characters:GetCombatantByPlayer(player)
		return if combatant ~= nil then combatant.Id else nil
	end

	-- The target's combatant with a body in the world (and alive when `needAlive`), or why not.
	local function resolve(value: any, needAlive: boolean): (Resolved?, string?)
		local target = toTarget(value)
		if target == nil then
			return nil, "Unknown player"
		end
		local name = nameOf(target)
		local id = actions.CombatantOf(target)
		local root: BasePart? = if id ~= nil then services().CharacterService:GetRootPart(id) else nil
		if id == nil or root == nil or root.Parent == nil then
			return nil, string.format("%s isn't in the round", name)
		end
		if needAlive and not isAlive(id) then
			return nil, string.format("%s is splatted", name)
		end
		return { Target = target, Id = id, Name = name, Root = root, Player = if target.Kind == "Player" then target.Player else nil }, nil
	end

	-- Yaw-only rotation (bodies stay upright).
	local function yawOf(cframe: CFrame): CFrame
		local look = cframe.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 1e-4 then
			return CFrame.identity
		end
		return CFrame.lookAt(Vector3.zero, flat.Unit)
	end

	local function finite(position: Vector3): boolean
		local sum = position.X + position.Y + position.Z
		return sum == sum and math.abs(sum) < math.huge
	end

	local function setAttribute(player: any?, name: string, value: any)
		if player ~= nil then
			player:SetAttribute(name, value)
		end
	end

	-- A Super Jump or a special owns the body: end it before an admin action moves or locks it.
	local function releaseBody(id: number, reason: string)
		local s = services()
		if s.SuperJumpService:IsJumping(id) then
			s.SuperJumpService:Cancel(id, reason)
		end
		if s.SpecialService:GetActive(id) ~= nil then
			s.SpecialService:Cancel(id, reason)
		end
	end

	-- A bot an admin moved or released: exempt for SETTLE seconds (the latest call wins); players skip it.
	local function settleBot(id: number, player: any?)
		if player ~= nil then
			return
		end
		local s = services()
		settleCount += 1
		local token = settleCount
		settling[id] = token
		s.MovementValidationService:SetExempt(id, true, SETTLE_REASON)
		local delay: any = s.Delay or task.delay
		delay(SETTLE, function()
			if settling[id] == token then
				settling[id] = nil
				s.MovementValidationService:SetExempt(id, false, SETTLE_REASON)
			end
		end)
	end

	--------------------------------------------------------------------------------------------------
	-- Fly and freeze bookkeeping
	--------------------------------------------------------------------------------------------------

	local function stopFly(id: number, handBack: boolean)
		local entry = flying[id]
		if entry == nil then
			return
		end
		flying[id] = nil
		local s = services()
		-- The validator resets at the body with HandBackGrace; the client lands once the attribute arrives.
		s.MovementValidationService:SetExempt(id, false, FLY_REASON)
		if handBack then
			local latency = math.clamp(2 * s.Ping(entry.Player), 0, MAX_LATENCY_GRACE)
			s.MovementValidationService:GrantGrace(id, HAND_BACK_GRACE + latency)
		end
		setAttribute(entry.Player, FLY_ATTRIBUTE, nil)
	end

	local function releaseFreeze(id: number, restore: boolean)
		local entry = frozen[id]
		if entry == nil then
			return
		end
		frozen[id] = nil -- first: the StateChanged handler must not release it twice
		local s = services()
		s.Motion.End(entry.Handle, Vector3.zero)
		if restore and isAlive(id) and s.CharacterService:GetState(id) == Id.AdminLocked then
			s.CharacterService:SetState(id, Id.KidAir, "AdminUnfreeze")
			s.MovementValidationService:GrantGrace(id, HAND_BACK_GRACE)
			settleBot(id, entry.Player)
		end
		setAttribute(entry.Player, FROZEN_ATTRIBUTE, nil)
	end

	local function clearAll(id: number)
		stopFly(id, false)
		releaseFreeze(id, false)
	end

	-- Death, respawn, despawn, leaving the round or the game end fly and freeze (connected once).
	local function watch()
		if watching then
			return
		end
		watching = true
		local s = services()
		local characters = s.CharacterService
		table.insert(
			connections,
			characters.StateChanged:Connect(function(combatant: any, state: number, old: number)
				local id = combatant.Id
				if not CharacterState.IsValidId(state) or not CharacterState.GetInfo(state).Alive then
					clearAll(id)
				elseif old == Id.AdminLocked and state ~= Id.AdminLocked then
					releaseFreeze(id, false) -- another system ended the lock: just release the body
				end
			end)
		)
		for _, signal in { characters.CharacterSpawned, characters.CharacterRemoving, characters.CombatantRemoving } do
			table.insert(
				connections,
				signal:Connect(function(combatant: any)
					clearAll(combatant.Id)
				end)
			)
		end
		local rotation = s.RotationService
		if rotation ~= nil and rotation.DeployedChanged ~= nil then
			table.insert(
				connections,
				rotation.DeployedChanged:Connect(function(player: any, deployed: boolean)
					if deployed then
						return
					end
					local combatant = characters:GetCombatantByPlayer(player)
					if combatant ~= nil then
						clearAll(combatant.Id)
					end
				end)
			)
		end
	end

	--------------------------------------------------------------------------------------------------
	-- Positions
	--------------------------------------------------------------------------------------------------

	function actions.FeetOf(value: any): CFrame?
		local resolved = resolve(value, false)
		if resolved == nil then
			return nil
		end
		local root = resolved.Root
		return CFrame.new(root.Position - Vector3.new(0, FEET_OFFSET, 0)) * yawOf(root.CFrame)
	end

	--[[
		The spot `BEHIND` studs behind the target, facing the same way. A group (index of count) stands
		in rows of ROW_SIZE, SPACING apart. The spot never ends up behind a wall: the body ball is swept
		from the target's body centre and stops short of anything solid.
	]]
	function actions.BesideOf(value: any, index: number?, count: number?): CFrame?
		local feet = actions.FeetOf(value)
		if feet == nil then
			return nil
		end
		local slot = math.max(1, math.floor(if type(index) == "number" and index == index then index else 1))
		local total = math.max(slot, math.floor(if type(count) == "number" and count == count then count else 1))
		local row = (slot - 1) // ROW_SIZE
		local column = (slot - 1) % ROW_SIZE
		local inRow = math.min(ROW_SIZE, total - row * ROW_SIZE)
		local lateral = (column - (inRow - 1) / 2) * SPACING
		local back = BEHIND + row * SPACING
		local offset = -feet.LookVector * back + feet.RightVector * lateral
		local spot = feet.Position + offset
		local distance = offset.Magnitude
		if distance > 1e-3 then
			local blocked = services().CastBody(feet.Position + Vector3.new(0, FEET_OFFSET, 0), offset)
			if blocked ~= nil and blocked < distance then
				spot = feet.Position + offset.Unit * math.max(0, blocked - SKIN)
			end
		end
		return CFrame.new(spot) * feet.Rotation
	end

	--------------------------------------------------------------------------------------------------
	-- Actions
	--------------------------------------------------------------------------------------------------

	function actions.Teleport(value: any, cframe: CFrame): (boolean, string?)
		if typeof(cframe) ~= "CFrame" or not finite(cframe.Position) then
			return false, "Bad destination"
		end
		local resolved, why = resolve(value, true)
		if resolved == nil then
			return false, why
		end
		local s = services()
		local id = resolved.Id
		releaseBody(id, "AdminTeleport")
		s.MovementValidationService:GrantGrace(id, TELEPORT_GRACE)
		if resolved.Player ~= nil then
			s.RequestStream(resolved.Player, cframe.Position)
		end
		-- The stream may have yielded: the body can be gone.
		local root: BasePart? = s.CharacterService:GetRootPart(id)
		if root == nil or root.Parent == nil or not isAlive(id) then
			return false, string.format("%s left the round", resolved.Name)
		end
		s.MovementValidationService:GrantGrace(id, TELEPORT_GRACE)
		local pivot = CFrame.new(cframe.Position + Vector3.new(0, FEET_OFFSET, 0)) * yawOf(cframe)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		local model: Model? = s.CharacterService:GetCharacter(id)
		if model ~= nil and model.PrimaryPart == root then
			model:PivotTo(pivot)
		else
			root.CFrame = pivot
		end
		settleBot(id, resolved.Player)
		return true, nil
	end

	function actions.IsFlying(value: any): boolean
		local id = actions.CombatantOf(value)
		return id ~= nil and flying[id] ~= nil
	end

	function actions.SetFly(value: any, on: boolean): (boolean, string?)
		local target = toTarget(value)
		if target == nil then
			return false, "Unknown player"
		end
		if target.Kind == "Bot" then
			return false, string.format("%s is a bot: bots can't fly", nameOf(target))
		end
		if not on then
			local id = actions.CombatantOf(target)
			if id ~= nil then
				stopFly(id, true)
			end
			return true, nil
		end
		local resolved, why = resolve(target, true)
		if resolved == nil then
			return false, why
		end
		local id = resolved.Id
		if flying[id] ~= nil then
			return true, nil
		end
		if frozen[id] ~= nil then
			return false, string.format("%s is frozen", resolved.Name)
		end
		watch()
		releaseBody(id, "AdminFly")
		services().MovementValidationService:SetExempt(id, true, FLY_REASON)
		flying[id] = { Player = resolved.Player }
		setAttribute(resolved.Player, FLY_ATTRIBUTE, true)
		return true, nil
	end

	function actions.IsFrozen(value: any): boolean
		local id = actions.CombatantOf(value)
		return id ~= nil and frozen[id] ~= nil
	end

	function actions.Freeze(value: any): (boolean, string?)
		local resolved, why = resolve(value, true)
		if resolved == nil then
			return false, why
		end
		local id = resolved.Id
		if frozen[id] ~= nil then
			return true, nil
		end
		watch()
		local s = services()
		stopFly(id, false)
		s.MovementValidationService:CheckNow(id) -- S2: a teleport made just before is still judged
		releaseBody(id, "AdminFreeze")
		if not s.CharacterService:SetState(id, Id.AdminLocked, "AdminFreeze") then
			return false, string.format("Couldn't freeze %s right now", resolved.Name)
		end
		local root: BasePart? = s.CharacterService:GetRootPart(id)
		if root == nil then
			s.CharacterService:SetState(id, Id.KidAir, "AdminUnfreeze")
			return false, string.format("%s left the round", resolved.Name)
		end
		frozen[id] = { Handle = s.Motion.Begin(root, resolved.Player), Player = resolved.Player }
		setAttribute(resolved.Player, FROZEN_ATTRIBUTE, true)
		return true, nil
	end

	function actions.Unfreeze(value: any): (boolean, string?)
		local target = toTarget(value)
		if target == nil then
			return false, "Unknown player"
		end
		local id = actions.CombatantOf(target)
		if id == nil or frozen[id] == nil then
			return false, string.format("%s isn't frozen", nameOf(target))
		end
		releaseFreeze(id, true)
		return true, nil
	end

	-- (audit 2026-11-12, D3 / server_meta#8 #9 #46) Ends every freeze (the body is handed back) and every fly: a ranked
	-- match starts, or (exceptAdmins: an admin's own stay) the last admin left. Returns how many it ended.
	function actions.ReleaseAll(exceptAdmins: boolean?): number
		local function kept(player: any): boolean
			if exceptAdmins ~= true or player == nil then
				return false
			end
			local ok, admin = pcall(function(): any
				return player:GetAttribute("IsAdmin")
			end)
			return ok and admin == true
		end
		local ended = 0
		local ids: { number } = {}
		for id in frozen do
			table.insert(ids, id)
		end
		for _, id in ids do
			local entry = frozen[id]
			if entry ~= nil and not kept(entry.Player) and pcall(releaseFreeze, id, true) then
				ended += 1
			end
		end
		table.clear(ids)
		for id in flying do
			table.insert(ids, id)
		end
		for _, id in ids do
			local entry = flying[id]
			if entry ~= nil and not kept(entry.Player) and pcall(stopFly, id, true) then
				ended += 1
			end
		end
		return ended
	end

	-- Drops this instance's fly / freeze bookkeeping and lifecycle connections (no attribute or state writes;
	-- pending bot settle exemptions end now).
	function actions.Reset()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		watching = false
		table.clear(flying)
		table.clear(frozen)
		local pending = settling
		settling = {}
		for id in pending do
			services().MovementValidationService:SetExempt(id, false, SETTLE_REASON)
		end
	end

	return actions
end

local Actions = build(realServices)

-- Specs: an isolated instance over fake services (the live module's state is never touched).
function Actions.new(services: Services): any
	return build(function(): Services
		return services
	end)
end

return Actions
