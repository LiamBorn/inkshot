-- MissionsInk Edit-mode visual check (ms-ink, 2026-11-04). Paste inline into execute_luau (Edit): a GetAsync +
-- loadstring driver was refused before, and HTTP to this Mac is blocked anyway. It builds a temporary non-Archivable
-- StarterGui._MissionsInkPreview (DisplayOrder 10000) from plain frames in the Missions colours (CONTRACT §2 names),
-- binds a real MissionsInk (through FreshRequire) on its own clock and leaves
--   _G.MsInkPreview.run(name, t)   name: "landed" (every moment at once, stepped to t s) ; returns Inspect()
--   _G.MsInkPreview.cleanup()      destroys the gui (do it right after the captures)
-- Rows (design px on a 1920 x 1080 board): the bar buttons clicked (DAILY green, RESET dark, SURE? red, BACK red, the
-- "+" squares gold / blue, centred), the sub tabs (the tab splat jumped to REWARDS and landed), and four CLAIM cards
-- like page/stills/claim_selected.jpg: at rest, selected by the mouse, selected by the pad (focus ring), clicked.

local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")

local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local Missions = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions
local MissionsInk = loader:Require(Missions.MissionsInk)
local MissionsMotion = loader:Require(Missions.MissionsMotion)
local C = MissionsMotion.Colors
local SPLAT = MissionsInk.SplatImage

local old = StarterGui:FindFirstChild("_MissionsInkPreview")
if old then
	old:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "_MissionsInkPreview"
gui.Archivable = false
gui.DisplayOrder = 10000
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function box(class, name, parent, cx, cy, w, h, z, color)
	local made = Instance.new(class)
	made.Name = name
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromOffset(cx, cy)
	made.Size = UDim2.fromOffset(w, h)
	made.ZIndex = z or 1
	made.BorderSizePixel = 0
	if color then
		made.BackgroundColor3 = color
		made.BackgroundTransparency = 0
	else
		made.BackgroundTransparency = 1
	end
	if made:IsA("ImageButton") or made:IsA("ImageLabel") then
		made.Image = ""
	end
	made.Parent = parent
	return made
end

local function label(parent, text, size, color, z)
	local t = Instance.new("TextLabel")
	t.Name = "Label"
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.Text = text
	t.TextSize = size
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.ZIndex = z or 3
	t.Parent = parent
	return t
end

-- a bar button like the template's: ImageButton > Art (its colour), Label
local function bar(name, parent, cx, cy, w, h, color, text, textColor, z)
	local b = box("ImageButton", name, parent, cx, cy, w, h, z or 4)
	box("Frame", "Art", b, w / 2, h / 2, w, h, 2, color)
	label(b, text, math.floor(h * 0.48), textColor, 3)
	return b
end

local cam = workspace.CurrentCamera
local view = cam and cam.ViewportSize or Vector2.new(1920, 1080)
local bg = box("Frame", "Background", gui, view.X / 2, view.Y / 2, view.X, view.Y, 1, Color3.fromHex("FFC85C"))
local board = box("Frame", "Board", gui, view.X / 2, view.Y / 2, 1920, 1080, 2)
local fit = Instance.new("UIScale")
fit.Name = "Fit"
fit.Scale = math.min(view.X / 1920, view.Y / 1080)
fit.Parent = board

