--!strict
--[[
	PartyController.PartyLayout — which layout the party screen gets on each device, and the touch layouts' geometry
	(2026-11-08, PartyUI round 2; reference/party_ui/PLAN.md §6, the preview's touchGeom; build/r2/CONTRACT.md). Pure: no
	services, no instances. Spec: Tests.Social["PartyLayout.spec"].

	  PartyLayout.kind(device, viewH, tenFoot) -> "Board" | "TV" | "Tablet" | "Phone"
	      device "PC" | "Touch" | "Pad". Touch: a screen under PhoneHeight points tall is a phone. A ten-foot pad = TV.
	      Board / TV use the Figma board (the template's own Scale layout; TV x TvScale inside title-safe).
	  PartyLayout.touch(kind, W, H) -> every rect in points inside W x H (the ScreenGui's safe area), font sizes in points:
	      Header, Title, Count, Member { x, y, w, h, pitch, Avatar, Crown, Name, NameNC, User, OptW1, OptW2, OptH, OptFont },
	      Back, Leave (a phone: beside BACK; a tablet: only w / h, it sits under the last member), Label (tablet only),
	      Tabs { All, Friends }, TabFont, Search { Icon, Box, Clear }, Grid { Cols, CardW, CardH, PitchX, PitchY, Avatar, Name,
	      User, Tag }, Scroll, Empty, FadeTop / FadeBottom (a phone's list edges; 0 on a tablet).
	Nothing here runs on the Board / TV path.
]]

local PartyLayout = {}

export type Kind = "Board" | "TV" | "Tablet" | "Phone"

PartyLayout.PhoneHeight = 500 -- points: a touch screen shorter than this gets the phone layout (PLAN §6)
PartyLayout.TvScale = 0.92 -- the board inside the title-safe area

function PartyLayout.kind(device: string, viewH: number, tenFoot: boolean): Kind
	if device == "Touch" then
		return if viewH < PartyLayout.PhoneHeight then "Phone" else "Tablet"
	end
	if tenFoot then
		return "TV"
	end
	return "Board"
end

function PartyLayout.touch(kind: Kind, W: number, H: number): any
	local phone = kind == "Phone"
	-- a phone's ScreenGui already sits inside the notch (DeviceSafeInsets), so its side gap is small; its top clears Roblox's
	-- own buttons (the preview's 48 / 50 pt counted the whole screen)
	local ix = if phone then 8 else 24
	local top = if phone then 50 else 64
	local bot = 12
	local lw = if phone then 196 else 250
	local gap = 10
	local hh = 34
	local mh = if phone then 50 else 56
	if phone then -- four member cards always fit above BACK (a 360 pt tall phone: 48 pt cards, never under 44)
		mh = math.clamp((H - bot - 46 - 4 - (top + hh + 6) - 3 * 5) / 4, 44, mh)
	end
	local ms = mh / 56
	local g: any = { Kind = kind, W = W, H = H }
	g.Header = { x = ix, y = top, w = lw, h = hh }
	g.Title = { x = ix + 9, y = top + 5, w = lw - 86, h = 24, font = 16 }
	g.Count = { x = ix + lw - 68, y = top + 6, w = 60, h = 22, font = 15 }
	g.Member = {
		x = ix,
		y = top + hh + 6,
		w = lw,
		h = mh,
		pitch = mh + 5,
		Avatar = { x = 6 * ms, y = 6 * ms, w = 44 * ms, h = 44 * ms },
		Crown = { x = 58 * ms, y = 13 * ms, w = 14, h = 9.4 },
		Name = { x = 58 * ms + 18, y = 6 * ms, w = lw - (58 * ms + 18) - 6, h = 22 * ms, font = 15 }, -- 4 pt after the crown
		NameNC = 58 * ms, -- the name's left edge without a crown
		User = { x = 58 * ms, y = 29 * ms, w = lw - 58 * ms - 6, h = 18 * ms, font = 12 },
		OptW1 = 98,
		OptW2 = 72,
		OptH = 26,
		OptFont = 12,
	}
	g.Back = { x = ix, y = H - bot - 46, w = if phone then 96 else 130, h = 46, font = 24 }
	g.Leave = if phone
		then { x = ix + 102, y = H - bot - 46, w = 94, h = 46, font = 13.5 }
		else { w = 150, h = 42, font = 16 }
	local rx = ix + lw + gap
	local rw = W - ix - rx
	local th = 44
	g.Label = if phone then nil else { x = rx, y = top + 6, w = 150, h = 30, font = 18 }
	local tx = rx + (if phone then 0 else 160)
	g.Tabs = { All = { x = tx, y = top, w = 84, h = th }, Friends = { x = tx + 90, y = top, w = 84, h = th } }
	g.TabFont = 17
	local sx = tx + 180
	local sw = math.max(rx + rw - sx, 120)
	g.Search = {
		x = sx,
		y = top,
		w = sw,
		h = th,
		Icon = { x = 14, y = 15, w = 14, h = 14 },
		Box = { x = 38, y = 10, w = math.max(sw - 78, 20), h = 24, font = 15 },
		Clear = { x = sw - 34, y = 11, w = 22, h = 22 },
	}
	local gy = top + th + 10
	local gh = H - bot - gy
	local minCard = if phone then 210 else 250 -- (the preview's 250 leaves a 667 pt phone one column; 210 keeps its two)
	local cols = math.max(1, math.floor((rw + gap) / (minCard + gap)))
	local cw = (rw - (cols - 1) * gap) / cols
	local ch = 82
	g.Grid = {
		x = rx,
		y = gy,
		w = rw,
		h = gh,
		Cols = cols,
		CardW = cw,
		CardH = ch,
		PitchX = cw + gap,
		PitchY = ch + 8,
		Avatar = { x = 6, y = 4, w = 52, h = 52 },
		Name = { x = 66, y = 6, w = cw - 74, h = 24, font = 18 },
		User = { x = 66, y = 30, w = cw - 74, h = 20, font = 13.5 },
		Tag = { x = 0, y = ch - 24, w = math.min(cw * 0.7, 176), h = 24, font = 14.5 },
	}
	g.Scroll = { x = rx + rw + 3, w = 4 }
	g.Empty = { x = rx, y = gy + 8, w = rw, h = 30, font = 17 }
	g.FadeTop = if phone then 16 else 0
	g.FadeBottom = if phone then 27 else 0
	return g
end

return PartyLayout
