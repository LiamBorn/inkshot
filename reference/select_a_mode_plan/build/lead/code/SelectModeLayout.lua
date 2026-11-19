--!strict
--[[
	GamemodesController.SelectModeLayout - the SELECT A MODE screen's geometry and device maths (reference/select_a_mode_plan/
	PLAN.md S6; the plan preview's SM.layout). Pure: no instances. The content block (the title, the cards and your X) and
	your party column place apart:
	  PC       the board (min(W / 1920, H / 1080)) centred; the party column at its board spot; the UI Scale setting
	           (0.8-1.2) multiplies the content
	  Console  the board in the 90 % title-safe area, the content x1.12 on top (the lobby's D14)
	  Tablet   the content as big as fits in 90 % of the width / 70 % of the height, a little above the middle; your
	           column x1.25 of the board scale, bottom-left
	  Phone    (touch, < 500 pt tall) your column in the left safe area (you 64 pt on a 390 pt phone), the content
	           beside it filling the height (x1.5 of the board scale)
	The detect rule is GamemodesLayout's (Force > TenFoot = Console > touch without a keyboard: < 500 pt tall = Phone,
	else Tablet > PC). GamemodesLayout stays as it is (the rollback's). Select A Mode build, 2026-11-17.
]]

local Base = require((script.Parent :: any).GamemodesLayout) :: any

local Layout = {}

Layout.BOARD = { W = 1920, H = 1080 }
-- the content block: the title (board y 138), the underline, the cards (to y 808.32) and your X (to x 1580.16)
Layout.CONTENT = { CX = 963.12, CY = 473.16, W = 1234.08, H = 670.32 }
-- your column: you (125 px at board (32.19, 938.45)) and "+" (85 px at (52.19, 844.45)) = x 32.19..157.19, y 844.45..1063.45
Layout.PARTY = { CX = 94.69, CY = 953.95, W = 125, H = 219 }
Layout.PHONE_HEIGHT = 500

Layout.CARD_ORDER = { "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard" }
local NAVY = Color3.fromRGB(0, 5, 26) -- the plate (#00051A): the colour a press would ink with (ClickSplat is off, D8)
Layout.CARDS = {
	CaptureTheFlagCard = { Order = 1, ModeId = "CaptureTheFlag", QueueId = "QuickCaptureTheFlag", Short = "CTF",
		X = 346.08, Y = 272.16, W = 393.6, H = 536.16, Title = "CAPTURE\nTHE FLAG", Ink = NAVY },
	TeamDeathmatchCard = { Order = 2, ModeId = "TeamDeathmatch", QueueId = "QuickTeamDeathmatch", Short = "TDM",
		X = 765.6, Y = 272.16, W = 393.6, H = 536.16, Title = "TEAM\nDEATHMATCH", Ink = NAVY },
	FreeForAllCard = { Order = 3, ModeId = "FreeForAll", QueueId = "QuickFreeForAll", Short = "FFA",
		X = 1186.08, Y = 272.16, W = 393.6, H = 536.16, Title = "FREE\nFOR ALL", Ink = NAVY },
}
Layout.SQUARES = { Size = 85, Me = 125, Pitch = 94, Max = 4 } -- friends' squares are the "+" square's size
-- E3: the square overlay's UIGradient Offset at the start of the open sweep (it slides to 0, 0): 1196.5 board px along
-- the colour fade's direction (Figma 2242:3134), so the whole screen starts clear
Layout.SWEEP = Vector2.new(-0.03223, 0.27002)
Layout.HEADER = Base.HEADER -- (the live selector's stars and lines: none on this frame)
Layout.detect = Base.detect

function Layout.rowX(_n: number, _j: number): number
	return 0 -- a column, not a row: the binder stacks the squares
end

function Layout.backdrop(_W: number, _H: number): { [string]: any }
	return {} -- no glow or corner splats: your squares are the template's
end

function Layout.fit(W: number, H: number, device: string, uiScale: number?): { [string]: any }
	local w, h = math.max(W, 1), math.max(H, 1)
	local u = math.clamp(uiScale or 1, 0.8, 1.2)
	local C, P = Layout.CONTENT, Layout.PARTY
	local b = math.min(w / 1920, h / 1080)
	local board = b
	local k = 1
	local center = Vector2.new(C.CX, C.CY)
	local ps = b
	local pc: Vector2
	local function boardSpot(s: number, x: number, y: number): Vector2
		return Vector2.new(w / 2 + (x - 960) * s, h / 2 + (y - 540) * s)
	end
	if device == "Phone" then
		-- (11-17 device check) "+" (85 board px) never under 44 pt: you 64 pt, "+" 44 pt on every phone
		ps = math.max(b * 1.427, 44 / 85)
		pc = Vector2.new(12 + P.W * ps / 2, h - 6 - P.H * ps / 2)
		local x0, x1, y0, y1 = 12 + P.W * ps + 16, w - 12, 6, h - 6
		local cs = math.min((x1 - x0) / C.W, (y1 - y0) / C.H) * math.min(u, 1)
		k = cs / b
		center = Vector2.new(960 + ((x0 + x1) / 2 - w / 2) / b, 540 + ((y0 + y1) / 2 - h / 2) / b)
	elseif device == "Tablet" then
		-- (11-17 device check) the content sits right of your column, so a party of 4 never reaches the first card
		ps = b * 1.25
		pc = Vector2.new(24 + P.W * ps / 2, h - 24 - P.H * ps / 2)
		local x0, x1 = 24 + P.W * ps + 16, w - 24
		local cs = math.min(0.9 * w / C.W, (x1 - x0) / C.W, 0.7 * h / C.H) * math.min(u, 1)
		k = cs / b
		center = Vector2.new(960 + ((x0 + x1) / 2 - w / 2) / b, 540 + (0.43 * h - h / 2) / b)
	elseif device == "Console" then
		board = 0.9 * b
		k = 1.12 * u
		ps = board
		pc = boardSpot(board, P.CX, P.CY)
	else
		k = u
		pc = boardSpot(b, P.CX, P.CY)
	end
	if device ~= "Phone" and device ~= "Tablet" then
		-- the UI Scale setting never pushes the content off the board
		k = math.min(k, 0.96 * 1920 / C.W, (540 - 8) / (C.H / 2 + math.abs(C.CY - 540)))
	end
	local total = board * k
	local touch = device == "Phone" or device == "Tablet"
	return {
		-- (11-17 device check) on touch your X is at least 54 pt (91 board px tall), and the pills' text never under 14 pt
		CloseXScale = if touch then math.max(1, 54 / (91 * total)) else 1,
		PillScale = math.max(1, 14 / (27 * total)),
		Device = device,
		Touch = device == "Phone" or device == "Tablet",
		W = w,
		H = h,
		Board = board, -- the Board's UIScale "Fit"
		Content = k, -- Content's UIScale "Scale"
		ContentCenter = center, -- Content's centre in board px
		Total = total,
		Party = ps, -- Party's UIScale "Scale"
		PartyCenter = pc, -- Party's centre in safe-area px
		Overlay = b, -- your square overlay keeps the board's own scale
		Subtitles = false,
		SubtitleScale = 1,
		HeaderScale = 1,
		Header = { StarLeft = 0, StarRight = 0, LineLeft = { 0, 0 }, LineRight = { 0, 0 } },
		CloseX = { Size = 0, Right = 0, Top = 0 },
		TopRow = 0,
	}
end

function Layout.toScreen(fit: { [string]: any }, boardX: number, boardY: number): Vector2
	local C = Layout.CONTENT
	local bx = fit.ContentCenter.X + (boardX - C.CX) * fit.Content
	local by = fit.ContentCenter.Y + (boardY - C.CY) * fit.Content
	return Vector2.new(fit.W / 2 + (bx - 960) * fit.Board, fit.H / 2 + (by - 540) * fit.Board)
end

return table.freeze(Layout)
