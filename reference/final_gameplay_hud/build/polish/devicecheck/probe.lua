--!nocheck
--[[
	devicecheck/probe.lua (2026-10-27, polish device check, read-only): lays a non-Archivable copy of
	Drafts.GameplayHUDScreen_FinalV2's Screen out at the 11 sizes of the import checker
	(figma-roblox-ui-import/scripts/studio/probe.lua) in an off-viewport box (the box = the device safe area) and measures
	the XP Feed's line stack against its neighbours.
	* Desktop / console: the full 4-line stack (newest line centre at design y DesignBottom 817.8, LineStep 35.5 up)
	  vs Screen.Abilities, Screen.Currency, the Crosshair box and the gun cards (GunSlots).
	* Touch: the stack moved by TouchDY, TouchMaxLines (2) lines, the abilities at GameplayHUDNew.TouchAbilities
	  (0.5, 0.79), the cards at TouchSlots (0.5, 0.925), the pill raised Coins.PhoneRaise (120 / 1080 of the height),
	  the minimap / kill feed / SpecialPrompt at their TouchPosition attributes, and the touch controls from the real
	  MobileController.TouchLayout.compute (HudScale = UIController Layout.computeScale(size, true)).
	  TouchDY is applied two ways, since the binder isn't written yet: "S" = Scale of the height (TouchDY / 1080 x H,
	  how the abilities move) and "K" = design px x the feed's own scale.
	A line's box is the template Line (257.28 x 34.56 design px, centred on DesignX) with its blot (44 px on the icon);
	"peak" adds the entrance extremes: the icon's x1.6 stamp, the blot's x1.12 overshoot, the exit's 10 px rise.
	Gaps are in screen px (negative = overlap); "(d)" = design px (gap / k).
	Returns the report text; leaves nothing behind (the probe ScreenGui is destroyed).
]]
-- the FinalV2 template: the draft before the lead's swap, UI.GameplayHUDScreen (Version FinalV2) after it
local UI = game.StarterGui.UI
local src = UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV2")
if src == nil and UI.GameplayHUDScreen:GetAttribute("Version") == "FinalV2" then
	src = UI.GameplayHUDScreen
end
assert(src, "no FinalV2 template (Drafts.GameplayHUDScreen_FinalV2 or UI.GameplayHUDScreen Version FinalV2)")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fr = F.new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local HudLayout = fr:Require(Controllers.UIController.Layout)
local TouchLayout = fr:Require(Controllers.MobileController.TouchLayout)