-- the left column on its dark panel (as on the board)
local left = box("Frame", "Left", board, 960, 540, 1920, 1080, 3)
box("Frame", "RewardPanel", left, 300, 540, 600, 1080, 1, C.Track or Color3.fromHex("151515"))
local P = {}
P.DailyBtn = bar("DailyBtn", left, 26 + 200, 160, 400, 103, C.Green, "DAILY", Color3.new(1, 1, 1), 4)
P.ResetBtn = bar("ResetBtn", left, 27 + 175, 300, 350, 78, C.Dark, "RESET", C.TabGrey, 5)
P.SureBtn = bar("SureBtn", left, 27 + 175, 420, 350, 78, C.Red, "SURE?", Color3.new(1, 1, 1), 6)
P.BackBtn = bar("BackBtn", left, 17 + 133, 560, 265, 84, C.Red, "BACK", Color3.new(1, 1, 1), 7)
-- the "+" squares (their own picture is their art: no children)
local coins = box("Frame", "Coins", board, 960, 540, 1920, 1080, 6)
P.PlusCoin = box("ImageButton", "PlusBtn", coins, 220, 720, 70, 70, 3, C.Coin)
P.PlusGem = box("ImageButton", "PlusBtn", coins, 380, 720, 70, 70, 4, C.Gem)
-- the sub tabs, the selected-tab splat at CHALLENGES' left end (+8, +34), Figma 1252, 129
local sub = box("Frame", "SubTabs", board, 1250, 140, 660, 90, 4) -- top-left (920, 95)
P.RewardsBtn = bar("RewardsBtn", sub, 153, 45, 306, 75, C.Dark, "REWARDS", C.TabGrey, 2)
P.ChallengesBtn = bar("ChallengesBtn", sub, 153 + 328, 45, 306, 75, C.Green, "CHALLENGES", Color3.new(1, 1, 1), 3)
P.TabSplat = box("ImageLabel", "TabSplat", sub, 328 + 8, 45 - 37.5 + 34, 120, 120, 1)
P.TabSplat.Image = SPLAT
P.TabSplat.ImageColor3 = C.Green
P.TabSplat.Rotation = -9
-- four CLAIM cards (Card #282828 > ClaimBtn 128 x 46 > Glow, Art, Label, Splat = the drawn splat, hidden at rest)
P.Claims = {}
local captions = { "at rest", "selected: mouse", "selected: pad", "clicked" }
for i = 1, 4 do
	local y = 330 + (i - 1) * 150
	local card = box("Frame", "Card" .. i, board, 1340, y, 900, 77, 5, C.Card)
	local cap = label(card, captions[i], 24, Color3.new(1, 1, 1), 3)
	cap.TextXAlignment = Enum.TextXAlignment.Left
	cap.Position = UDim2.new(0.5, 30, 0.5, 0)
	local claim = box("ImageButton", "ClaimBtn", card, 900 - 30 - 64, 38.5, 128, 46, 6)
	box("Frame", "Glow", claim, 64, 23, 140, 58, 1).BackgroundTransparency = 1
	box("Frame", "Art", claim, 64, 23, 128, 46, 2, C.Green)
	label(claim, "CLAIM", 23, Color3.new(1, 1, 1), 3)
	local drawn = box("ImageLabel", "Splat", claim, 2.8, 28.1, 59.9, 57.1, 5)
	drawn.Image = SPLAT
	drawn.ImageColor3 = C.Green
	drawn.ImageTransparency = 1
	drawn.Rotation = -29.2
	P.Claims[i] = claim
end
-- the pad's focus ring on the third CLAIM (E9: white 4 px + green glow)
local ring = box("Frame", "FocusRing", P.Claims[3], 64, 23, 128 + 16, 46 + 16, 9)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.new(1, 1, 1)
stroke.Thickness = 4
stroke.Parent = ring
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = ring

local templates = box("Frame", "Templates", board, 960, 540, 10, 10, 1)
templates.Visible = false
local splatTemplate = box("ImageLabel", "Splat", templates, 5, 5, 10, 10, 1)
splatTemplate.Image = SPLAT
local fly = box("Frame", "FlyLayer", board, 960, 540, 1920, 1080, 50)

gui.Parent = StarterGui
pcall(function()
	ContentProvider:PreloadAsync({ splatTemplate, P.TabSplat })
end)

local ink = MissionsInk.new(fly, {
	Splat = splatTemplate,
	Motion = MissionsMotion,
	Tier = function()
		return "High"
	end,
	Seed = 5,
})

local function stepTo(t)
	local now = ink:Inspect().Clock
	while now < t - 1e-9 do
		local dt = math.min(1 / 60, t - now)
		ink:Step(dt)
		now += dt
	end
end

_G.MsInkPreview = {
	gui = gui,
	ink = ink,
	run = function(name, t)
		if name == "landed" then
			ink:Clear()
			local hold = { Hold = 99 }
			ink:ClickSplat(P.DailyBtn, C.Green, hold)
			ink:ClickSplat(P.ResetBtn, C.Dark, hold)
			ink:ClickSplat(P.SureBtn, C.Red, { Hold = 99, Drops = 5 })
			ink:ClickSplat(P.BackBtn, C.Red, { Hold = 99, Drops = 7 })
			ink:ClickSplat(P.PlusCoin, C.Coin, { Hold = 99, Centre = true })
			ink:ClickSplat(P.PlusGem, C.Gem, { Hold = 99, Centre = true })
			ink:TabSplat(P.TabSplat, P.RewardsBtn)
			ink:SelectSplat(P.Claims[2], true, C.Green)
			ink:SelectSplat(P.Claims[3], true, C.Green)
			ink:ClaimLand(P.Claims[4])
			stepTo(ink:Inspect().Clock + (t or 0.75))
		end
		return ink:Inspect()
	end,
	cleanup = function()
		ink:Destroy()
		gui:Destroy()
		_G.MsInkPreview = nil
	end,
}
return { built = true, fit = fit.Scale, view = view, inspect = ink:Inspect() }
