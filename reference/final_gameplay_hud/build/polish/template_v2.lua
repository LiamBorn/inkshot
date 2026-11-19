--!nocheck
--[[
	template_v2.lua (2026-10-27, polish build, lead; CONTRACT.md): builds StarterGui.UI.Drafts.GameplayHUDScreen_FinalV2
	from today's live UI.GameplayHUDScreen (Design "Final", Version "FinalV1") plus:
	  * ScreenGui Version "FinalV2" + PolishNote
	  * Screen.Crosshair CrosshairStyle = "New" (CrosshairRig draws NewCrossHair; "Rig" = today's per-class rig)
	  * Screen.CoinFeed Style = "XP" (the orange line stays in the template, hidden by Final.Coins)
	  * Screen.XPFeed: the Figma XP Feed (Drafts.NewPolishedHUDScreen_Import.Screen.XPFeed, 1244:2) raised 60 px (D32),
	    with Templates.Line = { Blot, BlotRim, Icon, Words { Shadow, Text } } for Final.XPFeed to clone
	Refuses to run twice (a draft of that name exists) or on a live template that isn't FinalV1.
]]
local StarterGui = game:GetService("StarterGui")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local UI = StarterGui.UI
local live = UI.GameplayHUDScreen
local DW, DH = 1920, 1080
local A = {
	Icon_Kill = "rbxassetid://78052185367506",
	Icon_Headshot = "rbxassetid://80477072316444",
	Icon_Dominating = "rbxassetid://86754218727371",
	Icon_Assist = "rbxassetid://80339633883974",
	Blot = "rbxassetid://124841341279463",
	BlotRim = "rbxassetid://86353517125578",
}
assert(live:GetAttribute("Version") == "FinalV1", "the live template is not FinalV1: " .. tostring(live:GetAttribute("Version")))
assert(UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV2") == nil, "Drafts.GameplayHUDScreen_FinalV2 already exists")
local imp = UI.Drafts.NewPolishedHUDScreen_Import.Screen
local out = {}

local recording = ChangeHistoryService:TryBeginRecording("Polish template FinalV2")
local ok, err = pcall(function()
	local copy = live:Clone()
	copy.Name = "GameplayHUDScreen_FinalV2"
	copy.Enabled = false
	copy:SetAttribute("Version", "FinalV2")
	copy:SetAttribute("PolishNote", "2026-10-27 polish (reference/final_gameplay_hud/build/polish, PLAN.md §16, D31-D42 all recommended): XPFeed (Final.XPFeed) replaces the orange coin line (CoinFeed Style = XP); Crosshair CrosshairStyle = New (CrosshairRig NewCrossHair, the ink arc at the drawn spot). Rollback: build/polish/rollback.lua swaps Drafts.GameplayHUDScreen_FinalV1 back")
	local S = copy.Screen

	local cross = S.Crosshair
	cross:SetAttribute("CrosshairStyle", "New")
	cross:SetAttribute("CrosshairNote", (cross:GetAttribute("CrosshairNote") or "") .. " | 2026-10-27 polish: New = Figma NewCrossHair 1308:2 for every gun (CrosshairRig); Rig = the per-class rig, Classic = the old reticle.")
	S.CoinFeed:SetAttribute("Style", "XP")
	S.CoinFeed:SetAttribute("StyleNote", "2026-10-27 polish: XP = Final.XPFeed shows the coins (the XP Feed lines), this orange line stays hidden; absent / Goo = the orange line (rollback)")

	-- the XP Feed section, raised 60 px (D32: its newest line clears the ability icons)
	local feed = imp.XPFeed:Clone()
	feed.Position = UDim2.fromScale(945.65 / DW, 800.04 / DH)
	feed.ZIndex = 4
	for k, v in A do
		if string.sub(k, 1, 5) == "Icon_" then
			feed:SetAttribute(k, v)
		end
	end
	for k, v in {
		DesignX = 945.65, DesignBottom = 817.8, LineStep = 35.5, MaxLines = 4, Life = 3, Clear = 0.1, Stagger = 0.18,
		TouchMaxLines = 2, TouchDY = -98.8, IconGap = 10,
		FigmaNode = "XP Feed 1244:2 in NewPolishedGameplay 1309:12 (raised 60 px, D32)",
		Note = "2026-10-27 polish: Final.XPFeed clones Templates.Line per reward line (Line_<n>), newest at the bottom; Line1 / Line2 = the two lines as drawn (hidden samples)",
	} do
		feed:SetAttribute(k, v)
	end

	-- Templates.Line: 257.28 x 34.56 design px; the parts in Scale of the line
	local LW, LH = 257.28, 34.56
	local templates = Instance.new("Frame")
	templates.Name = "Templates"
	templates.AnchorPoint = Vector2.new(0.5, 0.5)
	templates.Position = UDim2.fromScale(0.5, 0.5)
	templates.Size = UDim2.fromScale(1, 1)
	templates.BackgroundTransparency = 1
	templates.Visible = false
	templates.Parent = feed
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Size = UDim2.fromScale(LW / 257.3, LH / 70.1)
	line.Position = UDim2.fromScale(0.5, (70.1 - LH / 2) / 70.1) -- the bottom slot
	line.BackgroundTransparency = 1
	line.Parent = templates
	local function img(name, image, cx, cy, w, h, z, fit)
		local i = Instance.new("ImageLabel")
		i.Name = name
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(cx / LW, cy / LH)
		i.Size = UDim2.fromScale(w / LW, h / LH)
		i.BackgroundTransparency = 1
		i.Image = image
		i.ScaleType = if fit then Enum.ScaleType.Fit else Enum.ScaleType.Stretch
		i.ZIndex = z
		i.Parent = line
		return i
	end
	-- the icon's visual centre (17.5, 17.28): the blot and its rim under it, the icon (art incl. its baked 0/2 shadow)
	img("Blot", A.Blot, 17.5, 17.28, 44, 44, 1, false)
	img("BlotRim", A.BlotRim, 17.5, 17.28, 44, 44, 2, false)
	img("Icon", A.Icon_Kill, 17.5, 18.48, 37, 36, 3, true)
	-- the words: the import's TextFrame of the Kill line, left-aligned from x 44.1 to the line's end
	local words = imp.XPFeed.Line1.Words:Clone()
	words.Name = "Words"
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Position = UDim2.fromScale(150.69 / LW, 18.63 / LH)
	words.Size = UDim2.fromScale(213.18 / LW, 25.1 / LH)
	words.ZIndex = 4
	for _, label in words:GetChildren() do
		if label:IsA("TextLabel") then
			label.TextXAlignment = Enum.TextXAlignment.Left
			label:SetAttribute("FitLine", nil) -- the binder poses these (FitLine would re-fit them on every resize)
			label.TextScaled = true
			label.RichText = true -- the count-up colours the number (Shadow and Text alike: the shadow-copy rule)
			local c = label:FindFirstChildOfClass("UITextSizeConstraint")
			if c then
				c:Destroy()
			end
		end
	end
	words.Parent = line

	-- the drawn lines stay as hidden samples (the binder never shows them)
	for _, name in { "Line1", "Line2" } do
		local sample = feed:FindFirstChild(name)
		if sample then
			sample.Visible = false
		end
	end
	feed.Parent = S

	-- every GuiObject anchored at 0.5, 0.5 (the import rule)
	local off = 0
	for _, d in copy:GetDescendants() do
		if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) and d:IsDescendantOf(feed) then
			off += 1
		end
	end
	copy.Parent = UI.Drafts
	local n = 0
	for _ in copy:GetDescendants() do
		n += 1
	end
	table.insert(out, string.format("built %s (Version %s): XPFeed lines template %s, Crosshair %s, CoinFeed Style %s, anchors off in XPFeed %d, descendants %d",
		copy:GetFullName(), copy:GetAttribute("Version"), feed.Templates.Line:GetFullName(), tostring(cross:GetAttribute("CrosshairStyle")), tostring(S.CoinFeed:GetAttribute("Style")), off, n))
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err)
end
return table.concat(out, "\n")
