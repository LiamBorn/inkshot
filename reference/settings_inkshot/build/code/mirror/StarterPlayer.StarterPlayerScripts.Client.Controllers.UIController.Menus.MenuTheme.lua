--!strict
--[[
	MenuTheme — design tokens for the menus (presentation only). Colours and fonts extend the HUD's
	Theme so menus and HUD read as one product: near-black purple panels, chunky Fredoka One display
	type with dark outlines, Builder Sans body text, a lime primary accent and a magenta secondary
	(INKWAVE's menu look, GAMEPLAY.md §7). Sizes are design pixels on the 1920x1080 canvas (touch:
	1600x760), scaled like the HUD (UIController/Layout).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)
local Theme = require(script.Parent.Parent.Theme)

return Immutable.deepFreeze({
	Color = {
		Ink = Theme.Color.Ink,
		InkSoft = Theme.Color.InkSoft,
		InkLine = Theme.Color.InkLine,
		Outline = Theme.Color.Outline,
		White = Theme.Color.White,
		Muted = Theme.Color.Muted,
		Dim = Theme.Color.Dim,
		Gold = Theme.Color.Gold,
		Danger = Theme.Color.Danger,
		Accent = Color3.fromRGB(178, 240, 44), -- lime (primary buttons, XP, focus splats)
		AccentDeep = Color3.fromRGB(92, 150, 12),
		Accent2 = Color3.fromRGB(226, 44, 214), -- magenta (secondary highlights)
		Accent2Deep = Color3.fromRGB(120, 20, 118),
		Good = Color3.fromRGB(96, 226, 120),
		Scrim = Color3.fromRGB(12, 9, 20),
	},

	Font = {
		Display = Theme.Font.Display,
		Body = Theme.Font.Body,
		BodyHeavy = Theme.Font.BodyHeavy,
		BodyMedium = Theme.Font.BodyMedium,
	},

	-- ScreenGui display orders: above the HUD (4 / 6), touch controls (7) and HUD overlay (30).
	DisplayOrder = {
		Backdrop = 38,
		Menu = 40,
		Status = 45, -- queue panel + toasts (also over the results screen)
		Transition = 60,
	},

	Size = {
		Margin = 72, -- screen edge to content (desktop)
		MarginCompact = 36,
		NavWidth = 520,
		NavHeight = 84,
		NavGap = 14,
		PrimaryHeight = 112,
		Title = 96, -- screen titles (authored at <= 100, scaled up with UIScale when bigger)
		Body = 24,
		Small = 19,
		Corner = 22,
		Stroke = 3,
		FocusStroke = 5,
		FocusScale = 1.05,
		RowHeight = 86,
	},

	Time = {
		Enter = 0.32, -- screen entrance
		Stagger = 0.035, -- per element
		Hover = 0.12,
		ToastHold = 2.6,
		ToastFade = 0.3,
		WipeIn = 0.38,
		WipeOut = 0.45,
	},

	-- INKWAVE-style tilts for stacked menu buttons (degrees).
	Tilts = { -1.6, 1.1, 1.2, -0.9, 1.3, -1.1, 0.9 },
})
