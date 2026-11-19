--!strict
--[[
	Theme — HUD design tokens (presentation only; gameplay numbers live in Shared/Config).

	Every size is in DESIGN PIXELS on the 1920x1080 reference canvas; the HUD canvas is scaled to the
	real viewport by Layout.computeScale (phone -> 4K). Proportions were measured from the INKWAVE
	gameplay footage (Documentation/GAMEPLAY.md §7) and the HUD table in
	Reference/INKWAVE_Systems.md §9. Team colours are NOT here: they come from ReplicatedStorage.Teams /
	PaintOwners at runtime (the values below are only fallbacks).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)

local BUILDER_SANS = "rbxasset://fonts/families/BuilderSans.json"

return Immutable.deepFreeze({
	Color = {
		Ink = Color3.fromRGB(24, 20, 34), -- pill / panel fill (near-black purple)
		InkSoft = Color3.fromRGB(42, 36, 58),
		InkLine = Color3.fromRGB(70, 62, 92),
		Outline = Color3.fromRGB(16, 12, 24), -- chunky text outlines
		White = Color3.fromRGB(255, 255, 255),
		Muted = Color3.fromRGB(190, 182, 208),
		Dim = Color3.fromRGB(128, 120, 148),
		Dead = Color3.fromRGB(84, 78, 98), -- splatted roster badge
		Yellow = Color3.fromRGB(255, 226, 64), -- last-minute timer digits
		LastMinute = Color3.fromRGB(64, 28, 100), -- last-minute timer pill
		Danger = Color3.fromRGB(238, 42, 70), -- final-ten timer, low ink, damage
		DangerSoft = Color3.fromRGB(255, 120, 132),
		Gold = Color3.fromRGB(255, 198, 46),
		Silver = Color3.fromRGB(196, 204, 222),
		Bronze = Color3.fromRGB(222, 142, 84),
		Neutral = Color3.fromRGB(150, 150, 168),
		AlphaFallback = Color3.fromRGB(178, 240, 44), -- lime
		BravoFallback = Color3.fromRGB(214, 38, 206), -- magenta
		Shadow = Color3.fromRGB(0, 0, 0),
	},

	Font = {
		Display = Font.fromEnum(Enum.Font.FredokaOne), -- numbers, banners, names
		Body = Font.new(BUILDER_SANS, Enum.FontWeight.Bold),
		BodyHeavy = Font.new(BUILDER_SANS, Enum.FontWeight.ExtraBold),
		BodyMedium = Font.new(BUILDER_SANS, Enum.FontWeight.Medium),
	},

	-- Display orders of the three HUD ScreenGuis (menus of Chat 27 should sit above Overlay).
	DisplayOrder = {
		Fx = 4, -- full-screen ink / vignettes (behind the HUD)
		Hud = 6, -- gameplay HUD
		Overlay = 30, -- judging + results
	},

	Size = {
		Margin = 28,
		TopMargin = 18,

		TimerWidth = 184,
		TimerHeight = 84,
		TimerText = 60,
		RosterBadge = 60,
		RosterGap = 16,
		RosterToTimer = 22,

		OrbDiameter = 140,
		OrbStroke = 5,
		ReadyPillWidth = 190,
		ReadyPillHeight = 52,
		PointsPillHeight = 38,
		PointsText = 28,

		FeedHeight = 40,
		FeedGap = 8,
		FeedText = 20,
		FeedMaxWidth = 440,

		CrosshairRing = 30,
		CrosshairStroke = 3,
		InkTankWidth = 22,
		InkTankHeight = 96,
		InkTankOffset = 70, -- right of the crosshair (roller 100, charger 86)

		MinimapWidth = 150, -- portrait: long side 14.5u, 2.2u inset (INKWAVE_Systems.md §9)
		MinimapHeight = 278,
		MinimapInset = 42,

		CalloutText = 88,
		BannerText = 150,
		CountdownText = 190,
		PromptText = 24,
		PromptHeight = 46,

		DeathName = 92,
		DeathCircle = 124,
	},

	-- Animation timings (seconds). Reference: INKWAVE_Systems.md §3, §4.3, §9.
	Time = {
		CalloutHold = 2.4, -- centre call-outs (2.4 s animation in INKWAVE)
		BannerHold = 1.6,
		CountdownHold = 1.0, -- each final-ten number is a 1 s pop
		FeedLifetime = 4.2,
		KillCardHold = 2.2,
		AssistCardHold = 1.7,
		AllyPingHold = 3.0,
		AllyPingFade = 0.6,
		DamageArcHold = 1.0,
		DamageArcFade = 0.6,
		HitMarkerHold = 0.22,
		HitStreakWindow = 0.55,
		InkIdleFade = 1.4,
		CantAffordFlash = 1.2,
		SpecialPromptDelay = 2.0,
		PaintHintDuration = 8.0,
		FloodSurge = 0.24,
		FloodHold = 0.5,
		FloodRecede = 0.55,
		IrisStart = 0.1,
		IrisEnd = 0.86,
		TimesUpHold = 2.6,
	},
})
