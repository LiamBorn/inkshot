local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local m = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesLayout
assert(cs(m.Source) == 4294273325, 'GamemodesLayout is not v1 (live ' .. cs(m.Source) .. ')')
local src = [=[--!strict
-- GamemodesLayout: the Gamemode Selector's device layouts (PLAN §6 of reference/gamemode_selector) and its board
-- geometry (the user's Figma frame GamemodeSelector, 1920 x 1080 design px). Pure maths: no instances.
-- The preview that rendered the approved videos does the same (preview/gamemode.js GS.layout); W and H here are the
-- ScreenGui's AbsoluteSize, i.e. the device safe area (ScreenInsets DeviceSafeInsets), so the phone's notch and home
-- indicator are already outside them.
-- Owner: Gamemode Selector build, lead ("Gamemode Selector plan with animations"), 2026-11-13.
-- v2 (22:1xZ): the Figma frame's own geometry (cards top 454; squares 100 px, 8 apart, top 854; header lines 2 px).
-- v3 (22:4xZ): the template's text sizes and centres (titles 71 / 78.5, subtitles 107.5, header 429.8, lines 793 / 1128).

local Layout = {}

-- ---------------------------------------------------------------- the board (design px, = the Figma frame)

Layout.BOARD = { W = 1920, H = 1080 }
Layout.CONTENT = { CX = 960, CY = 685.5, W = 1212, H = 536 } -- header + cards + squares (board x 354..1566, y 417.5..953.5)
Layout.PHONE_HEIGHT = 500 -- the lobby's rule: a touch screen under 500 pt tall is a phone

Layout.CARD_ORDER = { "CaptureTheFlagCard", "TeamDeathmatchCard", "FreeForAllCard" }
Layout.CARDS = {
	CaptureTheFlagCard = {
		Order = 1, ModeId = "CaptureTheFlag", QueueId = "QuickCaptureTheFlag", Short = "CTF",
		X = 354, Y = 454, W = 393, H = 210, TitleY = 71, TitleSize = 36.5, TitleStroke = 3.2, TitleTextSize = 45.3,
		Ink = Color3.fromRGB(174, 180, 194), -- #AEB4C2
		Face = { Color3.fromRGB(242, 244, 248), Color3.fromRGB(174, 180, 194), Color3.fromRGB(74, 82, 98) },
		Title = "Capture the Flag",
		Subtitle = { Fixed = "Steal the enemy flag to score!", Figma = "Race to the final weapon to win!" },
	},
	TeamDeathmatchCard = {
		Order = 2, ModeId = "TeamDeathmatch", QueueId = "QuickTeamDeathmatch", Short = "TDM",
		X = 763, Y = 454, W = 394, H = 210, TitleY = 78.5, TitleSize = 29.5, TitleStroke = 2.7, TitleTextSize = 36.8,
		Ink = Color3.fromRGB(58, 58, 200), -- #3A3AC8
		Face = { Color3.fromRGB(106, 122, 242), Color3.fromRGB(58, 58, 200), Color3.fromRGB(20, 20, 106) },
		Title = "Team Deathmatch",
		Subtitle = { Fixed = "The team with the most points wins!", Figma = "The team with the most points wins!" },
	},
	FreeForAllCard = {
		Order = 3, ModeId = "FreeForAll", QueueId = "QuickFreeForAll", Short = "FFA",
		X = 1173, Y = 454, W = 393, H = 210, TitleY = 78.5, TitleSize = 29.5, TitleStroke = 2.7, TitleTextSize = 36.8,
		Ink = Color3.fromRGB(46, 106, 216), -- #2E6AD8
		Face = { Color3.fromRGB(122, 204, 255), Color3.fromRGB(46, 106, 216), Color3.fromRGB(14, 26, 90) },
		Title = "Free For All",
		Subtitle = { Fixed = "The player with the most points wins!", Figma = "The player with the points wins" },
	},
}
Layout.SUBTITLE = { Y = 107.5, Size = 14.6, Stroke = 1.5, TextSize = 17.8 }
Layout.CHIP = { Top = 12, Right = 12, H = 22, Arcade = 84, Searching = 140, Found = 116, TextSize = 13.2, RobloxTextSize = 16 }
Layout.RING = { Pad = 6, Corner = 13, Stroke = 3, Color = Color3.fromRGB(178, 240, 44) } -- E9 SearchGlow (#B2F02C)
-- (the Figma frame's own values, read 2026-11-13 22:1x-22:4xZ by gs-import: they replace the screenshot measurements.
-- Text: *Size fields are the design's em sizes; Roblox's TextSize = 1.21 x em for FredokaOne / Montserrat, so the
-- template's TextSizes (TitleTextSize, SUBTITLE.TextSize, CHIP.RobloxTextSize, HEADER.TextSize) are the ones to draw)
Layout.HEADER = {
	CY = 429.8, LabelX = 960.3, StarY = 430, LineY = 429, LineYRight = 428, LineH = 2, Text = 21, TextSize = 25.4,
	Star = Vector2.new(22, 24), -- the star picture with its 1.5 px shadow
	LineLeft = { 354, 793 }, LineRight = { 1128, 1566 }, StarLeft = 814.1, StarRight = 1107,
	LineAlpha = { Left = { 0.85, 0.12 }, Right = { 0.12, 0.85 } }, -- opacity at the line's left end -> right end
}
Layout.SQUARES = { Y = 854, Size = 100, Gap = 8, CX = 960, Max = 4 } -- party squares: you (+ members) then "+" while < 4
Layout.SELECTED = { CardMargin = 16, SquareMargin = 10, Outline = 4, Ring = 2.5, SquareOutline = 3 }

-- the white-outline Selected look's leaning quad on a w x h card (GameLoadout's hover plate, scaled by h / 175):
-- top-left, top-right, bottom-right, bottom-left, card-local px
function Layout.leanQuad(w: number, h: number): { Vector2 }
	local k = h / 175
	return {
		Vector2.new(-3.5 * k, 14 * k),
		Vector2.new(w + 1 * k, 1.5 * k),
		Vector2.new(w - 3.5 * k, h + 1.5 * k),
		Vector2.new(6.5 * k, h - 4 * k),
	}
end

-- board x of square j's left edge (j = 0-based) in a centred row of n squares
function Layout.rowX(n: number, j: number): number
	local S = Layout.SQUARES
	return S.CX - (n * S.Size + (n - 1) * S.Gap) / 2 + j * (S.Size + S.Gap)
end

-- ---------------------------------------------------------------- devices

export type DeviceInfo = {
	Touch: boolean?,
	Keyboard: boolean?,
	Gamepad: boolean?,
	TenFoot: boolean?,
	Height: number?, -- the gui's height in pt (AbsoluteSize.Y)
	Force: string?, -- "PC" | "Console" | "Tablet" | "Phone" (gui attr ForceDevice / binder:SetDevice) wins
}

local DEVICES = { PC = true, Console = true, Tablet = true, Phone = true }

function Layout.detect(info: DeviceInfo): string
	local force = info.Force
	if force ~= nil and DEVICES[force] then
		return force
	end
	if info.TenFoot then
		return "Console"
	end
	if info.Touch and not info.Keyboard then
		if (info.Height or 1080) < Layout.PHONE_HEIGHT then
			return "Phone"
		end
		return "Tablet"
	end
	return "PC"
end

export type Fit = {
	Device: string,
	Touch: boolean,
	W: number,
	H: number,
	Board: number, -- the Board's UIScale "Fit"
	Content: number, -- Content's UIScale "Scale"
	ContentCenter: Vector2, -- Content's centre in board px (its Position inside the Board)
	Total: number, -- design px -> screen px for anything inside Content (Board * Content)
	Subtitles: boolean,
	SubtitleScale: number,
	HeaderScale: number,
	Header: { StarLeft: number, StarRight: number, LineLeft: { number }, LineRight: { number } },
	CloseX: { Size: number, Right: number, Top: number },
	TopRow: number, -- phones: the height kept free for the X row (px)
}

-- fit(W, H, device, uiScale): the layout for a W x H safe area. uiScale = the UI Scale setting (0.8..1.2, default 1):
-- it multiplies PC / Console, and can only shrink the touch layouts (they already fill the screen).
function Layout.fit(W: number, H: number, device: string, uiScale: number?): Fit
	local w = math.max(W, 1)
	local h = math.max(H, 1)
	local u = math.clamp(uiScale or 1, 0.8, 1.2)
	local C = Layout.CONTENT
	local b = math.min(w / 1920, h / 1080)
	local k = 1
	local center = Vector2.new(C.CX, C.CY)
	local subtitles, subScale, headScale = true, 1, 1
	local closeX = { Size = 64, Right = 24, Top = 24 }
	local topRow = 0

	if device == "Phone" then
		-- the content fills the width under a 70 px X row (8 px margins); subtitles hidden (the phone rule from Settings)
		topRow = 70
		local cs = math.min((w - 16) / C.W, (h - topRow - 8) / C.H) * math.min(u, 1)
		k = cs / b
		-- the content's top edge lands at y = 70: screen y of board y = H/2 + b (y - 540)
		local top = topRow
		local cy = 540 + (top + (C.H / 2) * cs - h / 2) / b
		center = Vector2.new(960, cy)
		subtitles, headScale = false, 1.15
		closeX = { Size = 46, Right = 8, Top = 12 }
	elseif device == "Tablet" then
		-- the content fills 90 % of the width / 84 % of the height, centred
		local cs = math.min(0.9 * w / C.W, 0.84 * h / C.H) * math.min(u, 1)
		k = cs / b
		center = Vector2.new(960, 540)
		subScale = 1.25
		closeX = { Size = 64, Right = 24, Top = 24 }
	elseif device == "Console" then
		-- 90 % title-safe x 1.12 (the lobby's TV rule, D15)
		k = 0.9 * 1.12 * u
		subScale = 1.2
	else
		k = u
	end

	if device ~= "Phone" and device ~= "Tablet" then
		-- never let the content leave the screen (a big UI Scale on a narrow PC window): its bottom sits 413.5 board px
		-- below the screen centre at k = 1
		local maxK = math.min(0.96 * w / (C.W * b), (h / 2 - 8) / ((C.CY - 540 + C.H / 2) * b))
		if k > maxK then
			k = maxK
		end
		-- PC / Console scale the whole board about the screen centre (as the preview does): the content's centre moves with it
		center = Vector2.new(960, 540 + (C.CY - 540) * k)
	end

	-- the header on phones: the label x1.15, the stars and the lines' inner ends move out with it
	local H0 = Layout.HEADER
	local header = { StarLeft = H0.StarLeft, StarRight = H0.StarRight, LineLeft = { H0.LineLeft[1], H0.LineLeft[2] }, LineRight = { H0.LineRight[1], H0.LineRight[2] } }
	if headScale ~= 1 then
		-- the gaps label -> star and star -> line stay as drawn (the label is ~6.024 x its text size wide each side)
		local half0 = 6.024 * H0.Text
		local half = half0 * headScale
		header.StarLeft = 960 - half - (960 - half0 - H0.StarLeft)
		header.StarRight = 960 + half + (H0.StarRight - 960 - half0)
		header.LineLeft = { H0.LineLeft[1], header.StarLeft - (H0.StarLeft - H0.LineLeft[2]) }
		header.LineRight = { header.StarRight + (H0.LineRight[1] - H0.StarRight), H0.LineRight[2] }
	end

	return {
		Device = device,
		Touch = device == "Phone" or device == "Tablet",
		W = w,
		H = h,
		Board = b,
		Content = k,
		ContentCenter = center,
		Total = b * k,
		Subtitles = subtitles,
		SubtitleScale = subScale,
		HeaderScale = headScale,
		Header = header,
		CloseX = closeX,
		TopRow = topRow,
	}
end

-- the backdrop's glow and corner splats for a W x H gui area (E1, E2; u = H / 1080)
function Layout.backdrop(W: number, H: number)
	local u = H / 1080
	return {
		Glow = { Center = Vector2.new(0.5 * W, 0.54 * H), Size = Vector2.new(W, 1.1 * H) },
		SplatBL = { Center = Vector2.new(115 * u, H - 95 * u), Size = 470 * u, Rotation = -18 },
		SplatBR = { Center = Vector2.new(W - 230 * u, H - 140 * u), Size = 660 * u, Rotation = 12 },
	}
end

-- where a board point lands on screen (gui px) for a fit: the Board is centred, Content scales about its centre
function Layout.toScreen(fit: Fit, boardX: number, boardY: number): Vector2
	local C = Layout.CONTENT
	local cx = 960 + (fit.ContentCenter.X - 960) -- content centre, board px
	local cy = fit.ContentCenter.Y
	-- a point inside Content: offset from Content's own centre (C.CX, C.CY) scaled by Content, then the board
	local bx = cx + (boardX - C.CX) * fit.Content
	local by = cy + (boardY - C.CY) * fit.Content
	return Vector2.new(fit.W / 2 + (bx - 960) * fit.Board, fit.H / 2 + (by - 540) * fit.Board)
end

return table.freeze(Layout)
]=]
assert(loadstring(src) ~= nil, 'v3 does not compile')
game:GetService('ScriptEditorService'):UpdateSourceAsync(m, function() return src end)
return string.format('%d/%d', #m.Source, cs(m.Source))
