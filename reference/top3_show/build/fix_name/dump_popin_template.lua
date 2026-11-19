-- Layout dump of the Top3 plates bound by the real binder (t3-screen, 2026-10-21): Studio isn't drawing (no
-- screen_capture), so this binds a non-Archivable clone in StarterGui with its Screen at W x H px, Prepares the
-- entries, Renders part time L, POSTs every visible GuiObject's absolute box / rotation / art / text / colours /
-- gradients to the build server (captures/layout_<TAG>.json) and removes the clone. render_layout.py redraws it.
-- (Top 3 lead, 2026-10-21, name-overlap fix) the 3rd plate's pop-in at p 0.27 / 0.29 / 0.31 / 0.34 / 0.45 (L = 0.65 + p),
-- names as in the live round (Liam / Zoe45 / itsCopper); one layout per L, POSTed to fix_name/captures on port 8961.
local LS, PREFIX, W, H, SET = { 0.92, 0.94, 0.96, 0.99, 1.10 }, "%PREFIX%", 1920, 1080, "Live"
local Http = game:GetService("HttpService")
local NAME = "Top3LayoutDump"
local old = game.StarterGui:FindFirstChild(NAME)
if old then
	old:Destroy()
end
local Dispatcher = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new():Require(
	game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.Top5PlayersScreen
)
local source = game.StarterGui.UI:FindFirstChild("Top5PlayersScreen")
if source == nil or source:GetAttribute("Version") ~= "Top3" then
	source = game.StarterGui.UI.Drafts.Top5PlayersScreen_Top3
end
local gui = source:Clone()
gui.Name = NAME
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
gui.Parent = game.StarterGui
local screenFrame = gui:FindFirstChild("Screen") :: Frame
screenFrame.AnchorPoint = Vector2.new(0.5, 0.5)
screenFrame.Size = UDim2.fromOffset(W, H)
screenFrame.Position = UDim2.fromOffset(W / 2, H / 2)
local function e(id, rank, kills, weapon, skin, life, add)
	return { CombatantId = id, TeamId = 1, Rank = rank, Score = kills * 100, Kills = kills, Deaths = 1, Assists = 0,
		WeaponId = weapon, Skin = skin, DisplayName = "Bot" .. id, Lifetime = life, LifetimeAdd = add, Awards = {}, AwardValues = {} }
