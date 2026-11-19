--!strict
--[[
	SuperJump/Integration/SuperJumpLive — the LIVE SuperJumpService with the real Studio player and
	server-owned test bots on the live map (run inside the game server VM through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "SuperJump/Integration" })

	  * jump to a bot teammate: SuperJumpCharge (server-owned body held in place, vulnerable) ->
	    SuperJumpTravel (Invulnerable, not SpawnProtected, above the start) -> KidAir / landed 4.4 studs
	    short of the teammate, body handed back to the player's client, landing splat in the player's
	    ink, Charge / Launch / Land events with the INKWAVE flight time;
	  * jump to the own spawn pad: lands on the pad top;
	  * death during the charge cancels the jump (Q6) and nothing launches;
	  * a teammate splatted during the charge cancels the jump at the end of the charge;
	  * invalid targets are refused: enemy, self, unknown id, splatted teammate.
	Freeze the player's input first (MovementController.DevBridge "Override", handoffs/06) when a
	person may be using the Studio window. Skipped outside a running server with a player.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services

local STATE = CharacterState.Id
local CONFIG = PlayerConfig.SuperJump
local FEET = CharacterRig.GetFeetOffset()
local TIMEOUT = 8
local RESPAWN_DELAY = 1

local function waitFor(predicate: () -> boolean, timeout: number?): boolean
	local deadline = os.clock() + (timeout or TIMEOUT)
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.03)
	end
	return predicate()
end

local function isLive(): boolean
	local server = ServerScriptService:FindFirstChild("Server")
	return server ~= nil and server:GetAttribute("BootState") == "Ready" and game:GetService("RunService"):IsRunning()
