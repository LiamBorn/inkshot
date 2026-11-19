"""Death screen goo (2026-10-07, user request + reference video): exact-text edits to MatchHud/Screens/SplattedScreen
and Tests/Hud/SplattedScreen.spec.

Usage: python3 patch_goo.py   (reads received/<Name>.lua, writes <Name>.lua next to this file)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
EDITS = {}

EDITS["SplattedScreen"] = [
# header
("""	  * Screen.SuperJumpHint: Pill.Outline.HoldLabel ("Hold" / "Tap") and TabKey.Keycap.Key.
]]""", """	  * Screen.SuperJumpHint: Pill.Outline.HoldLabel ("Hold" / "Tap") and TabKey.Keycap.Key.
	(2026-10-07, user request: "make the gooey border have a tween effect like the video reference") The
	Deathscreen layout's goo (gooScale): the screen is covered in the killer's ink at once, a hole pops open just
	after it and grows into the frame with a little overshoot, then, while the countdown runs, the frame slowly
	closes in and wobbles. Its drips (Screen.Border.Drips: the art's own drips, cut out of the top tiles, each a
	tint picture and a white Shine picture with the attributes PixelSize / StretchFrom / StretchTo / DH / Grow /
	Start) hang as drawn, then from Start stretch by Grow design px until the respawn: their stems lengthen and the
	drops keep their shape (gooDripLength).
]]"""),
# constants
("""local DRIP_MAX_LENGTH = 540 -- design px (half the screen height)
""", """local DRIP_MAX_LENGTH = 540 -- design px (half the screen height)
-- (2026-10-07) The Deathscreen layout's goo (the user's reference video): covered, a hole pops open and grows into
-- the frame (overshooting a little), settles, then the frame creeps in and wobbles until the respawn.
local GOO_HOLD = 0.08 -- s fully covered
local GOO_POP, GOO_POP_SIZE = 0.05, 0.33 -- the hole pops to a third of the frame
local GOO_OPEN, GOO_OVERSHOOT = 0.35, 1.03 -- then grows a little past the frame
local GOO_SETTLE = 0.2 -- and settles on it
local GOO_CREEP = 0.05 -- the frame closes in by this much by the respawn
local GOO_WOBBLE, GOO_WOBBLE_HZ = 0.004, 1.3 -- the frame's slow jelly wobble
local GOO_FEATHER = 0.015 -- the flood panels' soft edge at full size (thinner than the frame's band)
"""),
# the panels' feather shrinks with the Deathscreen frame (it is thin: a fixed feather hazed the opening hole)
("""		local middle = math.max(scale, 0)
		local depth = band + math.min(FEATHER, band * 1.5)""", """		local middle = math.max(scale, 0)
		-- (2026-10-07) the Deathscreen frame is thin: the feather shrinks with it, so it never hazes the hole
		local feather = if view.Layout == "Deathscreen" then GOO_FEATHER * middle else FEATHER
		local depth = band + math.min(feather, band * 1.5)"""),
# drip type
("""	Start: number, -- seconds after the splat
	MaxStretch: number,
	Parts: DripParts?,
	Shown: number, -- last applied length factor (-1 = never)
}""", """	Start: number, -- seconds after the splat
	MaxStretch: number,
	Parts: DripParts?,
	Shown: number, -- last applied length factor (-1 = never)
	RestPosition: UDim2,
	Grow: number?, -- (2026-10-07) Deathscreen drips: design px they stretch by until the respawn (hang as drawn first)
}"""),
# pure timeline
("""-- Drip length as a factor of its authored length, `t` seconds after the splat (0 = hidden).
""", """-- (2026-10-07) The Deathscreen layout's goo-frame scale `t` seconds after the splat (0 = covered, 1 = the frame);
-- `total` = seconds from the splat to the respawn (the creep ends there).
function DeathScreenModule.gooScale(t: number, total: number): number
	if t < GOO_HOLD then
		return 0
	end
	local u = t - GOO_HOLD
	if u < GOO_POP then
		return GOO_POP_SIZE * Easing.outQuad(u / GOO_POP)
	end
	u -= GOO_POP
	if u < GOO_OPEN then
		return Easing.lerp(GOO_POP_SIZE, GOO_OVERSHOOT, Easing.outQuad(u / GOO_OPEN))
	end
	u -= GOO_OPEN
	if u < GOO_SETTLE then
		return Easing.lerp(GOO_OVERSHOOT, 1, Easing.inOutSine(u / GOO_SETTLE))
	end
	u -= GOO_SETTLE
	local settled = GOO_HOLD + GOO_POP + GOO_OPEN + GOO_SETTLE
	local creep = GOO_CREEP * Easing.inOutSine(math.clamp(u / math.max(0.5, total - settled), 0, 1))
	local wobble = GOO_WOBBLE * math.sin(u * GOO_WOBBLE_HZ * 2 * math.pi) * math.clamp(u / 0.6, 0, 1)
	return 1 - creep + wobble
