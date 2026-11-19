--!strict
--[[
	QA/Scenario/TidewaterChaos — the production map in live matches (no other live spec loads it):
	Turf War, Team Deathmatch and Capture the Flag on TidewaterPlaza with eight real bots and the
	chaos monkey (playtest, Server datamodel, through the DevBridge; about 1.5 minutes):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "QA/Scenario/TidewaterChaos" })

	Per match: the map loads and registers paint surfaces, every bot spawns alive near its own team's
	pad, Capture the Flag finds its two FlagBase flags on solid ground, a bot dropped far outside the
	map falls into the sea, the match reaches its results and the lobby, every bot is alive and sane
	again, and no error or warning is logged. The roster is limited to the bots.
	Owner: Chat 26 (QA).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LiveMatch = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.LiveMatch)
local Chaos = require(script.Parent.Parent.Support.Chaos)
local QaKit = require(script.Parent.Parent.Support.QaKit)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local ALLOWED_LOG: { string } = {} -- every warning in the window is reviewed (Log:Error prints warnings)
local MAP_ID = "TidewaterPlaza"
local PLAYING_SECONDS = 12
local FEET = CharacterRig.GetFeetOffset()

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("Tidewater chaos (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local S = session.Services
	for name, service in QaKit.services({ "BombService", "MovementValidationService", "SpecialService", "SuperJumpService" }) do
		S[name] = service
	end

	t.afterEach(function()
		pcall(function()
			S.ObjectiveService:SetEnvironmentOverrides(nil)
		end)
		session:Cleanup()
	end)

	local function groundBelow(point: Vector3): Vector3?
		local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
		if map == nil then
			return nil
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map }
		local hit = Workspace:Raycast(point + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
		return if hit ~= nil then hit.Position else nil
	end

	for index, modeId in { "TurfWar", "TeamDeathmatch", "CaptureTheFlag" } do
		t.it(string.format("plays %s on %s with eight bots and chaos, cleanly", modeId, MAP_ID), function()
			t.expect(S.MapService:HasMap(MAP_ID)).toBe(true)
			t.expect(S.MapService:SupportsMode(MAP_ID, modeId)).toBe(true)
			local capture = QaKit.captureLog()
			local names = {}
			for n = 1, 8 do
				table.insert(names, string.format("QaTide%d_%d", index, n))
			end
			local ids = session:AddBots(names)
			local roster = table.clone(ids)
			S.ObjectiveService:SetEnvironmentOverrides({
				IncludeCombatant = function(id: number): boolean
					return table.find(roster, id) ~= nil
				end,
			})
			session:Start({ ModeId = modeId, MapId = MAP_ID, Duration = PLAYING_SECONDS, ScoreLimit = 99, TeamSize = 4 })
			t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MapId)).toBe(MAP_ID)
			t.expect(session:WaitPhase("Playing", 8)).toBe(true)
			t.expect(session:WaitAlive(ids, 8)).toBe(true)
			t.expect(#S.TurfGridService:GetSurfaces() > 100).toBe(true)

			-- Everyone spawned on (or dropping onto) its own team's pad.
			local farFromPad: { string } = {}
			for _, id in ids do
				local pad = S.SpawnService:GetSpawnPad(id)
				local position = S.CharacterService:GetPosition(id)
				if pad == nil or position == nil then
					table.insert(farFromPad, string.format("%d: pad %s position %s", id, tostring(pad), tostring(position)))
				else
					local flat = (position - pad.Position) * Vector3.new(1, 0, 1)
					if flat.Magnitude > math.max(pad.Size.X, pad.Size.Z) + 8 then
						table.insert(farFromPad, string.format("%d: %.1f studs from its pad", id, flat.Magnitude))
					end
				end
			end
			t.expect(farFromPad).toEqual({})

			if modeId == "CaptureTheFlag" then
				t.expect(S.ObjectiveService:GetObjectiveIds()).toEqual({ "Flag1", "Flag2" })
				for _, objectiveId in { "Flag1", "Flag2" } do
					local home = S.ObjectiveService:GetObjectiveState(objectiveId).HomePosition
					t.expect(QaKit.finiteVector(home)).toBe(true)
					local ground = groundBelow(home)
					t.expect(ground ~= nil and math.abs((ground :: Vector3).Y - home.Y) < 2).toBe(true)
				end
			end

			-- The sea: a bot dropped far outside the map is splatted by the water.
			local diver = ids[1]
			S.MovementValidationService:GrantGrace(diver, 3)
			local root = S.CharacterService:GetRootPart(diver) :: BasePart
			root.Anchored = true
			root.CFrame = CFrame.new(0, -30 + FEET, 5000)
			t.expect(session:WaitFor(function(): boolean
				return not S.DamageService:IsAlive(diver)
			end, 4)).toBe(true)

			local monkey = Chaos.new(S, 4000 + index)
			while S.MatchService:GetPhase() == "Playing" or S.MatchService:GetPhase() == "FinalPhase" do
				monkey:Step(ids)
				task.wait(0.04)
				if S.MatchService:IsOvertime() then
					S.MatchService:EndMatch("QA Tidewater: overtime cut")
				end
			end
			t.expect(session:WaitFor(function(): boolean
				return #session.Results > 0
			end, 10)).toBe(true)
			t.expect(session:WaitFor(function(): boolean
				return session:Idle()
			end, 15)).toBe(true)
			local stuck: { string } = {}
			session:WaitFor(function(): boolean
				table.clear(stuck)
				for _, id in ids do
					local state = S.CharacterService:GetState(id)
					if not S.DamageService:IsAlive(id) or not CharacterState.GetInfo(state).Alive then
						table.insert(stuck, string.format("%d %s", id, CharacterState.GetName(state)))
					end
				end
				return #stuck == 0
			end, 12)
			capture:Stop()
			t.expect(monkey.Raised).toEqual({})
			t.expect(stuck).toEqual({})
			t.expect(capture:Problems(ALLOWED_LOG)).toEqual({})
		end)
	end
end
