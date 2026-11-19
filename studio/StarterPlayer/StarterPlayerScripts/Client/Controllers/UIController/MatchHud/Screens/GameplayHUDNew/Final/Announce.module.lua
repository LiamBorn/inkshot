--!strict
--[[
	GameplayHUDNew.Final.Announce (2026-10-21, FinalGameplayHUD build, announce piece; reference/final_gameplay_hud/PLAN.md §7
	N1-N9, "Colours (you, 10-21)", D9 D10 D12 D13 D14 D23 D27 D30; build/CONTRACT.md; record build/announce/CHANGES.md):
	the Final HUD's announcements, ported from the plan's preview (preview/src/final.js: annPush, startAnn, stepAnn,
	renderAnn, abPush, renderCountdown), the motion of final_streaks.mp4 and final_abilities.mp4.

	Lane A, the announcement stack (2026-10-22, the user: "Replace the notification/announcement line with this one (See
	Image)", the kill banner; "Everything that showed within the orange notification/announcement have it be put within
	the new one"; "If there is more than 1 announcement that gets shown have it successfully have a smooth tweening effect
	so it doesn't take up too much of the players screen"). Every line is a row on the kill banner's lime slime: HudCallouts'
	KillBanner slash (cut in three, so a longer line stretches its middle and the splashy ends keep their shape), the words
	tilted with the band like the banner's title, white FredokaOne with a dark outline and a dark drop, at least 30.5 px
	(Figma; the user's "a little bit bigger", 10-22). Coloured words (D30): a player's name in their ink, a team word in
	that team's ink, YOUR FLAG in yours, the streak number and 1ST in gold; the rest white. A coloured word that would blend
	into the lime (an OKLab distance under 0.2 from the plate's ink: a lime name, lemon, mint, the gold) is drawn in a
	darker shade of its ink, the gold turned toward amber, its dark outline kept (readableInk / onPlate).
	  "<NAME> IS ON A <N> SPLAT STREAK"  every player, every 5 splats in a row (D9; yours too, D10): the record's Streak
	                                     (the Store's Streak field), else MatchHud's KillFeats (options.feats)
	  "<NAME> TOOK 1ST!"                 a splat that puts someone first in the top 10's order (kills, deaths, assists,
	                                     name); at most one every 6 s, none in the match's first 20 s (D12)
	  the CTF flag lines                 today's call-out texts in capitals: "PINK TOOK YOUR FLAG!" ... (N9)
	  the kill banner's lines            the viewer's feats (Models/KillFeats: Double Splat, Revenge, ...), in their own
	                                     words: on a Final template HudCallouts hands its banner lines over (KillLine)
	The stack (the lead's numbers, 10-22): the newest line lands at the main spot under the top 10 (today's lane A spot:
	centre x 966.5, top y 253.25); when another comes, the older one eases (0.3 s, a soft spring) to x0.72 and 85 % into a
	second row just under it, the stack about 1.7 rows tall. Two rows at most: a third pushes the oldest out (it dries
	away where it is). Each line keeps its own hold, then dries; the second row eases back up when the main one leaves.
	Lines that come together land 0.5 s apart. Flags 4 > yours 3 (your streak, your kill-banner lines) > other streaks 2
	= a new 1st 2: a line lands on top unless the main row outranks it (then it takes the second row); one outranked by
	both rows waits. Four wait at most (one splat can earn four feats), each dropped after 5 s behind other plate lines
	(12 s in all). Lines start only while the HUD shows (not under the big map).
	Motion (HudCallouts' Splat motion: InkSplat at 1/4 speed): a row lands as a splat turning into its tilt (x0.2 ->
	x1.12 -> x1, from 18 deg), its droplets fly as it hits, the words stamp (from x1.6), it holds still, then dries
	(x0.85 while fading). A chain line (Double -> Triple Splat) takes over the chain line up: a punch, a fresh stamp, its
	hold starts over and it moves to the main row. GooFx = false (D26): no droplets.
	(2026-10-29, the user: "Scale the announcement/notification bar with the text inside to make it look not so cramped",
	"Also remove the little dots around the announcement/notification bar") A row is 130 px tall (x1.3 of the 10-22 row;
	the words stay 30.5 px) with 34 px of the band kept clear beside its words (10 before), so the words sit with room on
	the lime and a longer line stretches the slash further. No dots: the slash is drawn from its clean copy (the four
	droplets baked into the KillBanner's picture taken out: SlashArt.Clean) and the rows throw no droplets. Screen.Announce's
	Dots attribute = true brings both back (the dotted picture, the spray); missing or false = none.
	(2026-11-09, the user: "Look "GameplayShowcase" and reimport & implement ... 3. Announcement/Notification", "Tween, Animate,
	and add effects"; record reference/gameplay_showcase/build/CHANGES.md) Screen.Announce attribute Look = "Splat" (the live
	template) draws each row as the Figma Announcement/notication (GameplayShowcase 1874:392): Body > Left, Middle, Right (the
	straight lime Panel cut in three, so a longer line stretches its middle), SplatLeft / SplatRight on its two ends, Sheen;
	the words white FredokaOne, 55 Figma px, a 5 px black outline, no drop (no LineShadow), tilted with the band (-4.24 deg, less
	on a long row). Everything above still holds (the stack, the queue, coloured words, the landing, stamp, punch, drying). On
	top of it (stepSplat; numbers in Announce.Splat; Announce.bakeSplat makes the parts): the ends burst in one after the other
	with a twist, the band flashes white as it hits, a shine runs along it, the ends breathe while it holds and shrink first
	when it dries, and a chain line bursts them again. The second row is x0.6, 0.643 rows lower, so two rows still end near
	y 474, clear of the crosshair. No Look (or "Slash"): the 2026-10-29 rows.
	(2026-11-10, the user: "add a little giggle tween animation to it when it pops up") a Splat row giggles as it hits: a
	quick wobble left and right that dies away in 0.75 s, swelling a little at each tilt (Announce.giggle; numbers in
	Announce.Splat.Giggle), again on a chain take-over. Screen.Announce's Giggle attribute false turns it off.
	Lane B, the ability banner (N8, D13 / D14): "<Ability> ready!" when the special or the grenade comes off its lock
	(spawn locks too): the icon in a dark circle ringed in its rarity's ink, the name in its rarity's gradient, the key
	cap, on the coin line's orange goo plate at x0.8 with its middle on (960, 452). It replaces the SpecialPrompt pill
	(HudCallouts shows no pill on a Design = "Final" template). (2026-10-22, the user: "Just remove this ability
	Notification announcement") OFF by default: no banner and no queue unless Screen.Announce's AbilityBanner attribute
	is true (the switch brings today's banner back; its parts stay in the template, hidden). It moves as one unit with its words, icon and key cap: a
	gentle pop (x0.7 -> 1.04 -> 1), a small wiggle as it lands, its droplets nudging out, 1.7 s, then a dry-away; a newer
	banner cuts the one showing short and starts once that has dried away.

	The spot (D23): the stack shares today's Callout / KillBanner spot and the countdown ring, through attributes on the
	Screen frame (HudCallouts writes its side on a Final template):
	  SpotCallout / SpotBanner / SpotCountdown   (HudCallouts) a call-out shows, a kill-banner line shows (only when it
	                                             draws its own banner), the last-10-s countdown runs
	  SpotPlate / SpotPlateFlag                  (here) a row is up until it has dried away; one of them is a flag line
	  AnnounceStack / AnnounceStackInbox         (here / HudCallouts) the stack is bound: HudCallouts appends its banner
	                                             lines ("kind \t now \t text", one a line) instead of showing them
	A line waits while a call-out shows; a kill-banner line or the countdown holds every line but a flag line; a call-out
	or the countdown cuts every row but a flag row (one a call-out cut within 0.8 s shows again after). The ring waits
	while a row is up.

	Tree (CONTRACT.md "Template tree"): the Final template's own parts (baked by Announce.bake), else built here at runtime
	(Archivable = false, attribute AnnounceRuntime) when the template has none:
	  Screen.Announce   LaneA > Unit (PlateScale) > Stretch > Plate > Body (Left, Middle, Right: the slash), Drop1-Drop5;
	                            Unit > LineShadow, Line (RichText; each a SlamScale for the stamp). The stack's other rows
	                            are runtime copies of Unit (Unit2-Unit4, made at rest, destroyed with the binder).
	                    LaneB > Unit (PlateScale) > Plate > Body, Drop1-Drop5;  Unit > Icon (PopScale; Ring, Disc, Image),
	                    Shadow, NameEdge, AbilityName (tier UIGradient; never "Name": a child named after a property
	                    hides behind it), Rest, Key (PopScale; Cap, Drop, Label)
	The slash is the KillBanner's (its Slash picture; the bake copies the banner's picture, title font, colours and tilt);
	lane B's goo pictures are Announce.Art (the import's build/import/assets.json "art": GooPlate, GooDrop1-5).
	Screen fades (UiScreens.Transitions records every part's look when the HUD's show / hide starts, drives it toward
	invisible and writes the recorded look back when it ends): the parts' authored looks are captured once, at rest (at
	bind, or the first Step with no transition running; lines wait until then), and a shown row writes its looks every
	frame, never from a cache, following the screen's own visibility while a transition runs. So neither a capture taken
	mid-fade nor a write-back can leave a row invisible (the top-10 cards' bug, 2026-10-21).

		Announce.new({ screen, store, gui, feats? }) -> Announce
		Announce.bake(screen, only?) -> Frame        the tree as a template's own, editable parts ("LaneA" / "LaneB": one)
		:OnEvent(name, payload, now)                 "Notify" CTF flag banners (Kind "Banner", Data.Id "Flag...")
		:KillLine(text, kind, now)                   a kill-banner line (HudCallouts' inbox lands here)
		:AbilityReady(key, abilityId, tier?, now)    the X / G slot came off its lock (nothing unless AbilityBanner)
		:Step(frame, info)                           frame { Now, Device? }, info { Visible?, MapOpen? }
		:Reset()   :Inspect()   :Destroy()
	Pure helpers (specs): Announce.streakLine, firstLine, flagLine, fitLine, readableInk, onPlate, contrast, bannerLayout,
	abilityName, leaderOf, shadowMarkup.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local function optional(node: Instance?): any
	if node == nil or not node:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, node)
	return if ok then value else nil
end

local MatchHudFolder = script:FindFirstAncestor("MatchHud") :: Instance
local Goo = require(script.Parent:FindFirstChild("Goo") :: ModuleScript)
local UIController = MatchHudFolder.Parent :: Instance
local Fade = require((UIController:FindFirstChild("UI") :: Instance):FindFirstChild("Fade") :: ModuleScript)
local KeyHints: any = optional(MatchHudFolder:FindFirstChild("KeyHints"))
local WeaponIcon: any = optional(MatchHudFolder:FindFirstChild("WeaponIcon"))
local Models = MatchHudFolder:FindFirstChild("Models")
local KillBarModel: any = optional(if Models ~= nil then Models:FindFirstChild("KillBarModel") else nil)
local Catalog: any = optional(UIController:FindFirstChild("Catalog"))
local UiScreensFolder = (UIController.Parent :: Instance):FindFirstChild("UiScreens")
local Transitions: any = optional(if UiScreensFolder ~= nil then UiScreensFolder:FindFirstChild("Transitions") else nil)
local ItemRarity: any = (function(): any
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local config = if shared ~= nil then shared:FindFirstChild("Config") else nil
	return optional(if config ~= nil then config:FindFirstChild("ItemRarity") else nil)
end)()
-- (2026-10-22) the kill banner's motion (HudCallouts' Splat motion) and the reduced-motion switch, from Client.UI
local ClientUI = ((UIController.Parent :: Instance).Parent :: Instance):FindFirstChild("UI") :: Instance
local InkSplat: any = require(ClientUI:FindFirstChild("InkSplat") :: ModuleScript)
local UiFx: any = optional(ClientUI:FindFirstChild("UiFx"))

local Announce = {}
Announce.__index = Announce

-- timing (PLAN §7 N1-N3, N8 and the queue rules; the preview's startAnn / stepAnn / abPush)
Announce.Hold = 2.2 -- (N2) s a line holds once landed (2026-10-22: from the end of its landing, like the kill banner's)
Announce.FlagHold = 2.4
Announce.KillHold = 1.55 -- s a kill-banner line holds once landed (HudCallouts.BannerHold)
Announce.BannerHold = 1.7 -- (N8)
Announce.MinShow = 0.8 -- s a line shows at least before a newer one pushes it out of the stack
Announce.QueueMax = 4 -- (one splat can earn four feats)
-- (2026-10-22, the lead) the stack: an older row eases into the second row in StackMove s; lines start StackGap s apart
Announce.StackMove = 0.3
Announce.StackGap = 0.5
Announce.QueueLife = 5 -- s a waiting line may spend behind other lines on the plate before it is dropped
-- (lead, 2026-10-21: a 5-splat streak line was lost behind a run of kill-banner lines) time behind a call-out, a
-- kill-banner line, the countdown or a hidden HUD doesn't count toward QueueLife; a line waits WaitMax s at most in all
Announce.WaitMax = 12
Announce.BannerFree = 0.35
Announce.StreakStep = 5 -- (N4) every 5 splats in a row
Announce.FirstGap = 6 -- (D12) s between two "took 1st" lines
Announce.FirstQuiet = 20 -- (D12) none in a match's first 20 s
Announce.Priority = table.freeze({ Flag = 4, Mine = 3, Streak = 2, First = 2 }) -- (a kill-banner line: Mine)
-- (N9) today's call-out texts (GameplayHUDNew.FlagRest), shown in capitals after the team word
Announce.FlagRest = {
	FlagTaken = { Mine = "Took Your Flag!", Other = "Took The Flag!" },
	FlagCaptured = "Captured The Flag!",
	FlagDropped = "Dropped The Flag!",
	FlagReturned = "Flag Returned!",
}
-- The goo plate's pictures (build/import/assets.json "art": GooPlate = the coin line's plate alone, Group 516 without
-- its droplets, coin or text; GooDrop1-5), drawn at 2.5 px per design px: Size = each picture's size in design px, its
-- top-left 1 px up and left of its Figma layer's. An empty Image = a native orange stand-in. The plate stretches as a
-- whole, as the approved videos show (the Figma Announcement is the coin plate stretched x1.935 / x1.112, splashy ends
-- included), not as a 9-slice.
Announce.Art = {
	Body = { Image = "rbxassetid://74374829457671", Size = { 348.8, 83.2 } },
	Drops = {
		{ Image = "rbxassetid://82861791667539", Size = { 22, 19.2 } },
		{ Image = "rbxassetid://99192177124592", Size = { 16.8, 11.2 } },
		{ Image = "rbxassetid://78665537462969", Size = { 15.2, 12 } },
		{ Image = "rbxassetid://106375472555456", Size = { 15.2, 11.2 } },
		{ Image = "rbxassetid://84958567114631", Size = { 16.8, 12.8 } },
	},
}

local WHITE = Color3.new(1, 1, 1)
local OUTLINE = Color3.fromRGB(10, 10, 18) -- #0A0A12
local DISC = Color3.fromRGB(8, 8, 11) -- #08080B (the icon's dark circle)
local KEY_INK = Color3.fromRGB(28, 23, 51) -- #1C1733
local KEY_DROP = Color3.fromRGB(93, 86, 126) -- #5D567E
local KEY_LOW = Color3.fromRGB(222, 218, 240) -- #DEDAF0
local GOO_LIGHT, GOO_DEEP = Color3.fromRGB(255, 196, 58), Color3.fromRGB(255, 120, 18) -- the stand-in's orange
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
-- (2026-11-18, FinalV5 D29; reference/gameplay_ui_build/hud/CHANGES.md) the font the parts built here take: the template's
-- own (its KillBanner title's, read by build / bakeSplat), FONT without one. The words are measured in the bound row's font
-- (Announce.fontOf): a Luckiest Guy template (FinalV5) lays its rows out in Luckiest Guy, FinalV4 in FredokaOne
local buildFont = FONT
local FIGMA_TEXT = 1.155 -- Roblox FredokaOne TextSize per Figma Fredoka Bold px (measured 2026-10-02)
local RUNTIME = "AnnounceRuntime" -- every instance built here carries it

-- design px (1920 x 1080)
local DESIGN = Vector2.new(1920, 1080)
-- the coin line's goo plate (Group 516): its 354 x 89 box, its middle, its layers { x, y, w, h }: the plate and five droplets
local GOO = Vector2.new(354, 89)
local GOO_MID = Vector2.new(177, 49)
local GOO_PLATE = { 0, 9, 346.59, 80.1 }
local GOO_DROPS = { { 45, 0, 20, 16.81 }, { 101, 15, 14.07, 8.9 }, { 128, 66, 12.59, 9.89 }, { 255, 22, 12.59, 8.9 }, { 340, 42, 14.07, 10.88 } }
local ART_OFFSET = -1 -- design px: each picture's top-left sits 1 px up and left of its layer's
-- lane A (2026-10-22, the user: "Replace the notification/announcement line with this one (See Image)"): the stack's rows
-- on the kill banner's lime slime (HudCallouts' KillBanner: its Slash picture, its Title turned -4.47 deg with the band,
-- white FredokaOne, a 3.4 px #0A0712 outline and a dark drop 3.4 px down at its size), the main row under the top 10 at
-- today's lane A spot. A row is ROW_H tall; the slash is cut in three (CUT_PX), so a longer line stretches the
-- middle and the splashy ends keep their shape. Art numbers are the source picture's (1182 x 398, gameplay_polishing_export
-- Slash.png); SLASH_PX is the picture as Roblox stores it (1022 x 344, measured 2026-10-22), for the slices' ImageRects
-- (another picture in the template's Slash wants its own SLASH_PX / CUT_PX).
local A_X, A_TOP = 966.5, 253.25 -- design px: the main row's middle x and its top
-- (2026-10-29, the user's "not so cramped") x1.3 of the 10-22 row (100 px, x0.6 of the KillBanner's 167), the words kept
-- at 30.5 px: two rows now end near y 474, clear of the crosshair (lane B's spot at y 416 is off since 10-22)
local ROW_H = 130 -- design px: a row's height
local SLASH = Vector2.new(1182, 398)
local SLASH_PX = Vector2.new(1022, 344)
-- (2026-10-29, the user: "remove the little dots around the announcement/notification bar") the KillBanner's Slash with its
-- four baked droplets taken out (build/announce/roomy/art/SlashClean.png, 1022 x 344 like the stored original); the rows
-- draw it in place of the dotted picture unless Screen.Announce's Dots is true (slashImage)
local SLASH_ART = "rbxassetid://73709505667928" -- the clean slash
local SLASH_DOTS = "rbxassetid://85428065472457" -- the KillBanner's Slash as drawn, with its droplets
local CUT_PX = Vector2.new(285, 735) -- SLASH_PX x where the ends meet the middle (art x 330 / 850)
local TEXT_EDGE = Vector2.new(150, 1030) -- art x: the band's straight run, where the words sit
local BAND_RISE = 85 -- art px the band's middle rises across TEXT_EDGE (its 5.5 deg slope as drawn)
local ROW_UNIT = ROW_H / SLASH.Y -- design px per art px
local ROW_W = SLASH.X * ROW_UNIT -- design px: a row as drawn (296.98)
local ROW_ENDS = ROW_W - (TEXT_EDGE.Y - TEXT_EDGE.X) * ROW_UNIT -- design px of a row beside the band's straight run
local LEFT_W, RIGHT_W = CUT_PX.X / SLASH_PX.X * ROW_W, (SLASH_PX.X - CUT_PX.Y) / SLASH_PX.X * ROW_W -- design px: the ends
-- the KillBanner's Title: its middle as a share of the slash's box (0.5097, 0.603 of the banner, whose slash is 1.0102
-- of its height) and its turn
local TITLE = { X = 0.509654522, Y = 0.603046298 / 1.0101523, Turn = -4.47 }
local A_SIZE, A_MIN = 30.5, 24.4 -- Figma px: the words (smaller only in a row wider than A_MAX_W)
local A_PAD = 34 -- design px kept between the words and the ends of the band's straight run (10 before 2026-10-29)
local A_MAX_W = 1200 -- design px
local A_OUTLINE, A_DROP = 2.5, 2.6 -- px: the words' outline and their dark drop (the KillBanner's 3.4 at its size)
local SHADOW_INK = Color3.fromRGB(10, 7, 18) -- #0A0712, the KillBanner's dark
local BANNER_INK = Color3.fromRGB(158, 232, 32) -- the slash's green (the KillBanner's InkColor attribute wins)
local MIN_CONTRAST = 0.2 -- the OKLab distance a coloured word keeps from the plate's ink
-- the stack (the lead's numbers): the second row x0.72, 85 %, its middle 0.84 rows under the main row's
local ROW2_SCALE, ROW2_ALPHA, ROW2_DY = 0.72, 0.85, 0.84
local ROWS = 4 -- rows drawn at most: two in the stack, two drying away
-- (2026-11-09, GameplayShowcase) the Splat look's numbers: design px in the band's own (untilted) frame. The art is the import's
-- Kit (reference/gameplay_showcase_figma_export/kit_cut): Panel1000 (stored 1000 x 138), SplatLeft / SplatRight, all white, tinted
-- with the lane's InkColor
Announce.Splat = table.freeze({
	Look = "Splat",
	RowW = 720, -- a row's box: the band and its splats (the splats' empty corners may run past it)
	RowH = 140,
	PanelW = 518.93, -- the band as drawn
	PanelH = 70,
	PanelBoxW = 521, -- its picture's box (1 px margins)
	PanelBoxH = 72,
	PicPx = Vector2.new(1000, 138), -- the Panel picture as stored
	CutPx = Vector2.new(120, 880), -- stored picture x where the ends meet the stretching middle
	Size = 55, -- Figma px: the words
	MinSize = 34, -- smaller only in a row wider than MaxW
	Pad = 61, -- design px between the words and each end of the band (DOUBLE SPLAT's 396.5 px gives the drawn 519 px band)
	MaxW = 1200,
	Outline = 5,
	Tilt = -4.236,
	SplatBox = 288, -- the splat pictures' square box
	SplatLeft = Vector2.new(-21.31, 7.49), -- its centre from the band's left end (x) and centre line (y)
	SplatRight = Vector2.new(21.76, 8.17), -- from the band's right end
	Text = Vector2.new(2.36, 2.22), -- the words' centre from the band's centre
	Ink = Color3.fromRGB(174, 241, 25), -- #AEF119
	Spot = Vector2.new(960.5, 335), -- the band's centre on screen, under the top 10
	Row2Scale = 0.6,
	Row2Alpha = 0.85,
	Row2Dy = 0.643,
	-- (2026-11-10) the giggle as a row hits (Announce.giggle): a quick wobble that dies away
	Giggle = table.freeze({
		Length = 0.75, -- s from the hit
		Hz = 5, -- wobbles a second
		Turn = 7.5, -- degrees either way at the start (a long row turns less, as its landing does); 4.5 until 11-10's "a bit bigger"
		Grow = 0.08, -- it swells this much at each tilt; 0.05 until 11-10's "a bit bigger"
		Ease = 0.05, -- s it eases in over
	}),
	Art = table.freeze({
		Panel = "rbxassetid://112696701345644",
		SplatLeft = "rbxassetid://70566078588928",
		SplatRight = "rbxassetid://109618590879730",
	}),
})
-- (2026-11-10) The giggle `t` s after a Splat row hits: its extra turn (degrees) and size (x). A quick wobble left and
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
local BANNER_LAND = { From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 18 }
local TITLE_AT = 0.06 -- plan s: the words stamp this long after a row starts
local DROPS_AT = 0.03 -- plan s: its droplets fly as it hits
local DROPS = { Count = 5, Distance = { 0.08, 0.35 }, Size = { 12, 26 }, Hold = 0.45 } -- HudCallouts' spray, on Drop1-5
local STACK, INBOX = "AnnounceStack", "AnnounceStackInbox" -- the Screen's attributes (HudCallouts' hand-over)
-- (2026-10-22, the user: "Just remove this ability Notification announcement") lane B's switch on Screen.Announce:
-- true brings the ability banner back; missing or false = no banner
local ABILITY_BANNER = "AbilityBanner"
-- (2026-10-29) the dots' switch on Screen.Announce: true brings back the slash's baked droplets and the rows' spray;
-- missing or false = no dots
local DOTS = "Dots"
-- (2026-11-10) the giggle's switch on Screen.Announce: false turns it off; missing or true = the Splat rows giggle as they hit
local GIGGLE = "Giggle"
local SHADOW_DROP = 1.5 -- px lane B's hard shadow sits under its words
-- lane B: the coin line's plate at x0.8 with its middle on (960, 452), 20 px under the old SpecialPrompt pill
local B_SCALE = 0.8
local B_AT = Vector2.new(960, 452)
local B_BAR = 296 -- the plate's bar
local B_ROW = 182 -- the row's centre in the box (5 px right of the plate's middle)
local B_ICON, B_GAP, B_KEY, B_KEY_GAP, B_SPARE = 45, 10, 34, 12, 36
local B_SIZE = 26 -- Figma px (the coin line's outlined words)
local B_KEY_SIZE = 22
local B_TEXT_Y = 48 -- the words' and key cap's middle in the box
local B_Q = Vector2.new(GOO_MID.X / GOO.X, GOO_MID.Y / GOO.Y) -- the plate's middle, as a share of its box
local TIERS: { [string]: boolean } = { Common = true, Uncommon = true, Rare = true, Epic = true, Legendary = true }

export type Options = {
	screen: Instance?, -- the template's Screen frame
	store: any,
	gui: ScreenGui?,
	feats: any?, -- MatchHud's KillFeats (:Streak(id)), the streak source until the Store has Streak
}

export type FrameInfo = { Now: number, Device: string?, [string]: any }
export type StepInfo = { Visible: boolean?, MapOpen: boolean?, [string]: any }

type Line = {
	Kind: string, -- "Flag" | "Streak" | "First" | "Kill" (a kill-banner line, HudCallouts')
	Feat: string?, -- a kill-banner line's KillFeats kind: "Chain" | "Shutdown" | "Revenge" | "First" | ...
	Priority: number,
	Plain: string, -- in capitals (a kill-banner line: its own words)
	Rich: string, -- the same with <font color> spans, readable on the plate (onPlate)
	Hold: number, -- s it holds once landed
	QueuedAt: number,
	Aged: number, -- s waited while lines held the plate (toward QueueLife)
	At: number, -- landed from (math.huge while waiting)
	ExitAt: number, -- dries from here
	Size: number, -- TextSize, design px
	Width: number, -- the words' width at Size, design px
	Stretch: number, -- its row's width / ROW_W (1 = as drawn)
	Slot: number, -- 1 the main row, 2 the second
	From: number, -- where it was (a slot, or between two) when it last started moving
	MoveAt: number, -- when it started moving
	Leaving: boolean, -- drying where it is (its hold is over, it was pushed out, or a call-out / the countdown cut it)
	PunchAt: number?, -- a chain take-over: a punch and a fresh stamp
	Row: Row?, -- the row drawing it
	Seed: number, -- its droplets' spray
	Lower: number, -- drawn: 0 at the main row .. 1 at the second
	Alpha: number, -- drawn: how much of it shows (0 .. 1)
	Giggle: number?, -- (2026-11-10) drawn: the giggle's extra turn, degrees
}

type Row = {
	Unit: GuiObject,
	Scale: UIScale, -- PlateScale: the landing, the drying, the punch and the second row's x0.72
	Plate: GuiObject,
	Body: GuiObject,
	Slices: { GuiObject }, -- Left, Middle, Right (none: Body is one picture, stretched)
	Drops: { GuiObject },
	Line: TextLabel,
	Shadow: TextLabel?,
	Stamps: { UIScale }, -- the words' SlamScale (Line's, LineShadow's)
	Home: number, -- the unit's authored Rotation
	Made: boolean, -- a runtime copy of the template's row (Unit2-Unit4)
	Shown: Line?,
	Sprayed: number, -- its droplets last flew from
	Splat: SplatParts?, -- (2026-11-09) the Splat look's ends and shine; nil: the slash
	Tilt: number, -- (2026-11-09) its turn for the line it shows (the Splat look: less on a long row)
	Flash: number, -- (2026-11-09) the white the band was last painted with (0 .. 1)
}

type SplatParts = {
	Left: GuiObject,
	Right: GuiObject,
	LeftPose: UIScale,
	RightPose: UIScale,
	Sheen: ImageLabel?,
	SheenG: UIGradient?,
	Stroke: UIStroke?,
}

export type BannerLayout = {
	Size: number, -- TextSize, design px (in the 354 x 89 box)
	NameWidth: number,
	RestWidth: number,
	RowWidth: number, -- icon + gap + words (+ gap + key cap)
	Left: number, -- the row's left edge in the box
	Stretch: number,
}

type Banner = {
	Key: string, -- "X" | "G"
	Ability: string,
	Tier: string,
	Name: string,
	Rest: string,
	KeyText: string, -- "" on touch: no key cap
	At: number,
	ExitAt: number,
	Layout: BannerLayout,
}

type Drop = { Part: GuiObject, Position: UDim2, Size: UDim2, Centre: Vector2 }

type LaneA = {
	Lane: GuiObject,
	Rows: { Row }, -- [1] = the template's own Unit; the others are runtime copies (made at rest)
	Ink: Color3, -- the plate's ink: its droplets and the contrast rule
}

type LaneB = {
	Lane: GuiObject,
	Unit: GuiObject,
	Scale: UIScale,
	Plate: GuiObject,
	Body: GuiObject,
	Drops: { Drop },
	Icon: GuiObject,
	IconScale: UIScale,
	Ring: GuiObject?,
	Image: ImageLabel?,
	Shadow: TextLabel?,
	NameEdge: TextLabel?,
	Name: TextLabel,
	Gradient: UIGradient,
	Rest: TextLabel,
	Key: GuiObject,
	KeyScale: UIScale,
	KeyLabel: TextLabel?,
	Shown: Banner?,
	Model: string?, -- the ability whose 3-D model the icon shows (WeaponIcon)
}

type Fields = {
	_screen: Instance,
	_gui: ScreenGui?,
	_store: any,
	_feats: any?,
	_root: GuiObject,
	_built: boolean,
	_a: LaneA,
	_b: LaneB,
	_rows: { Line }, -- the lines on the plate (landing, holding, moving, drying)
	_queue: { Line },
	_lastStart: number, -- when the last line landed (StackGap)
	_banner: Banner?,
	_bannerQueue: { Banner },
	_layer: Instance?, -- the HUD's ScreenGui (its transitions)
	_ready: boolean, -- the faded parts' authored looks are captured (at rest)
	_screenAlpha: number, -- how much of the screen shows while its transition runs (1 at rest)
	_captured: { Instance },
	_now: number,
	_stepped: boolean, -- a Step has run (its clock is _now)
	_visible: boolean,
	_device: string,
	_goo: boolean,
	_dots: boolean, -- (2026-10-29) Screen.Announce's Dots: the dotted slash and the rows' spray
	_look: string, -- (2026-11-09) "Splat" (Screen.Announce's Look) / "Slash"
	_giggle: boolean, -- (2026-11-10) Screen.Announce's Giggle (not false): the Splat rows giggle as they hit
	_font: Enum.Font, -- (2026-11-18, FinalV5) the words' font for measuring (the bound row's: Announce.fontOf)
	_matchId: string?,
	_matchSeen: number,
	_streaks: { [number]: number },
	_kills: { [number]: number },
	_leader: number?,
	_lastFirst: number,
	_source: string?, -- where the last streak came from: "Store" | "KillFeats"
	_scanVersion: number?, -- (2026-11-12, audit client_ui_hud#1) the Store's RosterVersion at the last streak / 1st scan
	_scanStreaks: number?, -- and its StreakVersion
	_scanDirty: boolean, -- a splat event or a reset since that scan (KillFeats' streaks move with the events)
}

export type Announce = typeof(setmetatable({} :: Fields, Announce))

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

local function u01(t: number, d: number): number
	return math.clamp(t / d, 0, 1)
end

-- The width of `text` in FredokaOne at TextSize `size`. (2026-11-18, FinalV5) in `font` when given (the bound row's).
local function textWidth(text: string, size: number, font: Enum.Font?): number
	if text == "" then
		return 0
	end
	local ok, bounds = pcall(function(): Vector2
		return TextService:GetTextSize(text, 100, font or Enum.Font.FredokaOne, Vector2.new(100000, 1000))
	end)
	return (if ok then bounds.X else 62 * #text) * size / 100
end

-- (2026-11-18, FinalV5) the font a label's words are measured in: its own Enum.Font (Luckiest Guy on FinalV5), else
-- FredokaOne
function Announce.fontOf(label: Instance?): Enum.Font
	if label ~= nil and label:IsA("TextLabel") and label.Font ~= Enum.Font.Unknown then
		return label.Font
	end
	return Enum.Font.FredokaOne
end

type Word = { Text: string, Color: Color3? }

-- One line in capitals: its plain text and its RichText (each coloured word in a <font color> span).
local function compose(words: { Word }): (string, string)
	local plain, rich = {}, {}
	for _, word in words do
		local text = string.upper(word.Text)
		table.insert(plain, text)
		table.insert(rich, Goo.rich(text, word.Color))
	end
	return table.concat(plain), table.concat(rich)
end

-- "<NAME> IS ON A <N> SPLAT STREAK": the name in their ink, the number in gold (N4, D9 / D30).
function Announce.streakLine(name: string, ink: Color3, count: number): (string, string)
	return compose({
		{ Text = name, Color = ink },
		{ Text = " is on a " },
		{ Text = tostring(count), Color = Goo.Gold },
		{ Text = " Splat Streak" },
	})
end

-- "<NAME> TOOK 1ST!": the name in their ink, 1ST in gold (N7, D30).
function Announce.firstLine(name: string, ink: Color3): (string, string)
	return compose({ { Text = name, Color = ink }, { Text = " took " }, { Text = "1st", Color = Goo.Gold }, { Text = "!" } })
end

-- A CTF flag line (N9): the team word in that team's ink, then today's call-out text with YOUR FLAG in `myInk`. nil for
-- an id that isn't a flag event. `mine` = the flag is the viewer's team's (FlagTaken's "Your" / "The").
function Announce.flagLine(id: string?, teamWord: string, teamInk: Color3, myInk: Color3, mine: boolean): (string?, string?)
	local rest: any = if id ~= nil then Announce.FlagRest[id] else nil
	if rest == nil or teamWord == "" then
		return nil, nil
	end
	local text: string = if type(rest) == "table" then (if mine then rest.Mine else rest.Other) else rest
	local words: { Word } = { { Text = teamWord, Color = teamInk } }
	local tail = " " .. text
	local lower = string.lower(tail)
	local from = 1
	while true do
		local first, last = string.find(lower, "your flag", from, true)
		if first == nil or last == nil then
			break
		end
		if first > from then
			table.insert(words, { Text = string.sub(tail, from, first - 1) })
		end
		table.insert(words, { Text = string.sub(tail, first, last), Color = myInk })
		from = last + 1
	end
	if from <= #tail then
		table.insert(words, { Text = string.sub(tail, from) })
	end
	local plain, rich = compose(words)
	return plain, rich
end

-- The line's TextSize (design px), its width and its row's stretch (width / ROW_W): A_SIZE (30.5 px) on the band's
-- straight run, A_PAD clear of its ends; a longer line stretches the slash's middle; a row past A_MAX_W shrinks its
-- words instead (A_MIN at the least). (2026-11-18, FinalV5) measured in `font` when given (the bound row's).
function Announce.fitLine(plain: string, look: string?, font: Enum.Font?): (number, number, number)
	if look == "Splat" then -- (2026-11-09) the words on the band, Pad clear of its ends; the band stretches, past MaxW the words shrink
		local S = Announce.Splat
		local splatSize = S.Size * FIGMA_TEXT
		local splatWidth = textWidth(plain, splatSize, font)
		local around = S.RowW - S.PanelW + 2 * S.Pad
		if splatWidth + around > S.MaxW then
			splatSize = math.max(S.MinSize * FIGMA_TEXT, splatSize * (S.MaxW - around) / splatWidth)
			splatWidth = textWidth(plain, splatSize, font)
		end
		return splatSize, splatWidth, math.max(1, (splatWidth + around) / S.RowW)
	end
	local size = A_SIZE * FIGMA_TEXT
	local width = textWidth(plain, size, font)
	local beside = ROW_ENDS + 2 * A_PAD
	if width + beside > A_MAX_W then
		size = math.max(A_MIN * FIGMA_TEXT, size * (A_MAX_W - beside) / width)
		width = textWidth(plain, size, font)
	end
	return size, width, math.max(1, (width + beside) / ROW_W)
end

-- (2026-10-22, the lead: "a coloured word must stay readable on the lime plate") colours in OKLab, where distance is
-- how different two colours look.
local function toLinear(c: number): number
	return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
end

local function toGamma(c: number): number
	local x = math.clamp(c, 0, 1)
	return if x <= 0.0031308 then 12.92 * x else 1.055 * x ^ (1 / 2.4) - 0.055
end

local function oklab(color: Color3): (number, number, number)
	local r, g, b = toLinear(color.R), toLinear(color.G), toLinear(color.B)
	local l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ^ (1 / 3)
	local m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ^ (1 / 3)
	local s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ^ (1 / 3)
	return 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s
end

-- An OKLab colour as the nearest 8-bit Color3 (channels outside sRGB clipped).
local function fromOklab(lightness: number, a: number, b: number): Color3
	local l = (lightness + 0.3963377774 * a + 0.2158037573 * b) ^ 3
	local m = (lightness - 0.1055613458 * a - 0.0638541728 * b) ^ 3
	local s = (lightness - 0.0894841775 * a - 1.291485548 * b) ^ 3
	local function channel(x: number): number
		return math.floor(toGamma(x) * 255 + 0.5)
	end
	return Color3.fromRGB(
		channel(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
		channel(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
		channel(-0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s)
	)
end

-- How different two colours look (their OKLab distance; under MIN_CONTRAST a word blends into its plate).
function Announce.contrast(x: Color3, y: Color3): number
	local l1, a1, b1 = oklab(x)
	local l2, a2, b2 = oklab(y)
	return math.sqrt((l1 - l2) ^ 2 + (a1 - a2) ^ 2 + (b1 - b2) ^ 2)
end

-- A coloured word's ink on a plate of ink `plate`: as it is when it stands apart, else a darker shade of it (a name's,
-- a team's, YOUR FLAG's: whose it is stays readable), or for a `highlight` (the gold of the numbers that count) the same
-- colour turned away from the plate's hue (gold -> amber), darker only if turning isn't enough.
function Announce.readableInk(ink: Color3, plate: Color3, highlight: boolean?): Color3
	if Announce.contrast(ink, plate) >= MIN_CONTRAST then
		return ink
	end
	local lightness, a, b = oklab(ink)
	if highlight then
		local _, plateA, plateB = oklab(plate)
		local hue, chroma = math.atan2(b, a), math.sqrt(a * a + b * b)
		local apart = (hue - math.atan2(plateB, plateA) + math.pi) % (2 * math.pi) - math.pi
		local away = if apart > 0 then 1 else -1
		for step = 1, 30 do
			local turned = hue + away * math.rad(2 * step)
			local color = fromOklab(lightness * (1 - 0.004 * step), chroma * math.cos(turned), chroma * math.sin(turned))
			if Announce.contrast(color, plate) >= MIN_CONTRAST then
				return color
			end
		end
	end
	for step = 1, 60 do
		local color = fromOklab(lightness * (1 - 0.01 * step), a, b)
		if Announce.contrast(color, plate) >= MIN_CONTRAST then
			return color
		end
	end
	return fromOklab(lightness * 0.4, a, b)
end

-- `rich` (Goo.rich spans) with every coloured word readable on a plate of ink `plate` (the gold as a highlight).
function Announce.onPlate(rich: string, plate: Color3): string
	local gold = Goo.Gold:ToHex()
	return (string.gsub(rich, '<font color="#(%x%x%x%x%x%x)">', function(hex: string): string
		local ink = Announce.readableInk(Color3.fromHex(hex), plate, string.lower(hex) == gold)
		return '<font color="#' .. ink:ToHex() .. '">'
	end))
end

-- The banner's row in the plate's 354 x 89 box: icon, gap, "<Name> ready!", gap, key cap (none when `keyText` is "");
-- a row wider than the bar stretches the plate (the preview's renderAnn lane B).
function Announce.bannerLayout(name: string, rest: string, keyText: string, font: Enum.Font?): BannerLayout
	local size = B_SIZE * FIGMA_TEXT
	local nameWidth, restWidth = textWidth(name, size, font), textWidth(rest, size, font) -- (2026-11-18, FinalV5) the bound font
	local row = B_ICON + B_GAP + nameWidth + restWidth + (if keyText ~= "" then B_KEY_GAP + B_KEY else 0)
	return {
		Size = size,
		NameWidth = nameWidth,
		RestWidth = restWidth,
		RowWidth = row,
		Left = B_ROW - row / 2,
		Stretch = math.max(1, (row + B_SPARE) / B_BAR),
	}
end

local NAMES: { [string]: string } = {
	TidalSlam = "Tidal Slam",
	InkTempest = "Ink Tempest",
	InkGrenade = "Ink Grenade",
	InkRPG = "Ink RPG",
	RainCloud = "Rain Cloud",
}

-- An ability's name: the HUD's own words (GameplayHUDNew's), else the catalog's, else the id split at capitals.
function Announce.abilityName(id: string): string
	if NAMES[id] ~= nil then
		return NAMES[id]
	end
	if Catalog ~= nil and type(Catalog.weapon) == "function" then
		local ok, entry = pcall(Catalog.weapon, id)
		if ok and type(entry) == "table" and type(entry.Name) == "string" and entry.Name ~= "" then
			return entry.Name
		end
	end
	local spaced = string.gsub(id, "(%l)(%u)", "%1 %2")
	return spaced
end

-- the top 10's order (D6, KillBarModel.before): kills, then fewer deaths, more assists, the name, the id
local function before(a: any, b: any): boolean
	if KillBarModel ~= nil and type(KillBarModel.before) == "function" then
		return KillBarModel.before(a, b)
	end
	if a.Kills ~= b.Kills then
		return a.Kills > b.Kills
	end
	if a.Deaths ~= b.Deaths then
		return a.Deaths < b.Deaths
	end
	if a.Assists ~= b.Assists then
		return a.Assists > b.Assists
	end
	local lowerA, lowerB = string.lower(a.Name or ""), string.lower(b.Name or "")
	if lowerA ~= lowerB then
		return lowerA < lowerB
	end
	return (a.Id or 0) < (b.Id or 0)
end

-- The first of `entries` in the top 10's order (nil for none).
function Announce.leaderOf(entries: { any }): any
	local best: any = nil
	for _, entry in entries do
		if best == nil or before(entry, best) then
			best = entry
		end
	end
	return best
end

------------------------------------------------------------------------------------------------
-- The tree (built when the template has none)
------------------------------------------------------------------------------------------------

local authoring = false -- (Announce.bake) the parts are a template's own: Archivable, no runtime attribute

local function make(className: string, name: string, parent: Instance?, props: { [string]: any }, attributes: { [string]: any }?): any
	local instance = Instance.new(className)
	instance.Name = name
	for key, value in props do
		(instance :: any)[key] = value
	end
	if not authoring then
		instance:SetAttribute(RUNTIME, true)
	end
	for key, value in attributes or {} do
		instance:SetAttribute(key, value) -- before parenting: the Scaler reads BaseThickness when it's added
	end
	instance.Archivable = authoring
	instance.Parent = parent
	return instance
end

local function box(name: string, parent: Instance, position: UDim2, size: UDim2, anchor: Vector2?, z: number?): Frame
	return make("Frame", name, parent, {
		AnchorPoint = anchor or Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = z or 1,
	})
end

local function stroke(parent: Instance, thickness: number, color: Color3?, transparency: number?): UIStroke
	return make("UIStroke", "UIStroke", parent, {
		Color = color or OUTLINE,
		Thickness = thickness,
		Transparency = transparency or 0,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, { BaseThickness = thickness })
end

local function label(name: string, parent: Instance, z: number, rich: boolean): TextLabel
	return make("TextLabel", name, parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.3),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = buildFont, -- (2026-11-18, FinalV5) the template's own font (FONT without one)
		RichText = rich,
		Text = "",
		TextColor3 = WHITE,
		TextScaled = true, -- (it sets TextWrapped; turning that off afterwards turns the scaling off)
		ZIndex = z,
	})
end

local function round(parent: Instance, radius: UDim?)
	make("UICorner", "UICorner", parent, { CornerRadius = radius or UDim.new(0.5, 0) })
end

-- A part of the coin plate's box { x, y, w, h } (design px of 354 x 89) as a Position / Size in its scale.
local function inGoo(x: number, y: number, w: number, h: number): (UDim2, UDim2)
	return UDim2.fromScale((x + w / 2) / GOO.X, (y + h / 2) / GOO.Y), UDim2.fromScale(w / GOO.X, h / GOO.Y)
end

type Art = { Image: string, Size: { number } }

-- A layer's box { x, y, w, h }: its picture's box when it has one, else the layer's own (the stand-in).
local function artBox(layer: { number }, art: Art?): (UDim2, UDim2)
	if art ~= nil and art.Image ~= "" then
		return inGoo(layer[1] + ART_OFFSET, layer[2] + ART_OFFSET, art.Size[1], art.Size[2])
	end
	return inGoo(layer[1], layer[2], layer[3], layer[4])
end

-- The plate's body and droplets in `plate` (the goo pictures, else the orange stand-in).
local function buildGoo(plate: Instance)
	local art = Announce.Art
	local bodyArt: Art? = art.Body
	local bodyImage = if bodyArt ~= nil then bodyArt.Image else ""
	local position, size = artBox(GOO_PLATE, bodyArt)
	local body = make("ImageLabel", "Body", plate, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = bodyImage,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 2,
	})
	if bodyImage == "" then
		-- the stand-in: an orange slab with a dark edge
		body.BackgroundTransparency = 0
		body.BackgroundColor3 = WHITE
		round(body, UDim.new(0.45, 0))
		make("UIGradient", "UIGradient", body, {
			Color = ColorSequence.new(GOO_LIGHT, GOO_DEEP),
			Rotation = 90,
		})
		stroke(body, 2)
	end
	for index, spot in GOO_DROPS do
		local dropArt: Art? = art.Drops[index]
		local image = if dropArt ~= nil then dropArt.Image else ""
		local dropPosition, dropSize = artBox(spot, dropArt)
		local drop = make("ImageLabel", "Drop" .. index, plate, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = dropPosition,
			Size = dropSize,
			BackgroundTransparency = if image == "" then 0 else 1,
			BackgroundColor3 = GOO_DEEP,
			BorderSizePixel = 0,
			Image = image,
			ZIndex = 1,
		})
		if image == "" then
			round(drop)
		end
	end
end

-- The kill banner's look on a template's Screen (its KillBanner: the slash picture, the title's font, colours and the
-- banner's tilt, the ink its droplets take), else the drawn defaults.
type KillLook = {
	Image: string,
	ImageColor: Color3,
	Font: Font,
	TextColor: Color3,
	Outline: Color3,
	ShadowInk: Color3,
	Tilt: number,
	Ink: Color3?,
}

local function killLook(screen: Instance): KillLook
	local look: KillLook = {
		Image = SLASH_ART,
		ImageColor = WHITE,
		Font = FONT,
		TextColor = WHITE,
		Outline = SHADOW_INK,
		ShadowInk = SHADOW_INK,
		Tilt = 0,
		Ink = nil,
	}
	local banner = screen:FindFirstChild("KillBanner")
	if banner == nil or not banner:IsA("GuiObject") then
		return look
	end
	look.Tilt = banner.Rotation
	local ink = banner:GetAttribute("InkColor")
	if typeof(ink) == "Color3" then
		look.Ink = ink
	end
	local slash = banner:FindFirstChild("Slash")
	if slash ~= nil and slash:IsA("ImageLabel") and slash.Image ~= "" then
		look.Image = slash.Image
		look.ImageColor = slash.ImageColor3
	end
	local title = banner:FindFirstChild("Title")
	local text = if title ~= nil and title:IsA("TextLabel") then title elseif title ~= nil then title:FindFirstChild("Text") else nil
	if text ~= nil and text:IsA("TextLabel") then
		look.Font = text.FontFace
		look.TextColor = text.TextColor3
		local outline = text:FindFirstChildOfClass("UIStroke")
		if outline ~= nil then
			look.Outline = outline.Color
		end
	end
	local shadow = if title ~= nil then title:FindFirstChild("Shadow") else nil
	if shadow ~= nil and shadow:IsA("TextLabel") then
		look.ShadowInk = shadow.TextColor3
	end
	return look
end

Announce.SlashArt = { Clean = SLASH_ART, Dots = SLASH_DOTS }

-- (2026-10-29) The picture a slice draws: the clean slash for the dotted one when `dots` is off, the dotted one back for
-- the clean one when it is on; any other picture as it is.
local function slashImage(image: string, dots: boolean): string
	if not dots and image == SLASH_DOTS then
		return SLASH_ART
	elseif dots and image == SLASH_ART then
		return SLASH_DOTS
	end
	return image
end
Announce.slashImage = slashImage

-- (2026-10-29) A row's slices in the picture the Dots switch wants (slashImage).
local function paintSlices(row: Row, dots: boolean)
	for _, part in row.Slices do
		if part:IsA("ImageLabel") then
			local image = slashImage(part.Image, dots)
			if part.Image ~= image then
				part.Image = image
			end
		end
	end
end

-- The slash's three slices in a row `width` design px wide: each one's middle and width as shares of the row, and its
-- crop of the stored picture.
type Slice = { Name: string, X: number, W: number, Offset: number, Size: number }

local function slices(width: number): { Slice }
	local middle = width - LEFT_W - RIGHT_W
	return {
		{ Name = "Left", X = LEFT_W / 2 / width, W = LEFT_W / width, Offset = 0, Size = CUT_PX.X },
		{ Name = "Middle", X = (LEFT_W + middle / 2) / width, W = middle / width, Offset = CUT_PX.X, Size = CUT_PX.Y - CUT_PX.X },
		{ Name = "Right", X = 1 - RIGHT_W / 2 / width, W = RIGHT_W / width, Offset = CUT_PX.Y, Size = SLASH_PX.X - CUT_PX.Y },
	}
end

-- One row of the stack in `lane`, as drawn: Unit (PlateScale) > Stretch > Plate > Body (the slash: Left, Middle, Right),
-- Drop1-Drop5 (its droplets, hidden at rest);  Unit > LineShadow, Line (RichText, each with a SlamScale for the stamp).
local function buildRow(lane: Instance, look: KillLook): GuiObject
	local unit = box("Unit", lane, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	unit.Rotation = look.Tilt
	make("UIScale", "PlateScale", unit, { Scale = 1 })
	local stretch = box("Stretch", unit, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	local plate = box("Plate", stretch, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	local body = box("Body", plate, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), nil, 2)
	for _, slice in slices(ROW_W) do
		make("ImageLabel", slice.Name, body, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(slice.X, 0.5),
			Size = UDim2.fromScale(slice.W, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = slashImage(look.Image, false),
			ImageColor3 = look.ImageColor,
			ImageRectOffset = Vector2.new(slice.Offset, 0),
			ImageRectSize = Vector2.new(slice.Size, SLASH_PX.Y),
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = 2,
		})
	end
	for index = 1, DROPS.Count do
		local drop = box("Drop" .. index, plate, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(18 / ROW_W, 18 / ROW_H), nil, 1)
		drop.BackgroundTransparency = 0
		drop.BackgroundColor3 = look.Ink or BANNER_INK
		drop.Visible = false
		round(drop)
	end
	local shadow = label("LineShadow", unit, 3, true) -- RichText like Line: it lays out the same (see shadowMarkup)
	shadow.FontFace = look.Font
	shadow.TextColor3 = look.ShadowInk
	stroke(shadow, A_OUTLINE, look.ShadowInk)
	make("UIScale", "SlamScale", shadow, { Scale = 1 })
	local line = label("Line", unit, 4, true)
	line.FontFace = look.Font
	line.TextColor3 = look.TextColor
	stroke(line, A_OUTLINE, look.Outline)
	make("UIScale", "SlamScale", line, { Scale = 1 })
	return unit
end

-- Screen.Announce with both lanes (the CONTRACT tree) under `screen`, parented last so the Scaler sees every stroke once;
-- lane A's look from `lookFrom`'s KillBanner (default `screen`'s).
local function build(screen: Instance, lookFrom: Instance?): GuiObject
	local root = make("Frame", "Announce", nil, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 12,
	})
	-- lane A: the stack's main spot, a row as drawn (ROW_W x ROW_H) under the top 10; the rows sit in it by slot. Every
	-- part is anchored at 0.5 (CONTRACT.md)
	local look = killLook(lookFrom or screen)
	buildFont = look.Font -- (2026-11-18, FinalV5) the parts built here take the template's own font
	local laneA = make("Frame", "LaneA", root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(A_X / DESIGN.X, (A_TOP + ROW_H / 2) / DESIGN.Y),
		Size = UDim2.fromScale(ROW_W / DESIGN.X, ROW_H / DESIGN.Y),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 12,
	}, if look.Ink ~= nil then { InkColor = look.Ink } else nil)
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", laneA, {
		AspectRatio = ROW_W / ROW_H,
		AspectType = Enum.AspectType.FitWithinMaxSize,
		DominantAxis = Enum.DominantAxis.Width,
	})
	buildRow(laneA, look)
	-- lane B: the coin plate's box (354 x 89) at x0.8 with the plate's middle on (960, 452); its box's centre sits
	-- (0.5 - B_Q) of the box from there
	local laneB = make("Frame", "LaneB", root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(
			(B_AT.X + (0.5 - B_Q.X) * GOO.X * B_SCALE) / DESIGN.X,
			(B_AT.Y + (0.5 - B_Q.Y) * GOO.Y * B_SCALE) / DESIGN.Y
		),
		Size = UDim2.fromScale(GOO.X * B_SCALE / DESIGN.X, GOO.Y * B_SCALE / DESIGN.Y),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 12,
	})
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", laneB, {
		AspectRatio = GOO.X / GOO.Y,
		AspectType = Enum.AspectType.FitWithinMaxSize,
		DominantAxis = Enum.DominantAxis.Width,
	})
	local unitB = box("Unit", laneB, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	make("UIScale", "PlateScale", unitB, { Scale = 1 })
	local plateB = box("Plate", unitB, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
	buildGoo(plateB)
	local icon = box("Icon", unitB, UDim2.fromScale(0.3, B_TEXT_Y / GOO.Y), UDim2.fromScale(B_ICON / GOO.X, B_ICON / GOO.Y), nil, 3)
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", icon, { AspectRatio = 1 })
	make("UIScale", "PopScale", icon, { Scale = 1 })
	local ring = box("Ring", icon, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(50 / B_ICON, 50 / B_ICON), nil, 3)
	ring.BackgroundTransparency = 0
	ring.BackgroundColor3 = WHITE
	round(ring)
	stroke(ring, 2, OUTLINE)
	local disc = box("Disc", icon, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), nil, 4)
	disc.BackgroundTransparency = 0
	disc.BackgroundColor3 = DISC
	round(disc)
	make("ImageLabel", "Image", icon, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(39 / B_ICON, 39 / B_ICON),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = "",
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 5,
	})
	local shadowB = label("Shadow", unitB, 3, false)
	shadowB.TextColor3 = OUTLINE
	shadowB.TextTransparency = 0.1
	shadowB.TextXAlignment = Enum.TextXAlignment.Left
	stroke(shadowB, 2, OUTLINE, 0.1)
	local edge = label("NameEdge", unitB, 4, false)
	edge.TextColor3 = OUTLINE
	edge.TextXAlignment = Enum.TextXAlignment.Left
	stroke(edge, 2)
	local name = label("AbilityName", unitB, 5, false)
	name.TextXAlignment = Enum.TextXAlignment.Left
	make("UIGradient", "UIGradient", name, { Color = Goo.rarity("Common").Gradient, Rotation = 0 })
	local rest = label("Rest", unitB, 5, false)
	rest.TextXAlignment = Enum.TextXAlignment.Left
	rest.Text = " ready!"
	stroke(rest, 2)
	local key = box("Key", unitB, UDim2.fromScale(0.8, B_TEXT_Y / GOO.Y), UDim2.fromScale(B_KEY / GOO.X, B_KEY / GOO.Y), nil, 5)
	make("UIAspectRatioConstraint", "UIAspectRatioConstraint", key, { AspectRatio = 1 })
	make("UIScale", "PopScale", key, { Scale = 1 })
	local cap = box("Cap", key, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), nil, 6)
	cap.BackgroundTransparency = 0
	cap.BackgroundColor3 = WHITE
	round(cap, UDim.new(7 / B_KEY, 0))
	make("UIGradient", "UIGradient", cap, { Color = ColorSequence.new(WHITE, KEY_LOW), Rotation = 90 })
	stroke(cap, 2.5, Color3.fromRGB(10, 7, 18))
	local drop = box("Drop", key, UDim2.new(0.5, 0, 0.5 + 3 / B_KEY, 0), UDim2.fromScale(1, 1), nil, 5)
	drop.BackgroundTransparency = 0
	drop.BackgroundColor3 = KEY_DROP
	round(drop, UDim.new(7 / B_KEY, 0))
	local keyLabel = label("Label", key, 7, false)
	keyLabel.Size = UDim2.fromScale(0.86, B_KEY_SIZE * FIGMA_TEXT / B_KEY)
	keyLabel.TextColor3 = KEY_INK
	root.Parent = screen
	return root
end

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

local function guiChild(parent: Instance?, name: string): GuiObject?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function textChild(parent: Instance?, name: string): TextLabel?
	local found = if parent ~= nil then parent:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end

local function scaleOf(gui: Instance, name: string): UIScale
	local existing = gui:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	return make("UIScale", name, gui, { Scale = 1 })
end

local function dropsOf(plate: Instance): { Drop }
	local list: { Drop } = {}
	for index = 1, #GOO_DROPS do
		local part = guiChild(plate, "Drop" .. index)
		if part ~= nil then
			local spot = GOO_DROPS[index]
			table.insert(list, {
				Part = part,
				Position = part.Position,
				Size = part.Size,
				Centre = Vector2.new(spot[1] + spot[3] / 2, spot[2] + spot[4] / 2),
			})
		end
	end
	return list
end

-- A row of the stack by its parts' names; nil when it lacks one.
local function rowOf(unit: GuiObject?, made: boolean): Row?
	local stretch = guiChild(unit, "Stretch")
	local plate = guiChild(stretch, "Plate")
	local body = guiChild(plate, "Body")
	local line = textChild(unit, "Line")
	if unit == nil or stretch == nil or plate == nil or body == nil or line == nil then
		return nil
	end
	line.RichText = true
	local shadow = textChild(unit, "LineShadow")
	if shadow ~= nil then
		shadow.RichText = true -- (a template baked before 2026-10-21 22:00 has it plain)
	end
	local parts: { GuiObject } = {}
	for _, name in { "Left", "Middle", "Right" } do
		local slice = guiChild(body, name)
		if slice ~= nil then
			table.insert(parts, slice)
		end
	end
	if #parts ~= 3 then
		table.clear(parts) -- (an older template's plate: one picture, stretched as a whole)
	end
	local drops: { GuiObject } = {}
	for index = 1, DROPS.Count do
		local drop = guiChild(plate, "Drop" .. index)
		if drop ~= nil then
			table.insert(drops, drop)
		end
	end
	local stamps = { scaleOf(line, "SlamScale") }
	if shadow ~= nil then
		table.insert(stamps, scaleOf(shadow, "SlamScale"))
	end
	-- (2026-11-09) the Splat look's ends and shine
	local splat: SplatParts? = nil
	local splatLeft, splatRight = guiChild(body, "SplatLeft"), guiChild(body, "SplatRight")
	if splatLeft ~= nil and splatRight ~= nil then
		local sheen = guiChild(body, "Sheen")
		splat = {
			Left = splatLeft,
			Right = splatRight,
			LeftPose = scaleOf(splatLeft, "BurstScale"),
			RightPose = scaleOf(splatRight, "BurstScale"),
			Sheen = if sheen ~= nil and sheen:IsA("ImageLabel") then sheen else nil,
			SheenG = if sheen ~= nil then sheen:FindFirstChildOfClass("UIGradient") else nil,
			Stroke = line:FindFirstChildOfClass("UIStroke"),
		}
	end
	return {
		Splat = splat,
		Tilt = unit.Rotation,
		Flash = 0,
		Unit = unit,
		Scale = scaleOf(unit, "PlateScale"),
		Plate = plate,
		Body = body,
		Slices = parts,
		Drops = drops,
		Line = line,
		Shadow = shadow,
		Stamps = stamps,
		Home = unit.Rotation,
		Made = made,
		Shown = nil,
		Sprayed = -math.huge,
	}
end

-- The lanes' parts by name; nil when the tree lacks one (a broken template: the module rebuilds its own).
local function bindLanes(root: Instance): (LaneA?, LaneB?)
	local laneA, laneB = guiChild(root, "LaneA"), guiChild(root, "LaneB")
	local unitB = guiChild(laneB, "Unit")
	local plateB = guiChild(unitB, "Plate")
	local bodyB, iconB = guiChild(plateB, "Body"), guiChild(unitB, "Icon")
	local nameB, restB, keyB = textChild(unitB, "AbilityName") or textChild(unitB, "Name"), textChild(unitB, "Rest"), guiChild(unitB, "Key")
	local row = rowOf(guiChild(laneA, "Unit"), false)
	if laneA == nil or row == nil then
		return nil, nil
	end
	if laneB == nil or unitB == nil or plateB == nil or bodyB == nil or iconB == nil or nameB == nil or restB == nil or keyB == nil then
		return nil, nil
	end
	local gradient = nameB:FindFirstChildOfClass("UIGradient")
	if gradient == nil then
		gradient = make("UIGradient", "UIGradient", nameB, { Rotation = 0 })
	end
	local image = iconB:FindFirstChild("Image")
	-- the plate's ink: the lane's InkColor (the bake copies the KillBanner's), else the KillBanner's own, else its green
	local banner = if root.Parent ~= nil then (root.Parent :: Instance):FindFirstChild("KillBanner") else nil
	local ink = laneA:GetAttribute("InkColor")
	if typeof(ink) ~= "Color3" and banner ~= nil then
		ink = banner:GetAttribute("InkColor")
	end
	local a: LaneA = {
		Lane = laneA,
		Rows = { row },
		Ink = if typeof(ink) == "Color3" then ink else BANNER_INK,
	}
	local b: LaneB = {
		Lane = laneB,
		Unit = unitB,
		Scale = scaleOf(unitB, "PlateScale"),
		Plate = plateB,
		Body = bodyB,
		Drops = dropsOf(plateB),
		Icon = iconB,
		IconScale = scaleOf(iconB, "PopScale"),
		Ring = guiChild(iconB, "Ring"),
		Image = if image ~= nil and image:IsA("ImageLabel") then image else nil,
		Shadow = textChild(unitB, "Shadow"),
		NameEdge = textChild(unitB, "NameEdge"),
		Name = nameB,
		Gradient = gradient :: UIGradient,
		Rest = restB,
		Key = keyB,
		KeyScale = scaleOf(keyB, "PopScale"),
		KeyLabel = textChild(keyB, "Label"),
		Shown = nil,
		Model = nil,
	}
	return a, b
end

-- The parts each lane fades: lane A's rows (each whole unit: slash, droplets, words); lane B's body, droplets, icon,
-- words, key cap.
local function fadeParts(a: LaneA, b: LaneB): { Instance }
	local parts: { Instance } = { b.Body, b.Icon, b.Name, b.Rest, b.Key }
	for _, row in a.Rows do
		table.insert(parts, row.Unit)
	end
	for _, extra in { b.Shadow, b.NameEdge } :: { Instance? } do
		if extra ~= nil then
			table.insert(parts, extra)
		end
	end
	for _, drop in b.Drops do
		table.insert(parts, drop.Part)
	end
	return parts
end

-- The HUD screen's show / hide transition is running (UiScreens.Transitions).
local function fading(self: Announce): boolean
	local layer = self._layer
	if Transitions == nil or layer == nil then
		return false
	end
	local ok, running = pcall(Transitions.IsRunning, layer)
	return ok and running == true
end

-- How much of the screen shows: its transition's visibility while one runs, else 1.
local function screenAlpha(self: Announce): number
	if not fading(self) then
		return 1
	end
	local ok, visibility = pcall(Transitions.GetVisibility, self._layer)
	return if ok and type(visibility) == "number" then math.clamp(visibility, 0, 1) else 1
end

-- A runtime copy of the stack's first row (Unit2 ...): not saved (Archivable = false, AnnounceRuntime), destroyed with
-- the binder. Clone needs Archivable parts: a row built here has none, so they are switched on for the copy.
local function copyRow(self: Announce, index: number): Row?
	local template = self._a.Rows[1].Unit
	local switched: { Instance } = {}
	for _, part in { template :: Instance, table.unpack(template:GetDescendants()) } do
		if not part.Archivable then
			part.Archivable = true
			table.insert(switched, part)
		end
	end
	local copy = template:Clone()
	for _, part in switched do
		part.Archivable = false
	end
	if copy == nil then
		return nil
	end
	copy.Name = "Unit" .. index
	for _, part in { copy :: Instance, table.unpack(copy:GetDescendants()) } do
		part.Archivable = false
		part:SetAttribute(RUNTIME, true)
	end
	copy.Visible = false
	copy.Parent = self._a.Lane
	return rowOf(copy, true)
end

-- Captures each faded part's authored look once, at rest: never while a transition runs, which would take its faded
-- looks as the authored ones (the stack's other rows are copied then too). True once captured.
local function captureLooks(self: Announce): boolean
	if self._ready then
		return true
	end
	if fading(self) then
		return false
	end
	local rows = self._a.Rows
	while #rows < ROWS do
		local row = copyRow(self, #rows + 1)
		if row == nil then
			break
		end
		table.insert(rows, row)
	end
	for _, part in fadeParts(self._a, self._b) do
		Fade.capture(part)
		table.insert(self._captured, part)
	end
	self._ready = true
	return true
end

function Announce.new(options: Options): Announce
	local gui = options.gui
	local screen: Instance = options.screen or (if gui ~= nil then gui:FindFirstChild("Screen") or gui else nil) :: Instance
	assert(screen ~= nil, "Announce.new: no screen")
	local built = false
	local root = guiChild(screen, "Announce")
	local a, b = nil, nil
	if root ~= nil then
		a, b = bindLanes(root)
		if a == nil then
			warn("[Announce] the template's Announce lacks parts (CONTRACT.md): building our own")
			root.Visible = false
			root.Name = "AnnounceUnbound"
		end
	end
	if a == nil or b == nil then
		local made = build(screen)
		a, b = bindLanes(made)
		root = made
		built = true
	end
	assert(a ~= nil and b ~= nil and root ~= nil, "Announce.new: the lanes could not be bound")
	local fields: Fields = {
		_screen = screen,
		_gui = gui,
		_store = options.store,
		_feats = options.feats,
		_root = root,
		_built = built,
		_a = a,
		_b = b,
		_rows = {},
		_queue = {},
		_lastStart = -math.huge,
		_banner = nil,
		_bannerQueue = {},
		_layer = gui or screen:FindFirstAncestorWhichIsA("LayerCollector"),
		_ready = false,
		_screenAlpha = 1,
		_captured = {},
		_now = 0,
		_stepped = false,
		_visible = true,
		_device = "KeyboardMouse",
		_goo = Goo.enabled(screen),
		_dots = root:GetAttribute(DOTS) == true,
		_giggle = root:GetAttribute(GIGGLE) ~= false,
		_look = if a.Rows[1].Splat ~= nil and root:GetAttribute("Look") == "Splat" then "Splat" else "Slash",
		_font = Announce.fontOf(a.Rows[1].Line), -- (2026-11-18, FinalV5) the row's own font
		_matchId = nil,
		_matchSeen = -math.huge,
		_streaks = {},
		_kills = {},
		_leader = nil,
		_lastFirst = -math.huge,
		_source = nil,
		_scanVersion = nil,
		_scanStreaks = nil,
		_scanDirty = true,
	}
	local self = setmetatable(fields, Announce)
	paintSlices(a.Rows[1], fields._dots) -- (2026-10-29) the template's row in the switch's picture (its copies follow)
	captureLooks(self) -- now if the screen is at rest, else on the first Step that is
	a.Lane.Visible = false
	for _, row in a.Rows do
		row.Unit.Visible = false
	end
	b.Lane.Visible = false
	-- (2026-10-22) the stack is here: HudCallouts hands its kill-banner lines over (INBOX) instead of showing them
	screen:SetAttribute(STACK, true)
	screen:SetAttribute(INBOX, nil)
	return self
end

------------------------------------------------------------------------------------------------
-- The queues
------------------------------------------------------------------------------------------------

local function spot(self: Announce, name: string): boolean
	return self._screen:GetAttribute(name) == true
end

local function setSpot(self: Announce, name: string, value: boolean)
	if self._screen:GetAttribute(name) ~= value then
		self._screen:SetAttribute(name, value)
	end
end

local function writeSpot(self: Announce)
	local up, flag = false, false
	for _, line in self._rows do
		up = true
		flag = flag or line.Kind == "Flag"
	end
	setSpot(self, "SpotPlate", up)
	setSpot(self, "SpotPlateFlag", flag)
end

-- A line's TextSize, width and stretch for `plain`, its words readable on the plate.
local function reword(self: Announce, line: Line, plain: string, rich: string)
	if self._look == "Splat" and line.Kind == "Kill" then -- (2026-11-09) the band's words are capitals, as drawn (DOUBLE SPLAT); tags stay lower case
		plain = string.upper(plain)
		rich = string.gsub(string.upper(rich), "%b<>", string.lower)
	end
	local size, width, stretch = Announce.fitLine(plain, self._look, self._font) -- (2026-11-18, FinalV5) in the row's own font
	line.Plain, line.Rich = plain, Announce.onPlate(rich, self._a.Ink)
	line.Size, line.Width, line.Stretch = size, width, stretch
	local row = line.Row
	if row ~= nil then
		row.Shown = nil -- laid out again on the next draw
	end
end

-- Queues a line (waiting lines by priority, first come first within one, `front` = first within it; QueueMax at most).
-- `kind` "Kill" is a kill-banner line (`feat` its KillFeats kind).
local function push(self: Announce, kind: string, priority: number, plain: string, rich: string, now: number, front: boolean?, feat: string?)
	local line: Line = {
		Kind = kind,
		Feat = feat,
		Priority = priority,
		Plain = plain,
		Rich = rich,
		Hold = if kind == "Flag" then Announce.FlagHold elseif kind == "Kill" then Announce.KillHold else Announce.Hold,
		QueuedAt = now,
		Aged = 0,
		At = math.huge,
		ExitAt = math.huge,
		Size = 0,
		Width = 0,
		Stretch = 1,
		Slot = 1,
		From = 1,
		MoveAt = -math.huge,
		Leaving = false,
		PunchAt = nil,
		Row = nil,
		Seed = 0,
		Lower = 0,
		Alpha = 0,
	}
	reword(self, line, plain, rich)
	local queue = self._queue
	local at = #queue + 1
	for index, waiting in queue do
		if line.Priority > waiting.Priority or (front and line.Priority == waiting.Priority) then
			at = index
			break
		end
	end
	table.insert(queue, at, line)
	while #queue > Announce.QueueMax do
		table.remove(queue)
	end
end

-- Where a line is in the stack `now`: 1 the main row, 2 the second, between while it moves (a soft spring: a back-out
-- that overshoots about 4 %).
local function slotAt(line: Line, now: number): number
	local u = (now - line.MoveAt) / Announce.StackMove
	if u <= 0 then
		return line.From
	elseif u >= 1 then
		return line.Slot
	end
	return line.From + (line.Slot - line.From) * Goo.outBack(u, 1.2)
end

local function moveTo(line: Line, slot: number, now: number)
	if line.Slot ~= slot then
		line.From = slotAt(line, now)
		line.MoveAt = now
		line.Slot = slot
	end
end

-- The line holding `slot` (not leaving), if any.
local function inSlot(self: Announce, slot: number): Line?
	for _, line in self._rows do
		if not line.Leaving and line.Slot == slot then
			return line
		end
	end
	return nil
end

-- A line leaves the stack: it dries where it is, from now (or from its own time if that is sooner).
local function leave(line: Line, now: number)
	line.Leaving = true
	if now < line.ExitAt then
		line.ExitAt = now
	end
end

-- Lands `line` in `slot` now: it holds once landed (the kill banner's landing), then dries.
local function start(self: Announce, line: Line, slot: number, now: number)
	line.At = now
	line.ExitAt = now + InkSplat.landEnd(BANNER_LAND) + line.Hold
	line.Slot, line.From, line.MoveAt = slot, slot, -math.huge
	line.Seed = 7919 * (#self._rows + 1) + math.floor(now * 1000)
	table.insert(self._rows, line)
	self._lastStart = now
end

-- (the lead's stack, 2026-10-22) Lands `line` if it can: on top (the main row's line easing down to the second row, the
-- second row's pushed out) unless the main row's line outranks it, then in the second row (pushing out the line there).
-- It waits while both rows outrank it, or while the line it would push out has shown less than MinShow.
local function place(self: Announce, line: Line, now: number): boolean
	local main, second = inSlot(self, 1), inSlot(self, 2)
	local slot = if main ~= nil and line.Priority < main.Priority then 2 else 1
	local out: Line? = if slot == 2 or main ~= nil then second else nil
	if out ~= nil and (line.Priority < out.Priority or now - out.At < Announce.MinShow) then
		return false
	end
	if out ~= nil then
		leave(out, now)
	end
	if slot == 1 and main ~= nil then
		moveTo(main, 2, now)
	end
	start(self, line, slot, now)
	return true
end

-- The stack this frame: waiting lines age (only while lines hold the plate) and go stale; a call-out / the countdown
-- cuts every row but a flag row (one a call-out cut early shows again after it); a row whose hold is over dries where
-- it is and leaves once dried; a second row with no main row above it eases back up; the next line lands when the spot
-- is free and StackGap has passed since the last one. `dt` = the time since the last Step.
local function stepStack(self: Announce, now: number, dt: number)
	local queue, rows = self._queue, self._rows
	local busy = #rows > 0 -- lines held the plate (showing, moving or drying) since the last Step
	for index = #queue, 1, -1 do
		local waiting = queue[index]
		if busy then
			waiting.Aged += math.min(dt, math.max(0, now - waiting.QueuedAt)) -- (only the time it was really waiting)
		end
		if waiting.Aged >= Announce.QueueLife or now - waiting.QueuedAt >= Announce.WaitMax then
			table.remove(queue, index)
		end
	end
	local callout, countdown = spot(self, "SpotCallout"), spot(self, "SpotCountdown")
	-- (2026-11-18, the lead, after the live Duel) the Duel's round-end words (GameplayHUDNew.RoundEnd's RoundEndSpot, which
	-- HudCallouts adds to SpotCallout) take the spot at once: a row they cut goes now, without its dry-away (0.64 s under
	-- WON) and without coming back after them
	local roundEnd = spot(self, "RoundEndSpot")
	for _, line in rows do
		if not line.Leaving and line.Kind ~= "Flag" and (callout or countdown) then
			if roundEnd then
				leave(line, now)
				line.ExitAt = now - InkSplat.dryEnd() - 1e-3
			else
				if callout and now - line.At < Announce.MinShow then
					push(self, line.Kind, line.Priority, line.Plain, line.Rich, now, true, line.Feat)
				end
				leave(line, now)
			end
		elseif not line.Leaving and now >= line.ExitAt then
			line.Leaving = true
		end
	end
	local dried = InkSplat.dryEnd()
	for index = #rows, 1, -1 do
		local line = rows[index]
		if line.Leaving and now >= line.ExitAt + dried then
			local row = line.Row
			if row ~= nil then
				row.Shown = nil
				row.Unit.Visible = false
				line.Row = nil
			end
			table.remove(rows, index)
		end
	end
	if inSlot(self, 1) == nil then
		local second = inSlot(self, 2)
		if second ~= nil then
			moveTo(second, 1, now) -- the stack eases back up
		end
	end
	local head = queue[1]
	if head ~= nil and self._visible and not callout and now >= self._lastStart + Announce.StackGap then
		if head.Kind == "Flag" or not (spot(self, "SpotBanner") or countdown) then
			if place(self, head, now) then
				table.remove(queue, 1)
			end
		end
	end
	writeSpot(self)
end

-- (2026-10-22) A kill-banner line (HudCallouts' "important feed": the viewer's Double Splat, Revenge, ...; `kind` its
-- KillFeats kind) in its own words, priority Mine. A chain line (Double -> Triple Splat) takes over the chain line on the
-- plate (a punch, a fresh stamp, its hold starts over, up to the main row unless that outranks it) or waiting. The
-- streak's banner is never shown: the stack's own streak lines show every streak (D10).
function Announce.KillLine(self: Announce, text: string, kind: string?, now: number)
	local feat = kind or "Feat"
	if text == "" or feat == "Streak" then
		return
	end
	local rich = Goo.rich(text, nil)
	if feat == "Notice" then -- (2026-11-09) HudCallouts' time and notification call-outs on the Splat band: the same words again are shown longer
		local capitals = string.upper(text)
		for _, shown in self._rows do
			if shown.Feat == "Notice" and shown.Plain == capitals and not shown.Leaving then
				shown.ExitAt = math.max(shown.ExitAt, now + shown.Hold)
				return
			end
		end
		for _, waiting in self._queue do
			if waiting.Feat == "Notice" and waiting.Plain == capitals then
				return
			end
		end
	end
	if feat == "Chain" then
		for _, line in self._rows do
			if line.Feat == "Chain" and not line.Leaving then
				reword(self, line, text, rich)
				line.PunchAt = now
				line.ExitAt = now + InkSplat.landEnd(BANNER_LAND) + line.Hold
				local main = inSlot(self, 1)
				if line.Slot == 2 and (main == nil or line.Priority >= main.Priority) then
					if main ~= nil then
						moveTo(main, 2, now)
					end
					moveTo(line, 1, now)
				end
				return
			end
		end
		for _, waiting in self._queue do
			if waiting.Feat == "Chain" then
				reword(self, waiting, text, rich)
				waiting.QueuedAt = now
				waiting.Aged = 0
				return
			end
		end
	end
	push(self, "Kill", Announce.Priority.Mine, text, rich, now, false, feat)
end

-- HudCallouts' kill-banner lines handed over since the last Step (INBOX: "kind \t now \t text", one a line).
local function drainInbox(self: Announce, now: number)
	local inbox = self._screen:GetAttribute(INBOX)
	if type(inbox) ~= "string" or inbox == "" then
		return
	end
	self._screen:SetAttribute(INBOX, nil)
	for entry in string.gmatch(inbox, "[^\n]+") do
		local kind, at, text = string.match(entry, "^([^\t]*)\t([^\t]*)\t(.*)$")
		if kind ~= nil and text ~= nil and text ~= "" then
			Announce.KillLine(self, text, kind, math.min(tonumber(at) or now, now))
		end
	end
end

-- Lane B this frame: the banner showing frees the lane once it has dried; the next one starts.
local function stepBanner(self: Announce, now: number)
	local banner = self._banner
	if banner ~= nil and now > banner.ExitAt + Announce.BannerFree then
		local nextBanner = table.remove(self._bannerQueue, 1)
		if nextBanner ~= nil then
			nextBanner.At = now
			nextBanner.ExitAt = now + Announce.BannerHold
		end
		self._banner = nextBanner
	end
end

------------------------------------------------------------------------------------------------
-- What the lines announce
------------------------------------------------------------------------------------------------

local function inkOf(self: Announce, id: number): Color3
	local store = self._store
	local ok, color = pcall(function(): any
		return store:InkColor(id)
	end)
	if ok and typeof(color) == "Color3" then
		return color
	end
	local entry = store:Get(id)
	return Goo.teamInk(store, if entry ~= nil then entry.TeamId else nil, store:LocalTeam())
end

local function localId(self: Announce): number?
	local player = self._store.Player
	return if type(player) == "table" then player.CombatantId else nil
end

-- A new match: the streaks, the 1st and the 20 s quiet start over.
local function noteMatch(self: Announce, now: number)
	local match = self._store.Match
	local id = if type(match) == "table" then match.MatchId else nil
	if id ~= self._matchId or self._matchSeen == -math.huge then
		self._matchId = id
		self._matchSeen = now
		table.clear(self._streaks)
		table.clear(self._kills)
		self._leader = nil
		self._lastFirst = -math.huge
		self._scanDirty = true -- (2026-11-12, audit client_ui_hud#1) the streaks start over: scan again
	end
end

-- (N4 / N5) Every 5 splats in a row, for every player: the record's Streak (the Store's field, D11) and KillFeats'
-- count, whichever is higher (the server's covers a late join; KillFeats' stands in while the Store has no Streak or
-- its record lags a frame). A first sight (a late join, a new match) only remembers; a streak that passes a multiple
-- of 5 announces that multiple.
local function watchStreaks(self: Announce, entries: { any }, now: number)
	local feats = self._feats
	local me = localId(self)
	for _, entry in entries do
		local id = entry.Id
		local fromStore: number? = if type(entry.Streak) == "number" then entry.Streak else nil
		local fromFeats: number? = nil
		if feats ~= nil then
			local ok, value = pcall(feats.Streak, feats, id)
			fromFeats = if ok and type(value) == "number" then value else nil
		end
		local streak: number? = if fromStore ~= nil and fromFeats ~= nil then math.max(fromStore, fromFeats) else (fromStore or fromFeats)
		if streak ~= nil then
			self._source = if fromStore ~= nil and (fromFeats == nil or fromStore >= fromFeats) then "Store" else "KillFeats"
			local last = self._streaks[id]
			self._streaks[id] = streak
			local step = Announce.StreakStep
			local reached = math.floor(streak / step) * step
			if last ~= nil and reached > 0 and reached > last then
				local plain, rich = Announce.streakLine(self._store:Name(id), inkOf(self, id), reached)
				local priority = if id == me then Announce.Priority.Mine else Announce.Priority.Streak
				push(self, "Streak", priority, plain, rich, now)
			end
		end
	end
end

-- (N7 / D12) A splat that puts someone first: "<NAME> TOOK 1ST!" (at most one every 6 s, none in the first 20 s).
local function watchLeader(self: Announce, entries: { any }, now: number)
	local leader = Announce.leaderOf(entries)
	local id: number? = if leader ~= nil then leader.Id else nil
	local was = self._leader
	local lastKills = if id ~= nil then self._kills[id] else nil
	for _, entry in entries do
		self._kills[entry.Id] = entry.Kills
	end
	self._leader = id
	if leader == nil or id == nil or was == nil or id == was then
		return
	end
	local kills = leader.Kills or 0
	if kills <= 0 or lastKills == nil or kills <= lastKills then
		return -- not taken with a splat (the old 1st died or left)
	end
	if now - self._matchSeen < Announce.FirstQuiet or now - self._lastFirst < Announce.FirstGap then
		return
	end
	self._lastFirst = now
	local plain, rich = Announce.firstLine(self._store:Name(id), inkOf(self, id))
	push(self, "First", Announce.Priority.First, plain, rich, now)
end

-- (N9) A CTF flag banner (Notify Kind "Banner", Data { Id, TeamId, FlagTeamId }).
function Announce.OnEvent(self: Announce, name: string, payload: any, now: number)
	if name == "CombatantEliminated" then
		self._scanDirty = true -- (2026-11-12, audit client_ui_hud#1) KillFeats' streaks moved: scan on the next Step
	end
	if name ~= "Notify" or type(payload) ~= "table" or payload.Kind ~= "Banner" then
		return
	end
	local data = if type(payload.Data) == "table" then payload.Data else payload
	local id = data.Id
	if type(id) ~= "string" or Announce.FlagRest[id] == nil then
		return
	end
	local store = self._store
	local teamId, flagTeamId = tonumber(data.TeamId), tonumber(data.FlagTeamId)
	-- whose word it is (GameplayHUDNew.flagLine): the flag's team when it returns, else the team that acted
	local who: number? = if id == "FlagReturned"
		then (flagTeamId or teamId)
		else (teamId or (if flagTeamId ~= nil then 3 - flagTeamId else nil))
	if who == nil or who <= 0 then
		return
	end
	local myTeam = store:LocalTeam()
	local plain, rich = Announce.flagLine(id, store:TeamName(who), Goo.teamInk(store, who, myTeam), Goo.teamInk(store, myTeam, myTeam), flagTeamId == myTeam)
	if plain ~= nil and rich ~= nil then
		push(self, "Flag", Announce.Priority.Flag, plain, rich, now)
	end
end

-- The key cap's text for slot `key` on this device ("" on touch: no cap).
local function keyCap(self: Announce, key: string): string
	if self._device == "Touch" then
		return ""
	end
	if KeyHints ~= nil and type(KeyHints.text) == "function" then
		local ok, text = pcall(KeyHints.text, if key == "X" then "Special" else "Grenade", self._device)
		if ok and type(text) == "string" and text ~= "" then
			return text
		end
	end
	return key
end

-- (N8, D13) The X or G slot came off its lock (a use's or a spawn's): "<Ability> ready!" on lane B. A newer banner
-- cuts the one showing short (abPush). Nothing while the HUD is away.
function Announce.AbilityReady(self: Announce, key: string, abilityId: string?, tier: string?, now: number)
	local slot = string.upper(tostring(key))
	if (slot ~= "X" and slot ~= "G") or type(abilityId) ~= "string" or abilityId == "" or not self._visible then
		return
	end
	if self._root:GetAttribute(ABILITY_BANNER) ~= true then
		return -- (2026-10-22) the ability banner is off: no banner, no queue
	end
	local tierName: string = if type(tier) == "string" and TIERS[tier] then tier else "Common"
	if not (type(tier) == "string" and TIERS[tier]) and ItemRarity ~= nil then
		local ok, found = pcall(ItemRarity.of, abilityId)
		tierName = if ok and type(found) == "string" and TIERS[found] then found else "Common"
	end
	local name = Announce.abilityName(abilityId)
	local keyText = keyCap(self, slot)
	local banner: Banner = {
		Key = slot,
		Ability = abilityId,
		Tier = tierName,
		Name = name,
		Rest = " ready!",
		KeyText = keyText,
		At = now,
		ExitAt = now + Announce.BannerHold,
		Layout = Announce.bannerLayout(name, " ready!", keyText, self._font), -- (2026-11-18, FinalV5) the bound font
	}
	local showing = self._banner
	if showing ~= nil and now < showing.ExitAt + 0.3 then
		showing.ExitAt = math.min(showing.ExitAt, now)
		for index = #self._bannerQueue, 1, -1 do
			if self._bannerQueue[index].Key == slot then
				table.remove(self._bannerQueue, index) -- the same slot again: the newer one stands
			end
		end
		table.insert(self._bannerQueue, banner)
	else
		self._banner = banner
	end
end

------------------------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------------------------

-- Writes a part's look `alpha` of the way from invisible to its authored one (times the screen's visibility while it
-- fades). Every frame while its lane shows, never from a cache: a transition's write-back can't stick.
local function fadeTo(self: Announce, part: Instance, alpha: number)
	Fade.apply(part, math.clamp(1 - alpha * self._screenAlpha, 0, 1))
end

local function setScale(scale: UIScale, value: number)
	local v = math.max(value, 0.001)
	if math.abs(scale.Scale - v) > 1e-4 then
		scale.Scale = v
	end
end

-- Hides a lane (its parts write their looks again every frame once it shows).
local function hideLane(lane: GuiObject)
	if lane.Visible then
		lane.Visible = false
	end
end

-- The plate's motion `at` s after it showed, `leaving` s into its drying (0 while holding): (scale, wiggle sx, sy,
-- turn, alpha); GooFx off: no wiggle.
local function plateMotion(self: Announce, at: number, leaving: number): (number, number, number, number, number)
	local scale, _, alpha = Goo.land(at, Goo.Presets.PlatePop, 2.2, 1)
	if leaving > 0 then
		local dryScale, dryAlpha = Goo.dry(leaving, 1.6)
		scale *= dryScale
		alpha *= dryAlpha
	end
	if not self._goo then
		return scale, 1, 1, 0, alpha
	end
	local sx, sy, turn = Goo.wiggleCalm(at - 0.18)
	return scale, sx, sy, turn, alpha
end

-- Where a part anchored at 0.5 sits when it grows kx / ky times about q (a share of its parent's box) instead of about its
-- own middle: q + (0.5 - q) * k. Every part is anchored at 0.5 (CONTRACT.md), so this keeps the plate's middle still.
local function pivotPosition(q: Vector2, kx: number, ky: number): UDim2
	return UDim2.fromScale(q.X + (0.5 - q.X) * kx, q.Y + (0.5 - q.Y) * ky)
end

-- The unit (plate + words) `scale` times (UIScale) with the wiggle's squash (Size) and tilt, about the plate's middle `q`.
local function moveUnit(unit: GuiObject, q: Vector2, scale: number, sx: number, sy: number, turn: number)
	local size = UDim2.fromScale(sx, sy)
	if unit.Size ~= size then
		unit.Size = size
	end
	local position = pivotPosition(q, scale * sx, scale * sy)
	if unit.Position ~= position then
		unit.Position = position
	end
	if math.abs(unit.Rotation - turn) > 1e-3 then
		unit.Rotation = turn
	end
end

-- The droplets flick out from under the plate (Goo.dropNudge); GooFx off: none.
local function stepDrops(self: Announce, drops: { Drop }, at: number, alpha: number)
	for index, drop in drops do
		local part = drop.Part
		local grow, pull = 0, 1
		if self._goo then
			grow, pull = Goo.dropNudge(index, at)
		end
		if part.Visible ~= (grow > 0) then
			part.Visible = grow > 0
		end
		if grow > 0 then
			local offset = (GOO_MID - drop.Centre) * pull * 0.3
			local position = drop.Position + UDim2.fromScale(offset.X / GOO.X, offset.Y / GOO.Y)
			local size = UDim2.new(drop.Size.X.Scale * grow, 0, drop.Size.Y.Scale * grow, 0)
			if part.Position ~= position then
				part.Position = position
			end
			if part.Size ~= size then
				part.Size = size
			end
			fadeTo(self, part, alpha)
		end
	end
end

-- The line's markup with every coloured word in the shadow's colour (`ink`, default the outline's). The shadow must be
-- RichText with the same markup: under TextScaled, RichText and plain text size differently, and a plain shadow came out
-- narrower than the line and drifted off its letters toward the ends (the user's "fix the stroke & drop shadow", 10-21).
local function shadowMarkup(rich: string, ink: Color3?): string
	return (string.gsub(rich, '<font color="#%x+">', '<font color="#' .. (ink or OUTLINE):ToHex() .. '">'))
end
Announce.shadowMarkup = shadowMarkup

-- (2026-11-09) A Splat row laid out for `line`: the band's middle stretched to the words, a splat on each end, the words on
-- its centre line; a longer band tilts less, so its ends swing no further.
local function layoutSplatRow(row: Row, line: Line)
	local S = Announce.Splat
	local width = S.RowW * line.Stretch
	local panelW = S.PanelW + width - S.RowW
	local boxW = panelW + S.PanelBoxW - S.PanelW
	row.Unit.Size = UDim2.fromScale(line.Stretch, 1)
	local leftW = S.CutPx.X / S.PicPx.X * S.PanelBoxW
	local rightW = (S.PicPx.X - S.CutPx.Y) / S.PicPx.X * S.PanelBoxW
	local left = 0.5 - boxW / 2 / width
	local spots = {
		{ left + leftW / 2 / width, leftW / width },
		{ 0.5 + (leftW - rightW) / 2 / width, (boxW - leftW - rightW + 1.5) / width }, -- (the middle laps 0.75 px under each end: no hairline on a tilted join)
		{ 1 - left - rightW / 2 / width, rightW / width },
	}
	for index, part in row.Slices do
		local spot = spots[index]
		part.Position = UDim2.fromScale(spot[1], 0.5)
		part.Size = UDim2.fromScale(spot[2], S.PanelBoxH / S.RowH)
	end
	local parts = row.Splat :: SplatParts
	local leftEnd, rightEnd = 0.5 - panelW / 2 / width, 0.5 + panelW / 2 / width
	parts.Left.Position = UDim2.fromScale(leftEnd + S.SplatLeft.X / width, 0.5 + S.SplatLeft.Y / S.RowH)
	parts.Right.Position = UDim2.fromScale(rightEnd + S.SplatRight.X / width, 0.5 + S.SplatRight.Y / S.RowH)
	local splatSize = UDim2.fromScale(S.SplatBox / width, S.SplatBox / S.RowH)
	parts.Left.Size = splatSize
	parts.Right.Size = splatSize
	if parts.Sheen ~= nil then
		(parts.Sheen :: ImageLabel).Size = UDim2.fromScale(boxW / width, S.PanelBoxH / S.RowH)
	end
	row.Tilt = S.Tilt * math.sqrt(S.PanelW / panelW)
	row.Line.Text = line.Rich
	row.Line.Position = UDim2.fromScale(0.5 + S.Text.X / width, 0.5 + S.Text.Y / S.RowH)
	row.Line.Size = UDim2.fromScale((line.Width * 1.04 + 6) / width, line.Size / S.RowH)
	row.Line.Rotation = 0
end

-- A row laid out for `line`: the slash's middle stretched to the line's width; the words on the band's straight run,
-- tilted with it (the KillBanner's -4.47 deg, flatter as the middle stretches), their dark drop A_DROP under them;
-- (2026-10-29) the slash without its dots unless `dots`.
local function layoutRow(row: Row, line: Line, dots: boolean?)
	row.Shown = line
	if row.Splat ~= nil then
		layoutSplatRow(row, line)
		return
	end
	local width = ROW_W * line.Stretch
	row.Unit.Size = UDim2.fromScale(line.Stretch, 1)
	if #row.Slices == 3 then
		for index, slice in slices(width) do
			local part = row.Slices[index]
			part.Position = UDim2.fromScale(slice.X, 0.5)
			part.Size = UDim2.fromScale(slice.W, 1)
		end
		paintSlices(row, dots == true)
	end
	local rise, run = BAND_RISE * ROW_UNIT, (TEXT_EDGE.Y - TEXT_EDGE.X) * ROW_UNIT
	local turn = TITLE.Turn * math.atan(rise / (run + width - ROW_W)) / math.atan(rise / run)
	local x = 0.5 + (TITLE.X - 0.5) * ROW_W / width
	local box = UDim2.fromScale((line.Width * 1.04 + 6) / width, line.Size / ROW_H)
	row.Line.Text = line.Rich
	row.Line.Position = UDim2.fromScale(x, TITLE.Y)
	row.Line.Size = box
	row.Line.Rotation = turn
	local shadow = row.Shadow
	if shadow ~= nil then
		shadow.Text = shadowMarkup(line.Rich, shadow.TextColor3)
		shadow.Position = UDim2.fromScale(x, TITLE.Y + A_DROP / ROW_H)
		shadow.Size = box
		shadow.Rotation = turn
	end
end

-- A free row for `line` (ROWS at most; with none free, the oldest drying line gives its row up).
local function rowFor(self: Announce, line: Line): Row?
	local used: { [Row]: boolean } = {}
	for _, other in self._rows do
		if other.Row ~= nil then
			used[other.Row :: Row] = true
		end
	end
	for _, row in self._a.Rows do
		if not used[row] then
			line.Row = row
			row.Shown = nil
			return row
		end
	end
	for _, other in self._rows do
		local row = other.Row
		if other ~= line and other.Leaving and row ~= nil then
			other.Row = nil -- (it dries out of sight)
			line.Row = row
			row.Shown = nil
			return row
		end
	end
	return nil
end

-- A row's droplets (HudCallouts' spray on the five Drop parts): they fly as it hits (and again with a punch), sit,
-- and dry; none with GooFx off, under reduced motion or on a low graphics tier; (2026-10-29) none unless the Dots switch
-- is on.
local function stepRowDrops(self: Announce, row: Row, line: Line, now: number, alpha: number, reduced: boolean)
	local launchAt = math.max(line.At + InkSplat.scaled(DROPS_AT), line.PunchAt or -math.huge)
	local count = if self._goo and self._dots and not reduced and now >= launchAt
		then InkSplat.dropletCount(#row.Drops)
		else 0
	local drops = if count > 0 then InkSplat.drops(count, DROPS, line.Seed + math.floor(launchAt * 1000)) else nil
	local width = ROW_W * line.Stretch
	for index, part in row.Drops do
		local drop = if drops ~= nil then drops[index] else nil
		local pose = if drop ~= nil then InkSplat.drop(now - launchAt, drop, 0.42 * ROW_W, DROPS, 1) else nil
		if pose == nil then
			if part.Visible then
				part.Visible = false
			end
		else
			part.Position = UDim2.fromScale(0.5 + pose.X / width, 0.5 + pose.Y / ROW_H)
			part.Size = UDim2.fromScale(pose.Width / width, pose.Height / ROW_H)
			part.Rotation = pose.Rotation
			fadeTo(self, part, alpha * pose.Alpha)
			if not part.Visible then
				part.Visible = true
			end
		end
	end
end

-- (2026-11-09) The Splat row's own effects, on top of what drawRow gives every row: the ends burst in one after the other with a
-- twist; the band flashes white as it hits; a shine runs along it; the ends breathe while it holds and shrink first as it
-- dries; a chain line (PunchAt) bursts them again. Reduced motion: only the ends' drying.
local function stepSplat(self: Announce, row: Row, line: Line, now: number, reduced: boolean)
	local parts = row.Splat :: SplatParts
	local ink = self._a.Ink
	-- the words' outline follows the row's size (a UIScale leaves a UIStroke's thickness alone): x0.6 in the second row
	if parts.Stroke ~= nil then
		local screen = self._root.AbsoluteSize
		local want = math.max(Announce.Splat.Outline * math.min(screen.X / DESIGN.X, screen.Y / DESIGN.Y) * row.Scale.Scale, 0.75)
		if math.abs((parts.Stroke :: UIStroke).Thickness - want) > 0.02 then
			(parts.Stroke :: UIStroke).Thickness = want
		end
	end
	local hitAt = InkSplat.scaled(BANNER_LAND.Hit)
	local from = line.At
	local punchAt = line.PunchAt
	if punchAt ~= nil and now >= punchAt then
		from = punchAt - hitAt * 0.5 -- a chain take-over: the ends go again at once
	end
	local age = now - from
	local dried = if now > line.ExitAt then math.clamp((now - line.ExitAt) / 0.25, 0, 1) else 0
	local function burst(delay: number, turn: number, pose: UIScale, part: GuiObject, phase: number)
		local t = age - delay
		local k, spin = 1, 0
		if not reduced then
			local u = math.clamp(t / 0.3, 0, 1)
			local v = u - 1
			local back = 1 + 3.2 * v * v * v + 2.2 * v * v -- out-back
			k = if t <= 0 then 0.001 else 0.25 + 0.75 * back
			spin = turn * (1 - (1 - (1 - u) ^ 3))
			if u >= 1 then
				k *= 1 + 0.025 * math.sin(now * 3.4 + phase)
			end
		end
		setScale(pose, k * (1 - 0.45 * dried))
		if math.abs(part.Rotation - spin) > 1e-3 then
			part.Rotation = spin
		end
	end
	burst(hitAt * 0.55, -24, parts.LeftPose, parts.Left, line.Seed)
	burst(hitAt * 0.85, 24, parts.RightPose, parts.Right, line.Seed + 2)
	-- the white flash as the band hits (the band and both ends, from their ink)
	local flashAge = age - hitAt
	local flash = if not reduced and flashAge >= 0 and flashAge < 0.22 then 0.7 * (1 - flashAge / 0.22) else 0
	if math.abs(flash - row.Flash) > 1e-3 then
		row.Flash = flash
		local color = ink:Lerp(WHITE, flash)
		for _, part in row.Slices do
			if part:IsA("ImageLabel") then
				part.ImageColor3 = color
			end
		end
		for _, part in { parts.Left, parts.Right } do
			if part:IsA("ImageLabel") then
				part.ImageColor3 = color
			end
		end
	end
	-- the shine along the band
	local sheen, gradient = parts.Sheen, parts.SheenG
	if sheen ~= nil then
		local u = (age - hitAt * 1.1) / 0.55
		local on = not reduced and u >= 0 and u < 1
		if sheen.Visible ~= on then
			sheen.Visible = on
		end
		if on and gradient ~= nil then
			gradient.Offset = Vector2.new(-1 + 2 * u, 0)
		end
	end
end

-- A row's look `now`: its slot (the second row x0.72, 85 %, 0.84 rows lower; between while it moves) times the kill
-- banner's landing, punch and drying; its words stamp; its droplets fly.
local function drawRow(self: Announce, line: Line, now: number, reduced: boolean)
	local row = line.Row or (if line.Leaving then nil else rowFor(self, line))
	if row == nil then
		return
	end
	if row.Shown ~= line then
		layoutRow(row, line, self._dots)
	end
	local unit = row.Unit
	local age = now - line.At
	local pose = InkSplat.land(age, BANNER_LAND, 1, nil, reduced)
	local scale, alpha = pose.Scale, pose.Alpha
	local stampAge = age - InkSplat.scaled(TITLE_AT)
	local punchAt = line.PunchAt
	if punchAt ~= nil and now >= punchAt then
		scale *= InkSplat.punch(now - punchAt, 1.12, reduced)
		stampAge = now - punchAt
	end
	if now > line.ExitAt then
		local dry = InkSplat.dry(now - line.ExitAt, reduced)
		scale *= dry.Scale
		alpha *= dry.Alpha
	end
	local lower = slotAt(line, now) - 1 -- 0 the main row .. 1 the second (a little past while it springs)
	local splat = row.Splat -- (2026-11-09) the Splat look's own second row
	local row2Scale = if splat ~= nil then Announce.Splat.Row2Scale else ROW2_SCALE
	local row2Dy = if splat ~= nil then Announce.Splat.Row2Dy else ROW2_DY
	local row2Alpha = if splat ~= nil then Announce.Splat.Row2Alpha else ROW2_ALPHA
	-- (2026-11-10) the Splat look's giggle from its hit (a chain take-over: from the ends' new burst, as stepSplat)
	local giggleTurn, giggleGrow = 0, 1
	if splat ~= nil and self._giggle then
		local hitAt = InkSplat.scaled(BANNER_LAND.Hit)
		local from = if punchAt ~= nil and now >= punchAt then punchAt - hitAt * 0.5 else line.At
		giggleTurn, giggleGrow = Announce.giggle(now - from - hitAt, reduced)
	end
	line.Giggle = giggleTurn
	setScale(row.Scale, scale * giggleGrow * (1 + (row2Scale - 1) * lower))
	local position = UDim2.fromScale(0.5, 0.5 + row2Dy * lower)
	if unit.Position ~= position then
		unit.Position = position
	end
	local rotation = (if splat ~= nil then row.Tilt else row.Home) + (pose.Rotation + giggleTurn) / line.Stretch -- a long row turns less: its ends swing no further
	if math.abs(unit.Rotation - rotation) > 1e-3 then
		unit.Rotation = rotation
	end
	local z = if line.Leaving then 1 elseif line.Slot == 1 then 3 else 2
	if unit.ZIndex ~= z then
		unit.ZIndex = z
	end
	local shown = alpha * (1 + (row2Alpha - 1) * math.clamp(lower, 0, 1))
	line.Lower, line.Alpha = lower, shown
	fadeTo(self, unit, shown)
	local stamp = if stampAge < 0 then 0.001 else InkSplat.land(stampAge, InkSplat.Presets.Stamp, 1, 1.6, reduced).Scale
	for _, slam in row.Stamps do
		setScale(slam, stamp)
	end
	stepRowDrops(self, row, line, now, shown, reduced)
	if splat ~= nil then
		stepSplat(self, row, line, now, reduced)
	end
	if not unit.Visible then
		unit.Visible = true
	end
end

local function drawStack(self: Announce, now: number)
	local a = self._a
	if #self._rows == 0 or not self._visible then
		for _, row in a.Rows do
			if row.Unit.Visible then
				row.Unit.Visible = false
			end
		end
		hideLane(a.Lane)
		return
	end
	local reduced = UiFx ~= nil and UiFx.IsReducedMotion() == true
	local used: { [Row]: boolean } = {}
	for _, line in self._rows do
		drawRow(self, line, now, reduced)
		if line.Row ~= nil then
			used[line.Row :: Row] = true
		end
	end
	for _, row in a.Rows do
		if not used[row] and row.Unit.Visible then
			row.Unit.Visible = false
			row.Shown = nil
		end
	end
	if not a.Lane.Visible then
		a.Lane.Visible = true
	end
end

-- The banner's icon: the X slot's picture (the Abilities frame's Icon_<id> / IconDefault), the G slot's 3-D model.
local function setIcon(self: Announce, b: LaneB, banner: Banner)
	local image = b.Image
	if image == nil then
		return
	end
	local abilities = self._screen:FindFirstChild("Abilities")
	local picture: any = if abilities ~= nil then abilities:GetAttribute("Icon_" .. banner.Ability) else nil
	if banner.Key == "X" and picture == nil and abilities ~= nil then
		picture = abilities:GetAttribute("IconDefault")
	end
	if type(picture) == "string" and picture ~= "" then
		if b.Model ~= nil and WeaponIcon ~= nil then
			pcall(WeaponIcon.Clear, image)
			b.Model = nil
		end
		image.Image = picture
		return
	end
	image.Image = ""
	if WeaponIcon ~= nil and b.Model ~= banner.Ability then
		pcall(WeaponIcon.Clear, image)
		local ok, shown = pcall(WeaponIcon.Set, image, banner.Ability, Vector2.new(1, 1), "Model")
		b.Model = if ok and shown then banner.Ability else nil
	end
end

-- Lane B's row for `banner`: icon, the name in its rarity, " ready!", the key cap; the plate stretched.
local function layoutBanner(self: Announce, b: LaneB, banner: Banner)
	local layout = banner.Layout
	local look = Goo.rarity(banner.Tier)
	local y = B_TEXT_Y / GOO.Y
	local height = layout.Size / GOO.Y
	local left = layout.Left
	b.Plate.Size = UDim2.fromScale(layout.Stretch, 1)
	b.Plate.Position = pivotPosition(B_Q, layout.Stretch, 1)
	b.Icon.Position = UDim2.fromScale((left + B_ICON / 2) / GOO.X, y)
	if b.Ring ~= nil then
		(b.Ring :: GuiObject).BackgroundColor3 = look.Ink
	end
	setIcon(self, b, banner)
	local textLeft = left + B_ICON + B_GAP
	local nameWidth = layout.NameWidth * 1.02 + 2
	local nameBox = UDim2.fromScale(nameWidth / GOO.X, height)
	b.Name.Text = banner.Name
	b.Name.Position = UDim2.fromScale((textLeft + nameWidth / 2) / GOO.X, y)
	b.Name.Size = nameBox
	b.Gradient.Color = look.Gradient
	local edge = b.NameEdge
	if edge ~= nil then
		edge.Text = banner.Name
		edge.Position = b.Name.Position
		edge.Size = nameBox
	end
	b.Rest.Text = banner.Rest
	local restWidth = layout.RestWidth * 1.04 + 4
	b.Rest.Position = UDim2.fromScale((textLeft + layout.NameWidth + restWidth / 2) / GOO.X, y)
	b.Rest.Size = UDim2.fromScale(restWidth / GOO.X, height)
	local shadow = b.Shadow
	if shadow ~= nil then
		shadow.Text = banner.Name .. banner.Rest
		local shadowWidth = (layout.NameWidth + layout.RestWidth) * 1.04 + 4
		shadow.Position = UDim2.fromScale((textLeft + shadowWidth / 2) / GOO.X, (B_TEXT_Y + SHADOW_DROP) / GOO.Y)
		shadow.Size = UDim2.fromScale(shadowWidth / GOO.X, height)
	end
	local hasKey = banner.KeyText ~= ""
	b.Key.Visible = hasKey
	if hasKey then
		b.Key.Position = UDim2.fromScale((textLeft + layout.NameWidth + layout.RestWidth + B_KEY_GAP + B_KEY / 2) / GOO.X, y)
		if b.KeyLabel ~= nil then
			(b.KeyLabel :: TextLabel).Text = banner.KeyText
		end
	end
end

local function drawBanner(self: Announce, now: number)
	local b = self._b
	local banner = self._banner
	if banner == nil or not self._visible then
		hideLane(b.Lane)
		b.Shown = nil
		return
	end
	if b.Shown ~= banner then
		b.Shown = banner
		layoutBanner(self, b, banner)
	end
	local at = now - banner.At
	local scale, sx, sy, turn, alpha = plateMotion(self, at, math.max(0, now - banner.ExitAt))
	setScale(b.Scale, scale)
	moveUnit(b.Unit, B_Q, scale, sx, sy, turn)
	fadeTo(self, b.Body, alpha)
	stepDrops(self, b.Drops, at, alpha)
	-- the icon and key cap pop (no spin), the words fade in (no slide)
	setScale(b.IconScale, Goo.pop(at - 0.04, 0.22, 0.85, 1.05))
	local iconAlpha = alpha * u01(at - 0.04, 0.1)
	fadeTo(self, b.Icon, iconAlpha)
	if b.Model ~= nil and WeaponIcon ~= nil and b.Image ~= nil then
		pcall(WeaponIcon.SetTint, b.Image, WHITE, 1 - iconAlpha * self._screenAlpha)
	end
	local words = alpha * u01(at - 0.08, 0.12)
	for _, part in { b.Name, b.Rest, b.NameEdge, b.Shadow } :: { Instance? } do
		if part ~= nil then
			fadeTo(self, part, words)
		end
	end
	setScale(b.KeyScale, Goo.pop(at - 0.12, 0.2, 0.85, 1.05))
	fadeTo(self, b.Key, alpha * u01(at - 0.12, 0.1))
	if not b.Lane.Visible then
		b.Lane.Visible = true
	end
end

------------------------------------------------------------------------------------------------
-- Baking the template's parts (the Final draft, 2026-10-21)
------------------------------------------------------------------------------------------------

Announce.BakedBy = "Announce.bake"

--[[
	Bakes Screen.Announce into a template's Screen (StarterGui.UI.Drafts.GameplayHUDScreen_Final) as the template's own,
	editable parts: the tree Announce.new binds by name (CONTRACT.md), Archivable, without the runtime attribute, with the
	pictures (lane A's from the template's KillBanner: its slash, title font, colours and tilt), showing a sample line
	("LIAMBORN IS ON A 5 SPLAT STREAK") and banner ("Tidal Slam ready!" [X]) where the binder draws them. The binder hides both lanes when it binds and lays every line out again, so an edit to a
	part's look (pictures, colours, fonts, strokes, the lanes' Position / Size) carries into the game; the words'
	places on the bar and the plate's stretch are recomputed per line. A bake replaces an earlier bake (BakedBy) and
	refuses to replace an Announce someone else made. With `only` ("LaneA" or "LaneB") it rebakes just that lane inside
	the earlier bake and leaves the other lane (and any edit to it) as it is.
]]
function Announce.bake(screen: Instance, only: string?): GuiObject
	local old = screen:FindFirstChild("Announce")
	if old ~= nil and old:GetAttribute("BakedBy") ~= Announce.BakedBy then
		error("Announce.bake: " .. old:GetFullName() .. " exists and wasn't baked by Announce.bake", 2)
	end
	if only ~= nil and (only ~= "LaneA" and only ~= "LaneB" or old == nil or old:FindFirstChild(only) == nil) then
		error("Announce.bake: no earlier bake's " .. tostring(only) .. " to rebake", 2)
	end
	-- one lane: the whole tree is built away from the screen and only that lane moves in
	local parent = if only ~= nil then Instance.new("Folder") else screen
	if only == nil and old ~= nil then
		old:Destroy()
	end
	authoring = true
	local ok, built = pcall(build, parent, screen)
	authoring = false
	if not ok then
		if only ~= nil then
			parent:Destroy()
		end
		error(built, 2)
	end
	local root = built :: GuiObject
	local a, b = bindLanes(root)
	assert(a ~= nil and b ~= nil, "Announce.bake: the baked lanes don't bind")
	-- the samples, laid out as the binder lays a line out
	local plain, rich = Announce.streakLine("LiamBorn", Color3.fromHex("#a2f00c"), 5)
	local size, width, stretch = Announce.fitLine(plain)
	local row = a.Rows[1]
	layoutRow(row, {
		Kind = "Streak",
		Feat = nil,
		Priority = Announce.Priority.Mine,
		Plain = plain,
		Rich = Announce.onPlate(rich, a.Ink),
		Hold = Announce.Hold,
		QueuedAt = 0,
		Aged = 0,
		At = 0,
		ExitAt = Announce.Hold,
		Size = size,
		Width = width,
		Stretch = stretch,
		Slot = 1,
		From = 1,
		MoveAt = -math.huge,
		Leaving = false,
		PunchAt = nil,
		Row = row,
		Seed = 0,
		Lower = 0,
		Alpha = 1,
	})
	row.Unit.Visible = true
	local keyText = "X"
	local banner: Banner = {
		Key = "X",
		Ability = "TidalSlam",
		Tier = "Rare",
		Name = "Tidal Slam",
		Rest = " ready!",
		KeyText = keyText,
		At = 0,
		ExitAt = Announce.BannerHold,
		Layout = Announce.bannerLayout("Tidal Slam", " ready!", keyText),
	}
	layoutBanner(({ _screen = screen } :: any) :: Announce, b, banner)
	a.Lane.Visible = true
	b.Lane.Visible = true
	if only ~= nil and old ~= nil then
		local previous = old:FindFirstChild(only) :: Instance
		(root:FindFirstChild(only) :: Instance).Parent = old
		previous:Destroy()
		parent:Destroy()
		root = old :: GuiObject
	end
	root:SetAttribute("BakedBy", Announce.BakedBy)
	if root:GetAttribute(ABILITY_BANNER) == nil then
		root:SetAttribute(ABILITY_BANNER, false) -- (2026-10-22) the ability banner is off; true brings it back
	end
	if root:GetAttribute(DOTS) == nil then
		root:SetAttribute(DOTS, false) -- (2026-10-29) no dots around the rows; true brings them back
	end
	local laneB = root:FindFirstChild("LaneB")
	if laneB ~= nil and laneB:IsA("GuiObject") then
		laneB.Visible = root:GetAttribute(ABILITY_BANNER) == true -- its sample shows only when it is on
	end
	root:SetAttribute(
		"Note",
		"2026-10-21 FinalGameplayHUD announce piece (reference/final_gameplay_hud/build/announce/CHANGES.md): LaneA = the "
			.. "announcement stack's row in the KillBanner's look (2026-10-22: its slash cut in three, the words 30.5 px; "
			.. "the stack's other rows are runtime copies of Unit), LaneB = the ability-ready banner (off unless "
			.. "AbilityBanner is true, 2026-10-22). (2026-10-29) Rows 130 px tall with 34 px of band beside the words; "
			.. "no dots unless Dots is true (the clean slash, no spray). "
			.. "GameplayHUDNew.Final.Announce binds these names, hides both lanes and draws every line (words, stretch, "
			.. "slots, motion); edit the looks freely."
	)
	assert(bindLanes(root) ~= nil, "Announce.bake: the baked lanes don't bind")
	return root
end

--[[
	(2026-11-09, GameplayShowcase) Rebakes a template's Screen.Announce.LaneA in the Splat look (Announce.Splat) and writes the
	Look attribute. The bound tree is the same one (Unit > PlateScale, Stretch > Plate > Body > Left, Middle, Right; Unit > Line)
	plus Body's SplatLeft, SplatRight (each with a BurstScale) and Sheen; there is no LineShadow. Lane B is left
	alone. Announce.bake(screen, "LaneA") and Look = nil bring the slash back.
]]
function Announce.bakeSplat(screen: Instance): GuiObject
	local root = screen:FindFirstChild("Announce")
	assert(root ~= nil and root:GetAttribute("BakedBy") == Announce.BakedBy, "Announce.bakeSplat: no baked Screen.Announce")
	local S = Announce.Splat
	buildFont = killLook(screen).Font -- (2026-11-18, FinalV5) the band's words in the template's own font
	authoring = true
	local ok, built = pcall(function(): GuiObject
		local lane = make("Frame", "LaneA", nil, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(S.Spot.X / DESIGN.X, S.Spot.Y / DESIGN.Y),
			Size = UDim2.fromScale(S.RowW / DESIGN.X, S.RowH / DESIGN.Y),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 12,
		}, { InkColor = S.Ink })
		make("UIAspectRatioConstraint", "UIAspectRatioConstraint", lane, {
			AspectRatio = S.RowW / S.RowH,
			AspectType = Enum.AspectType.FitWithinMaxSize,
			DominantAxis = Enum.DominantAxis.Width,
		})
		local unit = box("Unit", lane, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
		unit.Rotation = S.Tilt
		make("UIScale", "PlateScale", unit, { Scale = 1 })
		local stretch = box("Stretch", unit, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
		local plate = box("Plate", stretch, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1))
		local body = box("Body", plate, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), nil, 2)
		for _, slice in {
			{ "Left", 0, S.CutPx.X },
			{ "Middle", S.CutPx.X, S.CutPx.Y - S.CutPx.X },
			{ "Right", S.CutPx.Y, S.PicPx.X - S.CutPx.Y },
		} :: { any } do
			make("ImageLabel", slice[1], body, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.3, S.PanelBoxH / S.RowH),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = S.Art.Panel,
				ImageColor3 = S.Ink,
				ImageRectOffset = Vector2.new(slice[2], 0),
				ImageRectSize = Vector2.new(slice[3], S.PicPx.Y),
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = 2,
			})
		end
		for _, side in { "SplatLeft", "SplatRight" } do
			local part = make("ImageLabel", side, body, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(S.SplatBox / S.RowW, S.SplatBox / S.RowH),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = (S.Art :: any)[side],
				ImageColor3 = S.Ink,
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = 1,
			})
			make("UIScale", "BurstScale", part, { Scale = 1 })
		end
		for index = 1, DROPS.Count do -- (the CONTRACT tree: the Dots switch's spray, hidden)
			local drop = box("Drop" .. index, plate, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(18 / S.RowW, 18 / S.RowH), nil, 1)
			drop.BackgroundTransparency = 0
			drop.BackgroundColor3 = S.Ink
			drop.Visible = false
			round(drop)
		end
		local sheen = make("ImageLabel", "Sheen", body, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(S.PanelBoxW / S.RowW, S.PanelBoxH / S.RowH),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = S.Art.Panel,
			ImageColor3 = WHITE,
			ImageTransparency = 0.25,
			ScaleType = Enum.ScaleType.Stretch,
			Visible = false,
			ZIndex = 3,
		})
		make("UIGradient", "UIGradient", sheen, {
			Rotation = 20,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.42, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.58, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
		local line = label("Line", unit, 4, true)
		line.TextColor3 = WHITE
		stroke(line, S.Outline, Color3.new(0, 0, 0))
		make("UIScale", "SlamScale", line, { Scale = 1 })
		return lane
	end)
	authoring = false
	if not ok then
		error(built, 2)
	end
	local lane = built :: GuiObject
	local row = rowOf(lane:FindFirstChild("Unit") :: GuiObject, false)
	assert(row ~= nil and row.Splat ~= nil, "Announce.bakeSplat: the row doesn't bind")
	local sample = "DOUBLE SPLAT"
	local size, width, stretch = Announce.fitLine(sample, "Splat")
	layoutSplatRow(row, ({ Rich = sample, Size = size, Width = width, Stretch = stretch } :: any) :: Line)
	row.Unit.Rotation = row.Tilt
	row.Line.Size = UDim2.fromScale((width * 1.04 + 6) / (S.RowW * stretch), size / S.RowH)
	local old = root:FindFirstChild("LaneA")
	lane.Visible = true
	lane.Parent = root
	if old ~= nil then
		old:Destroy()
	end
	root:SetAttribute("Look", "Splat")
	if root:GetAttribute(GIGGLE) == nil then
		root:SetAttribute(GIGGLE, true) -- (2026-11-10) the rows giggle as they hit; false turns it off
	end
	return lane
end

------------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------------

function Announce.Step(self: Announce, frame: FrameInfo, info: StepInfo?)
	local now = frame.Now
	local dt = if self._stepped then math.max(0, now - self._now) else 0
	self._stepped = true
	self._now = now
	if type(frame.Device) == "string" then
		self._device = frame.Device
	end
	local step: StepInfo = info or {}
	-- nothing shows (and no line starts) until the authored looks are captured at rest
	local ready = captureLooks(self)
	self._visible = step.Visible ~= false and step.MapOpen ~= true and ready
	self._screenAlpha = screenAlpha(self)
	self._goo = Goo.enabled(self._screen)
	self._dots = self._root:GetAttribute(DOTS) == true -- (2026-10-29; a row picks it up when it lays out a line)
	self._giggle = self._root:GetAttribute(GIGGLE) ~= false -- (2026-11-10)
	noteMatch(self, now)
	local store = self._store
	-- (2026-11-12, audit client_ui_hud#1) the streaks and the 1st move only with the roster (kills / deaths bump
	-- RosterVersion), the Store's Streak attribute (StreakVersion) or a splat event (KillFeats): scan then, not every frame
	-- (Participants() sorts a new list per call)
	local version = store.RosterVersion
	local streaks = (store :: any).StreakVersion -- the Store's Streak attribute (not a roster field)
	if self._scanDirty or version == nil or version ~= self._scanVersion or streaks ~= self._scanStreaks then
		self._scanDirty = false
		self._scanVersion = version
		self._scanStreaks = streaks
		local ok, entries = pcall(store.Participants, store)
		if ok and type(entries) == "table" then
			watchStreaks(self, entries, now)
			watchLeader(self, entries, now)
		end
	end
	drainInbox(self, now)
	stepStack(self, now, dt)
	if self._root:GetAttribute(ABILITY_BANNER) ~= true and (self._banner ~= nil or #self._bannerQueue > 0) then
		self._banner = nil -- (the switch went off: lane B goes at once)
		table.clear(self._bannerQueue)
	end
	stepBanner(self, now)
	drawStack(self, now)
	drawBanner(self, now)
end

-- A new match: nothing showing or waiting, the streaks and the 1st start over.
function Announce.Reset(self: Announce)
	for _, line in self._rows do
		local row = line.Row
		if row ~= nil then
			row.Unit.Visible = false
			row.Shown = nil
		end
	end
	table.clear(self._rows)
	table.clear(self._queue)
	self._lastStart = -math.huge
	if self._screen:GetAttribute(INBOX) ~= nil then
		self._screen:SetAttribute(INBOX, nil)
	end
	self._banner = nil
	table.clear(self._bannerQueue)
	table.clear(self._streaks)
	table.clear(self._kills)
	self._leader = nil
	self._lastFirst = -math.huge
	self._scanDirty = true -- (2026-11-12, audit client_ui_hud#1)
	self._matchId = nil
	self._matchSeen = -math.huge
	hideLane(self._a.Lane)
	hideLane(self._b.Lane)
	self._b.Shown = nil
	writeSpot(self)
end

export type Inspection = {
	Built: boolean, -- Screen.Announce was built here (the template has none)
	Visible: boolean,
	Line: { Text: string, Kind: string, Priority: number, Age: number, Leaving: boolean, Size: number, Stretch: number }?, -- the main row's
	-- (2026-10-22) the stack's rows in landing order: Slot = where it heads (1 / 2), Lower = where it is drawn (0 the
	-- main row .. 1 the second), Scale = its PlateScale, Alpha = how much of it shows
	Rows: { { Text: string, Kind: string, Feat: string?, Priority: number, Slot: number, Lower: number, Age: number, Leaving: boolean, Scale: number, Alpha: number, Giggle: number } },
	Queue: { string },
	Banner: { Text: string, Key: string, KeyText: string, Ability: string, Tier: string, Age: number, Leaving: boolean, Stretch: number }?,
	BannerQueue: { string },
	AbilityBanner: boolean, -- (2026-10-22) lane B's switch (Screen.Announce's AbilityBanner attribute; off by default)
	Dots: boolean, -- (2026-10-29) the dots' switch (Screen.Announce's Dots attribute; off by default)
	Look: string, -- (2026-11-09) "Splat" / "Slash"
	Giggle: boolean, -- (2026-11-10) the giggle's switch (Screen.Announce's Giggle attribute; on unless false)
	RowHeight: number, -- (2026-10-29) design px
	ShownA: boolean,
	ShownB: boolean,
	Leader: number?,
	StreakSource: string?,
	Ready: boolean, -- the authored looks are captured (at rest); nothing shows before
}

function Announce.Inspect(self: Announce): Inspection
	local now = self._now
	local queue, bannerQueue = {}, {}
	for _, line in self._queue do
		table.insert(queue, line.Plain)
	end
	for _, banner in self._bannerQueue do
		table.insert(bannerQueue, banner.Name .. banner.Rest)
	end
	local banner = self._banner
	local rows = {}
	local line: Line? = nil
	for _, row in self._rows do
		if line == nil or (not row.Leaving and row.Slot == 1) then
			line = row
		end
		table.insert(rows, {
			Text = row.Plain,
			Kind = row.Kind,
			Feat = row.Feat,
			Priority = row.Priority,
			Slot = row.Slot,
			Lower = row.Lower,
			Age = now - row.At,
			Leaving = row.Leaving or now >= row.ExitAt,
			Scale = if row.Row ~= nil then (row.Row :: Row).Scale.Scale else 0,
			Alpha = row.Alpha,
			Giggle = row.Giggle or 0, -- (2026-11-10) degrees
		})
	end
	return {
		Built = self._built,
		Visible = self._visible,
		Rows = rows,
		Line = if line ~= nil
			then {
				Text = line.Plain,
				Kind = line.Kind,
				Priority = line.Priority,
				Age = now - line.At,
				Leaving = now >= line.ExitAt,
				Size = line.Size,
				Stretch = line.Stretch,
			}
			else nil,
		Queue = queue,
		Banner = if banner ~= nil
			then {
				Text = banner.Name .. banner.Rest,
				Key = banner.Key,
				KeyText = banner.KeyText,
				Ability = banner.Ability,
				Tier = banner.Tier,
				Age = now - banner.At,
				Leaving = now >= banner.ExitAt,
				Stretch = banner.Layout.Stretch,
			}
			else nil,
		BannerQueue = bannerQueue,
		AbilityBanner = self._root:GetAttribute(ABILITY_BANNER) == true,
		Dots = self._dots,
		Look = self._look, -- (2026-11-09)
		Giggle = self._giggle, -- (2026-11-10)
		RowHeight = if self._look == "Splat" then Announce.Splat.RowH else ROW_H,
		ShownA = self._a.Lane.Visible,
		ShownB = self._b.Lane.Visible,
		Leader = self._leader,
		StreakSource = self._source,
		Ready = self._ready,
	}
end

function Announce.Destroy(self: Announce)
	local image = self._b.Image
	if image ~= nil and WeaponIcon ~= nil then
		pcall(WeaponIcon.Clear, image)
	end
	for _, part in self._captured do
		Fade.forget(part)
	end
	table.clear(self._captured)
	self._ready = false
	table.clear(self._rows)
	self._banner = nil
	table.clear(self._queue)
	table.clear(self._bannerQueue)
	if self._screen:GetAttribute("SpotPlate") ~= nil then
		self._screen:SetAttribute("SpotPlate", nil)
		self._screen:SetAttribute("SpotPlateFlag", nil)
	end
	self._screen:SetAttribute(STACK, nil)
	self._screen:SetAttribute(INBOX, nil)
	if self._built then
		self._root:Destroy()
	else
		-- what it made in the template's tree goes with it (the stack's row copies, a missing SlamScale)
		for _, part in self._root:GetDescendants() do
			if part:GetAttribute(RUNTIME) == true then
				part:Destroy()
			end
		end
		self._a.Lane.Visible = false
		self._b.Lane.Visible = false
	end
end

return Announce
