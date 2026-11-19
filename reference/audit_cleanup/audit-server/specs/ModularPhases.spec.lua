--!strict
-- Audit/Server (2026-11-12) Modular, part 2 (after audit-gameplay's MatchPhases.IsUnderway):
--   the "match underway" phases (Loading, Intro, Playing, FinalPhase) have one owner, MatchPhases.IsUnderway
--   (MatchmakingService, MatchPlaceReceiver, LeaveRules and RotationMachine read it; their four copies are gone);
--   shared#47 the server decides R15 from AvatarService.RigAccess (its own ids + AvatarConfig's) and publishes CanPickR15.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local AvatarConfig = require(ReplicatedStorage.Shared.Config.AvatarConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local RigChoice = require(ReplicatedStorage.Shared.Characters.RigChoice)
local LeaveRules = require(Services.MatchService.LeaveRules)
local RigAccess = require(Services.AvatarService.RigAccess)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local UNDERWAY = { "Loading", "Intro", "Playing", "FinalPhase" }
local NOT_UNDERWAY = { "Waiting", "Lobby", "Ended", "Results", "Resetting", "Bogus" }

return function(t: TestKit.Context)
	t.describe("one owner per constant (modular, part 2)", function()
		t.it("IsUnderway holds exactly the four phases the copies held", function()
			for _, phase in UNDERWAY do
				t.expect(MatchPhases.IsUnderway(phase)).toBe(true)
			end
			for _, phase in NOT_UNDERWAY do
				t.expect(MatchPhases.IsUnderway(phase)).toBe(false)
			end
			t.expect(MatchPhases.IsUnderway(nil)).toBe(false)
		end)

		t.it("LeaveRules: a quit is possible in every underway phase, as before", function()
			for _, phase in UNDERWAY do
				local ok, reason = LeaveRules.check(phase, "m1", "m1", 1, true)
				t.expect(ok).toBe(true)
				t.expect(reason).toBeNil()
			end
			for _, phase in { "Waiting", "Lobby", "Resetting" } do
				t.expect(select(2, LeaveRules.check(phase, "m1", "m1", 1, true))).toBe("NoMatch")
			end
			t.expect(select(2, LeaveRules.check(nil, "m1", "m1", 1, true))).toBe("NoMatch")
			t.expect(select(2, LeaveRules.check("Ended", "m1", "m1", 1, true))).toBe("MatchOver")
		end)

		t.it("shared#47: the server's R15 list (RigAccess) holds AvatarConfig's ids and its own; the rules stay AvatarConfig's", function()
			for _, id in AvatarConfig.Rig.SpecialUserIds do
				t.expect(table.find(RigAccess.Config.SpecialUserIds, id) ~= nil).toBe(true)
			end
			t.expect(table.isfrozen(RigAccess.Config)).toBe(true)
			for key, value in (AvatarConfig.Rig :: any) do
				if key ~= "SpecialUserIds" then
					t.expect(RigAccess.Config[key]).toBe(value)
				end
			end
			for _, id in RigAccess.SpecialUserIds do
				t.expect(table.find(RigAccess.Config.SpecialUserIds, id) ~= nil).toBe(true)
				t.expect(RigChoice.canPickR15(id, false, RigAccess.Config)).toBe(RigChoice.isEnabled())
			end
			t.expect(RigChoice.canPickR15(1, false, RigAccess.Config)).toBe(RigChoice.canPickR15(1, false))
			t.expect(RigChoice.canPickR15(1, true, RigAccess.Config)).toBe(RigChoice.canPickR15(1, true))
		end)
	end)
end
