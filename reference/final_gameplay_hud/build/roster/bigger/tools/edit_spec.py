"""2026-10-29: Hud/FinalRoster for the x1.15 row, the real top 10 and no glow / yellow rank (before -> after).

- rig(..., fresh): without `fresh` the rig turns on Top10's YouOnLast + YouHighlight, so the cases written for the 10-21 /
  10-23 rules keep testing them (now the switches' old looks); `fresh` = the row as it ships;
- the frame's numbers: Scale 0.85 x 1.15 about the cards' centre line (y 203.525), their top 145.85;
- sizes read `* Roster.Scale` instead of `* 0.85`;
- bake: both switches false, YouGlow baked hidden; the live template's Top10 the same;
- a new case for the shipped defaults (the user's words in its comment).
"""
import pathlib

HERE = pathlib.Path(__file__).resolve().parent.parent
src = (HERE / "before" / "FinalRoster.spec.lua").read_text()


def sub(old: str, new: str, count: int = 1) -> None:
    global src
    n = src.count(old)
    assert n == count, f"{n} matches (want {count}) for: {old[:80]!r}"
    src = src.replace(old, new)


sub(
    """-- a template's own Top10, Reset and Destroy.
""",
    """-- a template's own Top10, Reset and Destroy.
-- (2026-10-29) the row as it ships: x1.15, the real top 10 (one card per player, at most 10), no glow and
-- a white rank for you; Top10's YouOnLast / YouHighlight bring the 10-21 / 10-23 looks back (the older cases turn them on).
""",
)

sub(
    """local function rig(store: any?, motion: any?, root: Frame?, gui: ScreenGui?, reduced: (() -> boolean)?): Rig
	local g, r = gui, root
	if g == nil or r == nil then
		g, r = screen()
	end
	local s = store or world()
	local roster = Roster.new({
		Root = r,
		Store = s,
		Goo = Goo,
		Motion = motion,
		Reduced = reduced,
		Lib = { Ui = Ui, KillBarModel = KillBarModel },
	})
""",
    """-- (2026-10-29) `fresh`: the row as it ships (no glow or yellow rank, the real top 10). Without it the rig turns on Top10's
-- YouOnLast and YouHighlight: the 10-21 / 10-23 rules these cases were written for, now the switches' old looks.
local function rig(store: any?, motion: any?, root: Frame?, gui: ScreenGui?, reduced: (() -> boolean)?, fresh: boolean?): Rig
	local g, r = gui, root
	if g == nil or r == nil then
		g, r = screen()
	end
	local s = store or world()
	local roster = Roster.new({
		Root = r,
		Store = s,
		Goo = Goo,
		Motion = motion,
		Reduced = reduced,
		Lib = { Ui = Ui, KillBarModel = KillBarModel },
	})
	local top = (r :: Frame):FindFirstChild("Top10")
	if not fresh and top ~= nil then
		top:SetAttribute("YouOnLast", true)
		top:SetAttribute("YouHighlight", true)
	end
""",
)

