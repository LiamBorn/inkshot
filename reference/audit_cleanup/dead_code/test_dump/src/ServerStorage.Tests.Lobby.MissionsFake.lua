--!strict
-- Lobby/MissionsFake (2026-11-04, Missions build; reference/missions/build/ms-screen/CHANGES.md): not a spec. The shared
-- pieces of the Missions specs: template() = StarterGui.UI.Drafts.PassScreen_Missions (or the live PassScreen once it is
-- the Missions design) cloned, else fakeGui(), a code-built CONTRACT §2 tree in Scale units (the import's way: AnchorPoint
-- 0.5, boxes from the board px of FinalChallanges); sampleView(now, patch?) = MS.DATA (missions.js) as ProfileView.Missions
-- (CONTRACT §3). The fake can carry the live coming-soon frame (opts.LiveMinimal) for the Topic routing specs.

local StarterGui = game:GetService("StarterGui")

local Fake = {}

------------------------------------------------------------------------------------------------ the tree
-- a part placed in board px, converted to Scale of its parent's board box (AnchorPoint 0.5, as the import makes them)
local boxes: { [Instance]: { number } } = {}

local function mk(class: string, name: string, parent: Instance, x: number, y: number, w: number, h: number): GuiObject
	local made = Instance.new(class) :: GuiObject
	made.Name = name
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.BackgroundTransparency = 1
	local pb = boxes[parent] or { 0, 0, 1920, 1080 }
	made.Position = UDim2.fromScale((x + w / 2 - pb[1]) / pb[3], (y + h / 2 - pb[2]) / pb[4])
	made.Size = UDim2.fromScale(w / pb[3], h / pb[4])
	boxes[made] = { x, y, w, h }
	if made:IsA("ImageLabel") or made:IsA("ImageButton") then
		(made :: any).Image = "rbxassetid://104354803303416"
	end
	if made:IsA("TextLabel") then
		local label = made :: any
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.new(1, 1, 1)
	end
	made.Parent = parent
	return made
end

local function full(class: string, name: string, parent: Instance): GuiObject
	local pb = boxes[parent] or { 0, 0, 1920, 1080 }
	return mk(class, name, parent, pb[1], pb[2], pb[3], pb[4])
end

local function button(name: string, parent: Instance, x: number, y: number, w: number, h: number, text: string?): GuiObject
	local b = mk("ImageButton", name, parent, x, y, w, h)
	mk("ImageLabel", "Art", b, x, y, w, h)
	if text ~= nil then
		local label = mk("TextLabel", "Label", b, x, y, w, h);
		(label :: TextLabel).Text = text
	end
	return b
end

