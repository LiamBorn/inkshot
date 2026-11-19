-- GamemodesScreen_Selector checks (gs-import, Edit mode). Lays a copy of the draft out at the skill's 11 sizes in an
-- off-viewport box (Board UIScale "Fit" = min(W / 1920, H / 1080), as the binder sets it on PC) and checks:
--   * 1080p: every named part's box vs Figma GamemodeSelector 1761:1111 (design px, tolerance 0.5 px);
--   * every size: the Content block on screen, Board scale right, no overlap between header / cards / squares;
--   * texts: every label's text fits its box width (TextBounds.X <= AbsoluteSize.X);
--   * every ImageLabel / ImageButton with an image loads (ContentProvider, ImageLabel instances, not id strings).
-- Runs inside task.spawn; the summary goes to the draft's attribute "ImportCheck" (read it in the next call).
local src = game.StarterGui.UI.Drafts.GamemodesScreen_Selector
local SIZES = {
	{ "iPhone SE", 667, 375 }, { "iPhone 15 safe", 734, 372 }, { "Android 20:9", 844, 390 },
	{ "iPad 4:3", 1024, 768 }, { "iPad Air", 1180, 820 }, { "Console 720p", 1280, 720 },
	{ "Steam Deck", 1280, 800 }, { "PC 1080p", 1920, 1080 }, { "21:9", 2560, 1080 },
	{ "Ultrawide 1440", 3440, 1440 }, { "4K", 3840, 2160 },
}
-- Figma boxes (left, top, width, height) in board px
local FIGMA = {
	["Content.Header.LineLeft"] = { 354, 429, 439, 2 },
	["Content.Header.LineRight"] = { 1128, 428, 438, 2 },
	["Content.Header.StarLeft"] = { 803.1, 419, 22, 24 }, -- the star picture = Figma's 22 px Icon + its 1.5 px shadow room
	["Content.Header.StarRight"] = { 1096, 419, 22, 24 },
	["Content.Cards.CaptureTheFlagCard"] = { 354, 454, 393, 210 },
	["Content.Cards.TeamDeathmatchCard"] = { 763, 454, 394, 210 },
	["Content.Cards.FreeForAllCard"] = { 1173, 454, 393, 210 },
	["Content.Cards.CaptureTheFlagCard.Selected"] = { 338, 438, 425, 242 },
	["Content.Cards.TeamDeathmatchCard.Selected"] = { 747, 438, 426, 242 },
	["Content.Cards.FreeForAllCard.Selected"] = { 1157, 438, 425, 242 },
	["Content.Cards.CaptureTheFlagCard.Text.ArcadeChip"] = { 651, 466, 84, 22 },
	["Content.Cards.TeamDeathmatchCard.Text.ArcadeChip"] = { 1061, 466, 84, 22 },
	["Content.Cards.FreeForAllCard.Text.ArcadeChip"] = { 1470, 466, 84, 22 },
	["Content.Cards.CaptureTheFlagCard.Body.Art.LongGun"] = { 375.3, 479, 370, 97 },
	["Content.Cards.CaptureTheFlagCard.Body.Art.Halftone"] = { 627, 454, 120, 120 },
	["Content.Cards.TeamDeathmatchCard.Body.Art.SplatYellow"] = { 739, 451, 192, 192 },
	["Content.Cards.TeamDeathmatchCard.Body.Art.SplatPurple"] = { 999, 461, 192, 192 },
	["Content.Party.Me"] = { 856, 854, 100, 100 },
	["Content.Party.InviteBtn"] = { 964, 854, 100, 100 },
	["Content.Party.Me.Selected"] = { 846, 844, 120, 120 },
	["Content.Party.Me.Headshot"] = { 860, 856, 92, 92 },
}
local SECTIONS = { "Content.Header", "Content.Cards.CaptureTheFlagCard", "Content.Cards.TeamDeathmatchCard", "Content.Cards.FreeForAllCard", "Content.Party.Me", "Content.Party.InviteBtn" }
local function find(root: Instance, path: string): Instance?
	local cur: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end