sub(
    """		t.it("keeps the frame's numbers: slots, the x0.85 row 12 px under the Points splats, ranks, the spring, the grey", function()
""",
    """		t.it("keeps the frame's numbers: slots, the x0.85 row 12 px under the Points splats grown x1.15, ranks, the spring, the grey", function()
""",
)
sub(
    """			-- (§2b) x0.85 toward (960, 176); the row's top (176 as drawn) lands 12 px under the x0.9 Points splats (164)
			local ax, ay = Roster.toScreen(960, 176)
			t.expect(ax).toBeCloseTo(960, 1e-6)
			t.expect(ay).toBeCloseTo(10 + (164 - 10) * 0.9 + 12, 1e-6)
			local bx, by = Roster.toScreen(1060, 276)
			t.expect(bx).toBeCloseTo(1045, 1e-6)
			t.expect(by).toBeCloseTo(ay + 85, 1e-6)
""",
    """			-- (§2b) x0.85 toward (960, 176), the row's top (176 as drawn) 12 px under the x0.9 Points splats (164); (2026-10-29,
			-- the user's "a little bit bigger") x1.15 more (Roster.Grow) about the cards' centre line, kept where x0.85 put it
			t.expect(Roster.Grow).toBe(1.15)
			t.expect(Roster.Scale).toBeCloseTo(0.85 * 1.15, 1e-9)
			local _, centre = Roster.toScreen(960, Roster.CardY)
			t.expect(centre).toBeCloseTo(176 + (Roster.CardY - 176) * 0.85 + (10 + (164 - 10) * 0.9 + 12 - 176), 1e-6)
			t.expect(centre).toBeCloseTo(203.525, 1e-6)
			local _, topY = Roster.toScreen(960, Roster.CardY - Roster.CardSize / 2)
			t.expect(topY).toBeCloseTo(203.525 - 118 * 0.9775 / 2, 1e-6)
			local ax, ay = Roster.toScreen(960, 176)
			t.expect(ax).toBeCloseTo(960, 1e-6)
			local bx, by = Roster.toScreen(1060, 276)
			t.expect(bx).toBeCloseTo(960 + 100 * 0.9775, 1e-6)
			t.expect(by).toBeCloseTo(ay + 97.75, 1e-6)
""",
)
sub("136 * 0.85", "136 * Roster.Scale", 4)
sub("118 * 0.85", "118 * Roster.Scale", 2)
sub(
    """			-- sizes (x0.85): the 1st card 136, the rest 118; the row centred on the drawn row
""",
    """			-- sizes (x0.85 x1.15): the 1st card 136, the rest 118; the row centred on the drawn row
""",
)

# bake
sub(
    """			local you = top:FindFirstChild("YouGlow") :: GuiObject
			t.expect(top:FindFirstChild("YouMark")).toBeNil()
			t.expect(card:FindFirstChild("Well", true)).toBeNil()
""",
    """			local you = top:FindFirstChild("YouGlow") :: GuiObject
			t.expect(top:FindFirstChild("YouMark")).toBeNil()
			t.expect(card:FindFirstChild("Well", true)).toBeNil()
			-- (2026-10-29) both switches written off, the glow baked hidden (it shows only with YouHighlight)
			t.expect(top:GetAttribute("YouHighlight")).toBe(false)
			t.expect(top:GetAttribute("YouOnLast")).toBe(false)
			t.expect(you.Visible).toBe(false)
""",
)

# the live template
sub(
    """			-- (10-23) no ▼ and no dark well
			t.expect(top:FindFirstChild("YouMark")).toBeNil()
			t.expect((top:FindFirstChild("CardTemplate") :: Instance):FindFirstChild("Well", true)).toBeNil()
""",
    """			-- (10-23) no ▼ and no dark well
			t.expect(top:FindFirstChild("YouMark")).toBeNil()
			t.expect((top:FindFirstChild("CardTemplate") :: Instance):FindFirstChild("Well", true)).toBeNil()
			-- (2026-10-29) rebaked: no glow or yellow rank, the real top 10
			t.expect(top:GetAttribute("YouHighlight")).toBe(false)
			t.expect(top:GetAttribute("YouOnLast")).toBe(false)
			t.expect((top:FindFirstChild("YouGlow") :: GuiObject).Visible).toBe(false)
""",
)
sub(
    """			-- its row sits 12 px under the Points splats (their bottom at y 148.6), the cards on y 203.5
""",
    """			-- its row sits under the Points splats (their bottom at y 148.6), the cards on y 203.5 (x1.15 about it since 10-29)
""",
)

