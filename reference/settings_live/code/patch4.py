def patch(name, edits, out=None):
    src = open("before/" + name + ".lua").read()
    for old, new in edits:
        n = src.count(old)
        assert n >= 1, (name, old[:70], n)
        src = src.replace(old, new)
    open("new/" + (out or name) + ".lua", "w").write(src)
    print("ok", out or name)

SP = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenPolicy"
patch(SP, [
("""	  Transition 70 InkSplatterScreen                                   over everything (InkSplatter drives it)""",
"""	  Settings 57   SettingsScreen (2026-10-10: the SETTINGS panel,       over results and the menu dim (56) at the old
	                UIController Menus' Screens/Settings)               code-built panel's order; frees the cursor, modal
	  Transition 70 InkSplatterScreen                                   over everything (InkSplatter drives it)"""),
("""export type LayerName = "Hud" | "HudText" | "Overlay" | "Menu" | "Popup" | "Results" | "Transition\"""",
"""export type LayerName = "Hud" | "HudText" | "Overlay" | "Menu" | "Popup" | "Results" | "Settings" | "Transition\""""),
("""	Results = { DisplayOrder = 47, Exclusive = false, FreeCursor = true, Modal = true },
""",
"""	Results = { DisplayOrder = 47, Exclusive = false, FreeCursor = true, Modal = true },
	-- (2026-10-10) the SETTINGS panel: where the old code-built panel (InkMenu, settings-only mode) sat
	Settings = { DisplayOrder = 57, Exclusive = false, FreeCursor = true, Modal = true },
"""),
("""	Top5PlayersScreen = { Layer = "Results", Order = 5, Transition = "None" },
""",
"""	Top5PlayersScreen = { Layer = "Results", Order = 5, Transition = "None" },
	-- (2026-10-10) the SETTINGS panel (Menus/Screens/SettingsDesigner); the menu facade plays its own open / back cues
	SettingsScreen    = { Layer = "Settings", Order = 0, Transition = "Pop", OpenSound = false, CloseSound = false },
"""),
])

patch("ServerStorage.Tests.UIKit.UiScreens.spec", [
("-- UIKit/UiScreens (Chat 30): the z-order / transition policy of the 18 designer screens,",
 "-- UIKit/UiScreens (Chat 30): the z-order / transition policy of the 19 designer screens,"),
("""		t.it("has a rule for each of the 18 screens with unique display orders", function()
			-- (weapon showroom, 2026-10-08) + MonetizationPackScreen, GunPreviewScreen; (match end build, 2026-10-09)
			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen
			t.expect(#SCREEN_NAMES).toBe(18)""",
"""		t.it("has a rule for each of the 19 screens with unique display orders", function()
			-- (weapon showroom, 2026-10-08) + MonetizationPackScreen, GunPreviewScreen; (match end build, 2026-10-09)
			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen,
			-- SettingsScreen
			t.expect(#SCREEN_NAMES).toBe(19)"""),
("""		-- appeared): the 18 screens the game binds must all be there with a design size; extra screens are allowed.
		t.it("include the 18 Keys.UiScreens screens, each with a design size (extra designer screens allowed)", function()""",
"""		-- appeared): the 19 screens the game binds must all be there with a design size; extra screens are allowed.
		t.it("include the 19 Keys.UiScreens screens, each with a design size (extra designer screens allowed)", function()"""),
])

patch("ServerStorage.Tests.UIKit.Integration.UiTemplatesLive.spec", [
("""	* UiTemplateService moved StarterGui.UI to ReplicatedStorage.UITemplates at boot: the 18 screens, no""",
"""	* UiTemplateService moved StarterGui.UI to ReplicatedStorage.UITemplates at boot: the 19 screens, no"""),
("""		-- (match end build, 2026-10-09) + the round-end show's three; (2026-10-10) + the Tab leaderboard
		t.expect(report.Screens >= 18).toBe(true)""",
"""		-- (match end build, 2026-10-09) + the round-end show's three; (2026-10-10) + the Tab leaderboard, SETTINGS
		t.expect(report.Screens >= 19).toBe(true)"""),
])

patch("ServerStorage.Tests.UIKit.Contracts.spec", [
("""			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen
			t.expect(screens).toBe(18)""",
"""			-- + MVPWinnerScreen, JudgingMeterScreen, Top5PlayersScreen; (2026-10-10) + LeaderboardQuestsScreen,
			-- SettingsScreen
			t.expect(screens).toBe(19)"""),
])
