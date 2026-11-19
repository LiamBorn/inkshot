"""Gameplay Polishing (538:2173) live: spec edits (Hud/HudScreens, Data/Rewards, Match/MatchMachine,
Specials/Integration/SpecialLive). KillRewards.spec.lua is a new file.

Usage: python3 patch_specs.py <dir with <Name>.before.lua> <out dir>
"""
import os
import sys

EDITS = {}

NEW_COMBAT_TEXT = '''	t.describe("CombatTextScreen", function()
		-- (2026-10-07) the live template is Figma "Gameplay Polishing" 538:2173 (DamageNumbers + PointsFeed)
		t.it("(Gameplay Polishing) one number per enemy that adds up: white body hits, gold head hits, red on the splat", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			local screen = CombatTextScreen.new(gui)
			local camera = Workspace.CurrentCamera
			screen:OnHit(7, 30, "Body", Vector3.new(0, 5, 0), false, false, 1)
			screen:OnHit(7, 24, "Body", Vector3.new(0, 5, 0), false, false, 1.1)
			t.expect(screen:Inspect().Numbers).toEqual({ "54:White" })
			screen:OnHit(7, 60, "Head", Vector3.new(0, 6, 0), false, false, 1.2)
			t.expect(screen:Inspect().Numbers).toEqual({ "114:Gold" })
			screen:OnHit(9, 40, "Body", nil, false, false, 1.25) -- another enemy: its own number
			screen:OnHit(9, 10, nil, nil, true, false, 1.26) -- blocked (spawn protection): nothing
			screen:OnHit(7, 89, "Body", Vector3.new(0, 5, 0), false, true, 1.3) -- the hit that splats
			local view = screen:Inspect()
			t.expect(view.Hits).toBe(5)
			t.expect(view.Numbers).toEqual({ "203:Red", "40:White" })
			screen:Step({ Dt = 1 / 60, Now = 1.4, Camera = camera })
			-- the red number holds (KillHold); the white one fades NumberHold s after its last hit
			screen:Step({ Dt = 1 / 60, Now = 2.0, Camera = camera })
			t.expect(screen:Inspect().ActiveNumbers).toBe(2)
			screen:Step({ Dt = 1 / 60, Now = 2.6, Camera = camera })
			t.expect(screen:Inspect().ActiveNumbers).toBe(0)
			-- a new hit on the splatted enemy's id later starts a new number
			screen:OnHit(7, 12, "Body", nil, false, false, 3)
			t.expect(screen:Inspect().Numbers).toEqual({ "12:White" })
			host:Destroy()
		end)

		t.it("(Gameplay Polishing) the points feed: the splat's coins, its bonus lines and the count-up to the total", function()
			local host = Instance.new("Folder")
			local gui = copy("CombatTextScreen", host)
			if gui == nil then
				t.fail("no CombatTextScreen template")
				return
			end
			local screen = CombatTextScreen.new(gui)
			local camera = Workspace.CurrentCamera
			local rates = KillRewards.rates(nil)
			local streak = ProgressionConfig.KillBonuses.DominatingStreak
			local reward = KillRewards.forSplat(true, streak, nil) -- a head-hit finish that makes the streak Dominating
			screen:OnKill(4, "P4", reward, 1)
			screen:OnKill(4, "P4", reward, 1.1) -- the same splat reported twice: once
			local view = screen:Inspect()
			t.expect(view.Kills).toBe(1)
			t.expect(view.FeedShown).toBe(true)
			t.expect(view.FeedLabel).toBe("Eliminated P4")
			t.expect(view.FeedPoints).toBe("+" .. rates.PerSplat .. "p")
			t.expect(view.FeedBonus).toEqual({ "+" .. rates.PerHeadshot .. "p Headshot", "+" .. rates.PerDominating .. "p Dominating!" })
			screen:Step({ Dt = 1 / 60, Now = 2.5, Camera = camera })
			t.expect(screen:Inspect().FeedPoints).toBe("+" .. reward.Total .. "p")
			screen:Step({ Dt = 1 / 60, Now = 5, Camera = camera })
			t.expect(screen:Inspect().FeedShown).toBe(false)
			-- a plain splat: just its line
			screen:OnKill(5, "P5", KillRewards.forSplat(false, 1, nil), 6)
			t.expect(screen:Inspect().FeedBonus).toEqual({})
			t.expect(screen:Inspect().FeedLabel).toBe("Eliminated P5")
			host:Destroy()
		end)
	end)

	t.describe("AbilityBar", function()
		-- (2026-10-07, Gameplay Polishing 538:2173; user's choices: slot 1 = the special, 2-3 locked, keys unchanged,
		-- locked SpecialConfig.Lock.Seconds at spawn and after each use)
		t.it("(Gameplay Polishing) slot 1 = the special: the lock counts down, then the charge, then ready; 2-3 locked", function()
			local host = Instance.new("Folder")
			local gui = copy("GameplayHUDScreen", host)
			if gui == nil then
				t.fail("no GameplayHUDScreen template")
				return
			end
			local bar = AbilityBar.new(gui)
			t.expect(bar).never.toBeNil()
			if bar == nil then
				host:Destroy()
				return
			end
			local frame: any = {
				Now = 0,
				ServerNow = 100,
				Device = "KeyboardMouse",
				Visible = true,
				SpecialKey = "F",
				SpecialId = "TidalSlam",
				SpecialReady = false,
				SpecialCharge = 0.25,
				SpecialLockedUntil = 103.2,
			}
			bar:Step(frame)
			local slots = bar:Inspect().Slots
			t.expect(#slots).toBe(3)
			t.expect(slots[1].State).toBe("Locked")
			t.expect(slots[1].Seconds).toBe(4)
			t.expect(slots[1].Fill).toBe(math.floor(3.2 / SpecialConfig.Lock.Seconds * 100 + 0.5) / 100)
			t.expect(slots[1].Key).toBe("F")
			t.expect(slots[1].KeyShown).toBe(true)
			t.expect(slots[1].Icon).toBe("TidalSlam")
			for index = 2, 3 do
				t.expect(slots[index].State).toBe("Soon")
				t.expect(slots[index].Lock).toBe(true)
				t.expect(slots[index].KeyShown).toBe(false)
			end
			-- the lock is over: the gauge's uncharged part stays shaded
			frame.ServerNow = 104
			bar:Step(frame)
			slots = bar:Inspect().Slots
			t.expect(slots[1].State).toBe("Charging")
			t.expect(slots[1].Seconds).toBeNil()
			t.expect(slots[1].Fill).toBe(0.75)
			-- full: ready, no shade
			frame.SpecialReady = true
			frame.SpecialCharge = 1
			bar:Step(frame)
			slots = bar:Inspect().Slots
			t.expect(slots[1].State).toBe("Ready")
			t.expect(slots[1].Fill).toBe(0)
			-- touch: no key cap; hidden with the HUD / the stage map
			frame.SpecialKey = ""
			bar:Step(frame)
			t.expect(bar:Inspect().Slots[1].KeyShown).toBe(false)
			frame.Visible = false
			bar:Step(frame)
			t.expect(bar:Inspect().Visible).toBe(false)
			host:Destroy()
		end)
	end)

'''

