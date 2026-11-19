--!strict
--[[
	Integration (playtest, Server VM): form colliders, grates and rails on the LIVE TestArena fixtures
	(DevTools/MapBuilders/TestArena: LowGap, GratePlatform, Rail) with server-owned test bots driven by
	a server-side CharacterDriver (the real MovementCore, FormFit and Roblox physics). Every predicted
	state is requested like a client and validated by the live MovementValidationService; the specs
	fail on any rejection or movement flag.

	  * the fixtures are tagged and in the Grate collision group; the groups collide as designed;
	    TurfGrid registered neither the grate nor the rail;
	  * low gap (3 studs): the kid is blocked, the squid slips under, a kid cannot stand up under it;
	  * grate: a kid stands on it, a squid falls through it onto the floor, no room for a kid under it;
	  * rail: a kid is blocked by it, balances on it (snapped, eased to the centre line), a squid passes
	    through it;
	  * shot rays pass through the grate, a real InkAK shot fired down through it paints the floor
	    below, and the grate is never painted.

	Run inside the game server VM through the Studio DevBridge (DEV_WORKFLOW §2):
	Server.DevBridge:Invoke("RunTests", { Filter = "Grates/Integration" }). Elsewhere it is skipped.
	RespawnService is suspended while the hand-placed bots exist (restored afterwards).
]]

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local BODY = PlayerConfig.Body
local FEET = CharacterRig.GetFeetOffset()
local GROUPS = CharacterRig.CollisionGroups

type Plan = (elapsed: number, motor: any, driver: CharacterDriver.Driver) -> (CharacterDriver.DriverInput?)
-- What a drive saw (appended to failure messages: a blocked-position check that fails says why).
type Diag = {
	Frames: number,
	Airborne: number,
	MaxWritten: number,
	OwnerLost: number,
	MapSwaps: number,
	Phases: { [string]: boolean },
	MinY: number,
	MaxY: number,
}

type Bot = {
	Id: number,
	Owner: number,
	Root: BasePart,
	Driver: CharacterDriver.Driver,
	Flags: { string },
	Rejections: { string },
	Diag: Diag,
}

local function newDiag(): Diag
	return { Frames = 0, Airborne = 0, MaxWritten = 0, OwnerLost = 0, MapSwaps = 0, Phases = {}, MinY = math.huge, MaxY = -math.huge }
end

local function describeDiag(diag: Diag): string
	local phases: { string } = {}
	for name in diag.Phases do
		table.insert(phases, name)
	end
	table.sort(phases)
	return string.format(
		" [drive: %d frames, %d airborne, max written %.1f studs/s, owner lost %d, map swaps %d, feet y %.2f..%.2f, phases %s]",
		diag.Frames,
		diag.Airborne,
		diag.MaxWritten,
		diag.OwnerLost,
		diag.MapSwaps,
		diag.MinY,
		diag.MaxY,
		table.concat(phases, ",")
	)
end

local function findPart(name: string): BasePart?
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	local found = if map ~= nil then map:FindFirstChild(name, true) else nil
	return if found ~= nil and found:IsA("BasePart") then found else nil
end

local function topOf(part: BasePart): number
	return part.Position.Y + part.Size.Y / 2
end

