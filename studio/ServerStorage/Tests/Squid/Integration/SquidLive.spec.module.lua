--!strict
--[[
	Integration (playtest, Server VM): squid rules against the LIVE services on the live SpecArena.
	Paint goes through the real PaintService; samples come from the live TurfGridService and
	MovementValidationService; characters are server-owned test bots.

	  * ground samples carry the real ink owner/relation (friendly, hostile, neutral) and the
	    enemy-ink exposure rule (IsOnEnemyInk) that DamageService uses;
	  * SquidSwimming / SquidWallSwimming requests are accepted only with own ink under / beside;
	  * an unsupported SquidSwimming state is demoted and flagged;
	  * the milestone chain on a server-side CharacterDriver (the real MovementCore + Roblox physics):
	    run -> own ink -> dive -> swim -> refill -> climb the inked tower face -> ledge pop onto the top
	    -> emerge, with every predicted state validated by the live service (no rejections, no flags).

	Run inside the game server VM through the Studio DevBridge (DEV_WORKFLOW §2):
	Server.DevBridge:Invoke("RunTests", { Filter = "Squid/Integration" }). Elsewhere it is skipped.
	Paint is reset at the end of every test.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local MovementValidationService = require(ServerScriptService.Server.Services.MovementValidationService)
local RespawnService = require(ServerScriptService.Server.Services.RespawnService)
local TurfGridService = require(ServerScriptService.Server.Services.TurfGridService)
local Course = require(script.Parent.Course)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local V = ValidationConfig.Movement
local FEET = CharacterRig.GetFeetOffset()

type Flag = { Category: string, Detail: string }

-- A server-owned bot with a team (TeamService assigns one on registration in the lobby). The bot is
-- placed by hand, so RespawnService (which spawns every new combatant) is suspended meanwhile.
local function withBot(feet: Vector3, anchored: boolean, body: (id: number, root: BasePart, owner: number, flags: { Flag }) -> ())
	local respawnsWereEnabled = RespawnService:IsEnabled()
	RespawnService:SetEnabled(false)
	local bot = CharacterService:RegisterBot("SquidTestBot")
	local flags: { Flag } = {}
	local connection = MovementValidationService.Flagged:Connect(function(id: number, category: string, _severity: string, detail: string)
		if id == bot.Id then
			table.insert(flags, { Category = category, Detail = detail })
		end
	end)
	local ok, err = pcall(function()
		local deadline = os.clock() + 2
		while bot.PaintOwnerId == 0 and os.clock() < deadline do
			task.wait()
		end
		assert(bot.PaintOwnerId ~= 0, "TeamService gave the test bot no PaintOwnerId")
		CharacterService:SpawnCharacter(bot.Id, CFrame.new(feet + Vector3.new(0, FEET, 0)))
		local root = CharacterService:GetRootPart(bot.Id)
		assert(root ~= nil, "bot has no root")
		root.Anchored = anchored
		task.wait(V.SpawnGrace + 0.2)
		body(bot.Id, root, bot.PaintOwnerId, flags)
	end)
	connection:Disconnect()
	CharacterService:UnregisterBot(bot.Id)
	if respawnsWereEnabled then
		RespawnService:SetEnabled(true)
	end
	Course.Clear()
	if not ok then
		error(err, 0)
	end
end

-- Moves an anchored bot and re-samples (server move: grace so it is not flagged as a teleport).
local function place(id: number, root: BasePart, feet: Vector3)
	MovementValidationService:GrantGrace(id, 1)
	root.CFrame = CFrame.new(feet + Vector3.new(0, FEET, 0))
	task.wait(0.1)
end

local function waitForState(id: number, state: number, timeout: number): boolean
	local deadline = os.clock() + timeout
	while CharacterService:GetState(id) ~= state and os.clock() < deadline do
		task.wait()
	end
	return CharacterService:GetState(id) == state
end

return function(t: TestKit.Context)
	if not CharacterService:IsStarted() then
		t.skip("requires the running services (run inside the game server VM)", function() end)
		return
	end
	local geometry, why = Course.Find()
	if geometry == nil then
		t.skip("requires the live SpecArena: " .. tostring(why), function() end)
		return
	end
	local course = geometry :: Course.Geometry
	local spot = course.Start + Vector3.new(0, 0, -6) -- dry floor away from the course

	t.it("samples the live ink under a bot: neutral, friendly, hostile, and the enemy-ink rule", function()
		withBot(spot, true, function(id, _root, owner, _flags)
			local sample = MovementValidationService:GetGroundSample(id)
			t.expect(sample.Grounded).toBe(true)
			t.expect(sample.Relation).toBe("Neutral")
			t.expect(sample.OwnerId).toBe(0)
			Course.PaintAt(spot, Vector3.yAxis, owner)
			task.wait(0.1)
			sample = MovementValidationService:GetGroundSample(id)
			t.expect(sample.Relation).toBe("Friendly")
			t.expect(sample.OwnerId).toBe(owner)
			t.expect(MovementValidationService:IsOnEnemyInk(id)).toBe(false)
			Course.PaintAt(spot, Vector3.yAxis, Course.EnemyOf(owner))
			task.wait(0.1)
			sample = MovementValidationService:GetGroundSample(id)
			t.expect(sample.Relation).toBe("Hostile")
			t.expect(sample.OwnerId).toBe(Course.EnemyOf(owner))
			t.expect(MovementValidationService:IsOnEnemyInk(id)).toBe(true)
			-- The server grid is the one the client replica mirrors.
			local direct = TurfGridService:GetOwnerAt(spot, Vector3.yAxis)
			t.expect(direct.OwnerId).toBe(Course.EnemyOf(owner))
		end)
	end)

	t.it("accepts squid requests only with own ink under or beside the bot", function()
		withBot(spot, true, function(id, root, owner, _flags)
			local ok, reason = MovementValidationService:ValidateStateRequest(id, Id.SquidSwimming)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoFriendlyInk")
			Course.PaintAt(spot, Vector3.yAxis, owner)
			task.wait(0.1)
			t.expect((MovementValidationService:ValidateStateRequest(id, Id.SquidSwimming))).toBe(true)
			-- Beside the tower's west face, 2 studs up (clinging height).
			local beside = Vector3.new(course.WallX - 1.6, course.FloorY + 2, course.CenterZ + 8)
			place(id, root, beside)
			local wallOk, wallReason = MovementValidationService:ValidateStateRequest(id, Id.SquidWallSwimming)
			t.expect(wallOk).toBe(false)
			t.expect(wallReason).toBe("NoFriendlyWall")
			Course.PaintAt(Vector3.new(course.WallX, beside.Y + 1.2, beside.Z), -Vector3.xAxis, Course.EnemyOf(owner))
			task.wait(0.1)
			t.expect((MovementValidationService:ValidateStateRequest(id, Id.SquidWallSwimming))).toBe(false)
			Course.PaintAt(Vector3.new(course.WallX, beside.Y + 1.2, beside.Z), -Vector3.xAxis, owner)
			task.wait(0.1)
			t.expect((MovementValidationService:ValidateStateRequest(id, Id.SquidWallSwimming))).toBe(true)
		end)
	end)

	t.it("demotes and flags a confirmed SquidSwimming state without friendly ink", function()
		withBot(spot, true, function(id, _root, _owner, flags)
			t.expect(CharacterService:SetState(id, Id.SquidDry, "Test")).toBe(true)
			t.expect(CharacterService:SetState(id, Id.SquidSwimming, "Test")).toBe(true)
			t.expect(waitForState(id, Id.SquidDry, ValidationConfig.Squid.StateTimeout + 0.6)).toBe(true)
			local flagged = false
			for _, flag in flags do
				flagged = flagged or (flag.Category == "Movement.State" and string.find(flag.Detail, "SquidSwimming", 1, true) ~= nil)
			end
			t.expect(flagged).toBe(true)
		end)
	end)

	t.it("runs the milestone chain on a server-side driver with every state validated live", function()
		withBot(course.Start, false, function(id, root, owner, flags)
			Course.Paint(course, owner)
			CharacterService:AddInk(id, -70) -- 30 left: the swim must refill it
			local model = CharacterService:GetCharacter(id) :: Model
			local driver = CharacterDriver.new(model, root)
			MovementEnvironment.BindInk(driver.Environment, function(part: BasePart, position: Vector3, normal: Vector3)
				return TurfGridService:GetOwnerOnSurface(part, position, normal)
			end, function(ownerId: number)
				return MovementEnvironment.RelationOf(ownerId, owner)
			end)

			local visited: { string } = {}
			local rejections: { string } = {}
			local popped = false
			local maxSwimSpeed = 0
			local swimStart: { Time: number, Ink: number }? = nil
			local wallStart: { Time: number, Ink: number }? = nil
			local phase = "Run"
			local elapsed = 0
			local emergeAt: number? = nil
			local done = false
			local connection = RunService.PreSimulation:Connect(function(dt: number)
				if done then
					return
				end
				elapsed += dt
				local motor = driver.Motor
				local squid = phase ~= "Run" and phase ~= "Emerged"
				if phase == "Run" and motor.Position.X >= course.InkStartX + 3 then
					phase = "Squid"
					squid = true
				end
				local move = if phase == "Emerged" or phase == "Top" then Vector3.zero else Vector3.xAxis
				local events = driver:Step(dt, { Move = move, JumpPressed = false, Squid = squid })
				if events ~= nil and events.LedgePopped then
					popped = true
					phase = "Top"
				end
				if motor.State == Id.SquidSwimming then
					maxSwimSpeed = math.max(maxSwimSpeed, Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z).Magnitude)
				end
				local confirmed = CharacterService:GetState(id)
				if confirmed == Id.SquidSwimming and swimStart == nil then
					swimStart = { Time = elapsed, Ink = CharacterService:GetInk(id) }
				elseif confirmed == Id.SquidWallSwimming and wallStart == nil then
					wallStart = { Time = elapsed, Ink = CharacterService:GetInk(id) }
				end
				if phase == "Top" and motor.Grounded and motor.Position.Y > course.TopY - 0.5 then
					emergeAt = emergeAt or elapsed + 0.3
					if elapsed >= (emergeAt :: number) then
						phase = "Emerged"
					end
				end
				-- The bot "requests" its predicted state like a client; the live service validates it.
				local serverState = CharacterService:GetState(id)
				if motor.State ~= serverState then
					local ok, reason = MovementValidationService:ValidateStateRequest(id, motor.State)
					if ok then
						CharacterService:SetState(id, motor.State, "Test")
						local name = CharacterState.GetName(motor.State)
						if visited[#visited] ~= name then
							table.insert(visited, name)
						end
					else
						table.insert(rejections, string.format("%.2fs %s: %s", elapsed, CharacterState.GetName(motor.State), tostring(reason)))
					end
				end
				if phase == "Emerged" and motor.State == Id.KidGround and CharacterService:GetState(id) == Id.KidGround then
					done = true
				end
			end)
			local deadline = os.clock() + 12
			while not done and os.clock() < deadline do
				task.wait()
			end
			connection:Disconnect()
			driver:Destroy()

			local trail = table.concat(visited, " > ")
			t.expect(done).toBe(true)
			t.expect(table.concat(rejections, "; ")).toBe("")
			t.expect(popped).toBe(true)
			t.expect(root.Position.Y - FEET).toBeGreaterThan(course.TopY - 0.5) -- on top of the tower
			-- The chain, in order (KidGround -> ... -> SquidSwimming -> SquidWallSwimming -> SquidAir -> ... -> KidGround).
			local order = { "SquidSwimming", "SquidWallSwimming", "SquidAir", "KidGround" }
			local cursor = 1
			for _, name in visited do
				if name == order[cursor] then
					cursor += 1
				end
			end
			if cursor <= #order then
				t.fail("state chain incomplete: " .. trail)
			end
			t.expect(maxSwimSpeed).toBeGreaterThan(PlayerConfig.Movement.Swim.TopSpeed - 1)
			-- Refilled at the swim rate while swimming (well above the kid 9/s and exposed 4.5/s).
			t.expect(swimStart).never.toBeNil()
			t.expect(wallStart).never.toBeNil()
			local swim = swimStart :: { Time: number, Ink: number }
			local wall = wallStart :: { Time: number, Ink: number }
			t.expect(wall.Time - swim.Time).toBeGreaterThan(0.2)
			local rate = (wall.Ink - swim.Ink) / (wall.Time - swim.Time)
			t.expect(rate).toBeGreaterThan(PlayerConfig.Ink.RefillSubmerged * 0.75)
			local movementFlags = {}
			for _, flag in flags do
				table.insert(movementFlags, flag.Category .. ": " .. flag.Detail)
			end
			t.expect(table.concat(movementFlags, "; ")).toBe("")
		end)
	end)
end
