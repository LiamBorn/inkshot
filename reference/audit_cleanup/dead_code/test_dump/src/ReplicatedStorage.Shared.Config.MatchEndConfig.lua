--!strict
--[[
	MatchEndConfig — the round-end show (reference/match_end/PLAN.md, CONTRACT.md §5): MVP shot → the team bars
	(JudgingMeterScreen) → the top-5 line-up, then the map vote. Every tunable of the show lives here.

	Sections and their owners (CONTRACT.md §1; change only your own section's VALUES, re-read before each push):
	  Score, TopCount, Awards ........ helper A (data)
	  Judge .......................... helper B (bars)
	  Stage, Lineup .................. helper C (3D stage)
	  Mvp, Top5 ...................... helper D (screens)
	  Enabled, Board, Wipe, Timeline . lead
	  LineupStyle, Top3 .............. Top 3 build lead (reference/top3_show/build/CONTRACT.md, 2026-10-21)
	Times are real seconds (1x). Owner: match end build (lead), 2026-10-09.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

local config = {
	-- false = the old round end: the judge on JudgingScreen, then the results board (the rollback switch)
	Enabled = true,
	-- true = the old VICTORY! / DEFEAT board plays after the top 5 (decision D3 retired it)
	Board = false,
	-- the transition between parts: "Splat" (SplatWipe; the user's decision 2026-10-09, replacing D9's goo with the
	-- ink-splat look; goo is the fallback on a screen without Screen.SplatWipe), "Goo" (GooWipe) or "Cut"
	Wipe = "Splat",

	-- match score = Kill·kills + Assist·assists + Capture·flags captured + Death·deaths, never below Floor (D1)
	Score = {
		Kill = 100,
		Assist = 50,
		Capture = 300,
		Death = -25,
		Floor = 0,
	},
	TopCount = 5, -- the line-up size

	-- award titles (Shared/Modes/Accolades holds the list; D8)
	Awards = {
		MaxPerPlayer = 3,
		CycleSeconds = 2.0, -- a title shows this long before the next one cuts in
		RollSeconds = 0.3, -- the slot-machine roll when the cards come in
		RollStep = 0.06, -- seconds per rolled title
	},

	-- the bars (JudgingMeterScreen): the unit under each team's number, per mode (D4)
	Judge = {
		Units = {
			TeamDeathmatch = "KILLS",
			CaptureTheFlag = "FLAGS",
			Duel = "ROUNDS",
			TurfWar = "%",
		},
		Backdrop = { Color = Color3.fromRGB(18, 14, 30), Transparency = 0.4 },
	},

	-- one clock (T = seconds from the Results phase start); a part's local clock starts when its wipe opens
	Timeline = {
		WipeCover = 0.3, -- a wipe's start → fully covered
		WipeHold = 0.15, -- covered → the reveal starts (the stage is swapped in here)
		WipeReveal = 0.6, -- the reveal's length
		-- each part: its wipe's start → the next wipe's start (the line-up: → the vote). The sum (20.35) is
		-- RotationConfig.ResultsDuration; a skipped part gives its time to the line-up. Sized for the splat wipe
		-- (covered at SplatWipe.coverTime() 1.2 s + 0.05, held 0.15: 1.4 s before each part's clock starts), so
		-- every part stays on screen as planned with the goo wipe: MVP 4.8 s, bars 5.1 s, line-up 6.25 s
		MvpLength = 6.2,
		JudgeLength = 6.5, -- the judge clock j runs 5.1 s before the next wipe starts
		LineupLength = 7.65,
	},

	-- part 1 (MVPWinnerScreen), local clock m = 0 when the reveal starts
	Mvp = {
		BannerAt = 1.0,
		BannerIn = 0.25, -- the splash brushes in
		NameAt = 1.1,
		NamePop = 0.3, -- 1.3 → 1
		ScoreAt = 1.35,
		ScoreCount = 0.6, -- 0 → N
		-- the screen area the MVP character is framed into (screen fractions, before the top inset). Models/Lineup.fitMvp
		-- centres the character at (X0 + X1) / 2: 0.22 keeps the head clear of the banner's left blob (from 0.355 W at
		-- 16:9 and 4:3, 0.40 W at 20:9, at the head's height) (helper D, 2026-10-09; was 0.10 .. 0.60)
		Area = { X0 = 0.04, X1 = 0.40, Y0 = 0.12, Y1 = 1.0 },
	},

	-- part 3 (Top5PlayersScreen), local clock l = 0 when the reveal starts
	Top5 = {
		CardsAt = 0.6, -- after the camera pull-back
		CardStagger = 0.1, -- #5 first … #1 last
		CardPop = 0.3,
		CountUp = 0.5, -- the stats count up
		ButtonsAt = 1.2, -- LobbyBtn, XpStrip
		FeetGap = 6, -- design px between a card's top and the feet of its player
	},

	-- 3D stage (MatchEndShow)
	Stage = {
		Fov = 40, -- MVP shot (long lens)
		PushFrom = 1.15, -- MVP camera distance × this → 1 over PushTime
		PushTime = 1.0,
		Drift = 0.3, -- studs/s sideways after the push
		DepthOfField = { InFocusRadius = 8, FarIntensity = 0.7, NearIntensity = 0 },
		LineupFov = 50,
		PullBackFrom = 0.6, -- line-up camera distance × this → 1 over PullBackTime
		PullBackTime = 0.6,
	},

	-- the line-up (Models/Lineup): turn-in per rank, in degrees (rank 1 faces the camera)
	Lineup = {
		TurnIn = { 0, 12, 12, 20, 20 },
	},

	-- (Top 3 build, 2026-10-21; reference/top3_show/PLAN.md, build/CONTRACT.md) part 3 as the Figma "Top3" frame:
	-- "Top3" = the top 3 drop onto a spot of the map and stand over the goo plates; "Top5" = the 10-09 line-up (the
	-- rollback). The screen, the stage and RoundEnd all read this one switch. LIVE since 2026-10-21 (the lead's swap;
	-- rollback: "Top5" + build/screen/rollback.lua).
	LineupStyle = "Top3",
	Top3 = {
		Count = 3,
		-- part time l (s) each rank lands: 1st, 2nd, 3rd (3rd first, 1st last, D2). Its landing marker shows MarkerLead
		-- before, it falls FallHeight studs over FallTime, its plate is revealed PlateDelay after the landing
		Land = { 2.0, 1.3, 0.6 },
		MarkerLead = 0.55,
		FallTime = 0.42,
		FallHeight = 34,
		PlateDelay = 0.05,
		ButtonsAt = 1.2, -- LobbyBtn + XpStrip, as Top5.ButtonsAt
		ExitAt = 6.0, -- the plates dry away (F11), before the vote at l 6.25
		FeetDown = 40, -- design px below a plate's top where its player's feet go (GetCardPoints)
		-- the end camera in spot space (studs; origin = the 1st's feet, +Z = toward the camera), solved from the Figma
		-- layout (PLAN §9 M3): Height up, Pitch degrees down, Back in front, Side to screen right; FOV vertical
		Camera = {
			Fov = 50,
			Height = 7.2,
			Pitch = 9,
			Back = 16.88,
			Side = -0.21,
			-- the push-in (C1) starts StartBack farther, StartUp higher, StartOrbit degrees round, at StartFov and
			-- StartPitch more pitch, and eases (in-out cubic) to the end pose over PushTime
			StartBack = 14,
			StartUp = 5,
			StartOrbit = -12,
			StartFov = 56,
			StartPitch = 6,
			PushTime = 1.6,
			-- then the drift (C2: DriftDegrees round the formation at DriftRate rad/s) and the 1st's landing kick (C3)
			DriftDegrees = 2.2,
			DriftRate = 0.35,
			Kick = 0.35,
			KickTime = 0.35,
		},
		-- stand points in spot space (studs: X = screen right, Z = toward the camera), per player count (D15); the
		-- spot check and the fallback use them (the stage itself stands each player on the ray of their plate's point)
		Formation = {
			[3] = { Vector2.new(0, 0), Vector2.new(10.15, -6.24), Vector2.new(-10.0, -6.24) },
			[2] = { Vector2.new(-3.74, 0), Vector2.new(4.55, -6.24) },
			[1] = { Vector2.new(-0.21, 0) },
		},
		SecondSide = "Right", -- D4 as drawn; "Left" = the 10-09 D10 sides (2nd left, 3rd right)
		-- the rank clips (D7), display-puppet emote kinds / actions in order: 1st Cheer then Victory, 2nd the gun
		-- twirl (Inspect), 3rd Wave; then gun-ready with the line-up's sway
		Clips = { { "Cheer", "Victory" }, { "Inspect" }, { "Wave" } },
		Sway = 1.5,
		SwayHz = 0.22,
		FirstGlow = true, -- F8 (D23)
	},
}

return Immutable.deepFreeze(config)
