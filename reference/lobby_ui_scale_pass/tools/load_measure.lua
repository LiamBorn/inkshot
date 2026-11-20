local src = [==[
-- Lobby UI scale pass (2026-11-20): shared measuring library, pasted into Edit-mode execute_luau and kept in _G.LSP.
-- M.scan(root, origin, opts) walks every DRAWN GuiObject under root (all ancestors Visible, something to draw:
-- a picture, a text, a filled background or a stroke), clips it by every ClipsDescendants ancestor and returns
-- rects relative to `origin` (a Vector2: the screen's top-left in absolute px). M.check(scan, W, H, opts) lists:
--   OFF   a drawn part past the screen / safe rect by > 1 px (opts.safe = {L, T, R, B} insets in screen px)
--   TEXT  a text whose rendered bounds overflow its box by > 1 px (not TextScaled-fitted; TextTruncate excused)
--   SMALL a text drawn smaller than opts.minText px (rendered line height; phones use GUI px = points)
--   OVER  two named groups (opts.groups = { name = GuiObject }) whose drawn parts overlap by > 1 px
-- M.centre(g, origin, W, H) = the left / right and top / bottom margins of a part (for "is it centred" checks).
local M = {}

local function isDrawn(g: GuiObject): boolean
	if g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox") then
		if (g :: any).Text ~= "" and (g :: any).TextTransparency < 0.99 then
			return true
		end
	end
	if g:IsA("ImageLabel") or g:IsA("ImageButton") then
		if (g :: any).Image ~= "" and (g :: any).ImageTransparency < 0.99 then
			return true
		end
	end
	if g:IsA("ViewportFrame") then
		return true
	end
	if g.BackgroundTransparency < 0.99 then
		return true
	end
	local st = g:FindFirstChildOfClass("UIStroke")
	if st and st.Enabled and st.Transparency < 0.99 and st.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
		return true
	end
	return false
end

-- drawn = all GuiObject ancestors up to the ScreenGui / LayerCollector are Visible
local function shown(g: Instance, stop: Instance?): boolean
	local p: Instance? = g
	while p and p ~= stop do
		if p:IsA("GuiObject") then
			if not p.Visible then
				return false
			end
		elseif p:IsA("LayerCollector") then
			return (p :: any).Enabled ~= false
		end
		p = p.Parent
	end
	return true
end

local function clipRect(g: GuiObject, stop: Instance?)
	local x0, y0 = g.AbsolutePosition.X, g.AbsolutePosition.Y
	local x1, y1 = x0 + g.AbsoluteSize.X, y0 + g.AbsoluteSize.Y
	local p = g.Parent
	local clipped = false
	while p and p ~= stop and not p:IsA("LayerCollector") do
		if p:IsA("GuiObject") and p.ClipsDescendants then
			local px0, py0 = p.AbsolutePosition.X, p.AbsolutePosition.Y
			local px1, py1 = px0 + p.AbsoluteSize.X, py0 + p.AbsoluteSize.Y
			if x0 < px0 then x0 = px0; clipped = true end
			if y0 < py0 then y0 = py0; clipped = true end
			if x1 > px1 then x1 = px1; clipped = true end
			if y1 > py1 then y1 = py1; clipped = true end
		end
		p = p.Parent
	end
	return x0, y0, x1, y1, clipped
end

local function short(g: Instance, root: Instance): string
	local parts = {}
	local p: Instance? = g
	while p and p ~= root do
		table.insert(parts, 1, p.Name)
		p = p.Parent
	end
	return table.concat(parts, ".")
end
M.short = short

function M.scan(root: Instance, origin: Vector2, opts: any?)
	opts = opts or {}
	local out = {}
	local list = root:GetDescendants()
	if root:IsA("GuiObject") then
		table.insert(list, 1, root)
	end
	for _, d in list do
		if d:IsA("GuiObject") and shown(d, nil) and isDrawn(d) and not (opts.skip and opts.skip(d)) then
			local x0, y0, x1, y1, clipped = clipRect(d, nil)
			if x1 - x0 > 0.5 and y1 - y0 > 0.5 then
				local e = {
					g = d,
					path = short(d, root),
					x0 = x0 - origin.X, y0 = y0 - origin.Y, x1 = x1 - origin.X, y1 = y1 - origin.Y,
					clipped = clipped,
				}
				if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
					local t = d :: any
					if t.Text ~= "" and t.TextTransparency < 0.99 then
						local lines = 1
						if t.TextWrapped then
							-- rendered line count from the bounds / one line's height
							local one = game:GetService("TextService"):GetTextSize("Hg", t.TextSize, t.Font, Vector2.new(1e5, 1e5)).Y
							if not t.TextScaled and one > 0 then
								lines = math.max(1, math.floor(t.TextBounds.Y / one + 0.5))
							end
						end
						e.text = {
							str = string.sub(t.Text, 1, 40),
							bx = t.TextBounds.X, by = t.TextBounds.Y,
							w = d.AbsoluteSize.X, h = d.AbsoluteSize.Y,
							scaled = t.TextScaled, wrapped = t.TextWrapped,
							trunc = t.TextTruncate ~= Enum.TextTruncate.None,
							fits = t.TextFits, lines = lines,
							px = t.TextBounds.Y / lines, -- rendered line height in px (~ the drawn font size)
						}
					end
				end
				table.insert(out, e)
			end
		end
	end
	return out
end

local function ov(a, b)
	return a.x0 < b.x1 - 1 and b.x0 < a.x1 - 1 and a.y0 < b.y1 - 1 and b.y0 < a.y1 - 1
end
M.ov = ov

function M.check(scan, W: number, H: number, opts: any?)
	opts = opts or {}
	local s = opts.safe or { 0, 0, 0, 0 }
	local L, T, R, B = s[1], s[2], W - s[3], H - s[4]
	local probs = {}
	local function add(kind, msg)
		table.insert(probs, kind .. " " .. msg)
	end
	for _, e in scan do
		if not e.clipped or opts.clippedToo then
			local dx0, dy0, dx1, dy1 = L - e.x0, T - e.y0, e.x1 - R, e.y1 - B
			local worst = math.max(dx0, dy0, dx1, dy1)
			if worst > 1 and not (opts.offOk and opts.offOk(e)) then
				add("OFF", string.format("%s by %.0f px (%.0f,%.0f %.0fx%.0f)", e.path, worst, e.x0, e.y0, e.x1 - e.x0, e.y1 - e.y0))
			end
		end
		local t = e.text
		if t then
			if not t.trunc and (t.bx > t.w + 1.5 or t.by > t.h + 1.5) and not (opts.textOk and opts.textOk(e)) then
				add("TEXT", string.format("%s '%s' %.0fx%.0f in %.0fx%.0f", e.path, t.str, t.bx, t.by, t.w, t.h))
			end
			if opts.minText and t.px > 0 and t.px < opts.minText and not (opts.smallOk and opts.smallOk(e)) then
				add("SMALL", string.format("%s '%s' %.1f px", e.path, t.str, t.px))
			end
		end
	end
	if opts.groups then
		local names = {}
		for n in opts.groups do
			table.insert(names, n)
		end
		table.sort(names)
		local per = {}
		for _, n in names do
			per[n] = {}
			local g = opts.groups[n]
			for _, e in scan do
				if e.g == g or e.g:IsDescendantOf(g) then
					table.insert(per[n], e)
				end
			end
		end
		for i = 1, #names do
			for j = i + 1, #names do
				local hit = nil
				for _, a in per[names[i]] do
					for _, b in per[names[j]] do
						if ov(a, b) then
							hit = a.path .. " x " .. b.path
							break
						end
					end
					if hit then break end
				end
				if hit and not (opts.overOk and opts.overOk(names[i], names[j])) then
					add("OVER", names[i] .. "/" .. names[j] .. ": " .. hit)
				end
			end
		end
	end
	return probs
end

-- margins of a part: left, right, top, bottom (screen px) and the centre offset
function M.centre(g: GuiObject, origin: Vector2, W: number, H: number)
	local x0 = g.AbsolutePosition.X - origin.X
	local y0 = g.AbsolutePosition.Y - origin.Y
	local x1, y1 = x0 + g.AbsoluteSize.X, y0 + g.AbsoluteSize.Y
	return {
		L = x0, R = W - x1, T = y0, B = H - y1,
		dx = ((x0 + x1) / 2) - W / 2, dy = ((y0 + y1) / 2) - H / 2,
		w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y,
	}
end

function M.rect(g: GuiObject, origin: Vector2)
	local x0 = g.AbsolutePosition.X - origin.X
	local y0 = g.AbsolutePosition.Y - origin.Y
	return string.format("%.0f,%.0f %.0fx%.0f", x0, y0, g.AbsoluteSize.X, g.AbsoluteSize.Y)
end

-- the 13 sizes of this pass: name, W, H, device, safe insets {L, T, R, B} inside W x H
M.SIZES = {
	{ "iPhone SE", 667, 375, "Phone", { 0, 0, 0, 0 } },
	{ "iPhone 15 notch", 852, 393, "Phone", { 59, 0, 59, 21 } },
	{ "Android 20:9", 844, 390, "Phone", { 0, 0, 0, 0 } },
	{ "iPad 4:3", 1024, 768, "Tablet", { 0, 0, 0, 0 } },
	{ "iPad Air", 1180, 820, "Tablet", { 0, 0, 0, 20 } },
	{ "Console 720p", 1280, 720, "Console", { 0, 0, 0, 0 } },
	{ "Steam Deck", 1280, 800, "PC", { 0, 0, 0, 0 } },
	{ "PC 1080p", 1920, 1080, "PC", { 0, 0, 0, 0 } },
	{ "Console 1080p", 1920, 1080, "Console", { 0, 0, 0, 0 } },
	{ "21:9", 2560, 1080, "PC", { 0, 0, 0, 0 } },
	{ "Ultrawide 1440", 3440, 1440, "PC", { 0, 0, 0, 0 } },
	{ "Console 4K", 3840, 2160, "Console", { 0, 0, 0, 0 } },
	{ "PC 4K", 3840, 2160, "PC", { 0, 0, 0, 0 } },
}

return M
]==]
local fn, err = loadstring(src)
assert(fn, err)
_G.LSP = _G.LSP or {}
_G.LSP.M = fn()
return 'measure loaded ' .. #src