EDITS["HudScreens.spec"] = [
("""local CombatTextScreen = require(MatchHudFolder.Screens.CombatTextScreen)
""", """local AbilityBar = require(MatchHudFolder.Screens.AbilityBar)
local CombatTextScreen = require(MatchHudFolder.Screens.CombatTextScreen)
"""),
("""local Keys = require(ReplicatedStorage.Shared.Types.Keys)
""", """local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
"""),
]

EDITS["Rewards.spec"] = [
("""			local draw = Rewards.compute(result(), { Kind = "Draw", Reason = "Exact tie" })
			t.expect(draw.Currency).toBe(156) -- 100 + 40.62 + 15
		end)
""", """			local draw = Rewards.compute(result(), { Kind = "Draw", Reason = "Exact tie" })
			t.expect(draw.Currency).toBe(156) -- 100 + 40.62 + 15
		end)

		t.it("(2026-10-07, Gameplay Polishing) adds the kill bonuses: head-hit splats and Dominating streaks", function()
			local rates = ProgressionConfig.Currency
			local plain = Rewards.compute(result(), TEAM_ALPHA_WINS)
			local bonus = Rewards.compute(result({ Headshots = 2, Dominations = 1 }), TEAM_ALPHA_WINS)
			t.expect(bonus.Currency - plain.Currency).toBe(2 * rates.PerHeadshot + rates.PerDominating)
			t.expect(bonus.Xp).toBe(plain.Xp) -- coins only
			t.expect(bonus.Stats.Headshots).toBe(2)
			t.expect(bonus.Stats.Dominations).toBe(1)
			local junk = Rewards.sanitizeStats({ Headshots = -3, Dominations = 10 ^ 9 })
			t.expect(junk.Headshots).toBe(0)
			t.expect(junk.Dominations).toBe(ProgressionConfig.MatchStatCaps.Dominations)
			-- rows from older producers (no fields): nothing added
			t.expect(Rewards.sanitizeStats(result()).Headshots).toBe(0)
		end)
"""),
]

