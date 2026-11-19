"""Round 4 (2026-11-19, the user: "Fix the crosshair preview corner marks").

What the marks are: the CROSSHAIR preview draws the REAL match crosshair (MatchHud.Screens.CrosshairPreview -> CrosshairRig ->
NewCrossHair): a ring, a dot and four spread lines whose centres sit at (+-177, +-56) of the rig's 200-px box
(CrosshairConfig.New.Spread). SettingsTabs drew it at match size (DesignHeight = the box's height: the rig's 200 px = 200 of the
template's design px), so the four lines reached about +-189 design px around a box only +-161 wide (322 x 167): they stood
past the box's left and right sides (playtest capture live_06). They are the lines LINE LENGTH / the colour change, so they
stay; the whole crosshair now draws smaller instead.

Fix (SettingsTabs only; CrosshairPreview / CrosshairRig / CrosshairConfig, shared with the match HUD, are untouched):
  * PreviewScale = 0.68 (CrosshairPreview's own Scale option): every line picture fits inside the box even at the longest
    LINE LENGTH (30 = x3.75): (177 + 15.5 x 3.75) x 0.68 = 159.9 <= 161; at the default (8) the lines end ~30 design px
    inside the box's sides.
  * The crosshair draws in its own clipping frame (CrosshairClip, the box's full size, ClipsDescendants) so nothing can stand
    outside the box (the rig's land, lines x1.6 for a moment) while the box's own stroke and corners stay as they are.
  * Spec: SettingsTabs.spec "fits the crosshair preview inside its box at every LINE LENGTH, and clips it".
"""
import json
def cs(b):
    h = 0
    for x in b: h = (h * 31 + x) % 2**32
    return h

TABS = [
 ("""SettingsTabs.HeaderPreviewDy = 206.7 -- CROSSHAIR: the info header sits under the preview box (your board)""",
  """SettingsTabs.HeaderPreviewDy = 206.7 -- CROSSHAIR: the info header sits under the preview box (your board)
-- (lead, 2026-11-19, the user: "Fix the crosshair preview corner marks") the preview draws the real match crosshair (a ring, a
-- dot and four spread lines at +-177, +-56 of the rig's 200-px box): at match size the four lines stood past the preview box's
-- sides. At 68 % every line fits inside the box even at the longest LINE LENGTH (30); it also draws in its own clipping frame.
SettingsTabs.PreviewScale = 0.68"""),
 ("""		local pb = Util.boxOf(self._previewBox)
		local ok, made = pcall(self._crosshairModule.new, self._previewBox, { Style = "Rifle", Settings = src, DesignHeight = pb.h })""",
  """		local pb = Util.boxOf(self._previewBox)
		-- (2026-11-19) its own clipping frame over the whole box: nothing stands outside the box, and the box's stroke and
		-- corners stay as they are
		local clip = Instance.new("Frame")
		clip.Name = "CrosshairClip"
		clip.Archivable = false
		clip.BackgroundTransparency = 1
		clip.BorderSizePixel = 0
		clip.AnchorPoint = Vector2.new(0.5, 0.5)
		clip.Position = UDim2.fromScale(0.5, 0.5)
		clip.Size = UDim2.fromScale(1, 1)
		clip.ClipsDescendants = true
		clip.ZIndex = self._previewBox.ZIndex
		clip:SetAttribute(RUNTIME, true)
		clip.Parent = self._previewBox
		self._previewClip = clip
		local ok, made = pcall(self._crosshairModule.new, clip, { Style = "Rifle", Settings = src, DesignHeight = pb.h, Scale = SettingsTabs.PreviewScale })"""),
]

SPEC = [
 ("""local SettingsTabs = require(Menus.Screens.SettingsTabs)
""",
  """local SettingsTabs = require(Menus.Screens.SettingsTabs)
local CrosshairConfig = require(ReplicatedStorage.Shared.Config.CrosshairConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
"""),
 ("""			bridge(world, "Tab", "Crosshair")
			bridge(world, "At", 8)
			t.expect(state(world).Preview).toBe(true)
			t.expect(state(world).Info).toBe("COLOR")
			destroy(world)
		end)
""",
  """			bridge(world, "Tab", "Crosshair")
			bridge(world, "At", 8)
			t.expect(state(world).Preview).toBe(true)
			t.expect(state(world).Info).toBe("COLOR")
			destroy(world)
		end)

		-- (2026-11-19, the user: "Fix the crosshair preview corner marks") the preview draws the real match crosshair (a ring, a
		-- dot and four spread lines at +-177, +-56 of the rig's 200-px box); at match size the lines stood past the box's sides
		t.it("fits the crosshair preview inside its box at every LINE LENGTH, and clips it", function()
			local world = build()
			openAt(world, 3)
			bridge(world, "Tab", "Crosshair")
			bridge(world, "At", 8)
			local screen: any = world.Screen
			local box: any = screen._previewBox
			t.expect(box).never.toBeNil()
			local clip: any = box:FindFirstChild("CrosshairClip")
			t.expect(clip).never.toBeNil()
			t.expect(clip.ClipsDescendants).toBe(true)
			t.expect(clip.Size).toEqual(UDim2.fromScale(1, 1))
			if screen._crosshair ~= nil then
				t.expect(screen._crosshair._frame).toBe(clip)
				t.expect(screen._crosshair._scale).toBe(SettingsTabs.PreviewScale)
			end
			-- the rig's 200 px = 200 of the box's design px (DesignHeight = the box's height) x PreviewScale; a line picture's
			-- half box grows with LINE LENGTH (x Max / Default at the longest)
			local cfg: any = CrosshairConfig.New
			local length: any = SettingsConfig.Fields.CrosshairLength
			local half = cfg.LineBox / 2 * length.Max / length.Default
			local s = SettingsTabs.PreviewScale
			t.expect((cfg.Spread.X + half) * s).toBeLessThanOrEqual(box.Size.X.Offset / 2)
			t.expect((cfg.Spread.Y + half) * s).toBeLessThanOrEqual(box.Size.Y.Offset / 2)
			destroy(world)
		end)
"""),
]

def run(src_path, out_path, edits):
    s = open(src_path, encoding="utf-8").read()
    for old, new in edits:
        assert s.count(old) == 1, (src_path, s.count(old), old[:60])
        s = s.replace(old, new)
    b = s.encode("utf-8"); open(out_path, "wb").write(b)
    print(out_path, len(b), cs(b))

run("lead/before/SettingsTabs_r4.lua", "lead/after/SettingsTabs_r4.lua", TABS)
run("lead/before/SettingsTabs.spec_r4.lua", "lead/after/SettingsTabs.spec_r4.lua", SPEC)
json.dump({"SettingsTabs": [{"old_string": o, "new_string": n} for o, n in TABS],
           "SettingsTabs.spec": [{"old_string": o, "new_string": n} for o, n in SPEC]},
          open("lead/edits_r4.json", "w"), ensure_ascii=False, indent=1)
