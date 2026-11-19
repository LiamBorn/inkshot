"""Round 4b (2026-11-19, same request): in Edit there is no LocalPlayer, so SettingsTabs never found the CrosshairPreview
module (it looks in the player's PlayerScripts) and Edit specs / previews drew no crosshair: the round-4 spec's clip check
would fail there. The screen now takes the module from App.CrosshairPreview when given (specs and Edit previews hand it
over; the game itself still finds it in PlayerScripts), and the spec's crosshair case builds with it, so the clip, the
frame and the scale are checked for real."""
import json
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 2**32
    return h
TABS = [
 ("""	self._crosshairModule = Util.tryRequire(Util.findModule(ps, "CrosshairPreview"))""",
  """	-- the live crosshair preview's module (2026-11-19: specs and Edit previews, which have no LocalPlayer, hand it over as
	-- App.CrosshairPreview)
	self._crosshairModule = (app :: any).CrosshairPreview or Util.tryRequire(Util.findModule(ps, "CrosshairPreview"))"""),
]
SPEC = [
 ("""local function build(device: string?, canQuit: boolean?): World""",
  """local function build(device: string?, canQuit: boolean?, crosshair: boolean?): World"""),
 ("""		KeyBindsController = keys,
		Quits = quits,
	}""",
  """		KeyBindsController = keys,
		Quits = quits,
		-- (2026-11-19) the real crosshair preview module on request (in Edit the screen can't find it: no LocalPlayer)
		CrosshairPreview = if crosshair == true then require(Controllers.UIController.MatchHud.Screens.CrosshairPreview) else nil,
	}"""),
 ("""		t.it("fits the crosshair preview inside its box at every LINE LENGTH, and clips it", function()
			local world = build()""",
  """		t.it("fits the crosshair preview inside its box at every LINE LENGTH, and clips it", function()
			local world = build(nil, nil, true)"""),
 ("""			if screen._crosshair ~= nil then
				t.expect(screen._crosshair._frame).toBe(clip)
				t.expect(screen._crosshair._scale).toBe(SettingsTabs.PreviewScale)
			end""",
  """			t.expect(screen._crosshair).never.toBeNil()
			t.expect(screen._crosshair._frame).toBe(clip)
			t.expect(screen._crosshair._scale).toBe(SettingsTabs.PreviewScale)"""),
]
def run(src_path, out_path, edits):
    s = open(src_path, encoding="utf-8").read()
    for old, new in edits:
        assert s.count(old) == 1, (src_path, s.count(old), old[:60])
        s = s.replace(old, new)
    b = s.encode("utf-8"); open(out_path, "wb").write(b)
    print(out_path, len(b), cs(b))
    return b
run("lead/after/SettingsTabs_r4.lua", "lead/after/SettingsTabs_r4b.lua", TABS)
run("lead/after/SettingsTabs.spec_r4.lua", "lead/after/SettingsTabs.spec_r4b.lua", SPEC)
json.dump({"SettingsTabs": [{"old_string": o, "new_string": n} for o, n in TABS],
           "SettingsTabs.spec": [{"old_string": o, "new_string": n} for o, n in SPEC]},
          open("lead/edits_r4b.json", "w"), ensure_ascii=False, indent=1)