EDITS["MatchMachine.spec"] = [
("""		t.it("runs to time: FinalPhase at Duration - FinalPhaseDuration, Ended at Duration, most splats wins", function()""",
"""		t.it("(2026-10-07, Gameplay Polishing) counts head-hit splats and Dominating streaks into the results rows", function()
			local c1, c2, c3, c4 = combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot")
			local h = MatchFakes.harness({ Combatants = { c1, c2, c3, c4 } })
			h:Run(0.1)
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			h:Run(1.05)
			h:Run(4.25)
			t.expect(h:Phase()).toBe("Playing")
			local function splat(victimId: number, killerId: number, headshot: boolean?)
				h.Fake.Signals.Eliminated:Fire({
					VictimId = victimId,
					KillerId = killerId,
					AssistIds = {},
					SourceKind = "Weapon",
					Position = Vector3.zero,
					ServerTime = h.Fake.Time,
					Headshot = headshot,
				})
				h:Run(0.1)
			end
			splat(1, 2) -- 2 starts a streak
			splat(2, 1, true) -- a head-hit finish ends 2's streak
			splat(4, 1)
			splat(2, 1) -- 1's third splat in a row: Dominating (and the score limit)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 3)).toBe(true)
			local byId: { [number]: any } = {}
			for _, entry in h.Ended[1].Combatants do
				byId[entry.CombatantId] = entry
			end
			t.expect(byId[1].Headshots).toBe(1)
			t.expect(byId[1].Dominations).toBe(1)
			t.expect(byId[2].Headshots).toBe(0)
			t.expect(byId[2].Dominations).toBe(0)
			t.expect(byId[3].Headshots).toBe(0)
		end)

		t.it("runs to time: FinalPhase at Duration - FinalPhaseDuration, Ended at Duration, most splats wins", function()"""),
]

EDITS["SpecialLive.spec"] = [
("""		t.it("is refused until the gauge is full", function()""",
"""		t.it("(2026-10-07, Gameplay Polishing) is locked after a spawn / a use while a match is live", function()
			local id = slammer.Id
			S.SpecialService:SetCharge(id, 1)
			S.SpecialService:_SetLockEnforced(true)
			local ok, problem = pcall(function()
				S.SpecialService:_SetLockedUntil(id, Workspace:GetServerTimeNow() + 5)
				t.expect(slammer.Record:GetAttribute(ATTRIBUTES.SpecialLockedUntil)).toBe(S.SpecialService:GetLockedUntil(id))
				local used, reason = S.SpecialService:SubmitUse(id, use(slammer, "TidalSlam"))
				t.expect(used).toBe(false)
				t.expect(reason).toBe("Locked")
				t.expect(S.SpecialService:GetActive(id)).toBeNil()
				-- unlocked: the use goes through; cutting it short locks it again for SpecialConfig.Lock.Seconds
				S.SpecialService:_SetLockedUntil(id, nil)
				local again = S.SpecialService:SubmitUse(id, use(slammer, "TidalSlam"))
				t.expect(again).toBe(true)
				local before = Workspace:GetServerTimeNow()
				S.SpecialService:Cancel(id, "Spec")
				local lockedUntil = S.SpecialService:GetLockedUntil(id)
				t.expect(lockedUntil).never.toBeNil()
				t.expect(math.abs((lockedUntil or 0) - (before + SpecialConfig.Lock.Seconds)) < 0.5).toBe(true)
			end)
			S.SpecialService:_SetLockEnforced(nil)
			S.SpecialService:_SetLockedUntil(id, nil)
			if not ok then
				t.fail(tostring(problem))
			end
		end)

		t.it("is refused until the gauge is full", function()"""),
]


def apply(name, text):
    for old, new in EDITS.get(name, []):
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: anchor found {count} times: {old[:80]!r}")
        text = text.replace(old, new)
    return text


def hud_screens(text):
    text = apply("HudScreens.spec", text)
    start = '\tt.describe("CombatTextScreen", function()\n'
    end = '\tt.describe("StageMapScreen", function()\n'
    if text.count(start) != 1 or text.count(end) != 1:
        sys.exit("HudScreens.spec: CombatTextScreen block anchors not unique")
    a, b = text.index(start), text.index(end)
    return text[:a] + NEW_COMBAT_TEXT + text[b:]


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    jobs = {
        "HudScreens.spec": hud_screens,
        "Rewards.spec": lambda t: apply("Rewards.spec", t),
        "MatchMachine.spec": lambda t: apply("MatchMachine.spec", t),
        "SpecialLive.spec": lambda t: apply("SpecialLive.spec", t),
    }
    for name, job in jobs.items():
        text = open(os.path.join(src, name + ".before.lua")).read()
        open(os.path.join(out, name + ".lua"), "w").write(job(text))
        print("wrote", name)
