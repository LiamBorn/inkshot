"""HUD polish (2026-10-07, user request): no killstreak meter, the user's icons in the ability slots (2-3 count down
after each spawn), no ammo count. Exact-text edits; AbilityBar.lua is a whole file.

Usage: python3 patch_icons.py   (reads <Name>.before.lua, writes <Name>.lua, next to this file)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
EDITS = {}

EDITS["GameplayScreen"] = [
("""	  (TeamColors)     the screen's attribute: false keeps the plates and badges in their authored colours
""", """	  (TeamColors)     the screen's attribute: false keeps the plates and badges in their authored colours
	  (AmmoCount)      the screen's attribute (2026-10-07): false shows no ammo count ("RELOADING" still shows)
"""),
("""the K, 1, 2, 3 and R caps stay one straight column.
]]""", """the K, 1, 2, 3 and R caps stay one straight column.
(2026-10-07, user request) The killstreak meter is gone from the screen (the ability slots, Screens/AbilityBar, show
the special's charge; a screen that still has one is still driven), and the live screen's AmmoCount is false: the
ink bar beside the reticle is the only ammo gauge.
]]"""),
("""		_teamColors: boolean,
""", """		_teamColors: boolean,
		_ammoCount: boolean, -- (2026-10-07) the screen's AmmoCount attribute
"""),
("""		_teamColors = gui:GetAttribute("TeamColors") ~= false,
""", """		_teamColors = gui:GetAttribute("TeamColors") ~= false,
		_ammoCount = gui:GetAttribute("AmmoCount") ~= false,
"""),
("""		local text = AmmoModel.text(entry.Ammo, entry.MagSize, reserve)
""", """		-- (2026-10-07, user request) AmmoCount false: no count (the ink bar beside the reticle shows what is left)
		local text = if self._ammoCount then AmmoModel.text(entry.Ammo, entry.MagSize, reserve) else nil
"""),
]

EDITS["MatchHud"] = [
("""				SpecialKey = KeyHints.text("Special", device),
				SpecialId = if entry ~= nil then entry.SpecialId else nil,
""", """				SpecialKey = KeyHints.text("Special", device),
				Alive = entry ~= nil and entry.Alive,
				SpecialId = if entry ~= nil then entry.SpecialId else nil,
"""),
]

EDITS["HudScreens.spec"] = [
# the ammo count is off on the live screen; the attribute turns it back on
("""			local perRound = GameplayScreen.inkPerRound("InkPistol")
			t.expect(view.Ammo).toBe(if perRound ~= nil then string.format("9 | %d", math.floor(62 / perRound + 1e-6)) else "9")
""", """			-- (2026-10-07, user request) the live screen shows no ammo count (AmmoCount = false): the ink bar does
			t.expect(gui:GetAttribute("AmmoCount")).toBe(false)
			t.expect(view.Ammo).toBeNil()
			local counted = copy("GameplayHUDScreen", host)
			if counted ~= nil then
				counted:SetAttribute("AmmoCount", true)
				local withCount = GameplayScreen.new({ Gui = counted, Store = store })
				withCount:Step(frame(1))
				local perRound = GameplayScreen.inkPerRound("InkPistol")
				t.expect(withCount:Inspect().Ammo).toBe(if perRound ~= nil then string.format("9 | %d", math.floor(62 / perRound + 1e-6)) else "9")
				withCount:Destroy()
			end