end

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not isLive() or player == nil then
		t.skip("live super jump flow (needs a running playtest with a player)", function() end)
		return
	end

	local CharacterService = (require :: any)(Services.CharacterService)
	local DamageService = (require :: any)(Services.DamageService)
	local MovementValidationService = (require :: any)(Services.MovementValidationService)
	local RespawnService = (require :: any)(Services.RespawnService)
	local SpawnService = (require :: any)(Services.SpawnService)
	local SecurityService = (require :: any)(Services.SecurityService)
	local SuperJumpService = (require :: any)(Services.SuperJumpService)
	local TeamService = (require :: any)(Services.TeamService)
	local TurfGridService = (require :: any)(Services.TurfGridService)

	local bots: { number } = {}
	local previousDelay = RespawnService:GetDelay()
	local previousEnabled = RespawnService:IsEnabled()

	local function playerId(): number
		local combatant = CharacterService:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the playtest player has no combatant")
		return combatant.Id
	end

	local function feet(id: number): Vector3
		local root = CharacterService:GetRootPart(id)
		assert(root ~= nil, "combatant " .. id .. " has no root")
		return root.Position - Vector3.new(0, FEET, 0)
	end

	-- The player standing (alive, a state that may super jump) and out of spawn protection.
	local function playerReady(): boolean
		return waitFor(function()
			local id = playerId()
			local state = CharacterService:GetState(id)
			return CharacterState.GetInfo(state).CanSuperJump and CharacterService:GetRootPart(id) ~= nil
		end, 12)
	end

	-- A bot on `teamId`, spawned by RespawnService, then held (anchored) at `spot` (feet).
	local function spawnBot(name: string, teamId: number, spot: Vector3?): number
		local bot = CharacterService:RegisterBot(name)
		table.insert(bots, bot.Id)
		if TeamService:GetTeam(bot.Id) ~= teamId then
			TeamService:SetTeam(bot.Id, teamId)
		end
		assert(waitFor(function()
			return CharacterService:GetRootPart(bot.Id) ~= nil and CharacterState.GetInfo(CharacterService:GetState(bot.Id)).Alive
		end), "bot " .. name .. " never spawned")
		if spot ~= nil then
			MovementValidationService:GrantGrace(bot.Id, 3)
			local root = CharacterService:GetRootPart(bot.Id) :: BasePart
			root.Anchored = true
			root.AssemblyLinearVelocity = Vector3.zero
			local model = CharacterService:GetCharacter(bot.Id) :: Model
			model:PivotTo(CFrame.new(spot + Vector3.new(0, FEET, 0)))
		end
		return bot.Id
	end

	type Recording = {
		States: { number },
		Events: { any },
		Landed: { Vector3 },
		Stop: () -> (),
	}

	local function record(id: number): Recording
		local recording: Recording
		local connections: { any } = {}
		recording = {
			States = {},
			Events = {},
			Landed = {},
			Stop = function()
				for _, connection in connections do
					connection:Disconnect()
				end
			end,
		}
		table.insert(connections, CharacterService.StateChanged:Connect(function(combatant: any, newState: number)
			if combatant.Id == id then
				table.insert(recording.States, newState)
			end
		end))
		table.insert(connections, SuperJumpService.JumpEvent:Connect(function(event: any)
			if event.CombatantId == id then
				table.insert(recording.Events, event)
			end
		end))
		table.insert(connections, SuperJumpService.Landed:Connect(function(jumper: number, position: Vector3)
			if jumper == id then
				table.insert(recording.Landed, position)
			end
		end))
		return recording
	end

	local function phases(recording: Recording): { string }
		local list = {}
		for _, event in recording.Events do
			table.insert(list, event.Phase)
		end
		return list
	end

	local function contains(list: { number }, value: number): boolean
		return table.find(list, value) ~= nil
	end

	-- Movement validation reports against the player (a landing must not look like a cheat).
	local MOVEMENT_CATEGORIES = { "Movement.State", "Movement.Teleport", "Movement.Speed", "Movement.Flight" }
	local function movementReports(): number
		local total = 0
		for _, category in MOVEMENT_CATEGORIES do
			total += SecurityService:GetViolationCount(player, category)
		end
		return total
	end

	t.beforeEach(function()
		previousDelay = RespawnService:GetDelay()
		previousEnabled = RespawnService:IsEnabled()
		RespawnService:SetEnabled(true)
		RespawnService:SetDelay(RESPAWN_DELAY)
		table.clear(bots)
		assert(playerReady(), "the player is not standing in a state that may super jump")
	end)

	t.afterEach(function()
		local id = playerId()
		if SuperJumpService:IsJumping(id) then
			SuperJumpService:Cancel(id, "TestCleanup")
		end
		for _, botId in bots do
			if CharacterService:GetCombatant(botId) ~= nil then
				CharacterService:UnregisterBot(botId)
			end
		end
		table.clear(bots)
		-- a splatted player is back before the next test
		waitFor(function()
			return CharacterState.GetInfo(CharacterService:GetState(id)).CanSuperJump
		end, 12)
		RespawnService:SetDelay(previousDelay)
		RespawnService:SetEnabled(previousEnabled)
	end)

	t.it("super jumps to a bot teammate: charge (held, vulnerable) -> travel (invulnerable) -> landing", function()
		local id = playerId()
		local team = TeamService:GetTeam(id)
		local start = feet(id)
		-- a teammate across the arena from the player
		local spot = Vector3.new(if start.X > 0 then -30 else 30, 0, if start.Z > 0 then -20 else 20)
		local ally = spawnBot("JumpAlly", team, spot)
		task.wait(0.3)
		local allyFeet = feet(ally)
		local rec = record(id)
		local root = CharacterService:GetRootPart(id) :: BasePart
		local reportsBefore = movementReports()

		local ok, reason = SuperJumpService:SubmitJump(id, { TargetKind = "Combatant", TargetCombatantId = ally })
		t.expect(ok).toBe(true)
		t.expect(reason).toBeNil()
		t.expect(CharacterService:GetState(id)).toBe(STATE.SuperJumpCharge)
		t.expect(root:GetNetworkOwner()).toBeNil() -- the server holds the body
		task.wait(0.4)
		t.expect(CharacterService:GetState(id)).toBe(STATE.SuperJumpCharge)
		t.expect(CharacterService:HasModifier(id, CharacterState.Modifier.Invulnerable)).toBe(false)
		t.expect((feet(id) - start).Magnitude).toBeLessThan(0.5) -- frozen in place

		t.expect(waitFor(function()
			return CharacterService:GetState(id) == STATE.SuperJumpTravel
		end, 1)).toBe(true)
		t.expect(CharacterService:HasModifier(id, CharacterState.Modifier.Invulnerable)).toBe(true)
		t.expect(CharacterService:HasModifier(id, CharacterState.Modifier.SpawnProtected)).toBe(false)
		local peak = -math.huge
		t.expect(waitFor(function()
			peak = math.max(peak, feet(id).Y)
			return CharacterService:GetState(id) ~= STATE.SuperJumpTravel
		end, 3)).toBe(true)
		t.expect(peak - math.max(start.Y, allyFeet.Y)).toBeGreaterThan(CONFIG.ApexBase * 0.8)

		local landedState = CharacterService:GetState(id)
		t.expect(landedState == STATE.KidAir or landedState == STATE.KidGround).toBe(true)
		t.expect(phases(rec)).toEqual({ "Charge", "Launch", "Land" })
		local launch = rec.Events[2]
		local flightTime = launch.LandTime - launch.StartTime
		local distance = (launch.To - launch.From).Magnitude
		t.expect(flightTime).toBeCloseTo(CONFIG.FlightBase + math.min(CONFIG.FlightExtraMax, distance / 320), 1e-3)
		-- 4.4 studs short of the teammate, on the jumper's side
		local to = launch.To :: Vector3
		local flat = Vector3.new(to.X - allyFeet.X, 0, to.Z - allyFeet.Z)
		t.expect(math.abs(flat.Magnitude - CONFIG.TeammateOffset)).toBeLessThan(0.1)
		t.expect(#rec.Landed).toBe(1)
		task.wait(0.2)
		t.expect((feet(id) - to).Magnitude).toBeLessThan(3)
		-- the client drives its body again, and the landing splat is the player's ink
		t.expect(root:GetNetworkOwner()).toBe(player)
		local sample = TurfGridService:GetOwnerAt(to + Vector3.new(0, 1, 0), Vector3.yAxis, 4)
		t.expect(sample.OwnerId).toBe(TeamService:GetPaintOwnerId(id))
		t.expect(waitFor(function()
			return not CharacterService:HasModifier(id, CharacterState.Modifier.Invulnerable)
		end, 1)).toBe(true)
		task.wait(1)
		t.expect(CharacterService:GetState(id)).toBe(STATE.KidGround)
		t.expect(movementReports() - reportsBefore).toBe(0)
		rec.Stop()
	end)

	t.it("super jumps to the own spawn pad and lands on its top", function()
		local id = playerId()
		local pad = SpawnService:GetTeamSpawnPad(TeamService:GetTeam(id))
		t.expect(pad).never.toBeNil()
		local top = MapQuery.getPadTop(pad)
		local rec = record(id)
		local reportsBefore = movementReports()
		local ok = SuperJumpService:SubmitJump(id, { TargetKind = "Spawn" })
		t.expect(ok).toBe(true)
		t.expect(waitFor(function()
			return #rec.Landed == 1
		end, 5)).toBe(true)
		t.expect(phases(rec)).toEqual({ "Charge", "Launch", "Land" })
		t.expect((rec.Landed[1] - top).Magnitude).toBeLessThan(0.01)
		task.wait(0.3)
		local now = feet(id)
		t.expect(Vector3.new(now.X - top.X, 0, now.Z - top.Z).Magnitude).toBeLessThan(2)
		t.expect(contains(rec.States, STATE.SuperJumpCharge) and contains(rec.States, STATE.SuperJumpTravel)).toBe(true)
		task.wait(1)
		t.expect(movementReports() - reportsBefore).toBe(0)
		rec.Stop()
	end)

	t.it("death during the charge cancels the jump (Q6)", function()
		local id = playerId()
		local rec = record(id)
		t.expect((SuperJumpService:SubmitJump(id, { TargetKind = "Spawn" }))).toBe(true)
		task.wait(0.3)
		DamageService:Kill(id, "Environment", nil)
		t.expect(CharacterService:GetState(id)).toBe(STATE.Dead)
		t.expect(SuperJumpService:IsJumping(id)).toBe(false)
		task.wait(CONFIG.ChargeTime)
		t.expect(phases(rec)).toEqual({ "Charge", "Cancel" })
		t.expect(contains(rec.States, STATE.SuperJumpTravel)).toBe(false)
		rec.Stop()
	end)

	t.it("a teammate splatted during the charge cancels the jump when the charge ends", function()
		local id = playerId()
		local team = TeamService:GetTeam(id)
		local start = feet(id)
		local ally = spawnBot("JumpAlly", team, Vector3.new(if start.X > 0 then -30 else 30, 0, 0))
		task.wait(0.3)
		local rec = record(id)
		local ok, reason = SuperJumpService:SubmitJump(id, { TargetKind = "Combatant", TargetCombatantId = ally })
		t.expect(reason).toBeNil()
		t.expect(ok).toBe(true)
		task.wait(0.2)
		DamageService:Kill(ally, "Environment", nil)
		t.expect(SuperJumpService:IsJumping(id)).toBe(true) -- INKWAVE checks at the end of the charge
		t.expect(waitFor(function()
			return not SuperJumpService:IsJumping(id)
		end, 2)).toBe(true)
		t.expect(phases(rec)).toEqual({ "Charge", "Cancel" })
		-- back in control (the exact restored state is covered by SuperJumpModel.spec; here the client
		-- re-predicts at once, e.g. KidEnemyInk on ink left by earlier specs)
		local after = CharacterService:GetState(id)
		t.expect(CharacterState.GetInfo(after).Alive).toBe(true)
		t.expect(after ~= STATE.SuperJumpCharge and after ~= STATE.SuperJumpTravel).toBe(true)
		t.expect(contains(rec.States, STATE.SuperJumpTravel)).toBe(false)
		rec.Stop()
	end)

	t.it("refuses invalid targets: enemy, self, unknown, splatted teammate", function()
		local id = playerId()
		local team = TeamService:GetTeam(id)
		local enemyTeam = if team == 1 then 2 else 1
		local start = feet(id)
		local enemy = spawnBot("JumpEnemy", enemyTeam, Vector3.new(if start.X > 0 then -24 else 24, 0, 10))
		local ally = spawnBot("JumpAllyDown", team, Vector3.new(if start.X > 0 then -24 else 24, 0, -10))
		task.wait(0.3)
		local rec = record(id)
		t.expect(select(2, SuperJumpService:SubmitJump(id, { TargetKind = "Combatant", TargetCombatantId = enemy }))).toBe("NotTeammate")
		t.expect(select(2, SuperJumpService:SubmitJump(id, { TargetKind = "Combatant", TargetCombatantId = id }))).toBe("Self")
		t.expect(select(2, SuperJumpService:SubmitJump(id, { TargetKind = "Combatant", TargetCombatantId = 987654 }))).toBe("UnknownTarget")
		DamageService:Kill(ally, "Environment", nil)
		t.expect(select(2, SuperJumpService:SubmitJump(id, { TargetKind = "Combatant", TargetCombatantId = ally }))).toBe("TargetDead")
		t.expect(#rec.Events).toBe(0)
		t.expect(SuperJumpService:IsJumping(id)).toBe(false)
		local targets = SuperJumpService:GetTargets(id)
		t.expect(targets[1].Kind).toBe("Spawn")
		for _, target in targets do
			t.expect(target.CombatantId ~= enemy and target.CombatantId ~= ally).toBe(true)
		end
		rec.Stop()
	end)
end
