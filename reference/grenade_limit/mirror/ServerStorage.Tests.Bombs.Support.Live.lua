--!strict
--[[
	Live — helpers for the bomb/special integration specs (playtest, Server datamodel, through the
	DevBridge so require returns the LIVE services):
		Live.services(): Services?                 -- nil outside the booted game VM (the spec skips)
		Live.findArena(radius): Arena?              -- an open, flat floor disc away from players
		Live.session(services): Session             -- hand-placed anchored bots + cleanup
	The session suspends RespawnService while its bots exist (restored in Cleanup), filters damage to
	its bots from anyone but its own bots (a human may be playing in the same Studio: ProjectileService,
	BombService and SpecialService sinks), and unregisters the bots at the end. Cleanup also resets the
	gameplay paint (TurfGridService:ResetPaint, as the Squid specs do): bombs, slams and clouds paint
	large areas that later specs expect to be neutral.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)

local Live = {}

function Live.services(): (any, string?)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		return nil, "needs a playtest (Server datamodel via the DevBridge)"
	end
	local server = ServerScriptService:FindFirstChild("Server")
	local folder: any = if server ~= nil then server:FindFirstChild("Services") else nil
	if folder == nil then
		return nil, "no Server.Services"
	end
	local CharacterService = (require :: any)(folder.CharacterService)
	if not CharacterService:IsStarted() then
		return nil, "services not booted in this VM (use the DevBridge)"
	end
	local function get(name: string): any
		return (require :: any)(folder:WaitForChild(name))
	end
	return {
		CharacterService = CharacterService,
		DamageService = get("DamageService"),
		RespawnService = get("RespawnService"),
		TeamService = get("TeamService"),
		TurfGridService = get("TurfGridService"),
		PaintService = get("PaintService"),
		SecurityService = get("SecurityService"),
		MovementValidationService = get("MovementValidationService"),
		ProjectileService = get("ProjectileService"),
		BombService = get("BombService"),
		SpecialService = get("SpecialService"),
		WeaponService = get("WeaponService"),
	}
end

local function playerPositions(): { Vector3 }
	local list: { Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
		if root ~= nil and root:IsA("BasePart") then
			table.insert(list, root.Position)
		end
	end
	return list
end

--[[
	An open disc of floor: flat (normal up, same height everywhere sampled), nothing solid at body
	heights out to `radius` in 8 directions and nothing above for `headroom`, at least `farFromPlayers`
	studs from every player. Returns { Center (floor point), Clearance, Direction (clearest heading) }.
]]
function Live.findArena(radius: number, headroom: number?, farFromPlayers: number?): any
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map == nil then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	local centre, size = (map :: Model):GetBoundingBox()
	local top = centre.Position.Y + size.Y / 2 + 5
	local function floorAt(x: number, z: number): Vector3?
		local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(size.Y + 20), 0), params)
		if hit ~= nil and hit.Normal.Y > 0.99 then
			return hit.Position
		end
		return nil
	end
	local players = playerPositions()
	local away = farFromPlayers or 30
	local up = headroom or 24
	local best: any = nil
	local directions: { Vector3 } = {}
	for index = 0, 7 do
		local angle = index * math.pi / 4
		table.insert(directions, Vector3.new(math.cos(angle), 0, math.sin(angle)))
	end
	for x = centre.Position.X - size.X / 2 + radius, centre.Position.X + size.X / 2 - radius, 6 do
		for z = centre.Position.Z - size.Z / 2 + radius, centre.Position.Z + size.Z / 2 - radius, 6 do
			local found = floorAt(x, z)
			local ok = found ~= nil
			local floor = found or Vector3.zero
			if ok then
				for _, position in players do
					if (Vector3.new(position.X, 0, position.Z) - Vector3.new(x, 0, z)).Magnitude < away then
						ok = false
						break
					end
				end
			end
			if ok and Workspace:Raycast(floor + Vector3.new(0, 0.5, 0), Vector3.new(0, up, 0), params) ~= nil then
				ok = false
			end
			if ok then
				local clearance = math.huge
				local bestDirection: Vector3? = nil
				local bestReach = -1
				for _, direction in directions do
					local reach = radius
					for _, height in { 1, 4.2, 8 } do
						local hit = Workspace:Raycast(floor + Vector3.new(0, height, 0), direction * radius, params)
						if hit ~= nil then
							reach = math.min(reach, hit.Distance)
						end
					end
					for _, fraction in { 0.5, 1 } do
						local sample = floorAt(floor.X + direction.X * radius * fraction, floor.Z + direction.Z * radius * fraction)
						if sample == nil or math.abs(sample.Y - floor.Y) > 0.05 then
							reach = 0
						end
					end
					clearance = math.min(clearance, reach)
					if reach > bestReach then
						bestReach = reach
						bestDirection = direction
					end
				end
				if clearance >= radius - 1e-3 and (best == nil or clearance > best.Clearance) then
					best = { Center = floor, Clearance = clearance, Direction = bestDirection }
					if clearance >= radius then
						return best
					end
				end
			end
		end
	end
	return best