function Fake.fakeGui(opts: { LiveMinimal: boolean? }?): ScreenGui
	table.clear(boxes)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PassScreen"
	gui:SetAttribute("Version", "Missions")
	gui:SetAttribute("Topic", "Pass")
	gui.Enabled = false
	local liveMinimal = nil
	if opts ~= nil and opts.LiveMinimal then
		local ui = StarterGui:FindFirstChild("UI")
		local live = if ui ~= nil then ui:FindFirstChild("PassScreen") else nil
		liveMinimal = if live ~= nil then live:FindFirstChild("Minimal") else nil
	end
	local minimal = if liveMinimal ~= nil then liveMinimal:Clone() else Instance.new("Frame")
	minimal.Name = "Minimal"
	minimal.Parent = gui
	local root = mk("Frame", "Missions", gui, 0, 0, 1920, 1080)
	local bg = full("Frame", "Background", root)
	bg.BackgroundColor3 = Color3.fromHex("FFC85C")
	bg.BackgroundTransparency = 0
	full("ImageLabel", "Pattern", bg)
	local board = full("Frame", "Board", root)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 16 / 9
	aspect.Parent = board
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = board
	local behind = full("Frame", "SplatsBehind", board)
	mk("ImageLabel", "SplatTL", behind, 674.7 - 95, 252.7 - 95, 190, 190)
	mk("ImageLabel", "SplatTR", behind, 1650 - 65, 246 - 65, 130, 130)
	mk("ImageLabel", "SplatBR", behind, 1806.5 - 79.5, 981 - 75, 159, 150)
	local left = full("Frame", "Left", board)
	mk("ImageLabel", "RewardPanel", left, -2, -5, 566, 1106)
	mk("ImageLabel", "SplatBL", left, 675.5 - 60, 983.5 - 60, 120, 120)
	local rail = mk("Frame", "Rail", left, 0, 0, 440, 1080)
	rail.ClipsDescendants = true
	mk("ImageLabel", "DailySplat", rail, 34 - 73.5, 781 - 73.5, 147, 147)
	mk("TextLabel", "NextLabel", left, 93, 125, 156, 21)
	mk("TextLabel", "NextName", left, 0, 150, 342, 41)
	local ring = mk("Frame", "Ring", left, 31, 211, 280, 280)
	mk("ImageLabel", "Glow", ring, 31, 211, 280, 280)
	mk("ImageLabel", "Track", ring, 31, 211, 280, 280)
	for _, key in { "ArcLeft", "ArcRight" } do
		local arc = mk("Frame", key, ring, if key == "ArcLeft" then 31 else 171, 211, 140, 280)
		arc.ClipsDescendants = true
		local half = mk("ImageLabel", "Half", arc, 31, 211, 280, 280)
		Instance.new("UIGradient").Parent = half
	end
	mk("ImageLabel", "Portrait", ring, 71, 251, 200, 200)
	local pill = mk("ImageLabel", "CountPill", left, 96, 503, 150, 46)
	mk("TextLabel", "Label", pill, 96, 503, 150, 46)
	local tag = mk("Frame", "ClaimableTag", left, 35, 564, 272, 46)
	mk("ImageLabel", "Art", tag, 35, 564, 272, 46)
	mk("TextLabel", "Label", tag, 35, 564, 272, 46)
	local daily = button("DailyBtn", left, 26.3, 730, 400, 103, nil)
	mk("ImageLabel", "Texture", daily, 26.3 + 400 - 143, 730, 143, 144)
	mk("TextLabel", "Label", daily, 37, 753, 156, 57.3)
	local dp = mk("ImageLabel", "TimerPill", daily, 226, 760, 153.6, 43.2)
	mk("ImageLabel", "Clock", dp, 242, 772, 20, 20)
	mk("TextLabel", "Time", dp, 272, 769.3, 73, 25)
	local reset = button("ResetBtn", left, 27, 849, 350, 78, nil)
	mk("TextLabel", "Label", reset, 27, 866, 155.4, 43.4)
	local sure = mk("Frame", "Sure", reset, 27, 849, 350, 78)
	sure.Visible = false
	mk("ImageLabel", "Art", sure, 27, 849, 350, 78)
	mk("TextLabel", "Label", sure, 27, 866, 155.4, 43.4)
	local rp = mk("ImageLabel", "TimerPill", reset, 212, 866, 153.6, 43.2)
	mk("ImageLabel", "Clock", rp, 228, 878, 20, 20)
	mk("TextLabel", "Time", rp, 258, 875.3, 73, 25)
	local back = button("BackBtn", left, 17, 970, 265.3, 83.5, "BACK")
	local backGlow = mk("ImageLabel", "Glow", back, 17, 970, 265.3, 83.5);
	(backGlow :: ImageLabel).ImageTransparency = 0.61
	local centre = full("Frame", "Centre", board)
	local subs = full("Frame", "SubTabs", centre)
	for i, name in { "RewardsBtn", "ChallengesBtn" } do
		local x = if i == 1 then 916 else 1244
		local b = mk("ImageButton", name, subs, x, 95, 306, 75)
		mk("ImageLabel", "ArtOn", b, x, 95, 306, 75)
		mk("ImageLabel", "ArtOff", b, x, 100, 306, 70)
		mk("ImageLabel", "Texture", b, x + 306 - 143, 95, 143, 144)
		mk("TextLabel", "Label", b, x, 95, 306, 75)
	end
	mk("ImageLabel", "TabSplat", subs, 1252 - 60, 129 - 60, 120, 120)
	local list = mk("Frame", "List", centre, 646, 190, 1205, 890)
	list.ClipsDescendants = true
	for _, key in { "Challenges", "Rewards" } do
		local s = mk("ScrollingFrame", key, list, 646, 190, 1205, 890)
		boxes[s] = { 646, 190, 1205, 890 }
	end
	local right = full("Frame", "Right", board)
	local coins = mk("Frame", "Coins", right, 1371, 25, 218, 50)
	mk("ImageLabel", "Icon", coins, 1371, 25, 50, 50)
	mk("ImageLabel", "Holder", coins, 1397, 28, 192, 43)
	mk("TextLabel", "Amount", coins, 1420, 28, 122, 43)
	mk("ImageButton", "PlusBtn", coins, 1550, 32, 35, 35)
	local gems = mk("Frame", "Gems", right, 1597, 18, 224, 61)
	mk("ImageLabel", "Icon", gems, 1597, 18, 61, 61)
	mk("ImageLabel", "Holder", gems, 1628, 27, 193, 43)
	mk("TextLabel", "Amount", gems, 1662, 30, 101, 36)
	mk("ImageButton", "PlusBtn", gems, 1780, 31, 35, 35)
	full("Frame", "FlyLayer", board)
	local ringFrame = full("Frame", "FocusRing", board)
	ringFrame.Visible = false
	local templates = full("Frame", "Templates", board)
	templates.Visible = false
	for _, key in { "SectionTag", "SectionTagSpecial" } do
		local st = mk("Frame", key, templates, 671, 199, 289, 40)
		mk("ImageLabel", "Art", st, 671, 199, 289, 40)
		mk("TextLabel", "Label", st, 671, 199, 289, 40)
	end
	local card = mk("Frame", "Card", templates, 676, 503, 1145, 77)
	mk("Frame", "Shadow", card, 678, 507, 1145, 77)
	local face = mk("Frame", "Face", card, 676, 503, 1145, 77)
	face.BackgroundColor3 = Color3.fromHex("282828")
	face.BackgroundTransparency = 0
	local stripe = mk("Frame", "Stripe", card, 676, 503, 7, 77)
	stripe.BackgroundColor3 = Color3.fromHex("49F365")
	stripe.BackgroundTransparency = 0
	local title = mk("TextLabel", "Title", card, 704, 519, 500, 21.4);
	(title :: TextLabel).TextXAlignment = Enum.TextXAlignment.Left
	local bar = mk("Frame", "Bar", card, 705, 552, 575, 10)
	bar.BackgroundTransparency = 0
	local fill = mk("Frame", "Fill", bar, 705, 552, 575, 10)
	fill.BackgroundTransparency = 0
	mk("TextLabel", "Count", card, 1292, 547, 120, 18)
	local chips = mk("Frame", "Chips", card, 1479, 527, 300, 30)
	local gem = mk("Frame", "Gem", chips, 1479, 527, 54, 26)
	mk("ImageLabel", "Icon", gem, 1479, 527, 23, 23)
	mk("TextLabel", "Amount", gem, 1503.2, 529.6, 30, 24)
	local coin = mk("Frame", "Coin", chips, 1550, 529.4, 68, 24)
	mk("ImageLabel", "Icon", coin, 1550, 529.4, 23, 23)
	mk("TextLabel", "Amount", coin, 1577.3, 529.6, 40, 24)
	local claim = mk("ImageButton", "ClaimBtn", card, 1663, 518, 128, 46)
	mk("ImageLabel", "Art", claim, 1663, 518, 128, 46)
	local glow = mk("ImageLabel", "Glow", claim, 1663, 518, 128, 46);
	(glow :: ImageLabel).ImageTransparency = 0.61
	local claimLabel = mk("TextLabel", "Label", claim, 1663, 518, 128, 46);
	(claimLabel :: TextLabel).Text = "CLAIM"
	local claimed = mk("Frame", "Claimed", claim, 1663, 518, 128, 46)
	claimed.Visible = false
	mk("ImageLabel", "Art", claimed, 1663, 518, 128, 46)
	mk("TextLabel", "Label", claimed, 1663, 518, 128, 46)
	local splat = mk("ImageLabel", "Splat", claim, 1663 + 2.8 - 30, 518 + 28.1 - 28.5, 59.9, 57.1);
	(splat :: ImageLabel).ImageTransparency = 1
	mk("ImageLabel", "Splat", templates, 0, 0, 120, 120)
	mk("Frame", "Drop", templates, 0, 0, 10, 10)
	mk("ImageLabel", "FlyCoin", templates, 0, 0, 30, 30)
	mk("ImageLabel", "FlyGem", templates, 0, 0, 30, 30)
	return gui
