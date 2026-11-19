"""2026-10-29: the top 10 without your glow / yellow rank, x1.15, the real top 10 (before/Roster.lua -> after/Roster.lua).

The user, on a live capture of the row:
  "Remove the glow around the player list to represent you the user as a player to show what your current position
   is & remove the yellow symbolizing how many kills you have, it should just be the regular color like everything else"
  "Also make the Player List a little bit bigger & it should also show however many players are in the server (If there
   is more than 10 players then it should just show the top 10 players"

Changes (each an exact, single-occurrence replacement):
- header: a dated paragraph; the D6 / R5 / R9 lines say what the switches do;
- Roster.Grow = 1.15: Scale 0.85 -> 0.9775, ShiftY keeps the cards' centre line (y 203.5): they grow 7.5 px each way
  (a first try kept their top and grew 15 px down: lane A then had to move 15 px, and a long second line touched the
  sniper crosshair's top corner; captures/try1_*.jpg);
- Screen.Top10 switches YouHighlight (glow + yellow rank) and YouOnLast (the 10th card as you), both off; bake writes
  them false and bakes YouGlow hidden;
- Step: the real top N unless YouOnLast (KillBarModel.rank with no local id, then yours marked where it is);
- stepGlow: hidden unless YouHighlight; the rank yellow only with YouHighlight;
- Inspect: YouHighlight, YouOnLast.
"""
import pathlib

HERE = pathlib.Path(__file__).resolve().parent.parent
src = (HERE / "before" / "Roster.lua").read_text()


def sub(old: str, new: str) -> None:
    global src
    n = src.count(old)
    assert n == 1, f"{n} matches for: {old[:80]!r}"
    src = src.replace(old, new)


# header
sub(
    """	step with your card's breathe (x1.00 <-> x1.05, 1.6 s); reduced motion: a steady glow, no breathe.
""",
    """	step with your card's breathe (x1.00 <-> x1.05, 1.6 s); reduced motion: a steady glow, no breathe.
	(2026-10-29, the user on the live row: "Remove the glow around the player list to represent you ... & remove the
	yellow ..., it should just be the regular color like everything else", "make the Player List a little bit bigger & it
	should also show however many players are in the server (If there is more than 10 players then it should just show
	the top 10 players") your card has no glow and a white rank like the others (it keeps its breathe, the 10-23
	animation); the row is x1.15 (Roster.Grow) about its centre line, under the Points splats; one card per
	player, at most the real top 10 (phones: the top 6). Switches on Screen.Top10 (bake writes both false):
	YouHighlight = true brings back the glow and the yellow rank, YouOnLast = true the 10th card as you below 10th.
""",
)
sub(
    """	top 10 get cards. Below 10th, the 10th card is you with your real place ("13th"). Phones (D29: frame.Device "Touch",
	unless the Screen says PhoneLayout = false): the top 5 + you, 6 cards.
""",
    """	top 10 get cards. (Top10.YouOnLast = true, off since 2026-10-29) below 10th, the 10th card is you with your real
	place ("13th"). Phones (D29: frame.Device "Touch", unless the Screen says PhoneLayout = false): 6 cards.
""",
)
sub(
    """	  R5  you below 10th: the 10th card is you with your place; climbing back, your card slides to its rank and the real
	      10th takes the last card
""",
    """	  R5  (YouOnLast) you below 10th: the 10th card is you with your place; climbing back, your card slides to its rank
	      and the real 10th takes the last card
""",
)
sub(
    """	  R9  phones: the top 5 + you
	Sizes (§2b): the frame's Leaderboard x0.85 toward (960, 176), its top 12 px under the scaled Points splats. Hidden
""",
    """	  R9  phones: the top 6 (the top 5 + you with YouOnLast)
	Sizes (§2b): the frame's Leaderboard x0.85 toward (960, 176), its top 12 px under the scaled Points splats; x1.15
	since 2026-10-29 (Roster.Grow), about the cards' centre line (y 203.5). Hidden
""",
)

# size
sub(
    """Roster.PhoneSlots = 6 -- (D29) the top 5 + you
""",
    """Roster.PhoneSlots = 6 -- (D29) the top 6 (the top 5 + you with Top10.YouOnLast)
""",
)
sub(
    """-- shrink x0.9 toward (960, 10); their bottom is y 164 as drawn)
Roster.Scale = 0.85
Roster.AnchorX = 960
Roster.AnchorY = 176
Roster.ShiftY = 10 + (164 - 10) * 0.9 + 12 - 176
""",
    """-- shrink x0.9 toward (960, 10); their bottom is y 164 as drawn)
-- (2026-10-29, the user: "a little bit bigger") then x1.15 (Roster.Grow) about the cards' centre line, which stays at
-- y 203.5: a card 100.3 -> 115.3 px (the 1st 115.6 -> 132.9), its top 153.4 -> 145.9, its bottom 253.7 -> 261.2
Roster.Grow = 1.15
Roster.Scale = 0.85 * Roster.Grow
Roster.AnchorX = 960
Roster.AnchorY = 176
Roster.ShiftY = 10 + (164 - 10) * 0.9 + 12 - 176 - (Roster.CardY - 176) * (Roster.Scale - 0.85)
""",
)