end

function Live.session(services: any): any
	local session: any = {
		Services = services,
		Created = {},
		RespawnsWereEnabled = true,
		Ready = false,
	}
	local S = services

	local function rootCFrame(feet: Vector3, facing: Vector3): CFrame
		local root = feet + Vector3.new(0, CharacterRig.GetFeetOffset() + 0.05, 0)
		return CFrame.lookAt(root, root + facing)
	end

	function session.Begin()
		if session.Ready then
			return
		end
		session.Ready = true
		session.RespawnsWereEnabled = S.RespawnService:IsEnabled()
		S.RespawnService:SetEnabled(false)
		local function mine(id: number?): boolean
			return id ~= nil and table.find(session.Created, id) ~= nil
		end
		local function sink(damageRequest: any): any
			if mine(damageRequest.VictimId) and not mine(damageRequest.AttackerId) then
				return { Applied = 0, Blocked = true, Killed = false, VictimHealth = S.DamageService:GetHealth(damageRequest.VictimId) }
			end
			return S.DamageService:ApplyDamage(damageRequest)
		end
		S.ProjectileService:_SetDamageSink(sink)
		S.BombService:_SetDamageSink(sink)
		S.SpecialService:_SetDamageSink(sink)
	end

	-- Anchored so positions are exact (bombs and specials restore the anchoring they found).
	function session.Place(combatant: any, feet: Vector3, facing: Vector3)
		S.MovementValidationService:GrantGrace(combatant.Id, 3)
		local model = S.CharacterService:GetCharacter(combatant.Id)
		local root = S.CharacterService:GetRootPart(combatant.Id)
		assert(model ~= nil and root ~= nil, "bot has no character")
		root.Anchored = true
		model:PivotTo(rootCFrame(feet, facing))
	end

	function session.SpawnBot(name: string, teamId: number, feet: Vector3, facing: Vector3, loadout: any?): any
		local combatant = S.CharacterService:RegisterBot(name)
		table.insert(session.Created, combatant.Id)
		S.TeamService:SetTeam(combatant.Id, teamId)
		if loadout ~= nil then
			S.WeaponService:Equip(combatant.Id, loadout)
		end
		S.CharacterService:SpawnCharacter(combatant.Id, rootCFrame(feet, facing))
		session.Place(combatant, feet, facing)
		S.CharacterService:RemoveModifier(combatant.Id, CharacterState.Modifier.SpawnProtected)
		S.CharacterService:SetState(combatant.Id, CharacterState.Id.KidGround, "Chat11Spec")
		S.DamageService:ResetHealth(combatant.Id)
		return combatant
	end

	-- Revives a splatted bot in place (RespawnService is suspended).
	function session.Revive(combatant: any, feet: Vector3, facing: Vector3)
		S.CharacterService:SpawnCharacter(combatant.Id, rootCFrame(feet, facing))
		session.Place(combatant, feet, facing)
		S.CharacterService:RemoveModifier(combatant.Id, CharacterState.Modifier.SpawnProtected)
		S.CharacterService:SetState(combatant.Id, CharacterState.Id.KidGround, "Chat11Spec")
		S.DamageService:ResetHealth(combatant.Id)
	end

	-- The combatant's own ink under its feet (no enemy-ink chip while HP is measured).
	function session.FriendlyFloor(combatant: any, feet: Vector3, radius: number?)
		S.PaintService:Paint(
			{ OwnerId = combatant.PaintOwnerId, CombatantId = nil, Kind = "System" },
			{ Position = feet + Vector3.new(0, 0.3, 0), Radius = radius or 6, Normal = Vector3.yAxis }
		)
	end

	function session.Feet(combatant: any): Vector3?
		local root = S.CharacterService:GetRootPart(combatant.Id)
		return if root ~= nil then root.Position - Vector3.new(0, CharacterRig.GetFeetOffset(), 0) else nil
	end

	function session.Cleanup()
		if not session.Ready then
			return
		end
		session.Ready = false
		for _, id in session.Created do
			pcall(function()
				S.SpecialService:Cancel(id, "SpecCleanup")
			end)
			pcall(function()
				S.CharacterService:UnregisterBot(id)
			end)
		end
		table.clear(session.Created)
		S.ProjectileService:_SetDamageSink(nil)
		S.BombService:_SetDamageSink(nil)
		S.SpecialService:_SetDamageSink(nil)
		S.RespawnService:SetEnabled(session.RespawnsWereEnabled)
		S.TurfGridService:ResetPaint()
	end

	return session
end

-- Waits until `predicate()` is truthy or `timeout` seconds pass; returns the last value.
function Live.waitFor(predicate: () -> any, timeout: number): any
	local started = os.clock()
	local value = predicate()
	while not value and os.clock() - started < timeout do
		task.wait(0.05)
		value = predicate()
	end
	return value
end

return Live