end

function Fake.template(): (ScreenGui, string)
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("PassScreen_Missions") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft:Clone(), "draft"
	end
	local live = if ui ~= nil then ui:FindFirstChild("PassScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "Missions" then
		return live:Clone(), "live"
	end
	return Fake.fakeGui(), "fake"
end

------------------------------------------------------------------------------------------------ data (MS.DATA, CONTRACT §3)
local TRACK_KINDS = {
	{ "Coins", 100 }, { "Gems", 5 }, { "Coins", 150 }, { "Item", 1, "QuestReroll" }, { "Coins", 200 }, { "Gems", 10 },
	{ "Coins", 250 }, { "Item", 1, "CoinBoost2x" }, { "Coins", 300 }, { "Gems", 10 }, { "Coins", 400 }, { "Title", 1, "Splatter" },
	{ "Coins", 300 }, { "Item", 1, "CoinBoost2x" }, { "Gems", 15 }, { "Title", 1, "InkMaster" }, { "Coins", 500 }, { "Gems", 25 },
	{ "Crate", 1, "KoiCrate" }, -- MissionsController's track has its own "Crate" kind (ms-systems)
}

function Fake.sampleView(now: number, patch: ((any) -> ())?): any
	local function daily(slot: number, id: string, title: string, progress: number, target: number): any
		return { Slot = slot, Id = id, Title = title, Progress = progress, Target = target, Coins = 250, Gems = 10, Done = progress >= target, Claimed = false }
	end
	local rows = {}
	for i, k in TRACK_KINDS do
		table.insert(rows, { Tier = i, Title = "TIER " .. i, Kind = k[1], Amount = k[2], ItemId = k[3], Reached = i <= 18, Claimed = i <= 16 })
	end
	local view = {
		Day = 20396,
		ResetsAt = now + 69240,
		ResetUsed = false,
		Daily = {
			daily(1, "SplatEnemies", "SPLAT 15 ENEMIES", 15, 15),
			daily(2, "InkTurf", "INK 1,000P OF TURF", 135, 1000),
			daily(3, "HeadHits", "GET 5 HEAD-HIT SPLATS", 4, 5),
			daily(4, "Damage", "DEAL 2,500 DAMAGE", 63, 2500),
			daily(5, "RoundCoins", "EARN 500 COINS FROM ROUNDS", 120, 500),
			daily(6, "JumpPads", "BOUNCE OFF A JUMP PAD 10 TIMES", 4, 10),
		},
		Special = {
			{ Slot = 1, Id = "Daily3", Title = "COMPLETE 3 DAILY CHALLENGES", Progress = 0, Target = 3, Coins = 500, Gems = 0, Done = false, Claimed = false },
			{ Slot = 2, Id = "Weekly3", Title = "COMPLETE ALL 3 WEEKLY QUESTS", Progress = 1, Target = 3, Coins = 1000, Gems = 25, Done = false, Claimed = false },
		},
		Track = {
			Season = 1, Tier = 18, Tiers = 19, Xp = 140, TierXp = 200, Claimable = 2,
			Next = { Tier = 19, Title = "KOI CRATE", Kind = "Crate", ItemId = "KoiCrate", Amount = 1 },
			Rows = rows,
		},
	}
	if patch ~= nil then
		patch(view)
	end
	return view
end

return Fake