src:SetAttribute("ImportCheck", "running")
task.spawn(function()
	local out = {}
	local probeGui = Instance.new("ScreenGui")
	probeGui.Name = "GS_ImportProbe"
	probeGui.Archivable = false
	probeGui.IgnoreGuiInset = true
	probeGui.Parent = game.StarterGui
	local ok, err = pcall(function()
		local worst1080, worstName = 0, "-"
		for _, s in SIZES do
			local name, W, H = s[1], s[2], s[3]
			local box = Instance.new("Frame")
			box.Size = UDim2.fromOffset(W, H)
			box.Position = UDim2.fromOffset(8000, 0)
			box.BackgroundTransparency = 1
			box.Parent = probeGui
			local screen = src.Screen:Clone()
			screen.Parent = box
			local board = screen.Board
			local k = math.min(W / 1920, H / 1080)
			board.Fit.Scale = k
			task.wait()
			task.wait()
			local origin = box.AbsolutePosition
			-- board px of a part: undo the centred board
			local function boardBox(g: GuiObject)
				local p, z = g.AbsolutePosition - origin, g.AbsoluteSize
				return (p.X - (W - 1920 * k) / 2) / k, (p.Y - (H - 1080 * k) / 2) / k, z.X / k, z.Y / k
			end
			local problems = {}
			local content = board.Content
			local cp, cz = content.AbsolutePosition - origin, content.AbsoluteSize
			if cp.X < -0.5 or cp.Y < -0.5 or cp.X + cz.X > W + 0.5 or cp.Y + cz.Y > H + 0.5 then
				table.insert(problems, "Content off screen")
			end
			if math.abs(cz.X - 1212 * k) > 0.6 then
				table.insert(problems, string.format("Content width %.1f vs %.1f", cz.X, 1212 * k))
			end
			if W == 1920 and H == 1080 then
				for path, f in FIGMA do
					local g = find(board, path) :: GuiObject?
					if g == nil then
						table.insert(problems, "missing " .. path)
					else
						local x, y, w, h = boardBox(g)
						local e = math.max(math.abs(x - f[1]), math.abs(y - f[2]), math.abs(w - f[3]), math.abs(h - f[4]))
						if e > worst1080 then worst1080, worstName = e, path end
						if e > 0.6 then
							table.insert(problems, string.format("%s off by %.2f px (%.1f, %.1f, %.1f, %.1f)", path, e, x, y, w, h))
						end
					end
				end
			end
			-- overlaps between the sections (header, cards, squares)
			for a = 1, #SECTIONS do
				for b = a + 1, #SECTIONS do
					local ga, gb = find(board, SECTIONS[a]) :: GuiObject, find(board, SECTIONS[b]) :: GuiObject
					local ax, ay, aw, ah = boardBox(ga)
					local bx, by, bw, bh = boardBox(gb)
					if ax < bx + bw - 0.5 and bx < ax + aw - 0.5 and ay < by + bh - 0.5 and by < ay + ah - 0.5 then
						table.insert(problems, "overlap " .. SECTIONS[a] .. " x " .. SECTIONS[b])
					end
				end
			end
			-- texts fit their boxes
			local texts, tight = 0, {}
			for _, d in screen:GetDescendants() do
				if d:IsA("TextLabel") and d.Name ~= "Shadow" then
					texts += 1
					if d.TextBounds.X > d.AbsoluteSize.X + 0.5 then
						table.insert(tight, string.format("%s %.0f>%.0f", d:GetFullName():gsub("^.-Board%.", ""), d.TextBounds.X, d.AbsoluteSize.X))
					end
				end
			end
			table.insert(out, string.format("%-15s %4dx%-4d k=%.3f texts=%d %s%s", name, W, H, k, texts,
				#problems > 0 and table.concat(problems, "; ") or "ok", #tight > 0 and (" | too wide: " .. table.concat(tight, ", ")) or ""))
			box:Destroy()
		end
		table.insert(out, string.format("1080p worst part error vs Figma: %.2f px (%s)", worst1080, worstName))
		-- anchors
		local off = {}
		for _, d in src:GetDescendants() do
			if d:IsA("GuiObject") and d.Name ~= "CloseX" and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then table.insert(off, d.Name) end
		end
		table.insert(out, "anchors not 0.5,0.5 (CloseX is 1,0 by contract): " .. (#off > 0 and table.concat(off, ",") or "0"))
		-- every picture loads
		local labels, ids = {}, {}
		for _, d in src:GetDescendants() do
			if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" and not ids[d.Image] then
				ids[d.Image] = d:GetFullName():gsub("^.-Selector%.", "")
				local l = Instance.new("ImageLabel")
				l.Image = d.Image
				table.insert(labels, l)
			end
		end
		local failed, n = {}, 0
		game:GetService("ContentProvider"):PreloadAsync(labels, function(id: string, status: Enum.AssetFetchStatus)
			n += 1
			if status ~= Enum.AssetFetchStatus.Success then table.insert(failed, (ids[id] or id) .. "=" .. status.Name) end
		end)
		for _, l in labels do l:Destroy() end
		table.insert(out, string.format("pictures: %d distinct, %d answered, failed: %s", #labels, n, #failed > 0 and table.concat(failed, "; ") or "none"))
	end)
	probeGui:Destroy()
	src:SetAttribute("ImportCheck", if ok then table.concat(out, "\n") else ("check failed: " .. tostring(err)))
end)
return "started"