end

-- (2026-10-07) A Deathscreen drip's length factor (1 = as drawn): from `start` it stretches steadily by `grow` design
-- px until the respawn (`total` s after the splat); `length` = its picture's design height.
function DeathScreenModule.gooDripLength(t: number, start: number, total: number, grow: number, length: number): number
	if length <= 0 or grow <= 0 then
		return 1
	end
	local u = math.clamp((t - start) / math.max(0.5, total - start), 0, 1)
	return 1 + grow * u / length
end

-- Drip length as a factor of its authored length, `t` seconds after the splat (0 = hidden).
"""),
# split parts keep NoTint (the drips' Shine pictures stay white)
("""		piece.ZIndex = image.ZIndex
		piece.Parent = image
		return piece""", """		piece.ZIndex = image.ZIndex
		if image:GetAttribute("NoTint") == true then
			piece:SetAttribute("NoTint", true) -- (2026-10-07) a drip's Shine stays white
		end
		piece.Parent = image
		return piece"""),
# collect: Deathscreen drips (no aspect constraint: they stretch with the screen like the tiles)
("""		local parts = if ratio ~= nil then splitDrip(image) else nil
		local speed = math.clamp(length * DRIP_SPEED, DRIP_MIN_SPEED, DRIP_MAX_SPEED) * (0.85 + 0.3 * hashUnit(index, 1))""",
"""		-- (2026-10-07) a Deathscreen drip (attribute Grow) has no aspect constraint: it stretches with the screen like
		-- the border tiles it was cut from
		local grow = image:GetAttribute("Grow")
		local start = image:GetAttribute("Start")
		local growing = type(grow) == "number" and grow > 0
		local parts = if ratio ~= nil or growing then splitDrip(image) else nil
		local speed = math.clamp(length * DRIP_SPEED, DRIP_MIN_SPEED, DRIP_MAX_SPEED) * (0.85 + 0.3 * hashUnit(index, 1))"""),
("""			Start = TIME.FloodSurge + 0.25 * hashUnit(index, 2),
			MaxStretch = if parts ~= nil then math.max(1, math.min(DRIP_MAX_STRETCH, DRIP_MAX_LENGTH / math.max(length, 1))) else 1,
			Parts = parts,
			Shown = -1,
		})""", """			Start = if type(start) == "number" then start else TIME.FloodSurge + 0.25 * hashUnit(index, 2),
			MaxStretch = if growing
				then 1 + (grow :: number) / math.max(length, 1)
				elseif parts ~= nil then math.max(1, math.min(DRIP_MAX_STRETCH, DRIP_MAX_LENGTH / math.max(length, 1)))
				else 1,
			Parts = parts,
			Shown = -1,
			RestPosition = image.Position,
			Grow = if growing then grow :: number else nil,
		})"""),
# place: keep the drip's top where it is whatever its AnchorPoint (the Deathscreen drips are centre-anchored)
("""	local rest = drip.RestSize
	image.Size = UDim2.new(rest.X.Scale, rest.X.Offset, rest.Y.Scale * stretch, rest.Y.Offset * stretch)""",
"""	local rest = drip.RestSize
	image.Size = UDim2.new(rest.X.Scale, rest.X.Offset, rest.Y.Scale * stretch, rest.Y.Offset * stretch)
	-- (2026-10-07) its top stays put: a centre-anchored drip moves down by half of what it grew
	local grown = (stretch - 1) * drip.Anchor.Y
	local home = drip.RestPosition
	image.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + rest.Y.Scale * grown, home.Y.Offset + rest.Y.Offset * grown)"""),
# step: the layout's own timeline
("""	local scale = DeathScreenModule.floodScale(t)
	self._flood = scale""", """	-- (2026-10-07) the Deathscreen layout's goo timeline (the reference video); Group 310 keeps INKWAVE's flood
	local scale = if view ~= nil and view.Layout == "Deathscreen" then DeathScreenModule.gooScale(t, total) else DeathScreenModule.floodScale(t)
	self._flood = scale"""),
("""	for _, drip in view.Drips do
		placeDrip(drip, DeathScreenModule.dripLength(t, drip.Start, drip.Speed, drip.Length, drip.MaxStretch))
	end""", """	for _, drip in view.Drips do
		local grow = drip.Grow
		placeDrip(drip, if grow ~= nil
			then DeathScreenModule.gooDripLength(t, drip.Start, total, grow, drip.Length)
			else DeathScreenModule.dripLength(t, drip.Start, drip.Speed, drip.Length, drip.MaxStretch))
	end"""),
]

EDITS["SplattedScreen.spec"] = [
("""-- (2026-10-06) The live template is Figma "DeathScreen": Border tiles and card art painted with the killer's ink
-- (their Shine layers stay white), the killer's headshot, the countdown well and the "Respawn" label as RESPAWN
-- NOW. Group 310 (parked as Drafts.SplattedScreen_Group310) is still drivable: one rollback test.""",
"""-- (2026-10-06) The live template is Figma "DeathScreen": Border tiles and card art painted with the killer's ink
-- (their Shine layers stay white), the killer's headshot, the countdown well and the "Respawn" label as RESPAWN
-- NOW. Group 310 (parked as Drafts.SplattedScreen_Group310) is still drivable: one rollback test.
-- (2026-10-07) The Deathscreen goo follows the user's reference video: covered, a hole pops open and grows into the
-- frame, which then creeps in and wobbles; the border's drips (cut out of the tiles) stretch until the respawn."""),
# unit tests for the goo
("""		t.it("drips grow at a steady speed up to their stretch limit", function()""",
"""		t.it("(2026-10-07) the Deathscreen goo: covered, pops open, overshoots, settles, then creeps in until the respawn", function()
			local total = ROTATION_DELAY
			t.expect(DeathScreen.gooScale(0, total)).toBe(0)
			t.expect(DeathScreen.gooScale(0.07, total)).toBe(0)
			-- a third of the frame 0.05 s after the hold, then it grows past the frame and settles on it
			t.expect(DeathScreen.gooScale(0.13, total)).toBeCloseTo(0.33, 1e-6)
			local peak = 0
			for i = 0, 40 do
				peak = math.max(peak, DeathScreen.gooScale(0.13 + i * 0.01, total))
			end
			t.expect(peak > 1.02 and peak < 1.05).toBe(true)
			t.expect(DeathScreen.gooScale(0.68, total)).toBeCloseTo(1, 1e-6)
			-- it only grows while opening
			local previous = -1
			for i = 0, 40 do
				local scale = DeathScreen.gooScale(0.08 + i * 0.01, total)
				t.expect(scale >= previous - 1e-9).toBe(true)
				previous = scale
			end
			-- by the respawn the frame has closed in a little (a wobble of a few thousandths on top)
			t.expect(math.abs(DeathScreen.gooScale(total, total) - 0.95) < 0.006).toBe(true)
			t.expect(math.abs(DeathScreen.gooScale(2.5, total) - 1) < 0.05).toBe(true)
			-- the drips hang as drawn, then stretch steadily by their Grow until the respawn
			t.expect(DeathScreen.gooDripLength(0.3, 0.6, total, 200, 50)).toBe(1)
			t.expect(DeathScreen.gooDripLength(0.6 + (total - 0.6) / 2, 0.6, total, 200, 50)).toBeCloseTo(3, 1e-9)
			t.expect(DeathScreen.gooDripLength(total, 0.6, total, 200, 50)).toBeCloseTo(5, 1e-9)
			t.expect(DeathScreen.gooDripLength(60, 0.6, total, 200, 50)).toBeCloseTo(5, 1e-9)
		end)

		t.it("drips grow at a steady speed up to their stretch limit", function()"""),
