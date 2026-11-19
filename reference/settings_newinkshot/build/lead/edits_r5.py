"""Round 5 (2026-11-19, the user: "Fix the OVERRIDE SPECIAL default crosshair issue").

The issue: OVERRIDE SPECIAL ("When enabled, the special crosshairs will be overridden with the default one") was built to
give EVERY gun the default class (Rifle) while on. Since 10-28 every gun draws the same NewCrossHair; only two classes draw
something of their own: the sniper (kind Brackets: its lines close with the charge and ticks fill the ring) and the rocket
(kind Blast: its ring at 45 % until loaded, then re-arming ticks and a pop). The pistol, SMG and shotgun draw the default
crosshair at their own rest spread and bloom (x0.85 / x1.1 / x1.3: how accurate the gun is), so the override also shrank
the shotgun's crosshair to a rifle's, showing it as more accurate than it is.

Fix (CrosshairRig only; the default, OVERRIDE SPECIAL off, is unchanged): Sim.step swaps a gun's class for the default only
when that class is special (CrosshairRig.isSpecial: its kind is Brackets or Blast). A forced class (the Settings preview)
still wins; styleFor is unchanged. Spec: SettingsTabsReaders "OVERRIDE SPECIAL" case 1 now checks the sniper and the
rocket take the default while the shotgun and the pistol keep theirs, plus isSpecial for every class.
"""
import json
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 2**32
    return h

RIG = [
 ("""	OverrideSpecial on: every gun draws the default class (CrosshairConfig.Default) instead of its special one (the
	sniper's brackets and charge ticks, the rocket's re-arming ring, the shotgun's ring); the Settings preview's forced
	class still wins. Followed like the look (BindSettings), off with UseSettings; on the Sim as SimState.OverrideSpecial.""",
  """	OverrideSpecial on: every gun draws the default class (CrosshairConfig.Default) instead of its special one (the
	sniper's brackets and charge ticks, the rocket's re-arming ring, the shotgun's ring); the Settings preview's forced
	class still wins. Followed like the look (BindSettings), off with UseSettings; on the Sim as SimState.OverrideSpecial.
	(2026-11-19, the user: "Fix the OVERRIDE SPECIAL default crosshair issue"; build/lead/CHANGES.md round 5) Only a gun
	whose class draws something of its own takes the default (isSpecial: kind Brackets, the sniper's charge; kind Blast,
	the rocket's re-arming ring). The pistol, SMG and shotgun keep their class: NewCrossHair at their own spread and bloom,
	which shows how accurate they are (the override had drawn the shotgun's crosshair as small as a rifle's)."""),
 ("""	OverrideSpecial: boolean, -- (2026-11-18, NewInkShot Settings) the default class for every gun (ApplySettings)""",
  """	OverrideSpecial: boolean, -- (2026-11-18, NewInkShot Settings) the default class for a special crosshair (ApplySettings)"""),
 ("""-- Advances the state to `now` (dt seconds since the last step).
function Sim.step(s: SimState, now: number, dt: number, input: StepInput)""",
  """-- (2026-11-19) OVERRIDE SPECIAL: the crosshair kinds that draw something of their own on NewCrossHair (Brackets: the
-- sniper's lines close with the charge and ticks fill the ring; Blast: the rocket's ring at 45 % until loaded, then its
-- re-arming ticks). Every other class draws the default crosshair at its own spread already.
local SPECIAL_KINDS: { [string]: boolean } = { Brackets = true, Blast = true }
local function isSpecial(style: string?): boolean
	local st = if style ~= nil then STYLES[style] else nil
	return type(st) == "table" and SPECIAL_KINDS[st.Kind] == true
end

-- Advances the state to `now` (dt seconds since the last step).
function Sim.step(s: SimState, now: number, dt: number, input: StepInput)"""),
 ("""	-- (2026-11-18, NewInkShot Settings: OVERRIDE SPECIAL) the default class for every gun (a forced class still wins)
	local style = if forced ~= nil and STYLES[forced] ~= nil then forced
		elseif s.OverrideSpecial == true then CrosshairConfig.Default
		else styleFor(weaponId)""",
  """	-- (2026-11-18, NewInkShot Settings: OVERRIDE SPECIAL) the default class (a forced class still wins); (2026-11-19) only
	-- for a special crosshair (isSpecial): the other guns keep their own spread
	local own = styleFor(weaponId)
	local style = if forced ~= nil and STYLES[forced] ~= nil then forced
		elseif s.OverrideSpecial == true and isSpecial(own) then CrosshairConfig.Default
		else own"""),
 ("""CrosshairRig.styleFor = styleFor""",
  """CrosshairRig.styleFor = styleFor
CrosshairRig.isSpecial = isSpecial -- (2026-11-19) OVERRIDE SPECIAL's classes (the sniper's, the rocket's)"""),
]

SPEC = [
 ("""		t.it("the Sim draws the default class for every gun while on (a forced class still wins); off = each gun's own", function()""",
  """		-- (2026-11-19, the user: "Fix the OVERRIDE SPECIAL default crosshair issue") only the special crosshairs take the default
		t.it("the Sim draws the default class for a special crosshair while on, the other guns keep theirs (a forced class still wins); off = each gun's own", function()"""),
 ("""			Sim.step(s, 1.2, 1 / 60, { WeaponId = "InkShotgun" })
			t.expect(s.Style).toBe(CrosshairConfig.Default)
			Sim.step(s, 1.3, 1 / 60, { WeaponId = "InkShotgun", Style = "Sniper" }) -- the Settings preview forces a class""",
  """			Sim.step(s, 1.2, 1 / 60, { WeaponId = "InkRPG" })
			t.expect(s.Style).toBe(CrosshairConfig.Default)
			-- the shotgun and the pistol draw the default crosshair at their own spread already: they keep their class
			Sim.step(s, 1.25, 1 / 60, { WeaponId = "InkShotgun" })
			t.expect(s.Style).toBe("Shotgun")
			Sim.step(s, 1.27, 1 / 60, { WeaponId = "InkPistol" })
			t.expect(s.Style).toBe("Pistol")
			Sim.step(s, 1.3, 1 / 60, { WeaponId = "InkShotgun", Style = "Sniper" }) -- the Settings preview forces a class"""),
 ("""			t.expect(CrosshairRig.styleFor("InkSniper")).toBe("Sniper") -- the pure class picker is unchanged""",
  """			t.expect(CrosshairRig.styleFor("InkSniper")).toBe("Sniper") -- the pure class picker is unchanged
			for name, special in { Sniper = true, Explosive = true, Rifle = false, SMG = false, Shotgun = false, Pistol = false } do
				t.expect(CrosshairRig.isSpecial(name)).toBe(special)
			end"""),
]

def run(src_path, out_path, edits):
    s = open(src_path, encoding="utf-8").read()
    for old, new in edits:
        assert s.count(old) == 1, (src_path, s.count(old), old[:70])
        s = s.replace(old, new)
    b = s.encode("utf-8"); open(out_path, "wb").write(b)
    print(out_path, len(b), cs(b))
run("lead/before/CrosshairRig_r5.lua", "lead/after/CrosshairRig_r5.lua", RIG)
run("lead/before/SettingsTabsReaders.spec_r5.lua", "lead/after/SettingsTabsReaders.spec_r5.lua", SPEC)
json.dump({"CrosshairRig": [{"old_string": o, "new_string": n} for o, n in RIG],
           "SettingsTabsReaders.spec": [{"old_string": o, "new_string": n} for o, n in SPEC]},
          open("lead/edits_r5.json", "w"), ensure_ascii=False, indent=1)