return function(t: TestKit.Context)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("grate integration (needs a playtest: Server datamodel via the DevBridge)", function() end)
		return
	end
	local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	local CharacterService = (require :: any)(Services:WaitForChild("CharacterService"))
	if not CharacterService:IsStarted() then
		t.skip("grate integration (services not booted in this VM: use the DevBridge)", function() end)
		return
	end
	local MovementValidationService = (require :: any)(Services:WaitForChild("MovementValidationService"))
	local RespawnService = (require :: any)(Services:WaitForChild("RespawnService"))
	local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
	local WeaponService = (require :: any)(Services:WaitForChild("WeaponService"))

	-- The TestArena template must carry the Chat 06B fixtures (DevTools.MapBuilders.TestArena.Build()).
	-- The LIVE map is resolved per test (settle): match cycles of earlier specs replace it.
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	local template = if maps ~= nil then maps:FindFirstChild("TestArena") else nil
	local fixtureNames = { "Floor", "LowGap_South", "GratePlatform_South", "Rail_South" }
	for _, name in fixtureNames do
		if template == nil or template:FindFirstChild(name, true) == nil then
			t.skip("grate integration (ServerStorage.Maps.TestArena lacks the Chat 06B fixtures: rebuild it)", function() end)
			return
		end
	end
	local floorPart: BasePart = nil :: any
	local gapPart: BasePart = nil :: any
	local gratePart: BasePart = nil :: any
	local railPart: BasePart = nil :: any
	local floorY = 0
	local activeMap: Instance? = nil
	-- Set when a match cycle reloaded the map, left the quiet phases or respawned the bot mid-test.
	local disturbed = false

	--[[
		Every test starts on a quiet, freshly resolved TestArena: in a full integration run earlier specs
		leave match cycles running (MatchService reloads the map on Resetting and respawns EVERY combatant
		in _finishReset, test bots included), which would pull the floor, the fixtures or the bot away in
		the middle of a drive. Waits for an idle match phase and re-resolves the fixture parts.
	]]
	local QUIET_PHASES: { [string]: boolean } = { Lobby = true, Waiting = true }
	local function matchPhase(): string?
		local value = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
		return if type(value) == "string" then value else nil
	end
	local function settle()
		local deadline = os.clock() + 60
		local quietSince: number? = nil
		while true do
			local phase = matchPhase()
			local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
			local f, g, gr, r = findPart("Floor"), findPart("LowGap_South"), findPart("GratePlatform_South"), findPart("Rail_South")
			local ready = (phase == nil or QUIET_PHASES[phase] == true) and map ~= nil and f ~= nil and g ~= nil and gr ~= nil and r ~= nil
			if ready then
				-- Quiet for a moment (a reset respawns everyone right after the phase changes).
				quietSince = quietSince or os.clock()
				if os.clock() - (quietSince :: number) >= 1 then
					floorPart, gapPart, gratePart, railPart = f :: BasePart, g :: BasePart, gr :: BasePart, r :: BasePart
					floorY = topOf(floorPart)
					activeMap = map
					return
				end
			else
				quietSince = nil
			end
			if os.clock() > deadline then
				error(string.format("no quiet TestArena to test on (match phase %s, active map %s)", tostring(phase), tostring(map)), 0)
			end
			task.wait(0.2)
		end
	end

	-- The kid collider must be the one colliding before a bot is driven (diagnoses a mis-rigged bot).
	local function assertKidCollider(root: BasePart)
		local pieces = CharacterRig.FindFormColliders(root)
		assert(pieces ~= nil, "the bot has no form colliders")
		local waist = pieces.KidWaist
		local summary = string.format(
			"root %s/%s, waist %s/%s, top %s/%s, squid %s/%s, owner %s",
			tostring(root.CanCollide),
			root.CollisionGroup,
			tostring(waist ~= nil and waist.CanCollide),
			if waist ~= nil then waist.CollisionGroup else "-",
			tostring(pieces.KidTop.CanCollide),
			pieces.KidTop.CollisionGroup,
			tostring(pieces.Squid.CanCollide),
			pieces.Squid.CollisionGroup,
			tostring(root:GetNetworkOwner())
		)
		local kidCollides = root.CanCollide and pieces.KidTop.CanCollide and (waist == nil or waist.CanCollide)
		local grouped = root.CollisionGroup == GROUPS.Body
			and pieces.KidTop.CollisionGroup == GROUPS.Body
			and (waist == nil or waist.CollisionGroup == GROUPS.Body)
			and pieces.Squid.CollisionGroup == GROUPS.Squid
		assert(kidCollides and not pieces.Squid.CanCollide and grouped, "kid collider not active: " .. summary)
		assert(root:GetNetworkOwner() == nil, "the bot is not server-owned: " .. summary)
	end

	-- A server-owned bot at `feet` with a server-side driver; `body` runs, then everything is removed.
	local function withBot(feet: Vector3, body: (bot: Bot) -> ())
		local respawnsWereEnabled = RespawnService:IsEnabled()
		RespawnService:SetEnabled(false)
		local combatant = CharacterService:RegisterBot("GrateTestBot")
		local flags: { string } = {}
		local connection = MovementValidationService.Flagged:Connect(function(id: number, category: string, _severity: string, detail: string)
			if id == combatant.Id then
				table.insert(flags, category .. ": " .. detail)
			end
		end)
		local driver: CharacterDriver.Driver? = nil
		local ok, err = pcall(function()
			local deadline = os.clock() + 2
			while combatant.PaintOwnerId == 0 and os.clock() < deadline do
				task.wait()
			end
			CharacterService:SpawnCharacter(combatant.Id, CFrame.new(feet + Vector3.new(0, FEET, 0)))
			local foundRoot: BasePart? = CharacterService:GetRootPart(combatant.Id)
			local foundModel: Model? = CharacterService:GetCharacter(combatant.Id)
			assert(foundRoot ~= nil and foundModel ~= nil, "bot has no character")
			local root = foundRoot :: BasePart
			local model = foundModel :: Model
			CharacterService:RemoveModifier(combatant.Id, CharacterState.Modifier.SpawnProtected)
			local created = CharacterDriver.new(model, root)
			driver = created
			assertKidCollider(root)
			local owner = combatant.PaintOwnerId
			MovementEnvironment.BindInk(created.Environment, function(part: BasePart, position: Vector3, normal: Vector3)
				return TurfGridService:GetOwnerOnSurface(part, position, normal)
			end, function(ownerId: number)
				return MovementEnvironment.RelationOf(ownerId, owner)
			end)
			body({ Id = combatant.Id, Owner = owner, Root = root, Driver = created, Flags = flags, Rejections = {}, Diag = newDiag() })
		end)
		connection:Disconnect()
		if driver ~= nil then
			local model = (driver :: CharacterDriver.Driver).Model
			if CharacterService:GetCharacter(combatant.Id) ~= model then
				disturbed = true -- respawned under us (MatchService resets respawn every combatant)
			end
			(driver :: CharacterDriver.Driver):Destroy()
		end
		CharacterService:UnregisterBot(combatant.Id)
		if respawnsWereEnabled then
			RespawnService:SetEnabled(true)
		end
		if not ok then
			error(err, 0)
		end
	end

	--[[
		Steps the bot's driver every PreSimulation with the plan's input until the plan returns nil or
		`timeout` passes (returns false then). The bot requests its predicted state like a client and
		the live service validates it (rejections are recorded on the bot).
	]]
	local function drive(bot: Bot, timeout: number, plan: Plan): boolean
		local elapsed = 0
		local done = false
		local connection = RunService.PreSimulation:Connect(function(dt: number)
			if done then
				return
			end
			elapsed += dt
			local driver = bot.Driver
			local input = plan(elapsed, driver.Motor, driver)
			if input == nil then
				done = true
				return
			end
			driver:Step(dt, input)
			local diag = bot.Diag
			diag.Frames += 1
			if not driver.Motor.Grounded then
				diag.Airborne += 1
			end
			diag.MaxWritten = math.max(diag.MaxWritten, driver._written.Magnitude)
			if bot.Root:GetNetworkOwner() ~= nil then
				diag.OwnerLost += 1
			end
			local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
			if map ~= activeMap then
				diag.MapSwaps += 1
				activeMap = map
				disturbed = true
			end
			local phase = matchPhase()
			diag.Phases[tostring(phase)] = true
			if phase ~= nil and not QUIET_PHASES[phase] then
				disturbed = true
			end
			local feetY = driver.Motor.Position.Y
			diag.MinY = math.min(diag.MinY, feetY)
			diag.MaxY = math.max(diag.MaxY, feetY)
			local predicted = driver.Motor.State
			if predicted ~= CharacterService:GetState(bot.Id) then
				local accepted, reason = MovementValidationService:ValidateStateRequest(bot.Id, predicted)
				if accepted then
					CharacterService:SetState(bot.Id, predicted, "GrateTest")
				else
					table.insert(bot.Rejections, string.format("%.2fs %s: %s", elapsed, CharacterState.GetName(predicted), tostring(reason)))
				end
			end
		end)
		local deadline = os.clock() + timeout
		while not done and os.clock() < deadline do
			task.wait()
		end
		connection:Disconnect()
		return done
	end

	local function input(move: Vector3?, squid: boolean?, jump: boolean?): CharacterDriver.DriverInput
		return { Move = move or Vector3.zero, JumpPressed = jump == true, Squid = squid == true }
	end

	-- Moves the bot (server teleport: grace for the validator) and lets the motor follow.
	local function teleport(bot: Bot, feet: Vector3)
		MovementValidationService:GrantGrace(bot.Id, 1)
		bot.Root.CFrame = CFrame.new(feet + Vector3.new(0, FEET, 0))
		bot.Root.AssemblyLinearVelocity = Vector3.zero
		MovementCore.Teleport(bot.Driver.Motor, feet)
	end

	--[[
		Runs one test body on a quiet arena; when a match cycle disturbed it (map reloaded, phase left
		Lobby/Waiting, bot respawned) the failure is not the collider's: settle and run it once more.
	]]
	local function scenario(body: () -> ())
		for attempt = 1, 2 do
			settle()
			disturbed = false
			local ok, err = pcall(function(): string?
				body()
				return nil
			end)
			if ok then
				return
			end
			if not disturbed or attempt == 2 then
				error(err, 0)
			end
		end
	end

	local function clean(bot: Bot)
		t.expect(table.concat(bot.Rejections, "; ")).toBe("")
		t.expect(table.concat(bot.Flags, "; ")).toBe("")
	end

	t.it("tags the fixtures, groups them as grates and never registers them for paint", function()
		scenario(function()
		t.expect(gratePart:HasTag(Keys.Tags.Grate)).toBe(true)
		t.expect(railPart:HasTag(Keys.Tags.Rail)).toBe(true)
		t.expect(gratePart.CollisionGroup).toBe(GROUPS.Grate)
		t.expect(railPart.CollisionGroup).toBe(GROUPS.Grate)
		t.expect(gapPart.CollisionGroup).toBe("Default")
		t.expect(PhysicsService:CollisionGroupsAreCollidable(GROUPS.Body, GROUPS.Grate)).toBe(true)
		t.expect(PhysicsService:CollisionGroupsAreCollidable(GROUPS.Squid, GROUPS.Grate)).toBe(false)
		t.expect(PhysicsService:CollisionGroupsAreCollidable(GROUPS.Squid, "Default")).toBe(true)
		t.expect(PhysicsService:CollisionGroupsAreCollidable(GROUPS.Squid, GROUPS.Body)).toBe(false)
		t.expect(PhysicsService:CollisionGroupsAreCollidable(GROUPS.GratePass, GROUPS.Grate)).toBe(false)
		t.expect(PhysicsService:CollisionGroupsAreCollidable(GROUPS.GratePass, "Default")).toBe(true)
		for _, surface in TurfGridService:GetSurfaces() do
			t.expect(surface.Part ~= gratePart and surface.Part ~= railPart).toBe(true)
		end
		end)
	end)

	t.it("low gap: the kid is blocked, the squid slips under, a kid cannot stand up under it", function()
		scenario(function()
		local front = gapPart.Position.Z - gapPart.Size.Z / 2
		local back = gapPart.Position.Z + gapPart.Size.Z / 2
		t.expect(gapPart.Position.Y - gapPart.Size.Y / 2 - floorY).toBeCloseTo(3, 1e-3)
		local start = Vector3.new(gapPart.Position.X, floorY, front - 8)
		withBot(start, function(bot)
			-- Kid walks into the gap for 1.2 s.
			t.expect(drive(bot, 3, function(elapsed)
				return if elapsed < 1.2 then input(Vector3.zAxis) else nil
			end)).toBe(true)
			local kidZ = bot.Driver.Motor.Position.Z
			assert(kidZ < front - BODY.Radius + 0.3, string.format("kid not blocked by the gap: z %.2f", kidZ) .. describeDiag(bot.Diag))
			t.expect(kidZ).toBeGreaterThan(front - BODY.Radius - 0.6)
			t.expect(bot.Driver.Motor.Form).toBe("Kid")
			-- Squid slips under to the middle, then wants to be a kid there for 0.5 s: no room.
			local blockedSeen = false
			local stoppedAt: number? = nil
			t.expect(drive(bot, 4, function(elapsed, motor, driver)
				if stoppedAt == nil and motor.Position.Z < gapPart.Position.Z then
					return input(Vector3.zAxis, true)
				end
				stoppedAt = stoppedAt or elapsed
				blockedSeen = blockedSeen or driver.KidBlocked
				return if elapsed - (stoppedAt :: number) > 0.5 then nil else input(nil, false)
			end)).toBe(true)
			t.expect(blockedSeen).toBe(true)
			t.expect(bot.Driver.Motor.Form).toBe("Squid")
			t.expect(CharacterRig.GetColliderForm(bot.Root)).toBe("Squid")
			t.expect(bot.Driver.Motor.Position.Y).toBeCloseTo(floorY, 0.05)
			-- Out the far side as a squid, then a kid again.
			t.expect(drive(bot, 4, function(_, motor)
				if motor.Position.Z < back + 3 then
					return input(Vector3.zAxis, true)
				end
				return if motor.Form == "Kid" then nil else input(nil, false)
			end)).toBe(true)
			t.expect(bot.Driver.Motor.Position.Z).toBeGreaterThan(back + 2)
			t.expect(CharacterRig.GetColliderForm(bot.Root)).toBe("Kid")
			clean(bot)
		end)
		end)
	end)

	t.it("grate: a kid stands on it, a squid falls through onto the floor and cannot stand up under it", function()
		scenario(function()
		local grateTop = topOf(gratePart)
		local centre = Vector3.new(gratePart.Position.X, grateTop, gratePart.Position.Z)
		withBot(centre + Vector3.new(0, 0.3, 0), function(bot)
			t.expect(drive(bot, 3, function(elapsed)
				return if elapsed < 1 then input() else nil
			end)).toBe(true)
			local motor = bot.Driver.Motor
			t.expect(motor.Grounded).toBe(true)
			t.expect(motor.GroundInstance).toBe(gratePart)
			t.expect(motor.Position.Y).toBeCloseTo(grateTop, 0.05)
			t.expect(CharacterService:GetState(bot.Id)).toBe(Id.KidGround)
			local kidSample = MovementValidationService:GetGroundSample(bot.Id)
			t.expect(kidSample.Grounded).toBe(true)
			t.expect(kidSample.Part).toBe(gratePart)
			-- Squid: through the grate onto the floor.
			t.expect(drive(bot, 3, function(elapsed, m)
				return if elapsed < 0.3 or not m.Grounded then input(nil, true) else nil
			end)).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(floorY, 0.05)
			t.expect(motor.State).toBe(Id.SquidDry)
			task.wait(0.2)
			t.expect(CharacterService:GetState(bot.Id)).toBe(Id.SquidDry)
			local squidSample = MovementValidationService:GetGroundSample(bot.Id)
			t.expect(squidSample.Grounded).toBe(true)
			t.expect(squidSample.Part).toBe(floorPart)
			-- A kid does not fit under the grate (3.6 studs): the bot stays a squid.
			local blocked = false
			t.expect(drive(bot, 2, function(elapsed, _, driver)
				blocked = blocked or driver.KidBlocked
				return if elapsed < 0.5 then input(nil, false) else nil
			end)).toBe(true)
			t.expect(blocked).toBe(true)
			t.expect(motor.Form).toBe("Squid")
			-- Out from under it, the kid stands up.
			local edge = gratePart.Position.X + gratePart.Size.X / 2
			t.expect(drive(bot, 4, function(_, m)
				if m.Position.X < edge + 2.5 then
					return input(Vector3.xAxis, true)
				end
				return if m.Form == "Kid" then nil else input(nil, false)
			end)).toBe(true)
			t.expect(motor.Form).toBe("Kid")
			clean(bot)
		end)
		end)
	end)

	t.it("rail: a kid is blocked by it and balances on it; a squid passes through it", function()
		scenario(function()
		local railTop = topOf(railPart)
		local lineX = railPart.Position.X
		local z = railPart.Position.Z
		withBot(Vector3.new(lineX - 5, floorY, z), function(bot)
			local motor = bot.Driver.Motor
			-- Walk into it: blocked (the kid's body starts 1.4 up, the rail is 1.5 .. 2).
			t.expect(drive(bot, 3, function(elapsed)
				return if elapsed < 1 then input(Vector3.xAxis) else nil
			end)).toBe(true)
			assert(motor.Position.X < lineX - 0.8, string.format("kid not blocked by the rail: x %.2f", motor.Position.X) .. describeDiag(bot.Diag))
			t.expect(motor.Position.Y).toBeCloseTo(floorY, 0.05)
			-- Dropped onto it off-centre: stands on its top and is eased onto the centre line.
			teleport(bot, Vector3.new(lineX + 0.45, railTop + 0.8, z))
			t.expect(drive(bot, 3, function(elapsed)
				return if elapsed < 1 then input() else nil
			end)).toBe(true)
			t.expect(motor.Grounded).toBe(true)
			t.expect(motor.GroundInstance).toBe(railPart)
			t.expect(motor.Position.Y).toBeCloseTo(railTop, 0.05)
			t.expect(math.abs(motor.Position.X - lineX)).toBeLessThan(0.05)
			local sample = MovementValidationService:GetGroundSample(bot.Id)
			t.expect(sample.Grounded).toBe(true)
			-- A squid falls through it, and passes through it on the floor.
			t.expect(drive(bot, 3, function(elapsed, m)
				return if elapsed < 0.3 or not m.Grounded then input(nil, true) else nil
			end)).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(floorY, 0.05)
			teleport(bot, Vector3.new(lineX - 4, floorY, z))
			t.expect(drive(bot, 4, function(_, m)
				return if m.Position.X < lineX + 3 then input(Vector3.xAxis, true) else nil
			end)).toBe(true)
			t.expect(motor.Position.X).toBeGreaterThan(lineX + 2.5)
			clean(bot)
		end)
		end)
	end)

	t.it("low obstacles above the step height block kids and squids: no climbing, no tunnelling", function()
		scenario(function()
		-- Temporary runtime boxes on open floor (destroyed below; the playtest map is discarded anyway).
		local lane = Vector3.new(36, floorY, -40)
		local function box(height: number, faceX: number): Part
			local part = Instance.new("Part")
			part.Name = "GrateSpecLowBox"
			part.Anchored = true
			part.Size = Vector3.new(4, height, 8)
			part.CFrame = CFrame.new(faceX + 2, floorY + height / 2, lane.Z)
			part.Parent = Workspace
			return part
		end
		local kidBox = box(2, lane.X + 6) -- a 2-stud box: above the kid's 1.4 step
		local ok, err = pcall(function()
			withBot(lane, function(bot)
				local motor = bot.Driver.Motor
				t.expect(drive(bot, 4, function(elapsed)
					return if elapsed < 2.5 then input(Vector3.xAxis) else nil
				end)).toBe(true)
				assert(motor.Position.X < lane.X + 6 - 0.5, string.format("kid not blocked by the 2-stud box: x %.2f y %.2f", motor.Position.X, motor.Position.Y) .. describeDiag(bot.Diag))
				t.expect(motor.Position.Y).toBeCloseTo(floorY, 0.05)
				t.expect(bot.Root.Position.Y - FEET).toBeCloseTo(floorY, 0.1)
				kidBox:Destroy()
				local squidBox = box(1.2, lane.X + 6) -- above the squid's 0.96 step
				teleport(bot, lane)
				t.expect(drive(bot, 4, function(elapsed)
					return if elapsed < 2.5 then input(Vector3.xAxis, true) else nil
				end)).toBe(true)
				assert(motor.Position.X < lane.X + 6 - 0.3, string.format("squid not blocked by the 1.2-stud box: x %.2f y %.2f", motor.Position.X, motor.Position.Y) .. describeDiag(bot.Diag))
				t.expect(motor.Position.Y).toBeCloseTo(floorY, 0.05)
				squidBox:Destroy()
				clean(bot)
			end)
		end)
		for _, part in Workspace:GetChildren() do
			if part.Name == "GrateSpecLowBox" then
				part:Destroy()
			end
		end
		if not ok then
			error(err, 0)
		end
		end)
	end)

	t.it("shots pass through the grate and paint the floor below; the grate stays unpainted", function()
		scenario(function()
		local grateTop = topOf(gratePart)
		local centre = Vector3.new(gratePart.Position.X, grateTop, gratePart.Position.Z)
		-- The shot-ray rule (projectiles, hitscans, drips).
		local query = WorldQuery.new()
		local hit = query:Cast(centre + Vector3.new(0, 6, 0), Vector3.new(0, -12, 0))
		t.expect(hit).never.toBeNil()
		if hit ~= nil then
			t.expect(hit.Instance).toBe(floorPart)
			t.expect(hit.Position.Y).toBeCloseTo(floorY, 1e-3)
		end
		-- Camera rays (GratePass group) see through it too.
		local params = RaycastParams.new()
		params.CollisionGroup = GROUPS.GratePass
		params.RespectCanCollide = true
		local cameraHit = Workspace:Raycast(centre + Vector3.new(0, 6, 0), Vector3.new(0, -12, 0), params)
		t.expect(cameraHit ~= nil and cameraHit.Instance == floorPart).toBe(true)

		-- A real InkAK shot from a kid standing on the grate, fired down through it (not while the
		-- match phase locks controls: WeaponService would reject it).
		local deadline = os.clock() + 8
		local function phaseLocked(): boolean
			local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
			return MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil)
		end
		while phaseLocked() and os.clock() < deadline do
			task.wait(0.25)
		end
		if phaseLocked() then
			t.fail("the match phase locks controls: the real shot through the grate was not fired")
			return
		end
		withBot(centre + Vector3.new(-3, 0.3, 0), function(bot)
			t.expect(drive(bot, 3, function(elapsed)
				return if elapsed < 0.8 then input() else nil
			end)).toBe(true)
			t.expect(bot.Driver.Motor.GroundInstance).toBe(gratePart)
			bot.Root.Anchored = true -- an exact muzzle while the shot resolves
			local direction = Vector3.new(0.35, -1, 0).Unit
			local muzzle = WeaponService:GetMuzzlePosition(bot.Id, direction)
			local expected = query:Cast(muzzle, direction * 30)
			t.expect(expected ~= nil and expected.Instance == floorPart).toBe(true)
			local accepted, reason = WeaponService:SubmitFire(bot.Id, {
				Seq = WeaponService:GetFireSequence(bot.Id) + 1,
				WeaponId = "InkAK",
				Origin = muzzle,
				Direction = direction,
				ClientTime = Workspace:GetServerTimeNow(),
			})
			t.expect(reason).toBeNil()
			t.expect(accepted).toBe(true)
			task.wait(0.6)
			if expected ~= nil then
				local painted = TurfGridService:GetOwnerAt(expected.Position, Vector3.yAxis)
				t.expect(painted.OwnerId).toBe(bot.Owner)
			end
			local onGrate = TurfGridService:GetOwnerOnSurface(gratePart, centre, Vector3.yAxis)
			t.expect(onGrate.OwnerId).toBe(0)
			bot.Root.Anchored = false
			clean(bot)
		end)
		end)
	end)
end