# the splat test: covered at first, then the frame (it creeps in after, so the panels stay as a thin feathered rim)
("""			screen:Show(info(), 0)
			at(screen, 0.35)
			local view = screen:Inspect()
			t.expect(view.Visible).toBe(true)
			t.expect(view.Flood).toBe(0)""", """			screen:Show(info(), 0)
			at(screen, 0.05) -- (2026-10-07) the goo covers the screen at once
			local view = screen:Inspect()
			t.expect(view.Visible).toBe(true)
			t.expect(view.Flood).toBe(0)"""),
("""			t.expect(view.InkColor).toBe(MAGENTA)
			t.expect(screen:GetTint()).toBe(1)
""", """			t.expect(view.InkColor).toBe(MAGENTA)
			t.expect(screen:GetTint() > 0).toBe(true) -- (fully in by 0.3 s, checked below)
"""),
("""			-- recedes into the frame; the card is fully in
			at(screen, TIME.FloodHold + TIME.FloodRecede + 0.3)
			t.expect(screen:Inspect().Flood).toBeCloseTo(1, 1e-6)
			t.expect(top.Visible).toBe(false)""", """			-- opens into the frame; the card is fully in (the frame then creeps in: the panels are only its thin rim)
			at(screen, TIME.FloodHold + TIME.FloodRecede + 0.3)
			t.expect(math.abs(screen:Inspect().Flood - 1) < 0.02).toBe(true)
			t.expect(screen:GetTint()).toBe(1)
			t.expect(not top.Visible or top.Size.Y.Scale < 0.06).toBe(true)"""),
