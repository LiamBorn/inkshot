"""2026-11-10 (the user: "With the Notification/Announcement Frame add a little giggle tween animation to it when it pops
up to make it look a little bit better"): the Splat rows giggle as they land. giggle/before/Announce.lua (= the
2026-11-09 code/Announce.lua, 114683 / 3985839286) -> giggle/code/Announce.lua + its multi_edit hunks."""
import json, pathlib
HERE = pathlib.Path(__file__).resolve().parent
HUNKS = [
# header
("""	when it dries, and a chain line bursts them again. The second row is x0.6, 0.643 rows lower, so two rows still end near
	y 474, clear of the crosshair. No Look (or "Slash"): the 2026-10-29 rows.
""", """	when it dries, and a chain line bursts them again. The second row is x0.6, 0.643 rows lower, so two rows still end near
	y 474, clear of the crosshair. No Look (or "Slash"): the 2026-10-29 rows.
	(2026-11-10, the user: "add a little giggle tween animation to it when it pops up") a Splat row giggles as it hits: a
	quick wobble left and right that dies away in 0.75 s, swelling a little at each tilt (Announce.giggle; numbers in
	Announce.Splat.Giggle), again on a chain take-over. Screen.Announce's Giggle attribute false turns it off.
"""),
# numbers
("""	Row2Dy = 0.643,
	Art = table.freeze({""", """	Row2Dy = 0.643,
	-- (2026-11-10) the giggle as a row hits (Announce.giggle): a quick wobble that dies away
	Giggle = table.freeze({
		Length = 0.75, -- s from the hit
		Hz = 5, -- wobbles a second
		Turn = 4.5, -- degrees either way at the start (a long row turns less, as its landing does)
		Grow = 0.05, -- it swells this much at each tilt
		Ease = 0.05, -- s it eases in over
	}),
	Art = table.freeze({"""),
# the pure curve, right after the Splat numbers
("""-- the kill banner's motion (HudCallouts' Splat motion, InkSplat's plan seconds at its 1/4 speed)
local BANNER_LAND = """, """-- (2026-11-10) The giggle `t` s after a Splat row hits: its extra turn (degrees) and size (x). A quick wobble left and
-- right that dies away, the row swelling a little at each tilt; nothing before the hit, after Length or under reduced motion.
function Announce.giggle(t: number, reduced: boolean?): (number, number)
	local G = Announce.Splat.Giggle
	if reduced or t <= 0 or t >= G.Length then
		return 0, 1
	end
	local fade = (1 - t / G.Length) ^ 2 * math.min(t / G.Ease, 1)
	local wave = math.sin(2 * math.pi * G.Hz * t)
	return G.Turn * wave * fade, 1 + G.Grow * wave * wave * fade
end
-- the kill banner's motion (HudCallouts' Splat motion, InkSplat's plan seconds at its 1/4 speed)
local BANNER_LAND = """),
# the switch's name
("""local DOTS = "Dots"
""", """local DOTS = "Dots"
-- (2026-11-10) the giggle's switch on Screen.Announce: false turns it off; missing or true = the Splat rows giggle as they hit
local GIGGLE = "Giggle"
"""),
# Line type
("""	Alpha: number, -- drawn: how much of it shows (0 .. 1)
}
""", """	Alpha: number, -- drawn: how much of it shows (0 .. 1)
	Giggle: number?, -- (2026-11-10) drawn: the giggle's extra turn, degrees
}
"""),
# fields
("""	_look: string, -- (2026-11-09) "Splat" (Screen.Announce's Look) / "Slash"
""", """	_look: string, -- (2026-11-09) "Splat" (Screen.Announce's Look) / "Slash"
	_giggle: boolean, -- (2026-11-10) Screen.Announce's Giggle (not false): the Splat rows giggle as they hit
"""),
("""		_dots = root:GetAttribute(DOTS) == true,
""", """		_dots = root:GetAttribute(DOTS) == true,
		_giggle = root:GetAttribute(GIGGLE) ~= false,
"""),
# drawRow
("""	local row2Alpha = if splat ~= nil then Announce.Splat.Row2Alpha else ROW2_ALPHA
	setScale(row.Scale, scale * (1 + (row2Scale - 1) * lower))
""", """	local row2Alpha = if splat ~= nil then Announce.Splat.Row2Alpha else ROW2_ALPHA
	-- (2026-11-10) the Splat look's giggle from its hit (a chain take-over: from the ends' new burst, as stepSplat)
	local giggleTurn, giggleGrow = 0, 1
	if splat ~= nil and self._giggle then
		local hitAt = InkSplat.scaled(BANNER_LAND.Hit)
		local from = if punchAt ~= nil and now >= punchAt then punchAt - hitAt * 0.5 else line.At
		giggleTurn, giggleGrow = Announce.giggle(now - from - hitAt, reduced)
	end
	line.Giggle = giggleTurn
	setScale(row.Scale, scale * giggleGrow * (1 + (row2Scale - 1) * lower))
"""),
("""	local rotation = (if splat ~= nil then row.Tilt else row.Home) + pose.Rotation / line.Stretch -- a long row turns less: its ends swing no further
""", """	local rotation = (if splat ~= nil then row.Tilt else row.Home) + (pose.Rotation + giggleTurn) / line.Stretch -- a long row turns less: its ends swing no further
"""),
# per frame
("""	self._dots = self._root:GetAttribute(DOTS) == true -- (2026-10-29; a row picks it up when it lays out a line)
""", """	self._dots = self._root:GetAttribute(DOTS) == true -- (2026-10-29; a row picks it up when it lays out a line)
	self._giggle = self._root:GetAttribute(GIGGLE) ~= false -- (2026-11-10)
"""),
# bake: the switch shows in Explorer
("""	root:SetAttribute("Look", "Splat")
	return lane
end
""", """	root:SetAttribute("Look", "Splat")
	if root:GetAttribute(GIGGLE) == nil then
		root:SetAttribute(GIGGLE, true) -- (2026-11-10) the rows giggle as they hit; false turns it off
	end
	return lane
end
"""),
# Inspect
("""	Rows: { { Text: string, Kind: string, Feat: string?, Priority: number, Slot: number, Lower: number, Age: number, Leaving: boolean, Scale: number, Alpha: number } },
""", """	Rows: { { Text: string, Kind: string, Feat: string?, Priority: number, Slot: number, Lower: number, Age: number, Leaving: boolean, Scale: number, Alpha: number, Giggle: number } },
"""),
("""	Look: string, -- (2026-11-09) "Splat" / "Slash"
""", """	Look: string, -- (2026-11-09) "Splat" / "Slash"
	Giggle: boolean, -- (2026-11-10) the giggle's switch (Screen.Announce's Giggle attribute; on unless false)
"""),
("""			Scale = if row.Row ~= nil then (row.Row :: Row).Scale.Scale else 0,
			Alpha = row.Alpha,
		})
""", """			Scale = if row.Row ~= nil then (row.Row :: Row).Scale.Scale else 0,
			Alpha = row.Alpha,
			Giggle = row.Giggle or 0, -- (2026-11-10) degrees
		})
"""),
("""		Look = self._look, -- (2026-11-09)
""", """		Look = self._look, -- (2026-11-09)
		Giggle = self._giggle, -- (2026-11-10)
"""),
]
src = (HERE / "before" / "Announce.lua").read_text()
for old, new in HUNKS:
    n = src.count(old)
    assert n == 1, f"{n} matches for {old[:90]!r}"
    src = src.replace(old, new)
out = HERE / "code" / "Announce.lua"
out.write_text(src)
b = out.read_bytes()
h = 0
for c in b:
    h = (h * 31 + c) % 4294967296
(HERE / "code" / "Announce.lua.hunks.json").write_text(json.dumps([{"old_string": o, "new_string": n} for o, n in HUNKS], ensure_ascii=False))
print("Announce.lua", len(b), h)
