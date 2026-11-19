local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("TK_TasksMotion")
if not v then v = Instance.new("StringValue"); v.Name = "TK_TasksMotion"; v.Archivable = true; v.Parent = f end
v.Value = [====[--!strict
--[[
	TasksMotion — PLAN §5 as data (TASKS build, 2026-11-19; reference/tasks_plan/PLAN.md §5 / §5a, build/CHANGES.md).
	Child of PassController.Tasks; the binder plays it from its own clock (Step), so specs see every pose. Each tween is
	{ time, style, direction, delay? } = TweenInfo.new(time, Enum.EasingStyle[style], Enum.EasingDirection[direction], 0, false,
	delay). The switches are module fields (the Missions convention) and can be flipped at run time from the binder.

	Pace rule: every control <= 0.3 s; a whole open ~0.6 s after the SPAWN wipe reveals; rows 40 ms apart; nothing moves at
	rest except the countdowns. Reduce Motion is ignored game-wide (since 10-12).
]]

local TasksMotion = {}

-- switches (PLAN §7 step 4): the effects, and the 11-17 looks one value away (all off in the user's 11-18 frame)
TasksMotion.InkFx = false -- D13: no ink on this screen
TasksMotion.Shine = true -- E5 the CardShine band over a newly selected card
TasksMotion.Overlay = true -- E3 the square overlay (the frame's Board Clip)
TasksMotion.TimerWarn = true -- E7 a day timer turns orange under an hour
TasksMotion.EdgeFade = true -- E8 the list's edges fade while there is more to scroll
TasksMotion.PassSection = true -- D12 the season's tiers as the list's last section
TasksMotion.PassPanel = false -- D12 alt: the 11-17 PASS panel (not built in this round: the frame has none)
TasksMotion.Counters = false -- D14 alt: coins / gems counters (not in the frame)
TasksMotion.RerollBadge = false -- D9 alt: the xN badge on SKIP TASK (not in the frame)
TasksMotion.Grain = false -- D26 the panels' grain stays off
TasksMotion.WeeklyCards = 3 -- D3: all three weekly quests (1 = the frame's one card)

TasksMotion.RevealDelay = 0.05 -- M1 starts this long after the open wipe's reveal
TasksMotion.RevealTimeout = 3 -- ... or this long after Shown when no reveal is seen
TasksMotion.SureTime = 2 -- E10: SURE? lets go after 2 s
TasksMotion.SendTimeout = 6 -- a request with no answer lets the screen go after this
TasksMotion.SkipWait = 3 -- after a Quest Reroll's OK, the new quest's view has this long to arrive

-- M1 · open (from the wipe's reveal + RevealDelay)
TasksMotion.Open = {
	Blur = { 0.22, "Quad", "Out" }, BlurSize = 12,
	OverlayFade = { 0.30, "Quad", "Out" }, OverlaySlide = { 0.40, "Cubic", "Out" }, OverlayFrom = Vector2.new(-24, 14),
	ListFade = { 0.20, "Quad", "Out" }, ListSlide = { 0.28, "Cubic", "Out" }, ListFrom = -60,
	Stripes = { 0.42, "Cubic", "Out" }, StripesFrom = 60,
	Row = { 0.22, "Cubic", "Out" }, RowFrom = 24, RowDelay = 0.10, RowStagger = 0.04,
	Bar = { 0.40, "Cubic", "Out" }, BarDelay = 0.22,
	Detail = 0.06, DetailFade = { 0.20, "Quad", "Out" }, DetailSlide = { 0.28, "Cubic", "Out" }, DetailFrom = 60,
	Words = { 0.22, "Cubic", "Out", 0.18 }, WordsFrom = 10, DetailBar = { 0.40, "Cubic", "Out", 0.26 },
	Action = { 0.24, "Back", "Out", 0.24 }, ActionFade = 0.12, ActionFrom = 0.6,
	Close = { 0.24, "Back", "Out", 0.12 }, CloseFrom = 0.6,
	Shine = { 0.45, "Cubic", "InOut", 0.45 },
}
TasksMotion.CardHover = { 0.12, "Quad", "Out" } -- M2: the white outline + 1.5 % grow
TasksMotion.CardGrow = 0.015
TasksMotion.Select = { -- M3
	Outline = { 0.15, "Quad", "Out" }, Pop = 0.22, PopScale = 0.02,
	Shine = { 0.45, "Cubic", "InOut", 0.06 },
	WordsOut = { 0.12, "Quad", "In" }, WordsIn = { 0.18, "Cubic", "Out", 0.13 }, WordsRise = 12,
	Bar = { 0.30, "Cubic", "Out" }, BannerPop = 0.04, BannerPopTime = 0.2,
	Action = { 0.24, "Back", "Out" },
}
TasksMotion.Press = { Down = 0.06, Up = 0.14, Scale = 0.94 } -- M4 (Quad In, then Back Out)
TasksMotion.Hover = { 0.12, "Quad", "Out", Grow = 0.05, CloseGrow = 0.06 } -- M5: colours stay the user's
TasksMotion.Fold = { Out = { 0.16, "Quad", "In" }, In = { 0.20, "Back", "Out" }, Stagger = 0.04 } -- M6 / M7
TasksMotion.Sure = { 0.15, "Quad", "Out" } -- E10
TasksMotion.Hide = { 0.16, "Quad", "In" } -- Refresh / SKIP TASK going away (hide-until-usable)
TasksMotion.Done = { -- M8
	CountPop = 0.18, CountScale = 0.18, Bar = { 0.30, "Cubic", "Out" },
	Claim = { 0.28, "Back", "Out", 0.38 }, ClaimFade = 0.12,
}
TasksMotion.Claim = { -- M9 / E6
	Rise = 0.9, Distance = 60, Gap = 34, Stagger = 0.12, PopIn = 0.3, FadeFrom = 0.7,
	XpBar = { 0.30, "Cubic", "Out", 0.5 }, Claimed = { 0.24, "Back", "Out" }, Grey = { 0.25, "Quad", "Out" },
}
TasksMotion.Scroll = { 0.30, "Cubic", "Out", Step = 140, BarIn = 0.12, BarOut = 0.40, BarHold = 0.7 } -- M10
TasksMotion.Close = { 0.20, "Cubic", "In", X = 0.16, Blur = { 0.22, "Quad", "Out" }, Slide = 40 } -- M12
TasksMotion.Jump = { 0.35, "Cubic", "Out", Pop = 0.06, PopTime = 0.20 } -- M14
TasksMotion.Shake = { 0.25, Amplitude = 7 } -- a refusal (deny)

TasksMotion.Colors = {
	Warn = Color3.fromHex("FFB23F"), White = Color3.new(1, 1, 1),
	Task = Color3.fromHex("5C5C5C"), TaskDone = Color3.fromHex("A9A9A9"), BodyDone = Color3.fromHex("E6E7E3"),
	Fill0 = Color3.fromHex("7FE3F7"), Fill1 = Color3.fromHex("C4F6FC"),
	GreenStroke = Color3.fromHex("16692A"), RefreshStroke = Color3.fromHex("8E8E8E"), SureStroke = Color3.fromHex("8A4A06"),
	Coins = Color3.fromHex("FFE08A"), Gems = Color3.fromHex("FFB3FF"), Item = Color3.fromHex("E2C8FF"), Xp = Color3.fromHex("7EE6FF"),
	FlyStroke = Color3.fromHex("1B1B1B"), Done = Color3.fromHex("3BBF4F"),
	GlyphB = Color3.fromHex("D2343F"), GlyphX = Color3.fromHex("2F7DE1"), GlyphY = Color3.fromHex("E3A51A"), GlyphLR = Color3.fromHex("2B2B2B"),
}

return TasksMotion
]====]
return "TK_TasksMotion part 1/1: " .. #v.Value