local SIZES = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
	{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
	{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
	{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
local DW, DH = 1920, 1080
local XPS = src.Screen.XPFeed
local X0, BOTTOM, STEP = XPS:GetAttribute("DesignX"), XPS:GetAttribute("DesignBottom"), XPS:GetAttribute("LineStep")
local MAXL, TMAXL, TDY = XPS:GetAttribute("MaxLines"), XPS:GetAttribute("TouchMaxLines"), XPS:GetAttribute("TouchDY")
local FEED_CX, FEED_CY, FEED_W = XPS.Position.X.Scale * DW, XPS.Position.Y.Scale * DH, XPS.Size.X.Scale * DW
local LW, LH = 257.28, 34.56
local ICON_X = 17.5 -- the icon / blot centre from the line's left (template)
local TOUCH_ABILITIES, TOUCH_SLOTS, PHONE_RAISE = UDim2.fromScale(0.5, 0.79), UDim2.fromScale(0.5, 0.925), 120

local function rect(x0, y0, x1, y1)
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
end
local function union(a, b)
	if a == nil then
		return b
	end
	return rect(math.min(a.x0, b.x0), math.min(a.y0, b.y0), math.max(a.x1, b.x1), math.max(a.y1, b.y1))
end
-- separation along the best axis (negative = overlap depth)
local function gap(a, b)
	return math.max(b.x0 - a.x1, a.x0 - b.x1, b.y0 - a.y1, a.y0 - b.y1)
end
local function gapCircle(r, c, radius)
	local dx = math.max(r.x0 - c.X, 0, c.X - r.x1)
	local dy = math.max(r.y0 - c.Y, 0, c.Y - r.y1)
	if dx == 0 and dy == 0 then
		return -(radius + math.min(c.X - r.x0, r.x1 - c.X, c.Y - r.y0, r.y1 - c.Y))
	end
	return math.sqrt(dx * dx + dy * dy) - radius
end
local function absRect(g, origin)
	local p, s = g.AbsolutePosition - origin, g.AbsoluteSize
	return rect(p.X, p.Y, p.X + s.X, p.Y + s.Y)
end
local function shownIn(d, top)
	local o = d
	while o ~= nil and o ~= top.Parent do
		if o:IsA("GuiObject") and not o.Visible then
			return false
		end
		o = o.Parent
	end
	return true
end
-- the drawn part of an image: its alpha > 20 box (EditableImage), placed as the ScaleType draws it
local AssetService = game:GetService("AssetService")
local ART = {}
local function artOf(id)
	if ART[id] == nil then
		ART[id] = false
		pcall(function()
			local img = AssetService:CreateEditableImageAsync(Content.fromUri(id))
			local size = img.Size
			local buf = img:ReadPixelsBuffer(Vector2.zero, size)
			local W, H = size.X, size.Y
			local x0, y0, x1, y1 = W, H, -1, -1
			for y = 0, H - 1 do
				for x = 0, W - 1 do
					if buffer.readu8(buf, (y * W + x) * 4 + 3) > 20 then
						x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x), math.max(y1, y)
					end
				end
			end
			img:Destroy()
			ART[id] = { W = W, H = H, x0 = x0, y0 = y0, x1 = x1 + 1, y1 = y1 + 1 }
		end)
		task.wait()
	end
	return ART[id] or nil
end
local function clipTo(r, d, top, origin)
	local o = d.Parent
	while o ~= nil and o ~= top.Parent do
		if o:IsA("GuiObject") and o.ClipsDescendants then
			local c = absRect(o, origin)
			r = rect(math.max(r.x0, c.x0), math.max(r.y0, c.y0), math.min(r.x1, c.x1), math.min(r.y1, c.y1))
			if r.x1 <= r.x0 or r.y1 <= r.y0 then
				return nil
			end
		end
		o = o.Parent
	end
	return r
end
local function drawnRect(d, origin, scale, art)
	local box = absRect(d, origin)
	if scale and scale ~= 1 then -- a UIScale pose about the centre (AnchorPoint 0.5)
		local cx, cy = (box.x0 + box.x1) / 2, (box.y0 + box.y1) / 2
		box = rect(cx + (box.x0 - cx) * scale, cy + (box.y0 - cy) * scale, cx + (box.x1 - cx) * scale, cy + (box.y1 - cy) * scale)
	end
	local st = (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.ScaleType
	if art and st and d.Image ~= "" and d.BackgroundTransparency >= 0.99 and (st == Enum.ScaleType.Fit or st == Enum.ScaleType.Stretch) then
		local a = artOf(d.Image)
		if a then
			local w, h = box.x1 - box.x0, box.y1 - box.y0
			local sx, sy = w / a.W, h / a.H
			local ox, oy = 0, 0
			if st == Enum.ScaleType.Fit then
				local s = math.min(sx, sy)
				sx, sy = s, s
				ox, oy = (w - a.W * s) / 2, (h - a.H * s) / 2
			end
			return rect(box.x0 + ox + a.x0 * sx, box.y0 + oy + a.y0 * sy, box.x0 + ox + a.x1 * sx, box.y0 + oy + a.y1 * sy)
		end
	elseif art and (d:IsA("TextLabel") or d:IsA("TextButton")) and d.BackgroundTransparency >= 0.99 then
		local tb = d.TextBounds
		local w, h = box.x1 - box.x0, box.y1 - box.y0
		local ax = if d.TextXAlignment == Enum.TextXAlignment.Left then 0 elseif d.TextXAlignment == Enum.TextXAlignment.Right then 1 else 0.5
		local ay = if d.TextYAlignment == Enum.TextYAlignment.Top then 0 elseif d.TextYAlignment == Enum.TextYAlignment.Bottom then 1 else 0.5
		local x0, y0 = box.x0 + (w - tb.X) * ax, box.y0 + (h - tb.Y) * ay
		return rect(x0, y0, x0 + tb.X, y0 + tb.Y)
	end
	return box
end
-- a section's drawn leaves as a list of rects (visible, not fully transparent, clipped by ClipsDescendants frames;
-- with `art`, images by their art's alpha box and texts by their TextBounds); `pose` scales the named leaves (e.g. the
-- abilities' ready stamp x1.3 on each Icon)
local function leafList(sec, origin, pose, art)
	local list = {}
	for _, d in sec:GetDescendants() do
		if d:IsA("GuiObject") and shownIn(d, sec) and d.AbsoluteSize.X > 0 then
			local drawn = d.BackgroundTransparency < 0.99
				or (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" and d.ImageTransparency < 0.99
				or (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.TextTransparency < 0.99
			if drawn then
				local rel = d:GetFullName():match("Screen%.[^%.]+%.(.+)$") or d.Name -- e.g. "AbilityX.Icon"
				local r = clipTo(drawnRect(d, origin, pose and (pose[rel] or pose[d.Name]), art), d, sec, origin)
				if r then
					r.name = d:GetFullName():match("Screen%.(.+)$") or d.Name
					table.insert(list, r)
				end
			end
		end
	end
	return list
end
local function leaves(sec, origin, pose, art)
	local u = nil
	for _, r in leafList(sec, origin, pose, art) do
		u = union(u, r)
	end
	return u
end
-- the closest pair of two rect lists (negative = the deepest overlap), with the pair's names
local function gapSet(A, B)
	local best, an, bn = math.huge, "-", "-"
	for _, a in A do
		for _, b in B do
			local v = gap(a, b)
			if v < best then
				best, an, bn = v, a.name or "?", b.name or "?"
			end
		end
	end
	return best, an .. " x " .. bn
end
-- the stack's parts: per line (1 = newest, centre y = DesignBottom - (i - 1) * LineStep in the feed's own scale k) the
-- Icon (37 x 36, centre 1.2 below the line's), the Blot as drawn (its art's alpha box: x -19..18.5, y -20..19.5 around
-- the icon centre) and the Words box (from 44.1 to the words' end, centre 1.35 below, 25.1 tall).
-- layout "template": the template Line (257.28 wide, words left-aligned to its end); a number = the content's width
-- (34 + 10 + text) centred on DesignX, as the preview lays the lines out. `peak`: icon x1.6, blot x1.12, 10 px rise.
local function stackParts(feedRect, n, dy, peak, lay)
	local k = (feedRect.x1 - feedRect.x0) / FEED_W
	local cx0, cy0 = (feedRect.x0 + feedRect.x1) / 2, (feedRect.y0 + feedRect.y1) / 2
	local parts = {}
	for i = 1, n do
		local cx = cx0 + (X0 - FEED_CX) * k
		local cy = cy0 + (BOTTOM - (i - 1) * STEP - FEED_CY) * k + dy
		local left, wordsEnd
		if lay == "template" then
			left = cx - LW / 2 * k
			wordsEnd = left + LW * k
		else
			left = cx - lay / 2 * k
			wordsEnd = left + lay * k
		end
		local ix, iy = left + ICON_X * k, cy + 1.2 * k
		local si, sb, rise = if peak then 1.6 else 1, if peak then 1.12 else 1, if peak then 10 * k else 0
		local function add(name, x0, y0, x1, y1)
			local r = rect(x0, y0 - rise, x1, y1)
			r.name = string.format("XP%d.%s", i, name)
			table.insert(parts, r)
		end
		add("Icon", ix - 18.5 * si * k, iy - 18 * si * k, ix + 18.5 * si * k, iy + 18 * si * k)
		add("Blot", ix - 19 * sb * k, cy - 20 * sb * k, ix + 18.5 * sb * k, cy + 19.5 * sb * k)
		add("Words", left + 44.1 * k, cy + (1.35 - 12.55) * k, wordsEnd, cy + (1.35 + 12.55) * k)
	end
	return parts, k
end
-- the union box of the stack (for the crosshair / pill / cards, which sit well apart)
local function stack(feedRect, n, dy, peak)
	local parts, k = stackParts(feedRect, n, dy, peak, "template")
	local u = nil
	for _, r in parts do
		u = union(u, r)
	end
	return u, parts, k
end

local probeGui = Instance.new("ScreenGui")
probeGui.Name = "DeviceCheckProbe"
probeGui.Archivable = false
probeGui.IgnoreGuiInset = true
probeGui.Parent = game.StarterGui

local function layout(W, H, touch)
	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(W, H)
	box.Position = UDim2.fromOffset(6000, 0)
	box.BackgroundTransparency = 1
	box.Parent = probeGui
	local screen = src.Screen:Clone()
	if touch then
		screen.Abilities.Position = TOUCH_ABILITIES
		screen.GunSlots.Position = TOUCH_SLOTS
		screen.Currency.Position += UDim2.fromScale(0, -PHONE_RAISE / DH)
		for _, name in { "Minimap", "KillFeed", "SpecialPrompt" } do
			local sec = screen:FindFirstChild(name)
			if sec and sec:GetAttribute("TouchPosition") then
				sec.Position = sec:GetAttribute("TouchPosition")
			end
			if sec and sec:GetAttribute("TouchSize") then
				sec.Size = sec:GetAttribute("TouchSize")
			end
		end
	end
	screen.Parent = box
	task.wait()
	task.wait()
	return box, screen
end

local function f(v)
	return string.format("%.1f", v)
end
local function g2(v, k)
	return string.format("%s(%s)", f(v), f(v / k))
end

-- the content widths of the widest and narrowest lines (D34 payouts), FredokaOne 21.5 design px
local TextService = game:GetService("TextService")
local function textW(text)
	local params = Instance.new("GetTextBoundsParams")
	params.Text = text
	params.Font = Font.new("rbxasset://fonts/families/FredokaOne.json")
	params.Size = 21.5
	params.Width = 10000
	local okW, v = pcall(TextService.GetTextBoundsAsync, TextService, params)
	return if okW then v.X else nil
end
local WIDE = 44 + (textW("[+5 Coins] Dominating") or 210)
local NARROW = 44 + (textW("[+5 Coins] Kill") or 140)
local LAYOUTS = { "template", WIDE, NARROW }

local rows, problems, notes = {}, {}, {}
-- GameplayHUDNew stamps an ability's Icon x1.3 when it comes off cooldown (IconPose): the special (X) and the grenade
-- (G, a model picture at runtime: empty in the template, so not measured here); Z is SOON and never stamps
local READY = { ["AbilityX.Icon"] = 1.3, ["AbilityG.Icon"] = 1.3 }
-- the closest pair over the three line layouts
local function worst(feed, n, dy, peak, B)
	local best, pair = math.huge, "-"
	for _, lay in LAYOUTS do
		local v, pr = gapSet((stackParts(feed, n, dy, peak, lay)), B)
		if v < best then
			best, pair = v, pr .. (if lay == "template" then " [template]" elseif lay == WIDE then " [centred wide]" else " [centred narrow]")
		end
	end
	return best, pair
end
local ok, err = pcall(function()
	for _, s in SIZES do
		local name, W, H = s[1], s[2], s[3]
		local kScreen = math.min(W / DW, H / DH)
		-- desktop / console: MaxLines (4) at home
		local box, screen = layout(W, H, false)
		local origin = box.AbsolutePosition
		local feed = absRect(screen.XPFeed, origin)
		local st, _, k = stack(feed, MAXL, 0, false)
		local pk = stack(feed, MAXL, 0, true)
		local abArt, abReady = leafList(screen.Abilities, origin, nil, true), leafList(screen.Abilities, origin, READY, true)
		local ab = absRect(screen.Abilities, origin)
		local cur = absRect(screen.Currency, origin)
		local xh = absRect(screen.Crosshair, origin)
		local gsArt = leafList(screen.GunSlots, origin, nil, true)
		local d = { AbilBox = gap(st, ab), Currency = gap(pk, cur), Crosshair = gap(st, xh), CrosshairPeak = gap(pk, xh) }
		d.Art, d.ArtPair = worst(feed, MAXL, 0, false, abArt)
		d.ArtPeak, d.ArtPeakPair = worst(feed, MAXL, 0, true, abArt)
		d.Ready, d.ReadyPair = worst(feed, MAXL, 0, false, abReady)
		d.Cards = worst(feed, MAXL, 0, true, gsArt)
		local others = {}
		for _, sec in screen:GetChildren() do
			if sec:IsA("GuiObject") and sec.Visible and not ({ XPFeed = 1, Abilities = 1, Currency = 1, Crosshair = 1, GunSlots = 1, Announce = 1, FlyingCoins = 1, CoinFeed = 1 })[sec.Name] then
				local l = leaves(sec, origin)
				if l and gap(pk, l) < 0 then
					table.insert(others, sec.Name .. " " .. f(gap(pk, l)))
				end
			end
		end
		box:Destroy()

		-- touch: TouchMaxLines (2) moved by TouchDY (S = scale of the height, K = design px x k)
		box, screen = layout(W, H, true)
		origin = box.AbsolutePosition
		feed = absRect(screen.XPFeed, origin)
		local tk = (feed.x1 - feed.x0) / FEED_W
		local dyS, dyK = TDY / DH * H, TDY * tk
		local tSp, tKp = stack(feed, TMAXL, dyS, true), stack(feed, TMAXL, dyK, true)
		local tabArt, tabReady = leafList(screen.Abilities, origin, nil, true), leafList(screen.Abilities, origin, READY, true)
		local tab = absRect(screen.Abilities, origin)
		local tcur = absRect(screen.Currency, origin)
		local txh = absRect(screen.Crosshair, origin)
		local tgsArt = leafList(screen.GunSlots, origin, nil, true)
		local mm = absRect(screen.Minimap, origin)
		local size = Vector2.new(W, H)
		local hudScale = HudLayout.computeScale(size, true)
		local tl = TouchLayout.compute(size, { HudScale = hudScale, TopInset = 0, MinimapRect = Rect.new(mm.x0, mm.y0, mm.x1, mm.y1) })
		local nearest, nearestGap = "-", math.huge
		local function tryCircle(nm, c, r)
			for _, which in { { "S", tSp }, { "K", tKp } } do
				local v = gapCircle(which[2], c, r)
				if v < nearestGap then
					nearestGap, nearest = v, nm .. "/" .. which[1]
				end
			end
		end
		for nm, b in tl.Buttons do
			tryCircle(nm, b.Center, b.Radius)
		end
		tryCircle("StickIdle", tl.StickIdle, tl.BaseRadius)
		for _, nm in { "SettingsButton", "InspectButton", "EmoteButton", "BoardButton" } do
			local r = tl[nm]
			if r then
				for _, which in { { "S", tSp }, { "K", tKp } } do
					local v = gap(which[2], rect(r.Min.X, r.Min.Y, r.Max.X, r.Max.Y))
					if v < nearestGap then
						nearestGap, nearest = v, nm .. "/" .. which[1]
					end
				end
			end
		end
		local t = {
			Crosshair = math.min(gap(tSp, txh), gap(tKp, txh)), Currency = math.min(gap(tSp, tcur), gap(tKp, tcur)),
			ShiftS = dyS, ShiftK = dyK, AbilityShift = (tab.y0 + tab.y1) / 2 - (ab.y0 + ab.y1) / 2,
		}
		t.ArtS, t.ArtSPair = worst(feed, TMAXL, dyS, false, tabArt)
		t.ArtK = worst(feed, TMAXL, dyK, false, tabArt)
		t.ArtPeak = worst(feed, TMAXL, dyS, true, tabArt)
		t.Ready, t.ReadyPair = worst(feed, TMAXL, dyS, false, tabReady)
		t.Cards = math.min((worst(feed, TMAXL, dyS, true, tgsArt)), (worst(feed, TMAXL, dyK, true, tgsArt)))
		local tothers = {}
		for _, sec in screen:GetChildren() do
			if sec:IsA("GuiObject") and not ({ XPFeed = 1, Abilities = 1, Currency = 1, Crosshair = 1, GunSlots = 1, Announce = 1, FlyingCoins = 1, CoinFeed = 1, CoinFeedOld = 1, EnemyInkBorder = 1, EnemyHealthbar = 1 })[sec.Name] then
				-- hidden sections that a binder shows (Callout, Countdown, KillBanner...) count too
				local l = absRect(sec, origin)
				local v = math.min(gap(tSp, l), gap(tKp, l))
				if v < 0 then
					table.insert(tothers, sec.Name .. (sec.Visible and "" or "(hidden)") .. " " .. f(v))
				end
			end
		end
		box:Destroy()

		table.insert(rows, string.format(
			"| %s %dx%d | %.3f | %s | %s | %s | %s | %s | %s | %s || %s | %s | %s | %s | %s | %s | %s | %s %s |",
			name, W, H, kScreen,
			g2(d.AbilBox, k), g2(d.Art, k), g2(d.ArtPeak, k), g2(d.Ready, k), g2(d.Crosshair, k), g2(d.Currency, k), g2(d.Cards, k),
			g2(t.ArtS, tk), g2(t.ArtK, tk), g2(t.ArtPeak, tk), g2(t.Ready, tk), g2(t.Crosshair, tk), g2(t.Cards, tk),
			string.format("%s/%s vs %s", f(t.ShiftS), f(t.ShiftK), f(t.AbilityShift)), nearest, g2(nearestGap, tk)))
		if W == 1920 and H == 1080 then
			table.insert(notes, "1080p closest pairs: rest " .. d.ArtPair .. "; XP entrance peak " .. d.ArtPeakPair .. "; ability ready x1.3 " .. d.ReadyPair .. "; touch rest " .. t.ArtSPair .. "; touch ready " .. t.ReadyPair)
		end
		for label, v in { ["desktop Abilities art"] = d.Art, ["desktop Abilities art (XP entrance peak)"] = d.ArtPeak, ["desktop Abilities ready stamp x1.3"] = d.Ready,
			["desktop Crosshair box"] = d.Crosshair, ["desktop Crosshair box (XP peak)"] = d.CrosshairPeak, ["desktop Currency"] = d.Currency, ["desktop Cards"] = d.Cards,
			["touch Abilities art (S)"] = t.ArtS, ["touch Abilities art (K)"] = t.ArtK, ["touch Abilities art (XP peak, S)"] = t.ArtPeak, ["touch Abilities ready stamp x1.3 (S)"] = t.Ready,
			["touch Crosshair box (XP peak)"] = t.Crosshair, ["touch Cards"] = t.Cards, ["touch Currency"] = t.Currency, ["touch controls " .. nearest] = nearestGap } do
			if v < 0 then
				table.insert(problems, string.format("%s %dx%d: XP stack x %s: %s px (%s design)", name, W, H, label, f(v), f(v / k)))
			end
		end
		if #others > 0 then
			table.insert(notes, string.format("%s %dx%d desktop: peak stack also touches %s", name, W, H, table.concat(others, ", ")))
		end
		if #tothers > 0 then
			table.insert(notes, string.format("%s %dx%d touch: stack box touches %s", name, W, H, table.concat(tothers, ", ")))
		end
	end
end)
probeGui:Destroy()
if not ok then
	return "probe failed: " .. tostring(err)
end
return table.concat({
	string.format("widths: wide %.1f, narrow %.1f design px", WIDE, NARROW),
	"| size | k | Abil box | Abil art | Abil art, XP peak | Abil ready x1.3 | Crosshair box | Pill | Cards || T art S | T art K | T art, XP peak | T ready x1.3 | T crosshair (peak) | T cards | T shift S/K vs abilities | nearest touch control |",
	table.concat(rows, "\n"),
	"PROBLEMS: " .. (#problems > 0 and ("\n" .. table.concat(problems, "\n")) or "none"),
	"NOTES: " .. (#notes > 0 and ("\n" .. table.concat(notes, "\n")) or "none"),
}, "\n")