# switches
sub(
    """Roster.GlowSize = 1.08 -- the glow's diameter over the card's width
""",
    """Roster.GlowSize = 1.08 -- the glow's diameter over the card's width
-- (2026-10-29) the switches on Screen.Top10, read every frame (Roster.bake writes both false): YouHighlight = true
-- brings back your glow and yellow rank (D7, 10-23); YouOnLast = true the 10th card as you below 10th (R5)
local YOU_HIGHLIGHT, YOU_ON_LAST = "YouHighlight", "YouOnLast"
""",
)

# bake
sub(
    """	local glow = buildYouGlow(true)
	local glowSize = Roster.CardSize * Roster.GlowSize
	place(glow, Roster.slotX(Roster.Slots, Roster.Slots), Roster.CardY, glowSize, glowSize)
	glow.Parent = top
	top.Parent = root
""",
    """	local glow = buildYouGlow(true)
	local glowSize = Roster.CardSize * Roster.GlowSize
	place(glow, Roster.slotX(Roster.Slots, Roster.Slots), Roster.CardY, glowSize, glowSize)
	glow.Visible = false -- (2026-10-29) shown only with YouHighlight
	glow.Parent = top
	top:SetAttribute(YOU_HIGHLIGHT, false)
	top:SetAttribute(YOU_ON_LAST, false)
	top.Parent = root
""",
)

# fields
sub(
    """	_hidden: boolean,
	_glowAlpha: number,
}
""",
    """	_hidden: boolean,
	_glowAlpha: number,
	_highlight: boolean, -- (2026-10-29) Top10.YouHighlight: your glow and yellow rank
	_onLast: boolean, -- Top10.YouOnLast: below 10th, the 10th card is you
}
""",
)
sub(
    """		_hidden = false,
		_glowAlpha = 0,
	} :: Fields, Roster)
""",
    """		_hidden = false,
		_glowAlpha = 0,
		_highlight = false,
		_onLast = false,
	} :: Fields, Roster)
""",
)

# rank colour
sub(
    """	-- the rank: none on 1st (the trophy), "2nd" ... "10th" / your place; yours yellow; it flips to a new place
""",
    """	-- the rank: none on 1st (the trophy), "2nd" ... "10th" / your place; white (yours yellow with YouHighlight); it
	-- flips to a new place
""",
)
sub(
    """	setTextColor(card.Rank, Roster.filter(if card.Local then GOLD else WHITE, deadU))
""",
    """	setTextColor(card.Rank, Roster.filter(if card.Local and self._highlight then GOLD else WHITE, deadU))
""",
)

# glow
sub(
    """	if mine == nil or not mine.Frame.Visible then
		setVisible(glow, false)
""",
    """	if mine == nil or not mine.Frame.Visible or not self._highlight then
		setVisible(glow, false)
""",
)

# who is shown
sub(
    """	-- (D29) phones: the top 5 + you
	local phone = frame.Device == "Touch" and self._root:GetAttribute("PhoneLayout") ~= false
""",
    """	-- (D29) phones: 6 cards
	local phone = frame.Device == "Touch" and self._root:GetAttribute("PhoneLayout") ~= false
""",
)
sub(
    """	local version = store.RosterVersion
	local key = string.format("%s|%d|%s", tostring(version), slots, tostring(localId))
""",
    """	local version = store.RosterVersion
	local top10 = self._top10
	self._highlight = top10:GetAttribute(YOU_HIGHLIGHT) == true
	local onLast = top10:GetAttribute(YOU_ON_LAST) == true
	self._onLast = onLast
	local key = string.format("%s|%d|%s|%s", tostring(version), slots, tostring(localId), tostring(onLast))
""",
)
sub(
    """		self._view = self._lib.KillBarModel.rank(list, localId, slots)
		self._viewKey = key
""",
    """		-- (2026-10-29) the real top N: one card per player, at most N; yours is marked where it is (YouOnLast: the
		-- last card is you below N, as before)
		local view = self._lib.KillBarModel.rank(list, if onLast then localId else nil, slots)
		if not onLast and localId ~= nil then
			for _, slot in view.Slots do
				slot.IsLocal = slot.Entry.Id == localId
			end
		end
		self._view = view
		self._viewKey = key
""",
)

# inspect
sub(
    """		You = you,
		YouGlow = {
""",
    """		You = you,
		YouHighlight = self._highlight,
		YouOnLast = self._onLast,
		YouGlow = {
""",
)

out = HERE / "after" / "Roster.lua"
out.write_text(src)
b = out.read_bytes()
h = 0
for c in b:
    h = (h * 31 + c) % 4294967296
print(out.name, len(b), h)
