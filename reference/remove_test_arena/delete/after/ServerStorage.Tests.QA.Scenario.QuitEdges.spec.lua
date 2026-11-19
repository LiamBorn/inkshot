--!strict
--[[
	QA/Scenario/QuitEdges — QUIT MATCH (Chat 27B: RequestLeaveMatch -> MatchService) at awkward
	moments, with the Studio player in a NoRewards match on the LIVE services (playtest, Server
	datamodel, through the DevBridge; freeze the player's input first; about 40 s):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Scenario/QuitEdges" })
	  * Capture the Flag: the player quits while carrying the enemy flag: the flag must not stay with
	    the benched quitter (dropped or home);
	  * the player quits during its own Super Jump flight: the jump ends, and nothing lands, respawns
	    or re-adds the benched player while the match runs;
	  * a quit during Intro is accepted, a repeated one is refused (NotParticipant) and changes nothing.
	Every case quits through MatchService:HandleLeaveRequest (the remote's handler) or :LeaveMatch,
	then ends the match: the player must be back in the lobby with a living character, the profile
	unchanged (NoRewards), and no server error or warning other than [Security] may be logged.
	Held CharacterService bots fill the other roster slots (no BotService brains: nothing random).
	Owner: Chat 26 (QA).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SHORT_PHASES = { Loading = 0.3, Intro = 0.5, Ended = 1, Results = 0.6, Resetting = 0.3 }
-- The benched client's stray requests (state, aim) are refused and reported; nothing else may log.
local ALLOWED_LOG: { string } = { "[Security]" }

return function(t: TestKit.Context)
	local player = Players:GetPlayers()[1]
	if not QaKit.live() or player == nil then
		t.skip("QUIT MATCH edges (needs a running playtest with the Studio player)", function() end)
		return
	end

	local S = QaKit.services({
		"CharacterService",
		"DataService",
		"MatchService",
		"MovementValidationService",
		"ObjectiveService",
		"SuperJumpService",
		"TeamService",
	})
	local bots: { number } = {}
	local connections: { any } = {}
	local capture: QaKit.LogCapture? = nil

	local function idle(): boolean
		local phase = S.MatchService:GetPhase()
		return phase == "Waiting" or phase == "Lobby"
	end

	-- What a NoRewards match must never change in the Studio profile.
	local function progress(): { [string]: any }?
		local view = S.DataService:GetView(player)
		if view == nil then
			return nil
		end
		return { Level = view.Level, Xp = view.Xp, Currency = view.Currency, Matches = view.Stats.Matches }
	end

	local function alive(id: number): boolean
		return S.CharacterService:GetRootPart(id) ~= nil and CharacterState.GetInfo(S.CharacterService:GetState(id)).Alive
	end

	t.afterEach(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if not idle() then
			pcall(function()
				S.MatchService:EndMatch("QaQuitEdges cleanup")
			end)
			QaKit.waitFor(idle, 20)
		end
		pcall(function()
			S.MatchService:SetPhaseDurations(nil)
		end)
		for _, id in bots do
			if S.CharacterService:GetCombatant(id) ~= nil then
				S.CharacterService:UnregisterBot(id)
			end
		end
		table.clear(bots)
		if capture ~= nil then
			capture:Stop()
			capture = nil
		end
	end)

	-- The Studio player (profile loaded, server idle) plus `count` held bots. Returns the player's
	-- combatant id, the ParticipantLeft log and the profile before.
	local function prepare(count: number): (number, { any }, { [string]: any }?)
		assert(QaKit.waitFor(function(): boolean
			return S.DataService:IsLoaded(player)
		end, 20), "the Studio player's profile never loaded")
		assert(QaKit.waitFor(idle, 20), "a match is already running")
		capture = QaKit.captureLog()
		local leaves: { any } = {}
		table.insert(
			connections,
			S.MatchService.ParticipantLeft:Connect(function(info: any)
				table.insert(leaves, info)
			end)
		)
		for index = 1, count do
			table.insert(bots, S.CharacterService:RegisterBot("QaQuitBot" .. index).Id)
		end
		local combatant = S.CharacterService:GetCombatantByPlayer(player)
		assert(combatant ~= nil, "the Studio player has no combatant")
		return combatant.Id, leaves, progress()
	end

	local function start(settings: { [string]: any }, phase: string, phases: { [string]: number }): string
		S.MatchService:SetPhaseDurations(phases)
		settings.MapId = "SpecArena"
		settings.NoRewards = true
		local matchId = S.MatchService:StartMatch(settings)
		assert(QaKit.waitFor(function(): boolean
			return S.MatchService:GetPhase() == phase
		end, 15), "the match never reached " .. phase)
		return matchId
	end

	-- The real handler of RequestLeaveMatch: the player is out of the running match and benched.
	local function quit(id: number, matchId: string, leaves: { any })
		S.MatchService:HandleLeaveRequest(player, { MatchId = matchId })
		t.expect(S.MatchService:IsBenched(id)).toBe(true)
		t.expect(S.MatchService:IsInMatch(id)).toBe(false)
		t.expect(#leaves).toBe(1)
		t.expect(leaves[1] ~= nil and leaves[1].Reason).toBe("Quit")
	end

	-- Ends the match; the player must be back in the lobby: not benched, alive, profile unchanged.
	local function finish(id: number, before: { [string]: any }?)
		if not idle() then
			S.MatchService:EndMatch("QaQuitEdges")
		end
		t.expect(QaKit.waitFor(idle, 20)).toBe(true)
		t.expect(S.MatchService:IsBenched(id)).toBe(false)
		t.expect(QaKit.waitFor(function(): boolean
			return alive(id)
		end, 15)).toBe(true)
		local state = S.CharacterService:GetState(id)
		t.expect(state ~= CharacterState.Id.SuperJumpCharge and state ~= CharacterState.Id.SuperJumpTravel).toBe(true)
		t.expect(S.SuperJumpService:IsJumping(id)).toBe(false)
		t.expect(progress()).toEqual(before)
		t.expect((capture :: QaKit.LogCapture):Problems(ALLOWED_LOG)).toEqual({})
	end

	local function place(id: number, feet: Vector3)
		S.MovementValidationService:GrantGrace(id, 3)
		local root = S.CharacterService:GetRootPart(id) :: BasePart
		root.AssemblyLinearVelocity = Vector3.zero
		local model = S.CharacterService:GetCharacter(id) :: Model
		model:PivotTo(CFrame.new(feet + Vector3.new(0, CharacterRig.GetFeetOffset() + 0.05, 0)))
	end

	local function groundNear(x: number, z: number): Vector3
		local map = Workspace:FindFirstChild("ActiveMap")
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map :: Instance }
		local hit = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -400, 0), params)
		assert(hit ~= nil, "no ground")
		return hit.Position
	end

	t.it("Capture the Flag: a carrier who quits does not keep the flag", function()
		local id, leaves, before = prepare(1)
		local objectives = S.ObjectiveService
		local events: { any } = {}
		table.insert(
			connections,
			objectives.ObjectiveEvent:Connect(function(event: any)
				table.insert(events, event)
			end)
		)
		local matchId = start({ ModeId = "CaptureTheFlag", Duration = 60, ScoreLimit = 3, TeamSize = 1 }, "Playing", SHORT_PHASES)
		t.expect(QaKit.waitFor(function(): boolean
			return alive(id)
		end, 10)).toBe(true)
		local team = S.TeamService:GetTeam(id)
		t.expect(team == 1 or team == 2).toBe(true)
		local enemyFlag = "Flag" .. tostring(3 - team)
		local home = (objectives:GetObjectiveState(enemyFlag) :: any).HomePosition
		place(id, home)
		t.expect(QaKit.waitFor(function(): boolean
			return (objectives:GetObjectiveState(enemyFlag) :: any).CarrierId == id
		end, 4)).toBe(true)
		quit(id, matchId, leaves)
		t.expect(QaKit.waitFor(function(): boolean
			local state = objectives:GetObjectiveState(enemyFlag) :: any
			return state.CarrierId == nil and state.Status ~= "Carried"
		end, 3)).toBe(true)
		local resting = (objectives:GetObjectiveState(enemyFlag) :: any).Position
		t.expect(QaKit.finiteVector(resting)).toBe(true)
		local kinds: { string } = {}
		for _, event in events do
			if event.ObjectiveId == enemyFlag then
				table.insert(kinds, tostring(event.Kind) .. ":" .. tostring(event.Data and event.Data.Reason))
			end
		end
		print("[QA quit] flag events after the carrier quit: " .. table.concat(kinds, ", "))
		finish(id, before)
	end)

	t.it("a player who quits during its own Super Jump flight: the jump ends, nothing lands or respawns it", function()
		local id, leaves, before = prepare(1)
		local matchId = start({ ModeId = "TurfWar", Duration = 60 }, "Playing", SHORT_PHASES)
		t.expect(QaKit.waitFor(function(): boolean
			return alive(id)
		end, 10)).toBe(true)
		task.wait(1) -- the spawn drop lands
		place(id, groundNear(-30, 30))
		task.wait(0.5)
		local ok, reason = S.SuperJumpService:SubmitJump(id, { TargetKind = "Spawn" })
		t.expect(if ok then "ok" else tostring(reason)).toBe("ok")
		t.expect(QaKit.waitFor(function(): boolean
			return S.CharacterService:GetState(id) == CharacterState.Id.SuperJumpTravel
		end, 3)).toBe(true)
		quit(id, matchId, leaves)
		t.expect(QaKit.waitFor(function(): boolean
			return not S.SuperJumpService:IsJumping(id)
		end, 2)).toBe(true)
		-- The flight's landing time passes: nothing may land, respawn or re-add the benched player.
		task.wait(2.5)
		t.expect(S.CharacterService:GetCharacter(id)).toBeNil()
		t.expect(S.MatchService:IsBenched(id)).toBe(true)
		t.expect(S.SuperJumpService:IsJumping(id)).toBe(false)
		finish(id, before)
	end)

	t.it("a quit during Intro is accepted; a repeated one is refused and changes nothing", function()
		local id, leaves, before = prepare(1)
		local phases = table.clone(SHORT_PHASES)
		phases.Intro = 4
		local matchId = start({ ModeId = "TeamDeathmatch", Duration = 30 }, "Intro", phases)
		local ok, reason = S.MatchService:LeaveMatch(player, matchId)
		t.expect(if ok then "ok" else tostring(reason)).toBe("ok")
		local again, againReason = S.MatchService:LeaveMatch(player, matchId)
		t.expect(again).toBe(false)
		t.expect(againReason).toBe("NotParticipant")
		t.expect(#leaves).toBe(1)
		-- Playing starts without the quitter: it gets no character while the match runs.
		t.expect(QaKit.waitFor(function(): boolean
			return S.MatchService:GetPhase() ~= "Intro"
		end, 8)).toBe(true)
		task.wait(1)
		t.expect(S.CharacterService:GetCharacter(id)).toBeNil()
		finish(id, before)
	end)
end
