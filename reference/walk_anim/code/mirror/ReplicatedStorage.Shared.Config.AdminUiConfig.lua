--!strict
--[[
	AdminUiConfig: the admin command bar's look and motion numbers (AdminController's PanelView and Banner).
	Owner: client helper, admin panel 2026-10-08. CONTRACT.md §1 / §7, PLAN.md §2 (look) and §4 (tweens).

	Every size is in DESIGN pixels of a 1920 x 1080 screen; the panel's canvas UIScale maps them to the real
	screen (min(width / 1920, height / 1080), the UiScale rule every screen uses). Times are seconds.
	Pure data, frozen; requiring it has no side effects.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

return Immutable.deepFreeze({
	Gui = {
		Name = "AdminPanel",
		DisplayOrder = 90, -- above the transition layers (70 / 71), below DebugOverlay (1000)
		DesignWidth = 1920,
		DesignHeight = 1080,
	},

	Font = {
		Family = "rbxasset://fonts/families/BuilderSans.json", -- the game's body font (UIController.Theme)
		Regular = Enum.FontWeight.Medium,
		Selected = Enum.FontWeight.Bold,
	},

	Layout = {
		-- Bubble top below the safe area when no match HUD is showing (lobby, menus).
		Top = 196,
		-- In a match the column starts Gap px under the lowest of these HUD parts (the score bar and the kill
		-- bar), so the scores stay visible. Each path starts at the PlayerGui ScreenGui named Gui.
		FollowHud = {
			Gui = "GameplayHUDScreen",
			Paths = { { "Screen", "Top", "TopBar" }, { "Screen", "Top", "Roster" } },
			Gap = 12,
		},
		MinTop = 8, -- the column never starts higher than this ...
		MaxTop = 420, -- ... or lower than this (design px below the safe area)
		ColumnGap = 10, -- between the banner, the bar and the result feed
	},

	Bubble = {
		Height = 30,
		PaddingX = 12, -- side padding of a pill with a command line in it
		TightPaddingX = 5, -- a lone short word: the reference's ~36 x 30 circle around "fly"
		HintSlack = 6, -- px added to the hint's measured width
		MinWidth = 30, -- a circle when short
		MaxWidth = 760,
		Color = BLACK,
		Transparency = 0.4,
		-- 26, not PLAN's 20: the reference's letters are 1.4x the size Builder Sans draws at 20 ("Kick" 38 x 15
		-- px against 27 x 11), measured on an Edit-mode capture beside reference.png
		TextSize = 26,
		TextColor = WHITE,
		TypedTransparency = 0.15, -- what is being typed
		PrefixTransparency = 0.45, -- the command so far
		HintTransparency = 0.65, -- the next prompt's name
		-- the highlighted command, previewed grey in the empty box (the reference's grey "fly"); with the
		-- box's TextTransparency this reads like the "command so far" grey
		PreviewColor = Color3.fromRGB(185, 185, 185),
		HintFormat = "‹%s›",
		Gap = 5, -- px between the prefix, the typed text and the hint
	},

	List = {
		Gap = 10, -- between the bubble and the list
		Corner = 12,
		Color = BLACK,
		Transparency = 0.4,
		SidePadding = 48, -- width = widest visible name + this
		MinWidth = 132,
		MaxWidth = 420,
		RowHeight = 36,
		MaxRows = 10, -- then the list scrolls (no visible scrollbar)
		TextSize = 26, -- see Bubble.TextSize
		TextColor = WHITE,
		DimTransparency = 0.6, -- rows shown but not usable (a lobby player for a command that needs a body)
		SelectedColor = WHITE,
		SelectedTextColor = Color3.fromHex("#111111"),
	},

	Result = {
		Height = 32,
		PaddingX = 12,
		TextSize = 21, -- PLAN's 17, scaled like the rows
		LineHeight = 26, -- multi-line answers
		Dot = 8,
		DotGap = 8,
		OkColor = Color3.fromHex("#3EE07A"),
		RefusedColor = Color3.fromHex("#FF5A5A"),
		Color = BLACK,
		Transparency = 0.4,
		TextColor = WHITE,
		MaxWidth = 640,
		Hold = 3.5,
		LinesHold = 8,
		MaxLines = 8,
		MaxPills = 4, -- newest on top
		Gap = 6,
	},

	Banner = {
		Color = BLACK,
		Transparency = 0.4,
		Corner = 12,
		PaddingX = 22,
		PaddingY = 10,
		TextSize = 28,
		FromTextSize = 18,
		FromTransparency = 0.45,
		TextColor = WHITE,
		MaxWidth = 900,
		MinWidth = 220,
		Hold = 6, -- seconds, plus PerChar for long text, at most MaxHold
		PerChar = 0.04,
		MaxHold = 12,
		FromFormat = "Announcement from %s",
	},

	TouchButton = {
		Size = 52, -- design px; never under MinPhysical real px
		MinPhysical = 44,
		Margin = 16,
		Text = ">_", -- a command prompt
		TextSize = 26,
	},

	Request = {
		Timeout = 3, -- one command in flight; no answer after this = refused
		CatalogRetry = 5, -- one more catalog pull when none arrived after this
	},

	History = 20, -- Ctrl+Up / Ctrl+Down remembers this many commands

	Tweens = {
		OpenBubble = 0.18, -- UIScale BubbleScaleFrom -> 1 (Back Out) and fade in
		BubbleScaleFrom = 0.85,
		OpenList = 0.22, -- height 0 -> fit (Quint Out) and GroupTransparency 1 -> 0
		RowStagger = 0.015, -- rows fade in this far apart ...
		StaggerRows = 10, -- ... the first this many
		Filter = 0.12, -- list height follows the rows; new rows slide up SlidePx and fade in
		SlidePx = 6,
		Highlight = 0.10, -- the white bar slides to the new row
		Scroll = 0.12, -- CanvasPosition follows the highlight
		BubbleWidth = 0.08,
		NextPrompt = 0.12, -- the taken row pops; old rows slide up and fade; new rows slide in from below
		Pop = 1.06,
		Run = 0.15, -- bubble flash (background Transparency -> FlashTo -> back), list collapses
		FlashTo = 0.1,
		Shake = 0.25, -- refused: x +-6, +-4, +-2 px
		ShakePx = { 6, 4, 2 },
		Close = 0.14, -- reverse of open, Quad In
		ResultIn = 0.15, -- a result drops ResultDrop px and fades in
		ResultDrop = 6,
		ResultOut = 0.3, -- fades out after its hold
		BannerIn = 0.22,
		BannerOut = 0.3,
	},
})