"""),
# the killstreak meter is gone
("""		-- (Group 356) the killstreak bar is the special's charge; centre-anchored fills keep their bottom / left edge
		t.it("fills the killstreak bar with the special's charge and says Ready (F) when it is full", function()""",
"""		-- (Group 356) centre-anchored fills keep their bottom / left edge; (2026-10-07, user request) the killstreak meter
		-- is gone: the ability slots show the special's charge
		t.it("has no killstreak meter; the ink and health fills keep their edges", function()"""),
("""			t.expect(view.Killstreak).toBeCloseTo(0.5, 1e-6)
			t.expect(view.KillstreakText).toBeNil()
			local root = gui:FindFirstChild("Screen") :: any
""", """			t.expect(view.KillstreakText).toBeNil()
			local root = gui:FindFirstChild("Screen") :: any
			t.expect(root:FindFirstChild("Killstreak")).toBeNil()
"""),
("""			t.expect(bottom(root.Killstreak.Bar.Fill)).toBeCloseTo(1, 1e-6)
			t.expect(root.Crosshair.InkTank.Fill.Size.Y.Scale).toBeCloseTo(0.62, 1e-6)
""", """			t.expect(root.Crosshair.InkTank.Fill.Size.Y.Scale).toBeCloseTo(0.62, 1e-6)
"""),
("""			local after = screen:Inspect()
			t.expect(after.Killstreak).toBeCloseTo(1, 1e-6)
			t.expect(after.KillstreakText).toBe("Ready (F)")
			t.expect(bottom(root.Killstreak.Bar.Fill)).toBeCloseTo(1, 1e-6)
""", """			t.expect(screen:Inspect().KillstreakText).toBeNil()
"""),
("""			t.expect(screen:Inspect().KillstreakText).toBe("Ready!")
""", """			t.expect(screen:Inspect().KillstreakText).toBeNil()
"""),
]

ABILITY_TEST_OLD_START = """	t.describe("AbilityBar", function()
"""
ABILITY_TEST_OLD_END = """	t.describe("StageMapScreen", function()
"""
ABILITY_TEST_NEW = """	t.describe("AbilityBar", function()
		-- (2026-10-07, Gameplay Polishing 538:2173; the user's choices: slot 1 = the special, keys unchanged, locked
		-- SpecialConfig.Lock.Seconds at spawn and after each use; later the same day: the user's icons on all three
		-- slots, and 2-3 count down after each spawn too)
		t.it("(Gameplay Polishing) all slots count down after a spawn; slot 1 = the special: then its charge, then ready", function()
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
				Alive = true,
				SpecialId = "TidalSlam",
				SpecialReady = false,
				SpecialCharge = 0.25,
				SpecialLockedUntil = 103.2,
			}
			bar:Step(frame)
			local slots = bar:Inspect().Slots
			t.expect(#slots).toBe(3)
			for index = 1, 3 do
				-- the spawn's lock: every slot counts down, its icon greyed, no padlock
				t.expect(slots[index].State).toBe("Locked")
				t.expect(slots[index].Seconds).toBe(4)
				t.expect(slots[index].Fill).toBe(math.floor(3.2 / SpecialConfig.Lock.Seconds * 100 + 0.5) / 100)
				t.expect(slots[index].Icon ~= nil and slots[index].Icon ~= "").toBe(true)
				t.expect(slots[index].IconWhite).toBe(false)
				t.expect(slots[index].Lock).toBe(false)
			end
			-- the user's icons: the rain cloud on slot 1, the splash on 2 and 3
			t.expect(slots[2].Icon).toBe(slots[3].Icon)
			t.expect(slots[1].Icon ~= slots[2].Icon).toBe(true)
			t.expect(slots[1].Key).toBe("F")
			t.expect(slots[1].KeyShown).toBe(true)
			t.expect(slots[2].KeyShown).toBe(false)
			t.expect(slots[3].KeyShown).toBe(false)
			-- the lock is over: slot 1 shades the gauge's uncharged part, 2-3 look ready
			frame.ServerNow = 104
			bar:Step(frame)
			slots = bar:Inspect().Slots
			t.expect(slots[1].State).toBe("Charging")
			t.expect(slots[1].Seconds).toBeNil()
			t.expect(slots[1].Fill).toBe(0.75)
			t.expect(slots[1].IconWhite).toBe(false)
			for index = 2, 3 do
				t.expect(slots[index].State).toBe("Ready")
				t.expect(slots[index].Fill).toBe(0)
				t.expect(slots[index].Seconds).toBeNil()
				t.expect(slots[index].IconWhite).toBe(true)
			end
			-- full: ready, no shade
			frame.SpecialReady = true
			frame.SpecialCharge = 1
			bar:Step(frame)
			slots = bar:Inspect().Slots
			t.expect(slots[1].State).toBe("Ready")
			t.expect(slots[1].Fill).toBe(0)
			t.expect(slots[1].IconWhite).toBe(true)
			-- the special used: slot 1 locks again, 2-3 stay ready
			frame.SpecialReady = false
			frame.SpecialCharge = 0
			frame.SpecialLockedUntil = 108
			frame.ServerNow = 104.5
			bar:Step(frame)
			slots = bar:Inspect().Slots
			t.expect(slots[1].State).toBe("Locked")
			t.expect(slots[1].Seconds).toBe(4)
			t.expect(slots[2].State).toBe("Ready")
			-- splatted (hidden with the HUD), then the next spawn's lock: all three count down again
			frame.Alive = false
			frame.Visible = false
			frame.ServerNow = 110
			bar:Step(frame)
			t.expect(bar:Inspect().Visible).toBe(false)
			frame.Alive = true
			frame.Visible = true
			frame.ServerNow = 111 -- the old lock may still be the record's for a frame: 2-3 wait for the new one
			bar:Step(frame)
			t.expect(bar:Inspect().Slots[2].State).toBe("Ready")
			frame.SpecialLockedUntil = 116
			frame.ServerNow = 112
			bar:Step(frame)
			slots = bar:Inspect().Slots
			for index = 1, 3 do
				t.expect(slots[index].State).toBe("Locked")
				t.expect(slots[index].Seconds).toBe(4)
			end
			-- touch: no key cap
			frame.SpecialKey = ""
			bar:Step(frame)
			t.expect(bar:Inspect().Slots[1].KeyShown).toBe(false)
			host:Destroy()
		end)
	end)

"""

EDITS["HudPolish.spec"] = [
("""			local pcMap, pcStreak, pcPrompt = root.Minimap.Position, root.Killstreak.Position, root.SpecialPrompt.Position
""", """			local pcMap, pcPrompt = root.Minimap.Position, root.SpecialPrompt.Position
			-- (2026-10-07, user request) the killstreak meter is gone (the ability slots show the special's charge)
			t.expect(root:FindFirstChild("Killstreak")).toBeNil()
"""),
("""			-- touch: the card is top left (the MAP button), the special's bar back down, the prompt above the slots
""", """			-- touch: the card is top left (the MAP button), the prompt above the slots
"""),
("""			t.expect(root.Killstreak.Position.Y.Scale > pcStreak.Y.Scale).toBe(true)
""", ""),
("""			t.expect(root.Killstreak.Position).toBe(pcStreak)
""", ""),
("""				"Crosshair.Reticle", "Crosshair.InkTank", "Loadout", "HealthBar", "KillFeed", "ModeLabel", "Killstreak",
""", """				"Crosshair.Reticle", "Crosshair.InkTank", "Loadout", "HealthBar", "KillFeed", "ModeLabel",
"""),
]


def apply(name, text):
    for old, new in EDITS.get(name, []):
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: anchor found {count} times: {old[:90]!r}")
        text = text.replace(old, new)
    if name == "HudScreens.spec":
        start = text.find(ABILITY_TEST_OLD_START)
        end = text.find(ABILITY_TEST_OLD_END)
        if start < 0 or end < 0 or end < start or text.count(ABILITY_TEST_OLD_START) != 1:
            sys.exit("HudScreens.spec: AbilityBar block not found")
        text = text[:start] + ABILITY_TEST_NEW + text[end:]
    return text


def checksum(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


if __name__ == "__main__":
    for name in ("GameplayScreen", "MatchHud", "HudScreens.spec", "HudPolish.spec"):
        text = open(os.path.join(HERE, name + ".before.lua")).read()
        out = apply(name, text)
        open(os.path.join(HERE, name + ".lua"), "w").write(out)
        print(f"{name}: {checksum(text.encode())} -> {checksum(out.encode())} ({len(out.encode())} bytes)")
    for name in ("AbilityBar",):
        before = open(os.path.join(HERE, name + ".before.lua"), "rb").read()
        after = open(os.path.join(HERE, name + ".lua"), "rb").read()
        print(f"{name}: {checksum(before)} -> {checksum(after)} ({len(after)} bytes)")
