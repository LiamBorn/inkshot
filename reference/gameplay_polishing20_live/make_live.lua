--[[
	make_live.lua — GameplayPolishing2.0 (Figma 578:413) goes live in StarterGui.UI.GameplayHUDScreen (2026-10-08).
	Run in Studio (Edit). Built on a copy of the live HUD and swapped in only when every step succeeded (another
	session holds the plugin's ChangeHistory recording, so this can't be one undo step); the HUD as it was moves to
	Drafts as GameplayHUDScreen_PrePolishing2 (roll back: swap the two again).

	  KillFeed      the design's pill rows (Kill1 / Kill2 = the draft's KillFeed, Content flattened into the row),
	                FeedStyle "Polishing2": GameplayScreen centres killer, gun and victim as one group
	  WeaponPanel   the dark plate (Rectangle 9754) + Gun (the gun in hand) + GunName (FredokaOne)
	  KeyBar        the draft's BottomBar: "Grenade G" (was Quick Melee F, user answer) + "Leaderboard TAB",
	                its right edge on the plate's
	  Controls      moved down 144 px, clear of a full kill feed (5 rows)
	  Actions       hidden (the KeyBar takes the bottom-right corner); kept: InkWarning copies its key cap
	Every new GuiObject is centre-anchored.
]]

local TextService = game:GetService("TextService")

local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local live = UI.GameplayHUDScreen
assert(live.Screen:FindFirstChild("WeaponPanel") == nil, "already live (WeaponPanel exists)")
assert(UI.Drafts:FindFirstChild("GameplayHUDScreen_PrePolishing2") == nil, "a GameplayHUDScreen_PrePolishing2 backup exists")
local hud = live:Clone()
local screen = hud.Screen
local draft = UI.Drafts.GameplayPolishing20Screen.Screen
local W, H = 1920, 1080
local report = {}

local function px(x: number, y: number): UDim2
	return UDim2.fromScale(x / W, y / H)
end

local function design(part: GuiObject, x: number, y: number, w: number, h: number)
	part:SetAttribute("DX", x)
	part:SetAttribute("DY", y)
	part:SetAttribute("DW", w)
	part:SetAttribute("DH", h)
end

-- Absolute design rects (px) of `root`'s GuiObject descendants, `rect` = root's.
local function rectsOf(root: GuiObject, rect: { number }): { [Instance]: { number } }
	local map: { [Instance]: { number } } = { [root] = rect }
	local function walk(node: Instance, parent: { number })
		for _, child in node:GetChildren() do
			if child:IsA("GuiObject") then
				local pw, ph = parent[3] - parent[1], parent[4] - parent[2]
				local w = child.Size.X.Scale * pw + child.Size.X.Offset
				local h = child.Size.Y.Scale * ph + child.Size.Y.Offset
				local cx = parent[1] + child.Position.X.Scale * pw + child.Position.X.Offset
				local cy = parent[2] + child.Position.Y.Scale * ph + child.Position.Y.Offset
				local x0, y0 = cx - w * child.AnchorPoint.X, cy - h * child.AnchorPoint.Y
				local r = { x0, y0, x0 + w, y0 + h }
				map[child] = r
				walk(child, r)
			end
		end
	end
	walk(root, rect)
	return map
end

-- Sets `part` (centre-anchored) to `rect` inside `parent` (both absolute px).
local function place(part: GuiObject, rect: { number }, parent: { number })
	local pw, ph = parent[3] - parent[1], parent[4] - parent[2]
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Size = UDim2.fromScale((rect[3] - rect[1]) / pw, (rect[4] - rect[2]) / ph)
	part.Position = UDim2.fromScale(((rect[1] + rect[3]) / 2 - parent[1]) / pw, ((rect[2] + rect[4]) / 2 - parent[2]) / ph)
end

local function setLabel(label: Instance, text: string, align: Enum.TextXAlignment?)
	for _, child in label:GetChildren() do
		if child:IsA("TextLabel") then
			child.Text = text
			if align ~= nil then
				child.TextXAlignment = align
			end
		end
	end