# the new case
sub(
    """		-- (2026-10-21 live bug, the lead's playtest) the HUD's show fade (UiScreens.Transitions) drives every part it recorded,
""",
    """		-- (2026-10-29, the user on the live row: "Remove the glow around the player list to represent you ... & remove the
		-- yellow ..., it should just be the regular color like everything else", "make the Player List a little bit bigger &
		-- it should also show however many players are in the server (If there is more than 10 players then it should just
		-- show the top 10 players")
		t.it("(2026-10-29) shows the real top 10, one card per player, x1.15, no glow and a white rank for you; Top10's switches bring the old looks back", function()
			local x = rig(nil, nil, nil, nil, nil, true)
			run(x, 1.2)
			local i = x.Roster:Inspect()
			t.expect(i.YouHighlight).toBe(false)
			t.expect(i.YouOnLast).toBe(false)
			-- 16 players: the top 10; you (13th) aren't among them
			t.expect(i.Count).toBe(10)
			for slot = 1, 10 do
				t.expect(i.Cards[slot].Id).toBe(slot + 1)
				t.expect(i.Cards[slot].Local).toBe(false)
			end
			t.expect(i.Cards[10].Rank).toBe("10th")
			t.expect(i.You).toBeNil()
			t.expect(top10(x):FindFirstChild("Card_1")).toBeNil()
			t.expect(i.YouGlow.Shown).toBe(false)
			-- x1.15: the 1st card 132.9 px, the rest 115.3, on the same centre line (y 203.5), their top 145.9
			t.expect(i.Cards[1].Size).toBeCloseTo(136 * 0.85 * 1.15, 0.05)
			t.expect(i.Cards[2].Size).toBeCloseTo(118 * 0.85 * 1.15, 0.05)
			t.expect(i.Cards[2].Y - i.Cards[2].Size / 2).toBeCloseTo(145.85, 0.1)
			t.expect(i.Cards[1].Y).toBeCloseTo(203.525, 0.1)
			t.expect((i.Cards[1].X + i.Cards[10].X) / 2).toBeCloseTo(screenX(963), 0.1)
			-- phones: the top 6
			x.Device = "Touch"
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.Count).toBe(6)
			t.expect(i.Cards[6].Id).toBe(7)
			t.expect(i.You).toBeNil()
			x.Device = "KeyboardMouse"
			run(x, 0.8)
			-- YouOnLast = true: the 10th card is you again (13th); off: the real 10th comes back
			top10(x):SetAttribute("YouOnLast", true)
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.YouOnLast).toBe(true)
			t.expect(i.Cards[10].Id).toBe(1)
			t.expect(i.Cards[10].Rank).toBe("13th")
			top10(x):SetAttribute("YouOnLast", false)
			run(x, 0.8)
			t.expect(x.Roster:Inspect().Cards[10].Id).toBe(11)
			-- in the top 10 you're on your own card, white like the rest, no glow, still breathing (the 10-23 animation)
			x.Store:ApplyAttribute(1, ATTR.Kills, 15) -- level with id 5 and ahead by name: 4th
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.You.Slot).toBe(4)
			t.expect(i.Cards[4].Local).toBe(true)
			t.expect(i.Cards[10].Id).toBe(10)
			local mine = top10(x):FindFirstChild("Card_1") :: Instance
			t.expect(colorOf(mine:FindFirstChild("Rank", true))).toBe(Color3.new(1, 1, 1))
			t.expect(i.YouGlow.Shown).toBe(false)
			t.expect((top10(x):FindFirstChild("YouGlow") :: GuiObject).Visible).toBe(false)
			t.expect(i.Cards[4].Scale).toBeCloseTo(1 + Roster.Breathe * i.YouGlow.Breath, 0.002)
			-- YouHighlight = true: the gold glow and the yellow rank come back
			top10(x):SetAttribute("YouHighlight", true)
			run(x, DT)
			i = x.Roster:Inspect()
			t.expect(i.YouGlow.Shown).toBe(true)
			t.expect(colorOf(mine:FindFirstChild("Rank", true))).toBe(GOLD)
			top10(x):SetAttribute("YouHighlight", nil)
			run(x, DT)
			t.expect(x.Roster:Inspect().YouGlow.Shown).toBe(false)
			-- 8 players: 8 cards, centred
			for id = 9, 16 do
				x.Store:MarkRemoved(id)
			end
			run(x, 0.8)
			i = x.Roster:Inspect()
			t.expect(i.Count).toBe(8)
			t.expect(#cardsIn(x)).toBe(8)
			t.expect((i.Cards[1].X + i.Cards[8].X) / 2).toBeCloseTo(screenX(963), 0.1)
			x.Roster:Destroy()
			x.Gui:Destroy()
		end)

		-- (2026-10-21 live bug, the lead's playtest) the HUD's show fade (UiScreens.Transitions) drives every part it recorded,
""",
)

out = HERE / "after" / "FinalRoster.spec.lua"
out.write_text(src)
b = out.read_bytes()
h = 0
for c in b:
    h = (h * 31 + c) % 4294967296
print(out.name, len(b), h)
