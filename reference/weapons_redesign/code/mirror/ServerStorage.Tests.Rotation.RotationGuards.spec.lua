--!strict
-- Rotation/RotationGuards (Chat 44, the integrator's live-readiness review): while the wave H rotation runs the
-- server's rounds (MatchService roster policy Owner = "Rotation"):
--   1. (2026-10-11, user request: the match HUD's Lobby button) QUIT MATCH takes a deployed player to the lobby
--      (AllowQuit = true), but not mid-fight: QuitCombatLock refuses it ("InCombat") for a player hit in the last
--      few seconds, so a quit + redeploy (RequestDeploy) cannot dodge a splat with full health. Chat 44 had it off
--      altogether ("QuitDisabled", still the rule for a policy with AllowQuit = false). The classic flow (no
--      policy) keeps QUIT MATCH with no lock.
--   2. matchmaking launches nothing (MatchPort:IsReserved -> the in-server Launcher refuses "RotationRunning"),
--      so a crafted queue or custom-lobby request in the idle gap between two rounds cannot start a match.
-- The request handlers (queue eligibility, custom-lobby actions) are checked live in Rotation/Integration/RotationLive.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local LeaveRules = require(Services.MatchService.LeaveRules)
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchFakes = require(script.Parent.Parent.Match.Support.MatchFakes)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local SocialFakes = require(script.Parent.Parent.Social.Fakes.SocialFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local ROTATION_POLICY = {
	AutoJoin = function(c: any): boolean
		return c.Kind == "Bot"
	end,
	SpawnOnReset = function(_c: any): boolean
		return false
	end,
	KeepMap = true,
	AllowQuit = true,
	QuitCombatLock = 5, -- (2026-10-11) RotationService's QUIT_COMBAT_LOCK
	Owner = "Rotation",
}

local SETTINGS = { ModeId = "TurfWar", MapId = "TestArena" }

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function(): boolean
		return h:Phase() == phase
	end
end

-- A fake MatchService for MatchPort with a roster policy.
local function policyService(policy: any): any
	local fake: any = SocialFakes.matchService()
	fake.Policy = policy
	fake.GetRosterPolicy = function(self: any): any
		return self.Policy
	end
	return fake
end

return function(t: TestKit.Context)
	t.describe("QUIT MATCH while the rotation runs", function()
		t.it("LeaveRules: quitting disabled refuses first; nil / true keep the rules", function()
			local ok, reason = LeaveRules.check("Playing", "M1", "M1", 1, true, false)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("QuitDisabled")
			ok, reason = LeaveRules.check("Results", "M1", "M1", 1, true, false)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("QuitDisabled") -- refused first, whatever the phase
			ok, reason = LeaveRules.check("Playing", "M1", "M1", 1, true, nil)
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			ok, reason = LeaveRules.check("Playing", "M1", "M1", 1, true, true)
			t.expect(ok).toBe(true)
			ok, reason = LeaveRules.check("Playing", "M1", "M1", 1, true)
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
		end)

		t.it("(2026-10-11) LeaveRules: in combat refuses last; every other rule first", function()
			local ok, reason = LeaveRules.check("Playing", "M1", "M1", 1, true, true, true)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InCombat")
			ok, reason = LeaveRules.check("Playing", "M1", "M1", 1, true, true, false)
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			ok, reason = LeaveRules.check("Playing", "M1", "M1", 1, true, true, nil)
			t.expect(ok).toBe(true)
			-- the other refusals win over the fight
			t.expect(select(2, LeaveRules.check("Playing", "M1", "M1", 1, true, false, true))).toBe("QuitDisabled")
			t.expect(select(2, LeaveRules.check("Results", "M1", "M1", 1, true, true, true))).toBe("MatchOver")
			t.expect(select(2, LeaveRules.check("Playing", "M1", "M2", 1, true, true, true))).toBe("WrongMatch")
			t.expect(select(2, LeaveRules.check("Playing", "M1", "M1", 1, false, true, true))).toBe("NotParticipant")
		end)

		t.it("MatchService: the rotation's policy refuses QUIT MATCH with AllowQuit = false (the player stays in the round); off: allowed again", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot"), combatant(3, "Bot") } })
			local closed = table.clone(ROTATION_POLICY) :: any
			closed.AllowQuit = false -- (Chat 44) the rotation's policy before the Lobby button
			closed.QuitCombatLock = nil
			h.Machine:SetRosterPolicy(closed)
			local policy = h.Machine:GetRosterPolicy()
			t.expect(policy.AllowQuit).toBe(false)
			t.expect(policy.Owner).toBe("Rotation")
			local matchId = h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			t.expect(h.Machine:IsInMatch(1)).toBe(false) -- a human joins only by deploying
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true) -- deployed
			t.expect(h.Machine:IsInMatch(1)).toBe(true)
			local ok, reason = h.Machine:LeaveMatch(1, matchId)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("QuitDisabled")
			t.expect(h.Machine:IsInMatch(1)).toBe(true) -- still in the round: no bench, no free respawn
			t.expect(h.Machine:IsBenched(1)).toBe(false)
			-- the rotation off (no policy): QUIT MATCH works as before
			h.Machine:SetRosterPolicy(nil)
			t.expect(h.Machine:GetRosterPolicy()).toEqual({})
			ok, reason = h.Machine:LeaveMatch(1, matchId)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(h.Machine:IsBenched(1)).toBe(true)
		end)

		t.it("(2026-10-11) the rotation's policy: QUIT MATCH (the Lobby button) out of combat, refused InCombat when hit lately", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot"), combatant(3, "Bot") } })
			local since: { [number]: number } = {} -- seconds since each combatant was hit (none: never)
			local env = h.Fake.Env :: any
			env.SecondsSinceDamage = function(id: number): number
				return since[id] or math.huge
			end
			h.Machine:SetRosterPolicy(ROTATION_POLICY)
			local policy = h.Machine:GetRosterPolicy()
			t.expect(policy.AllowQuit).toBe(true)
			t.expect(policy.QuitCombatLock).toBe(5)
			local matchId = h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true) -- deployed
			-- hit 2 s ago: mid-fight, refused; still in the round
			since[1] = 2
			local ok, reason = h.Machine:LeaveMatch(1, matchId)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("InCombat")
			t.expect(h.Machine:IsInMatch(1)).toBe(true)
			t.expect(h.Machine:IsBenched(1)).toBe(false)
			-- just under the lock still counts
			since[1] = 4.99
			t.expect(select(2, h.Machine:LeaveMatch(1, matchId))).toBe("InCombat")
			-- the lock is over: leaves for the lobby (benched until a deploy)
			since[1] = 5
			ok, reason = h.Machine:LeaveMatch(1, matchId)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(h.Machine:IsInMatch(1)).toBe(false)
			t.expect(h.Machine:IsBenched(1)).toBe(true)
			-- a deploy brings the player back; never hit since: leaves at once
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true)
			t.expect(h.Machine:IsBenched(1)).toBe(false)
			since[1] = nil
			t.expect((h.Machine:LeaveMatch(1, matchId))).toBe(true)
			-- a failing hook never keeps a player in: out of combat
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true)
			env.SecondsSinceDamage = function(_id: number): number
				error("boom")
			end
			t.expect((h.Machine:LeaveMatch(1, matchId))).toBe(true)
			-- no hook at all (an environment without it): out of combat
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true)
			env.SecondsSinceDamage = nil
			t.expect((h.Machine:LeaveMatch(1, matchId))).toBe(true)
		end)

		t.it("(2026-10-11) without a QuitCombatLock a hit does not matter (the classic flow)", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			local env = h.Fake.Env :: any
			env.SecondsSinceDamage = function(_id: number): number
				return 0
			end
			local matchId = h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			t.expect((h.Machine:LeaveMatch(1, matchId))).toBe(true)
		end)

		t.it("validates the new policy fields", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			t.expect(function()
				h.Machine:SetRosterPolicy({ AllowQuit = "no" } :: any)
			end).toThrow("AllowQuit must be a boolean")
			t.expect(function()
				h.Machine:SetRosterPolicy({ Owner = 7 } :: any)
			end).toThrow("Owner must be a non-empty string")
			t.expect(function()
				h.Machine:SetRosterPolicy({ Owner = "" } :: any)
			end).toThrow("Owner must be a non-empty string")
			h.Machine:SetRosterPolicy({ AllowQuit = true })
			t.expect(h.Machine:GetRosterPolicy()).toEqual({ AllowQuit = true })
			-- (2026-10-11) QuitCombatLock: a finite number >= 0
			for _, bad in { -1, "5", 0 / 0, math.huge } :: { any } do
				t.expect(function()
					h.Machine:SetRosterPolicy({ QuitCombatLock = bad } :: any)
				end).toThrow("QuitCombatLock must be a number >= 0")
			end
			h.Machine:SetRosterPolicy({ AllowQuit = true, QuitCombatLock = 5 })
			t.expect(h.Machine:GetRosterPolicy()).toEqual({ AllowQuit = true, QuitCombatLock = 5 })
		end)
	end)

	t.describe("matchmaking while the rotation runs", function()
		t.it("MatchPort:IsReserved reads the roster policy's Owner (feature-detected, never throws)", function()
			t.expect(MatchPort.fromService(policyService({ Owner = "Rotation" })):IsReserved()).toBe(true)
			t.expect(MatchPort.fromService(policyService({})):IsReserved()).toBe(false)
			t.expect(MatchPort.fromService(policyService({ KeepMap = true })):IsReserved()).toBe(false)
			t.expect(MatchPort.fromService(SocialFakes.matchService()):IsReserved()).toBe(false) -- no GetRosterPolicy
			local broken = policyService(nil)
			broken.GetRosterPolicy = function(): any
				error("boom")
			end
			t.expect(MatchPort.fromService(broken):IsReserved()).toBe(false)
		end)

		t.it("the in-server launcher starts nothing while reserved, even when MatchService looks idle", function()
			local service = policyService({ Owner = "Rotation" })
			service.Phase = "Lobby" -- the idle gap between two rotation rounds
			local launcher = Launcher.inServer(MatchPort.fromService(service))
			local can, reason = launcher:CanLaunch()
			t.expect(can).toBe(false)
			t.expect(reason).toBe("RotationRunning")
			local ok, result, why = launcher:Launch({ Kind = "Custom", MatchId = "room", Settings = SETTINGS :: any, UserIds = { 1 }, Players = {} })
			t.expect(ok).toBe(false)
			t.expect(result).toBeNil()
			t.expect(why).toBe("RotationRunning")
			ok, result, why = launcher:Launch({ Kind = "Queue", MatchId = "token", Settings = SETTINGS :: any, UserIds = { 1 }, Players = {} })
			t.expect(ok).toBe(false)
			t.expect(why).toBe("RotationRunning")
			t.expect(#service.Started).toBe(0)
			-- the rotation off: launches again
			service.Policy = {}
			t.expect((launcher:CanLaunch())).toBe(true)
			ok = launcher:Launch({ Kind = "Queue", MatchId = "token", Settings = SETTINGS :: any, UserIds = { 1 }, Players = {} })
			t.expect(ok).toBe(true)
			t.expect(#service.Started).toBe(1)
		end)

		t.it("a hand-made port without IsReserved keeps the old checks", function()
			local fake = SocialFakes.matchService()
			local port: any = {
				IsAvailable = function(): boolean
					return true
				end,
				IsIdle = function(): boolean
					return true
				end,
				StartMatch = function(_self: any, settings: any): (boolean, string)
					return true, fake:StartMatch(settings)
				end,
			}
			local launcher = Launcher.inServer(port)
			t.expect((launcher:CanLaunch())).toBe(true)
		end)
	end)
end
