--!strict
--[[
	GamemodesController.SelectModeMotion - the SELECT A MODE screen's motion numbers (reference/select_a_mode_plan/PLAN.md
	S5 / S5a; the plan's videos are the spec) on GamemodesMotion's engine: the same Step-driven clock (no TweenService, so
	specs and frozen captures are exact), the same spec shape { T, S, D, Delay?, From?, To?, Stagger? }. Every key the
	selector's binder reads is here: the live selector's numbers where this plan keeps them (the cards, labels, pills, the
	Selected pop, the squares, the shine, the close), this plan's where it changes them (the title's drop, the X's pop,
	the leader bubble), and the new parts (the underline, the X's hover, the picture's settle, the blur, the square
	overlay's sweep, the party column's slot move). GamemodesMotion stays as it is (the rollback's; its specs pin it).
	Select A Mode build, 2026-11-17.
]]

local Base = require((script.Parent :: any).GamemodesMotion) :: any

local function copy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in t do
		out[k] = copy(v)
	end
	return out
end

local T = copy(Base.T)
local O = T.Open
-- M1 open, from the wipe's reveal (the gui is up under the ink at cover)
O.LabelFade = { T = 0.15, S = "Cubic", D = "Out", Delay = 0.05 } -- the title fades in ...
O.LabelDrop = { T = 0.15, S = "Cubic", D = "Out", Delay = 0.05, From = -14 } -- ... while it drops Y -14 -> 0
O.Lines = { T = 0.18, S = "Cubic", D = "Out", Delay = 0.08, From = 0.6 } -- the underline grows from its centre x0.6 -> 1 ...
O.UnderFade = { T = 0.18, S = "Cubic", D = "Out", Delay = 0.08 } -- ... and fades in
O.CloseXFade = { T = 0.12, S = "Quad", D = "Out", Delay = 0.10 } -- your X fades in ...
O.CloseXSlide = { T = 0.18, S = "Back", D = "Out", Delay = 0.10, From = 0 } -- (no slide: it pops)
O.CloseXPop = { T = 0.18, S = "Back", D = "Out", Delay = 0.10, From = 0.6 } -- ... as it pops UIScale 0.6 -> 1
O.Picture = { T = 0.40, S = "Cubic", D = "Out", From = 1.08 } -- E10 each card's picture settles 1.08 -> 1 with its card
O.Blur = { T = 0.22, S = "Quad", D = "Out", To = 12 } -- E2 GamemodesBlur 0 -> 12 under the wipe (from Prepare)
O.Overlay = { T = 0.36, S = "Cubic", D = "Out", Delay = 0 } -- E3 your squares sweep in from the bottom-left
-- (CardDelay 0.10, CardStagger 0.06, CardFade / CardRise +40 / CardScale 0.94, TitleFade / TitleStamp 1.18, Chip, the
-- squares from +0.34 50 ms apart, the shine 0.48 s from +0.56 80 ms apart: GamemodesMotion's = PLAN S5's)

-- M8 your X: hover / pad focus grows it 8 %; a press squashes it 0.9 -> 1 (CloseXPress, kept), then M7
T.CloseXHover = { T = 0.10, S = "Quad", D = "Out", To = 1.08 }
T.CloseXLeave = { T = 0.10, S = "Quad", D = "Out", To = 1 }
-- M7 close: the X fades with the title (0.14 s, +0.04)
T.Close.CloseX = { T = 0.14, S = "Quad", D = "In", Delay = 0.04 }
-- M10 your party column: a friend takes the next slot above you, "+" moves up one (85 px squares, 9 px apart)
T.Party.Slot = { T = 0.20, S = "Cubic", D = "Out" }
T.Party.Pitch = 94
-- M12 a party member's press: the leader-only bubble holds 1.35 s
T.LeaderBubble.Hold = 1.35

return setmetatable({ T = T }, { __index = Base })