end
local SETS = {
	Main = { e(12, 1, 137, "InkSniper", nil, 36203, 137), e(4, 2, 118, "InkShotgun", nil, 12940, 118), e(7, 3, 96, "InkAK", "InkAK_Koi", 8411, 96) },
	Figma = { e(12, 1, 137, "InkAK", nil, 36203, 137), e(4, 2, 137, "InkAK", nil, 36203, 137), e(7, 3, 137, "InkAK", nil, 36203, 137) },
	Live = { e(12, 1, 16, "InkSniper", nil, 94, 16), e(4, 2, 8, "InkSniper", nil, nil, nil), e(7, 3, 5, "InkSniper", nil, nil, nil) },
	Bot = { e(12, 1, 137, "InkRPG", nil, 36203, 137), e(4, 2, 1, "InkBurstRifle", nil, nil, nil), e(7, 3, 96, "InkPistol", nil, 8411, 96) },
}
local NAMES = SET == "Live" and { [12] = "Liam", [4] = "Zoe45", [7] = "itsCopper" } or SET == "Figma" and { [12] = "LIAMBORN", [4] = "LIAMBORN", [7] = "LIAMBORN" } or { [12] = "LIAMBORN", [4] = "NightCode", [7] = "Milkyway_Long_Name20" }
local out: any = nil
local replies = {}
local ok, err = pcall(function()
	local screen = Dispatcher.new(gui, function() end, { LowQuality = function()
		return false
	end })
	screen:Prepare({ Entries = SETS[SET], NameOf = function(id)
		return NAMES[id]
	end, Colors = {} })
	local function visibleChain(o: Instance): boolean
		local x: Instance? = o
		while x ~= nil and x ~= gui do
			if x:IsA("GuiObject") and not x.Visible then
				return false
			end
			x = x.Parent
		end
		return true
	end
	local function chain(o: Instance): (number, number)
		local r, s = 0, 1
		local x: Instance? = o
		while x ~= nil and x ~= gui do
			if x:IsA("GuiObject") then
				r += x.Rotation
				for _, c in x:GetChildren() do
					if c:IsA("UIScale") then
						s *= c.Scale
					end
				end
			end
			x = x.Parent
		end
		return r, s
	end
	local function zpath(o: Instance): { number }
		local list = {}
		local x: Instance? = o
		while x ~= nil and x ~= gui do
			if x:IsA("GuiObject") then
				table.insert(list, 1, x.ZIndex)
			end
			x = x.Parent
		end
		return list
	end
	for _, L in LS do
		local TAG = PREFIX .. string.format("_L%.2f", L)
		screen:Render(L, false, { Xp = 120, Coins = 40, LeveledUp = false })
		task.wait()
		out = { Tag = TAG, L = L, Size = { W, H }, Items = {} }
		local order = 0
		for _, d in gui:GetDescendants() do
			if d:IsA("GuiObject") and visibleChain(d) and d.Name ~= "PreviewBackdrop" then
				order += 1
				local rotation, scale = chain(d)
				local item: any = {
					Path = string.sub(d:GetFullName(), #gui:GetFullName() + 2),
					Class = d.ClassName,
					Order = order,
					Z = zpath(d),
					X = d.AbsolutePosition.X, Y = d.AbsolutePosition.Y, W = d.AbsoluteSize.X, H = d.AbsoluteSize.Y,
					R = rotation,
					S = scale,
					BgT = d.BackgroundTransparency,
					Bg = d.BackgroundColor3:ToHex(),
				}
				local corner = d:FindFirstChildOfClass("UICorner")
				if corner then
					item.Corner = { corner.CornerRadius.Scale, corner.CornerRadius.Offset }
				end
				local stroke = d:FindFirstChildOfClass("UIStroke")
				if stroke and stroke.Enabled then
					item.Stroke = { stroke.Thickness * scale, stroke.Color:ToHex(), stroke.Transparency, stroke.ApplyStrokeMode.Name }
				end
				local grad = d:FindFirstChildOfClass("UIGradient")
				if grad and grad.Enabled then
					local keys = {}
					for _, k in grad.Color.Keypoints do
						table.insert(keys, { k.Time, k.Value:ToHex() })
					end
					local tk = {}
					for _, k in grad.Transparency.Keypoints do
						table.insert(tk, { k.Time, k.Value })
					end
					item.Grad = { Rotation = grad.Rotation, Color = keys, Transparency = tk, Offset = { grad.Offset.X, grad.Offset.Y } }
				end
				if d:IsA("ImageLabel") or d:IsA("ImageButton") then
					item.Image = d.Image
					item.ImgT = d.ImageTransparency
					item.ImgC = d.ImageColor3:ToHex()
				end
				if d:IsA("TextLabel") or d:IsA("TextButton") then
					item.Text = d.Text
					item.TxtT = d.TextTransparency
					item.TxtC = d.TextColor3:ToHex()
					item.XAlign = d.TextXAlignment.Name
					item.TextSize = if d.TextScaled then d.TextBounds.Y else d.TextSize * scale
					item.Scaled = d.TextScaled
				end
				table.insert(out.Items, item)
			end
		end
		out.Inspect = screen:Inspect()
		local reply = Http:PostAsync("http://127.0.0.1:8961/save?dir=captures&name=layout_" .. TAG .. ".json", Http:JSONEncode(out), Enum.HttpContentType.TextPlain)
		table.insert(replies, TAG .. " " .. reply .. " items=" .. #out.Items)
	end
	screen:Destroy()
end)
gui:Destroy()
if not ok then
	return "ERROR " .. tostring(err)
end
return table.concat(replies, " | ")