("""			screen:Show(again, 7)
			at(screen, 7.3, 7.3)""", """			screen:Show(again, 7)
			at(screen, 7.05, 7.05)"""),
("""			t.expect(screen:Inspect().Flood).toBe(0) -- flooded again, 0.3 s after the new splat""",
"""			t.expect(screen:Inspect().Flood).toBe(0) -- covered again, just after the new splat"""),
]

# a template test for the drips: added after the "works without the template" test
DRIP_TEST_ANCHOR = """		t.it("works without the template: no splatted screen, no errors", function()"""
DRIP_TEST = """		t.it("(2026-10-07) the border's drips hang as drawn, then stretch in the killer's ink (highlights stay white)", function()
			local screen, host = rig()
			local gui = host:FindFirstChild("SplattedScreen") :: ScreenGui
			local drips = node(gui, "Screen.Border.Drips") :: Frame
			t.expect(drips).never.toBeNil()
			if drips == nil then
				cleanup(screen, host)
				return
			end
			local tints, shines = {}, {}
			for _, image in drips:GetChildren() do
				if image:IsA("ImageLabel") then
					t.expect(type(image:GetAttribute("Grow"))).toBe("number")
					t.expect(image.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
					if image:GetAttribute("NoTint") == true then
						table.insert(shines, image)
					else
						table.insert(tints, image)
					end
				end
			end
			t.expect(#tints > 0 and #tints == #shines).toBe(true)
			screen:Show(info(), 0)
			at(screen, 0.3)
			local first = tints[1]
			local top = first.Position.Y.Scale - first.Size.Y.Scale * first.AnchorPoint.Y
			local restHeight = first.Size.Y.Scale
			t.expect((node(first, "InkStem") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(shines[1], "InkStem") :: ImageLabel).ImageColor3).toBe(WHITE)
			-- 0.5 s before the respawn: longer, its top where it was
			at(screen, ROTATION_DELAY - 0.5)
			t.expect(first.Size.Y.Scale).toBeGreaterThan(restHeight * 1.5)
			t.expect(first.Position.Y.Scale - first.Size.Y.Scale * first.AnchorPoint.Y).toBeCloseTo(top, 1e-6)
			t.expect((screen:Inspect().Drip :: number) > 1.5).toBe(true)
			cleanup(screen, host)
		end)

"""


def apply(name, text):
    for old, new in EDITS[name]:
        count = text.count(old)
        if count != 1:
            sys.exit(f"{name}: anchor found {count} times: {old[:90]!r}")
        text = text.replace(old, new)
    if name == "SplattedScreen.spec":
        if text.count(DRIP_TEST_ANCHOR) != 1:
            sys.exit("SplattedScreen.spec: drip test anchor not found")
        text = text.replace(DRIP_TEST_ANCHOR, DRIP_TEST + DRIP_TEST_ANCHOR)
    return text


def checksum(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    return h


if __name__ == "__main__":
    for name in EDITS:
        text = open(os.path.join(HERE, "received", name + ".lua")).read()
        out = apply(name, text)
        open(os.path.join(HERE, name + ".lua"), "w").write(out)
        print(f"{name}: {checksum(text.encode())} -> {checksum(out.encode())} ({len(out.encode())} bytes)")
