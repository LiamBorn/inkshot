--!strict
--[[
	MissionsLayout — where everything of the Missions screen sits, per device (reference/missions/PLAN.md §6; the numbers
	are the preview's, reference/missions/preview/missions.js: BOARD, touchGeom, chipPos / chipPosReady). Pure: no
	Instances, no services. Read by PassController.Missions (the binder), which applies it to the template.

	  MissionsLayout.BOARD                     the Figma frame FinalChallanges 1598:407 in board px (1920 x 1080, from its
	                                           Base Color corner, D21): rows, chips, tabs, timers, splats
	  MissionsLayout.touchGeom(W, H, kind)     the touch layouts (kind "phone" | "tablet"), canvas px (★ D10)
	  MissionsLayout.device(size, override?, input?) -> Device
	                                           size = the screen (Missions frame) in px; override "Phone" | "Tablet" |
	                                           "Gamepad" | "Wide" | nil; input = { Touch, TenFoot, Gamepad } (the real device)
	  MissionsLayout.compute(size, device) -> Layout
	                                           Board: scale = min(W / 1920, H / 1080) x Safe (0.92 on a TV), Ext / ExtY = the
	                                           board px between the board and the screen's edges, pins (★ D11: the left
	                                           column to the left edge, coins / gems to the right; 0 on a TV);
	                                           Touch: the canvas (phone 507 / tablet 800 px tall, the screen's aspect)
	  MissionsLayout.items(page, tiers, geom) -> { Item }  the list's items (tags + cards) with their y, in order
	  MissionsLayout.chips(key, ready) -> { Chip }?        a CHALLENGES row's chip spots (board px), nil off the board
	  MissionsLayout.fmt(n) "1,000"   fmtK(n) "1K" / "1.5K"   timeLeft(seconds) "19H 14M"
	Owner: ms-screen, "Missions build: screen binder + motion" (reference/missions/build/ms-screen/CHANGES.md).
]]

local MissionsLayout = {}

MissionsLayout.DesignW = 1920
MissionsLayout.DesignH = 1080
MissionsLayout.PhoneHeight = 500 -- pt: touch screens shorter than this get the phone layout (PLAN §6)
MissionsLayout.SafeScale = 0.92 -- console / TV title-safe area
MissionsLayout.PhoneCanvasH = 507 -- the phone canvas (1097 x 507 = 844 x 390 pt shown x1.3)
MissionsLayout.TabletCanvasH = 800 -- the tablet canvas (1067 x 800 ~ iPad 1024 x 768 pt)
MissionsLayout.TouchMin = 44 -- pt: invisible touch areas bring small taps up to this (PLAN §6 Touch)

-- chip spots: [kind, icon x, icon y, amount x, amount y] in board px (Figma), per row key (R0, R1 special; D0..D5 daily)
export type Chip = { Kind: string, IconX: number, IconY: number, AmountX: number, AmountY: number }

local function chip(kind: string, ix: number, iy: number, ax: number, ay: number): Chip
	return { Kind = kind, IconX = ix, IconY = iy, AmountX = ax, AmountY = ay }
end

-- open = the CLAIM is hidden (the chips sit where the user drew them, at the bar's right end)
local CHIP_OPEN: { [string]: { Chip } } = {
	R0 = { chip("Coin", 1717, 278, 1744.3, 278.2) },
	R1 = { chip("Gem", 1648, 366, 1672.2, 368.6), chip("Coin", 1735, 368.4, 1762.3, 368.6) },
	-- D0 is claimable in the design, so the frame has no open spot for it: the D1..D5 pattern at its bar's y (503)
	D0 = { chip("Gem", 1655, 503 + 22.1, 1679.2, 503 + 24.7), chip("Coin", 1726, 503 + 24.5, 1753.3, 503 + 24.7) },
}
-- ready = the CLAIM is up (left of it, where the user put the finished bar's)
local CHIP_READY: { [string]: { Chip } } = {
	R0 = { chip("Coin", 1550, 276.9, 1577.3, 277.1) },
	R1 = { chip("Gem", 1479, 364.7, 1503.2, 367.3), chip("Coin", 1550, 367.1, 1577.3, 367.3) },
	D0 = { chip("Gem", 1479, 527, 1503.2, 529.6), chip("Coin", 1550, 529.4, 1577.3, 529.6) },
}
for i, y in { 591.8, 681.1, 770.4, 859.7, 949 } do
	CHIP_OPEN["D" .. i] = { chip("Gem", 1655, y + 22.1, 1679.2, y + 24.7), chip("Coin", 1726, y + 24.5, 1753.3, y + 24.7) }
	CHIP_READY["D" .. i] = { chip("Gem", 1479, y + 24.4, 1503.2, y + 27), chip("Coin", 1550, y + 26.8, 1577.3, y + 27) }
end

-- BOARD = the Figma frame in board px (relative to the 1920 x 1080 Base Color). Text boxes are Figma text boxes; fs = Figma
-- size (Roblox TextSize = 1.155 x fs: TextSize measures the line, not the letter; PLAN §3).
MissionsLayout.BOARD = table.freeze({
	board = true,
	-- the Reward Panel polygon (reaches past the board's left / top / bottom: D21)
	panel = { { -2, -5 }, { 325.4, -5 }, { 476.1, 569.1 }, { 406, 516.3 }, { 564.4, 1100.9 }, { -2, 1100.9 } },
	-- corner splats [cx, cy, w, h, Figma turn]: all four round the card list (11-04)
	behind = { { 674.7, 252.7, 190, 190, -18 }, { 1650, 246, 130, 130, 75 }, { 1806.5, 981, 159.1, 149.9, 28.6 }, { 675.5, 983.5, 120, 120, -40 } },
	claimSplat = { 2.8, 28.1, 59.9, 57.1, 29.2 }, -- CLAIM's own splat in 128 x 46 button px (centre, size, turn)
	nextLab = { 93, 125, 156, 21, 19.2 },
	nextRew = { 0, 150, 342, 41, 35.7 },
	ring = { cx = 171, cy = 351, r = 140 },
	pill = { 96, 503, 150, 46, 35 },
	tag = { 35, 564, 272, 46, 25 },
	daily = { box = { 26.3, 730, 400, 103 }, lab = { 37, 753, 156, 57.3, 50 }, pill = { 226, 760, 153.6, 43.2 }, clock = { 242, 772, 20 }, time = { 272, 769.3, 73, 25, 20.6 } },
	reset = { box = { 27, 849, 350, 78 }, lab = { 27, 866, 155.4, 43.4, 40 }, pill = { 212, 866, 153.6, 43.2 }, clock = { 228, 878, 20 }, time = { 258, 875.3, 73, 25, 20.6 } },
	sel = { 34, 781, 147, 9 }, -- the DAILY selected-tab splat [cx, cy, size, turn]
	back = { box = { 17, 970, 265.3, 83.5 }, fs = 40 },
	cur = {
		coin = { hold = { 1397, 28, 192, 43 }, plus = { 1550, 32, 35, 35 }, num = { 1420, 28, 122, 43, 30 }, icon = { 1371, 25, 50, 50 } },
		gem = { hold = { 1628, 27, 193, 43 }, plus = { 1780, 31, 35, 35 }, num = { 1662, 30, 101, 36, 30 }, icon = { 1597, 18, 61, 61 } },
	},
	sub = { xs = { 916, 1244 }, act = { 95, 306, 75 }, inact = { 100, 306, 70 }, fs = 40, splat = { 8, 34, 120, 9 } },
	list = { x = 676, w = 1145, clipTop = 190, clipBottom = 1080, rowH = 77, gap = 12.5, headH = 40,
		heads = { special = { 671, 289, 40, 20 }, daily = { 673, 287, 38, 20 }, track = { 671, 289, 40, 20 } } },
	-- the list's slots (Figma y of each tag / row top); REWARDS: the SEASON TRACK tag, then the 19 tiers 89.5 px apart
	slots = {
		challenges = { { "H", "special", 199 }, { "R", 1, 250 }, { "R", 2, 340 }, { "H", "daily", 452 }, { "D", 1, 503 }, { "D", 2, 592 },
			{ "D", 3, 681 }, { "D", 4, 770 }, { "D", 5, 860 }, { "D", 6, 949 } },
		rewardsTop = 199, rewardsFirst = 250, rewardsStep = 89.5,
	},
	row = { title = { 28, 16, 18.5 }, track = { 29, 49, 575, 10 }, count = { 616, 44, 15.8 }, chipFs = 20, chipRight = 35,
		claim = { 128, 46, 15, 30, 20 }, gap = 27, stripe = 7 },
})

export type Geom = { [string]: any }

-- touch layouts (phone 1097 x 507 shown x1.75 = 844 x 390 pt; tablet 1067 x 800 ~ iPad 1024 x 768 pt), PLAN §6
function MissionsLayout.touchGeom(W: number, H: number, kind: string): Geom
	local ph = kind == "phone"
	local u = if ph then 1 else 1.3
	local Pw = if ph then 330 else 430
	local cx = 0.43 * Pw
	local Y = if ph
		then { lab = 60, rew = 82, ringTop = 114, r = 52, pill = 204, tag = 248, daily = 296, reset = 364, back = 437 }
		else { lab = 78, rew = 106, ringTop = 152, r = 84, pill = 302, tag = 358, daily = 430, reset = 524, back = 690 }
	local dW, dH = (if ph then 276 else 356), (if ph then 60 else 80)
	local rW, rH = (if ph then 248 else 316), (if ph then 57 else 70)
	local pillW, pillH = (if ph then 118 else 150), (if ph then 36 else 42)
	local tfs = if ph then 15.6 else 18.2 -- timer text >= 14 pt
	local ix = 14 * u -- DAILY / RESET inset from the screen edge, as the frame's 27 px
	local function tab(y: number, w: number, h: number, lfs: number, lw: number): { [string]: any }
		return {
			box = { ix, y, w, h },
			lab = { ix + 12 * u, y, lw, h, lfs },
			pill = { ix + w - pillW - 14 * u, y + (h - pillH) / 2, pillW, pillH },
			clock = { ix + w - pillW - 2 * u, y + h / 2 - 9 * u, 18 * u },
			time = { ix + w - pillW + 20 * u, y + (h - 22 * u) / 2, pillW - 40 * u, 22 * u, tfs },
		}
	end
	local lx = Pw + (if ph then 22 else 16)
	local lw = W - lx - (if ph then 10 else 12)
	local ks = if ph then 0.75 else 0.9
	local subW = 306 * ks
	local subY = if ph then 58 else 76
	local subCx = lx + lw / 2
	local curH = if ph then 36 else 44
	local cs = curH / 43
	local gemR = W - 10 * u
	local gemL = gemR - 180 * cs
	local coinR = gemL - 30 * u
	local coinL = coinR - 236 * cs
	local cy0 = if ph then 8 else 12
	local rowH = if ph then 82 else 92
	local rk = if ph then 1 else 1.12
	local claimW, claimH = (if ph then 118 else 132), (if ph then 56 else 62)
	return {
		board = false,
		kind = kind,
		u = u,
		W = W,
		H = H,
		panel = { { -2, -5 }, { 0.76 * Pw, -5 }, { 0.93 * Pw, 0.52 * H }, { 0.85 * Pw, 0.47 * H }, { Pw, H + 5 }, { -2, H + 5 } },
		panelW = Pw,
		behind = {
			{ lx + 6 * u, subY + 75 * ks + 44 * u, 130 * u, 130 * u, -18 },
			{ W - 70 * u, Y.lab + 40 * u, 90 * u, 90 * u, 75 },
			{ W - 34 * u, H - 30 * u, 110 * u, 104 * u, 28.6 },
			{ lx + 4 * u, H - 34 * u, 84 * u, 84 * u, -40 },
		},
		claimSplat = { 2.8, 28.1, 59.9, 57.1, 29.2 },
		nextLab = { cx - 120 * u, Y.lab, 240 * u, 20 * u, if ph then 15.6 else 17.3 },
		nextRew = { cx - 140 * u, Y.rew, 280 * u, 30 * u, if ph then 22.5 else 27.7 },
		ring = { cx = cx, cy = Y.ringTop + Y.r, r = Y.r },
		pill = { cx - (if ph then 50 else 64), Y.pill, if ph then 100 else 128, if ph then 36 else 44, if ph then 22.5 else 27.7 },
		tag = { cx - (if ph then 113 else 140), Y.tag, if ph then 226 else 280, if ph then 36 else 44, if ph then 16.5 else 20.8 },
		daily = tab(Y.daily, dW, dH, if ph then 29.4 else 38, 130 * u),
		reset = tab(Y.reset, rW, rH, if ph then 26 else 33, 120 * u),
		sel = { ix + 8 * u, Y.daily + dH * 0.5, 110 * u, 9 },
		back = { box = { 14 * u, Y.back, if ph then 176 else 220, if ph then 58 else 70 }, fs = if ph then 27.7 else 33 },
		cur = {
			coin = {
				hold = { coinL + 24 * cs, cy0, 212 * cs, curH },
				plus = { coinR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs },
				num = { coinL + 50 * cs, cy0, 236 * cs - 96 * cs, curH, 26 * cs },
				icon = { coinL, cy0 - 2 * cs, 50 * cs, 50 * cs },
			},
			gem = {
				hold = { gemL + 26 * cs, cy0, 154 * cs, curH },
				plus = { gemR - 40 * cs, cy0 + 4 * cs, 35 * cs, 35 * cs },
				num = { gemL + 50 * cs, cy0, 180 * cs - 96 * cs, curH, 26 * cs },
				icon = { gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs },
			},
		},
		sub = { xs = { subCx - subW - 4.5, subCx + 4.5 }, act = { subY, subW, 75 * ks }, inact = { subY + 5 * ks, subW, 70 * ks }, fs = 40 * ks, splat = { 8 * ks, 34 * ks, 120 * ks, 9 } },
		list = {
			x = lx,
			w = lw,
			clipTop = subY + 75 * ks + 10,
			clipBottom = H,
			rowH = rowH,
			gap = if ph then 10 else 12,
			headH = 38 * u,
			heads = { special = { lx - 4, 260 * u, 36 * u, 18 * u }, daily = { lx - 2, 250 * u, 34 * u, 18 * u }, track = { lx - 4, 230 * u, 36 * u, 18 * u } },
		},
		row = {
			title = { 16 * rk, 12 * rk, if ph then 16.5 else 18.5 },
			track = { 16 * rk, rowH - 26 * rk, lw * (if ph then 0.4 else 0.38), 10 * rk },
			count = { 0, rowH - 33 * rk, if ph then 15.6 else 16.5 },
			chipFs = if ph then 18 else 19,
			chipRight = 18 * rk,
			claim = { claimW, claimH, (rowH - claimH) / 2, 14 * rk, if ph then 20 else 22 },
			gap = 18 * rk,
			stripe = 7 * u,
		},
	}
end

------------------------------------------------------------------------------------------------
-- Device and layout
------------------------------------------------------------------------------------------------

export type Input = { Touch: boolean?, TenFoot: boolean?, Gamepad: boolean? }

export type Device = {
	Name: string, -- "PC" | "Wide" | "Console" | "Phone" | "Tablet"
	Touch: boolean, -- the touch layout (phones and tablets)
	Pad: boolean, -- gamepad: glyphs + the focus ring (E9)
	Safe: number, -- the board's title-safe scale (0.92 on a TV)
}

function MissionsLayout.device(size: Vector2, override: string?, input: Input?): Device
	local i: Input = input or {}
	local h = size.Y
	if override == "Phone" then
		return { Name = "Phone", Touch = true, Pad = false, Safe = 1 }
	elseif override == "Tablet" then
		return { Name = "Tablet", Touch = true, Pad = false, Safe = 1 }
	elseif override == "Gamepad" then
		return { Name = "Console", Touch = false, Pad = true, Safe = MissionsLayout.SafeScale }
	elseif override == "Wide" then
		return { Name = "Wide", Touch = false, Pad = false, Safe = 1 }
	end
	if i.Touch == true and not i.Gamepad then
		local phone = h > 1 and h < MissionsLayout.PhoneHeight
		return { Name = if phone then "Phone" else "Tablet", Touch = true, Pad = false, Safe = 1 }
	end
	if i.TenFoot == true then
		return { Name = "Console", Touch = false, Pad = true, Safe = MissionsLayout.SafeScale }
	end
	local wide = size.X > 1 and size.Y > 1 and size.X / size.Y > 16 / 9 + 0.01
	return { Name = if wide then "Wide" else "PC", Touch = false, Pad = i.Gamepad == true, Safe = 1 }
end

export type Layout = {
	Device: Device,
	Board: boolean, -- the Figma board (PC / Wide / Console) or a touch canvas
	Canvas: Vector2, -- design px of the board / canvas
	Screen: Vector2, -- the screen (Missions frame) in px
	Scale: number, -- screen px per design px (the board's fit x Safe)
	Ext: number, -- design px between the board's left edge and the screen's left edge (>= 0)
	ExtY: number, -- design px between the board's top edge and the screen's top edge (>= 0)
	PinL: number, -- design px the left column moves (-Ext on wide screens, 0 on a TV / 16:9)
	PinR: number, -- design px the coins / gems move (+Ext)
	Geom: Geom, -- BOARD or touchGeom(...)
}

function MissionsLayout.compute(size: Vector2, device: Device): Layout
	local W = if size.X > 1 then size.X else MissionsLayout.DesignW
	local H = if size.Y > 1 then size.Y else MissionsLayout.DesignH
	if device.Touch then
		local ch = if device.Name == "Phone" then MissionsLayout.PhoneCanvasH else MissionsLayout.TabletCanvasH
		local cw = math.max(ch * 1.2, ch * W / H)
		return {
			Device = device,
			Board = false,
			Canvas = Vector2.new(cw, ch),
			Screen = Vector2.new(W, H),
			Scale = H / ch,
			Ext = 0,
			ExtY = 0,
			PinL = 0,
			PinR = 0,
			Geom = MissionsLayout.touchGeom(cw, ch, if device.Name == "Phone" then "phone" else "tablet"),
		}
	end
	local fit = math.min(W / MissionsLayout.DesignW, H / MissionsLayout.DesignH)
	local bs = fit * device.Safe
	local ext = math.max(0, (W / bs - MissionsLayout.DesignW) / 2)
	local extY = math.max(0, (H / bs - MissionsLayout.DesignH) / 2)
	local pinned = device.Safe >= 1 -- on a TV everything stays inside the safe area (the preview's pinL = 0)
	return {
		Device = device,
		Board = true,
		Canvas = Vector2.new(MissionsLayout.DesignW, MissionsLayout.DesignH),
		Screen = Vector2.new(W, H),
		Scale = bs,
		Ext = ext,
		ExtY = extY,
		PinL = if pinned then -ext else 0,
		PinR = if pinned then ext else 0,
		Geom = MissionsLayout.BOARD :: any,
	}
end

------------------------------------------------------------------------------------------------
-- The list
------------------------------------------------------------------------------------------------

export type Item = {
	Kind: string, -- "Tag" | "Special" | "Daily" | "Tier"
	Key: string, -- "special" / "daily" / "track" for tags; "R1" / "D3" / "T7" for cards
	Slot: number?, -- the data slot (1-based) for cards
	Y: number, -- top, in board / canvas px
	H: number,
}

-- the items of a page ("Challenges" | "Rewards") in order. Board: the Figma slots; touch: flowing with the plan's gaps.
function MissionsLayout.items(page: string, tiers: number, geom: Geom): { Item }
	local L = geom.list
	local out: { Item } = {}
	if geom.board then
		local S = geom.slots
		if page == "Challenges" then
			for _, s in S.challenges do
				if s[1] == "H" then
					table.insert(out, { Kind = "Tag", Key = s[2], Y = s[3], H = L.heads[s[2]][3] })
				else
					local kind = if s[1] == "R" then "Special" else "Daily"
					table.insert(out, { Kind = kind, Key = (if s[1] == "R" then "R" else "D") .. tostring(s[2] - 1), Slot = s[2], Y = s[3], H = L.rowH })
				end
			end
		else
			table.insert(out, { Kind = "Tag", Key = "track", Y = S.rewardsTop, H = L.heads.track[3] })
			for i = 1, tiers do
				table.insert(out, { Kind = "Tier", Key = "T" .. tostring(i - 1), Slot = i, Y = S.rewardsFirst + S.rewardsStep * (i - 1), H = L.rowH })
			end
		end
		return out
	end
	local u = geom.u
	local y = L.clipTop + 8
	local function tag(key: string)
		local hd = L.heads[key]
		table.insert(out, { Kind = "Tag", Key = key, Y = y, H = hd[3] })
		y += hd[3] + 10 * u
	end
	local function row(kind: string, key: string, slot: number)
		table.insert(out, { Kind = kind, Key = key, Slot = slot, Y = y, H = L.rowH })
		y += L.rowH + L.gap
	end
	if page == "Challenges" then
		tag("special")
		row("Special", "R0", 1)
		row("Special", "R1", 2)
		y += 12 * u
		tag("daily")
		for i = 1, 6 do
			row("Daily", "D" .. tostring(i - 1), i)
		end
	else
		tag("track")
		for i = 1, tiers do
			row("Tier", "T" .. tostring(i - 1), i)
		end
	end
	return out
end

-- the content height of a page (its last item's bottom + 16), for the scroll range
function MissionsLayout.contentBottom(items: { Item }): number
	local last = items[#items]
	return if last ~= nil then last.Y + last.H + 16 else 0
end

-- a CHALLENGES row's chip spots (board px), open (CLAIM hidden) or ready (CLAIM up); nil for other rows
function MissionsLayout.chips(key: string, ready: boolean): { Chip }?
	return if ready then CHIP_READY[key] else CHIP_OPEN[key]
end

------------------------------------------------------------------------------------------------
-- Text
------------------------------------------------------------------------------------------------

-- 143879 -> "143,879"
function MissionsLayout.fmt(n: number): string
	local whole = math.floor(math.max(0, if n == n then n else 0) + 0.5)
	local text = tostring(whole)
	local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return formatted
end

-- chip amounts: 250 -> "250", 1000 -> "1K", 1500 -> "1.5K" (the preview's fmtK)
function MissionsLayout.fmtK(n: number): string
	local v = math.floor(math.max(0, if n == n then n else 0) + 0.5)
	if v < 1000 then
		return tostring(v)
	end
	if v % 1000 == 0 then
		return tostring(v // 1000) .. "K"
	end
	local text = string.format("%.1f", v / 1000)
	text = string.gsub(text, "%.0$", "")
	return text .. "K"
end

-- the DAILY / RESET timers (QuestWeek's style): "19H 14M" under a day, "05M 09S" under an hour, "1D 03H 10M" past a day
function MissionsLayout.timeLeft(seconds: number): string
	local s = if seconds == seconds and seconds > 0 then math.floor(seconds) else 0
	local days = s // 86400
	local hours = (s % 86400) // 3600
	local minutes = (s % 3600) // 60
	local secs = s % 60
	if days > 0 then
		return string.format("%dD %02dH %02dM", days, hours, minutes)
	elseif hours > 0 then
		return string.format("%02dH %02dM", hours, minutes)
	end
	return string.format("%02dM %02dS", minutes, secs)
end

-- "2 Rewards Claimable!" / "1 Reward Claimable!"
function MissionsLayout.claimableText(n: number): string
	return tostring(n) .. (if n == 1 then " Reward" else " Rewards") .. " Claimable!"
end

return table.freeze(MissionsLayout)
