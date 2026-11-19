#!/usr/bin/env python3
"""Live leaderboard on Tab (2026-10-10): the existing specs that pin the screen count, the bind order, the Map key."""
import pathlib
import sys

HERE = pathlib.Path(__file__).parent


class Patch:
    def __init__(self, name: str, out: str):
        self.name = name
        self.out = out
        self.src = (HERE / "received" / f"{name}.lua").read_text()

    def sub(self, old: str, new: str, count: int = 1):
        found = self.src.count(old)
        if found != count:
            sys.exit(f"{self.name}: expected {count} x {old[:80]!r}, found {found}")
        self.src = self.src.replace(old, new)

    def save(self):
        (HERE / f"{self.out}.lua").write_text(self.src)
        print("ok", self.out, len(self.src))


# UIKit/UiScreens.spec: 17 -> 18
p = Patch("UiScreensSpec", "UiScreens.spec")
p.sub("the z-order / transition policy of the 17 designer screens", "the z-order / transition policy of the 18 designer screens")
p.sub(
    """		t.it("has a rule for each of the 17 screens with unique display orders", function()
			-- (weapon showroom, 2026-10-08) + MonetizationPackScreen, GunPreviewScreen; (match end build, 2026-10-09)
			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen
			t.expect(#SCREEN_NAMES).toBe(17)
""",
    """		t.it("has a rule for each of the 18 screens with unique display orders", function()
			-- (weapon showroom, 2026-10-08) + MonetizationPackScreen, GunPreviewScreen; (match end build, 2026-10-09)
			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen
			t.expect(#SCREEN_NAMES).toBe(18)
""",
)
p.sub(
    """appeared): the 17 screens the game binds must all be there with a design size; extra screens are allowed.
		t.it("include the 17 Keys.UiScreens screens, each with a design size (extra designer screens allowed)", function()
""",
    """appeared): the 18 screens the game binds must all be there with a design size; extra screens are allowed.
		t.it("include the 18 Keys.UiScreens screens, each with a design size (extra designer screens allowed)", function()
""",
)
p.save()

# UIKit/Contracts.spec: 17 -> 18
c = Patch("UIKitContracts", "Contracts.spec")
c.sub(
    """			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen
			t.expect(screens).toBe(17)
""",
    """			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen
			t.expect(screens).toBe(18)
""",
)
c.save()

# UIKit/Integration/UiTemplatesLive.spec: >= 18
u = Patch("UiTemplatesLive", "UiTemplatesLive.spec")
u.sub("boot: the 17 screens, no", "boot: the 18 screens, no")
u.sub(
    """		t.expect(report.Screens >= 17).toBe(true) -- (match end build, 2026-10-09) + the round-end show's three
""",
    """		-- (match end build, 2026-10-09) + the round-end show's three; (2026-10-10) + the Tab leaderboard
		t.expect(report.Screens >= 18).toBe(true)
""",
)
u.save()

# Hud/DeathFlow.spec: the leaderboard binds last
d = Patch("DeathFlowSpec", "DeathFlow.spec")
d.sub(
    """			SCREENS.Top5PlayersScreen,
			SCREENS.MapVotingScreen,
		}
""",
    """			SCREENS.Top5PlayersScreen,
			SCREENS.MapVotingScreen,
			SCREENS.LeaderboardQuestsScreen, -- (2026-10-10) the Tab leaderboard
		}
""",
)
d.sub(
    """				"bind:" .. SCREENS.MapVotingScreen,
			})
""",
    """				"bind:" .. SCREENS.MapVotingScreen,
				"bind:" .. SCREENS.LeaderboardQuestsScreen, -- (2026-10-10)
			})
""",
)
d.save()

# Hud/HudPolish.spec: the map card shows M (Tab holds the leaderboard)
h = Patch("HudPolishSpec", "HudPolish.spec")
h.sub(
    """			screen:Step(frameFor("KeyboardMouse", 1))
			t.expect(screen:Inspect().MapKey).toBe("TAB")
""",
    """			screen:Step(frameFor("KeyboardMouse", 1))
			-- (2026-10-10, user request) the map is on M only: Tab holds the leaderboard
			t.expect(screen:Inspect().MapKey).toBe("M")
""",
)
h.save()

# Hud/HudScreens.spec: no Leaderboard shortcut on a pad (keyboard only for now)
s = Patch("HudScreensSpec", "HudScreens.spec")
s.sub(
    """			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("VIEW")
""",
    """			-- (2026-10-10) the leaderboard is keyboard only for now: no shortcut on a pad (VIEW holds the map)
			t.expect(view.Hints["KeyBar.LeaderboardShortcut.LeaderboardKey"]).toBe("(hidden)")
""",
)
s.save()

# InputCamera/InputProcessor.spec: the map is held with M (Tab is no longer bound)
i = Patch("InputProcessorSpec", "InputProcessor.spec")
i.sub("Enum.KeyCode.Tab", "Enum.KeyCode.M", 6)
i.save()

# CrossPlatform/TouchParity.spec: the same
t = Patch("TouchParitySpec", "TouchParity.spec")
t.sub('like holding Tab", function()', 'like holding M", function()')
t.sub("Enum.KeyCode.Tab", "Enum.KeyCode.M", 2)
t.save()
