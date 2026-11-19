"""2026-10-29: lane A 7.5 px lower, under the bigger top 10 (before/Announce.lua -> after/Announce.lua, and the spec).

The top 10's cards grew x1.15 about their centre line (Final.Roster: Roster.Grow); their bottom moved from y 253.7 to
261.2, so the announcement stack's main row moves from top y 253.25 to 260.75 (two rows now end near y 482). (A first
try grew the cards 15 px down and moved this 15 px: a long second line then touched the sniper crosshair's top corner.) Exact single-occurrence
replacements. The template's LaneA is rebaked afterwards (Announce.bake(screen, "LaneA")).
"""
import pathlib

HERE = pathlib.Path(__file__).resolve().parent.parent


def edit(name: str, pairs: list[tuple[str, str]]) -> None:
    src = (HERE / "before" / name).read_text()
    for old, new in pairs:
        n = src.count(old)
        assert n == 1, f"{name}: {n} matches for {old[:80]!r}"
        src = src.replace(old, new)
    out = HERE / "after" / name
    out.write_text(src)
    b = out.read_bytes()
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    print(name, len(b), h)


edit("Announce.lua", [
    (
        """	centre x 966.5, top y 253.25); when another comes, the older one eases (0.3 s, a soft spring) to x0.72 and 85 % into a
""",
        """	centre x 966.5, top y 260.75 since 2026-10-29, 253.25 before); when another comes, the older one eases (0.3 s, a soft spring) to x0.72 and 85 % into a
""",
    ),
    (
        """local A_X, A_TOP = 966.5, 253.25 -- design px: the main row's middle x and its top
-- (2026-10-29, the user's "not so cramped") x1.3 of the 10-22 row (100 px, x0.6 of the KillBanner's 167), the words kept
-- at 30.5 px: two rows now end near y 474, clear of the crosshair (lane B's spot at y 416 is off since 10-22)
""",
        """-- (2026-10-29) the main row's top 7.5 px lower than 253.25: the top 10's cards grew x1.15 about their centre line (the
-- user's "a little bit bigger"; Final.Roster's Roster.Grow), their bottom y 253.7 -> 261.2
local A_X, A_TOP = 966.5, 260.75 -- design px: the main row's middle x and its top
-- (2026-10-29, the user's "not so cramped") x1.3 of the 10-22 row (100 px, x0.6 of the KillBanner's 167), the words kept
-- at 30.5 px: two rows now end near y 482 (474 before the move above); lane B's spot at y 416 is off since 10-22
""",
    ),
])

edit("FinalAnnounce.spec.lua", [
    (
        """			-- at y 253.25 (today's lane A spot, under the top 10); lane B's plate x0.8 with its middle on (960, 452)
""",
        """			-- at y 260.75 (under the top 10; 253.25 until its cards grew x1.15 on 2026-10-29); lane B's plate x0.8 with its middle on (960, 452)
""",
    ),
    (
        """			t.expect(laneA.Position.Y.Scale).toBeCloseTo((253.25 + ROW_H / 2) / 1080, 1e-5)
""",
        """			t.expect(laneA.Position.Y.Scale).toBeCloseTo((260.75 + ROW_H / 2) / 1080, 1e-5)
""",
    ),
    (
        """			t.expect((path(root, "LaneA") :: Frame).Size.Y.Scale).toBeCloseTo(ROW_H / 1080, 1e-5)
			t.expect(root:GetAttribute("Dots") == true).toBe(false)
""",
        """			t.expect((path(root, "LaneA") :: Frame).Size.Y.Scale).toBeCloseTo(ROW_H / 1080, 1e-5)
			t.expect((path(root, "LaneA") :: Frame).Position.Y.Scale).toBeCloseTo((260.75 + ROW_H / 2) / 1080, 1e-5) -- (10-29) under the bigger top 10
			t.expect(root:GetAttribute("Dots") == true).toBe(false)
""",
    ),
])