end

local function textWidth(text: string, font: Font, size: number): number
	local params = Instance.new("GetTextBoundsParams")
	params.Text = text
	params.Font = font
	params.Size = size
	params.Width = 100000
	return TextService:GetTextBoundsAsync(params).X
end

local ok, err = pcall(function()
	-- 1. Kill feed: the design's pill (380 x 48 at (1508, 206)); a second row 8 px under it gives the step.
	local feed = screen.KillFeed
	for _, name in { "Kill1", "Kill2" } do
		local old = feed:FindFirstChild(name)
		if old ~= nil then
			old:Destroy()
		end
	end
	local ROW, GAP = 48, 8
	local feedH = ROW * 2 + GAP
	feed.AnchorPoint = Vector2.new(0.5, 0.5)
	feed.Position = px(1508 + 190, 206 + feedH / 2)
	feed.Size = px(380, feedH)
	local feedRatio = feed:FindFirstChildOfClass("UIAspectRatioConstraint") or Instance.new("UIAspectRatioConstraint")
	feedRatio.AspectRatio = 380 / feedH
	feedRatio.Parent = feed
	design(feed, 1508, 206, 380, feedH)
	feed:SetAttribute(
		"Note",
		"GameplayPolishing2.0 (578:413, 2026-10-08): Kill1 is the row look (Kill2 only gives the step); GameplayScreen shows copies of Kill1"
	)

	local pill = draft.KillFeed:Clone()
	pill.Name = "Kill1"
	local pillRatio = pill:FindFirstChildOfClass("UIAspectRatioConstraint")
	if pillRatio ~= nil then
		pillRatio:Destroy()
	end
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, (ROW / 2) / feedH)
	pill.Size = UDim2.fromScale(1, ROW / feedH)
	pill.ZIndex = 1
	local content = pill.Content
	local cx, cy = content.Position.X.Scale, content.Position.Y.Scale
	local cw, ch = content.Size.X.Scale, content.Size.Y.Scale
	for _, child in content:GetChildren() do
		if child:IsA("GuiObject") then
			child.Position = UDim2.fromScale(cx + (child.Position.X.Scale - 0.5) * cw, cy + (child.Position.Y.Scale - 0.5) * ch)
			child.Size = UDim2.fromScale(child.Size.X.Scale * cw, child.Size.Y.Scale * ch)
		end
		child.Parent = pill
	end
	content:Destroy()
	-- the sample row laid out as GameplayScreen centres it ("Liam [gun] GamesChief08"); the gun's slot is wider
	-- than the design's pictogram (guns are long): its X scale is the slot GameplayScreen keeps
	local WEAPON_W, SPACE = 0.17, 0.012
	local killer, weapon, victim = pill.Killer, pill.Weapon, pill.Victim
	local nameFont = (killer.Text :: TextLabel).FontFace
	local nameH = killer.Size.Y.Scale * ROW
	local kw = textWidth("Liam", nameFont, nameH) / 380 + 0.008
	local vw = textWidth("GamesChief08", nameFont, nameH) / 380 + 0.008
	local left = 0.5 - (kw + vw + WEAPON_W + 2 * SPACE) / 2
	killer.Position = UDim2.fromScale(left + kw / 2, 0.5)
	killer.Size = UDim2.fromScale(kw, killer.Size.Y.Scale)
	weapon.Position = UDim2.fromScale(left + kw + SPACE + WEAPON_W / 2, 0.5)
	weapon.Size = UDim2.fromScale(WEAPON_W, weapon.Size.Y.Scale)
	victim.Position = UDim2.fromScale(left + kw + 2 * SPACE + WEAPON_W + vw / 2, 0.5)
	victim.Size = UDim2.fromScale(vw, victim.Size.Y.Scale)
	setLabel(killer, "Liam", Enum.TextXAlignment.Right)
	setLabel(victim, "GamesChief08", Enum.TextXAlignment.Left)
	pill.Shine.ZIndex = 1
	killer.ZIndex = 2
	victim.ZIndex = 2
	weapon.ZIndex = 3
	pill.Outline.ZIndex = 4
	pill:SetAttribute("FeedStyle", "Polishing2")
	pill:SetAttribute(
		"Note",
		"GameplayPolishing2.0 feed pill: GameplayScreen centres Killer, the gun (white sketch in Weapon) and Victim as one group; Weapon's X scale = the gun slot's width"
	)
	pill.Parent = feed
	local second = pill:Clone()
	second.Name = "Kill2"
	second.Position = UDim2.fromScale(0.5, (ROW + GAP + ROW / 2) / feedH)
	second.ZIndex = 2
	second:SetAttribute("Note", nil)
	second.Parent = feed
	table.insert(report, string.format("feed: names %.3f / %.3f, sample left %.3f", kw, vw, left))

	-- 2. Weapon panel: the plate's 320 x 102 at centre (1724, 773.3) (its picture is 102 x 320 turned -90).
	local plateSource = draft.DarkPlate
	local PW, PH = 320, 102
	local pcx, pcy = plateSource.Position.X.Scale * W, plateSource.Position.Y.Scale * H
	local panel = Instance.new("Frame")
	panel.Name = "WeaponPanel"
	panel.BackgroundTransparency = 1
	panel.BorderSizePixel = 0
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = px(pcx, pcy)
	panel.Size = px(PW, PH)
	panel.ZIndex = 1
	local panelRatio = Instance.new("UIAspectRatioConstraint")
	panelRatio.AspectRatio = PW / PH
	panelRatio.Parent = panel
	design(panel, pcx - PW / 2, pcy - PH / 2, PW, PH)
	panel:SetAttribute(
		"Note",
		"GameplayPolishing2.0 (2026-10-08, user request): the gun in hand on the dark plate (Rectangle 9754). GameplayScreen draws Gun (white sketch of the active slot's weapon) and GunName (its name). PC / console; touch keeps the Loadout slot row"
	)
	local plate = plateSource:Clone()
	plate.Name = "Plate"
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.fromScale(0.5, 0.5)
	plate.Size = UDim2.fromScale(PH / PW, PW / PH)
	plate.ZIndex = 1
	plate.Parent = panel
	local gun = Instance.new("Frame")
	gun.Name = "Gun"
	gun.BackgroundTransparency = 1
	gun.BorderSizePixel = 0
	gun.AnchorPoint = Vector2.new(0.5, 0.5)
	gun.Position = UDim2.fromScale(0.6, 0.4)
	gun.Size = UDim2.fromScale(0.5, 0.62)
	gun.ZIndex = 2
	gun.Parent = panel
	local nameSource = draft.BottomBar.LeaderboardShortcut.LeaderboardKey.Label
	local gunName = nameSource:Clone()
	gunName.Name = "GunName"
	gunName.AnchorPoint = Vector2.new(0.5, 0.5)
	gunName.Position = UDim2.fromScale(0.6, 0.83)
	gunName.Size = UDim2.fromScale(0.62, 0.27)
	gunName.ZIndex = 3
	setLabel(gunName, "Ink AK", Enum.TextXAlignment.Center)
	gunName.Parent = panel
	panel.Parent = screen

	-- 3. Key bar: the draft's BottomBar; "Quick Melee F" becomes "Grenade G", its label box shrunk to the shorter
	-- word and the bar's left end pulled in by as much (padding as designed; the right end stays on the plate's).
	local bar = draft.BottomBar:Clone()
	bar.Name = "KeyBar"
	local barRect = {
		bar.Position.X.Scale * W - bar.Size.X.Scale * W / 2,
		bar.Position.Y.Scale * H - bar.Size.Y.Scale * H / 2,
		bar.Position.X.Scale * W + bar.Size.X.Scale * W / 2,
		bar.Position.Y.Scale * H + bar.Size.Y.Scale * H / 2,
	}
	local rects = rectsOf(bar, barRect)
	local grenade = bar.MeleeShortcut
	grenade.Name = "GrenadeShortcut"
	local grenadeKey = grenade.QuickMeleeKey
	grenadeKey.Name = "GrenadeKey"
	local label = grenadeKey.Label
	local labelFont = (label.Text :: TextLabel).FontFace
	local oldW = textWidth("Quick Melee", labelFont, 40)
	local newW = textWidth("Grenade", labelFont, 40)
	local labelRect = rects[label]
	local delta = (labelRect[3] - labelRect[1]) * (1 - newW / oldW)
	setLabel(label, "Grenade")
	grenadeKey.Keycap.Key.Text = "G"
	local newBar = { barRect[1] + delta, barRect[2], barRect[3], barRect[4] }
	local shortcutRect = { rects[grenade][1] + delta, rects[grenade][2], rects[grenade][3], rects[grenade][4] }
	local keyRect = { rects[grenadeKey][1] + delta, rects[grenadeKey][2], rects[grenadeKey][3], rects[grenadeKey][4] }
	local newLabel = { labelRect[1] + delta, labelRect[2], labelRect[3], labelRect[4] }
	place(bar, newBar, { 0, 0, W, H })
	bar:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio = (newBar[3] - newBar[1]) / (newBar[4] - newBar[2])
	place(grenade, shortcutRect, newBar)
	place(grenadeKey, keyRect, shortcutRect)
	place(label, newLabel, keyRect)
	place(grenadeKey.Keycap, rects[grenadeKey.Keycap], keyRect)
	place(bar.LeaderboardShortcut, rects[bar.LeaderboardShortcut], newBar)
	design(bar, newBar[1], newBar[2], newBar[3] - newBar[1], newBar[4] - newBar[2])
	bar:SetAttribute(
		"Note",
		"GameplayPolishing2.0 BottomBar (2026-10-08): Grenade (SubWeapon, G) + Leaderboard (Scoreboard, TAB); key caps from KeyHints per device. Right end on the WeaponPanel's. PC / console only"
	)
	bar.Parent = screen
	table.insert(report, string.format("bar: Grenade/Quick Melee %.3f, left end +%.1f px -> %.1f..%.1f", newW / oldW, delta, newBar[1], newBar[3]))

	-- 4. Controls (Settings K) down 144 px: clear of a full feed (5 rows reach y 478)
	local controls = screen.Controls
	controls.Position = controls.Position + UDim2.fromScale(0, 144 / H)
	controls:SetAttribute("DY", (controls:GetAttribute("DY") or 0) + 144)

	-- 5. The old bottom-right hint row
	local actions = screen.Actions
	actions.Visible = false
	actions:SetAttribute(
		"Note",
		"Hidden since 2026-10-08 (GameplayPolishing2.0): the KeyBar takes the bottom-right corner. Kept: InkWarning copies ReloadKey's key cap. MapKey removed 2026-10-06 (user request): the map card shows the map key"
	)

	hud:SetAttribute("FigmaNode", tostring(hud:GetAttribute("FigmaNode")) .. " + GameplayPolishing2.0 (578:413)")

	-- anchors
	local bad = 0
	for _, part in { feed, panel, bar } do
		for _, d in part:GetDescendants() do
			if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				bad += 1
			end
		end
	end
	table.insert(report, "anchors not 0.5: " .. bad)
end)
if not ok then
	hud:Destroy()
	error(err)
end
-- swap: the edited copy goes live, the HUD as it was to Drafts
live.Name = "GameplayHUDScreen_PrePolishing2"
live.Parent = UI.Drafts
hud.Parent = UI
table.insert(report, "swapped: " .. hud:GetFullName() .. " live, backup " .. live:GetFullName())
return table.concat(report, "\n")
