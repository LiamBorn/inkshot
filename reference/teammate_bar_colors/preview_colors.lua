-- preview_colors.lua (Studio Edit, 2026-10-11): the teammates' over-head bars next to the player's bottom-left bar, for a
-- screen capture. The real EnemyBars runs on hurt teammates standing in front of the edit camera (non-Archivable parts in
-- Workspace.TeamBarColorsPreview); each bar's "Health" frame is then copied into a 2-D preview ScreenGui under a
-- non-Archivable StarterGui folder "TeamBarColorsPreview". Row 3 is one teammate's bar copied every few frames while it
-- drains 90 % -> 20 % (the colour sweep). Run with CLEAN = true (first line) to remove both.
local CLEAN = false
for _, parent in { workspace, game.StarterGui } do
	local old = parent:FindFirstChild("TeamBarColorsPreview")
	if old then
		old:Destroy()
	end
end
if CLEAN then
	return "cleaned"
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local MHF = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local EnemyBars = F:Require(MHF.Screens.EnemyBars)
local GameplayScreen = F:Require(MHF.Screens.GameplayScreen)
local Store = F:Require(MHF.Store)
local Keys = require(game.ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes
local LIME, MAGENTA = Color3.fromHex("#a6f01a"), Color3.fromHex("#e02cd8")
local HUD = game.StarterGui.UI.GameplayHUDScreen.Screen
local camera = workspace.CurrentCamera

local FRACTIONS = { 0.9, 0.7, 0.5, 0.35, 0.15 }
local world = Instance.new("Folder")
world.Name = "TeamBarColorsPreview"
world.Archivable = false
local anchors: { [number]: Attachment } = {}
local ids = {}
for index = 1, #FRACTIONS + 1 do -- the last one is the drain strip's teammate
	local id = 1 + index * 2
	table.insert(ids, id)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = camera.CFrame * CFrame.new(-10 + index * 3, 0, -25)
	local top = Instance.new("Attachment")
	top.Parent = part
	part.Parent = world
	anchors[id] = top
end
world.Parent = workspace

local store = Store.new()
store:SetTeam(1, "Lime", LIME)
store:SetTeam(2, "Magenta", MAGENTA)
store:ApplyAttribute(1, ATTR.DisplayName, "LiamBorn")
store:ApplyAttribute(1, ATTR.TeamId, 1)
for index, id in ids do
	local fraction = FRACTIONS[index]
	store:ApplyAttribute(id, ATTR.DisplayName, if fraction then string.format("Teammate %d%%", fraction * 100) else "Draining")
	store:ApplyAttribute(id, ATTR.TeamId, 1)
	store:ApplyAttribute(id, ATTR.MaxHP, 200)
	store:ApplyAttribute(id, ATTR.HP, 200)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
local host = Instance.new("Folder")
local bars = EnemyBars.new({
	Store = store,
	Template = HUD.EnemyHealthbar,
	Parent = host,
	Attachment = function(id: number): Attachment?
		return anchors[id]
	end,
})
local clock = 1
local function run(frames: number)
	for _ = 1, frames do
		clock += 1 / 30
		bars:Step({ Now = clock, Dt = 1 / 30, Camera = camera })
	end
end
local function barOf(id: number): GuiObject?
	for _, gui in (host:FindFirstChild("EnemyHealthbars") :: Folder):GetChildren() do
		if gui:IsA("BillboardGui") and gui.Adornee == anchors[id] then
			return gui:FindFirstChild("Health") :: GuiObject
		end
	end
	return nil
end

-- the preview screen
local folder = Instance.new("Folder")
folder.Name = "TeamBarColorsPreview"
folder.Archivable = false
local screen = Instance.new("ScreenGui")
screen.Name = "Preview"
screen.IgnoreGuiInset = true
screen.DisplayOrder = 50
screen.Parent = folder
local backdrop = Instance.new("Frame")
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = Color3.fromRGB(58, 78, 112)
backdrop.BorderSizePixel = 0
backdrop.Parent = screen
local function label(text: string, x: number, y: number)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextSize = 26
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(900, 32)
	l.Parent = backdrop
end
local function place(health: GuiObject?, x: number, y: number, width: number)
	if health == nil then
		return
	end
	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.Position = UDim2.fromOffset(x, y)
	box.Size = UDim2.fromOffset(width, width * 39 / 460)
	local copy = health:Clone()
	local grow = copy:FindFirstChild("BarScale")
	if grow then
		grow:Destroy()
	end
	copy.Parent = box
	box.Parent = backdrop
end

-- rows 1-2: teammates at rest, and the player's bar at the same health
run(2)
for index, fraction in FRACTIONS do
	store:ApplyAttribute(ids[index], ATTR.HP, 200 * fraction)
end
run(60)
label("Teammates' bars over their heads (new)", 60, 40)
label("Your bar, bottom left (same colours)", 60, 300)
for index, fraction in FRACTIONS do
	local x = 60 + (index - 1) * 360
	place(barOf(ids[index]), x, 90, 330)
	-- the player's bar as GameplayScreen colours it (fill = healthColor; the HP number left out)
	local mine = HUD.HealthBar:Clone()
	for _, extra in mine:GetChildren() do
		if extra:IsA("UIAspectRatioConstraint") or extra.Name == "Flash" then
			extra:Destroy()
		end
	end
	mine.AnchorPoint = Vector2.zero
	mine.Position = UDim2.fromOffset(x + 4, 350)
	mine.Size = UDim2.fromOffset(322, 21)
	local fill = mine:FindFirstChild("Fill") :: Frame
	fill.Size = UDim2.new(fraction, 0, 1, 0)
	fill.Position = UDim2.new(fraction * fill.AnchorPoint.X, 0, 0.5, 0)
	fill.BackgroundColor3 = GameplayScreen.healthColor(fraction)
	mine.Parent = backdrop
	label(string.format("%d%%", fraction * 100), x + 140, 385)
end

-- row 3: one teammate drained 90 % -> 20 % in one hit, copied every 2 frames (1/15 s)
local drain = ids[#ids]
store:ApplyAttribute(drain, ATTR.HP, 180)
run(60)
store:ApplyAttribute(drain, ATTR.HP, 40)
label("One hit, 90% -> 20%: the colour sweeps while the bar drains (one copy every 1/15 s)", 60, 480)
local samples = {}
for step = 0, 9 do
	if step > 0 then
		run(2)
	end
	local view
	for _, entry in bars:Inspect().Team do
		if entry.Id == drain then
			view = entry
		end
	end
	place(barOf(drain), 60 + (step % 5) * 360, 540 + math.floor(step / 5) * 140, 330)
	table.insert(samples, string.format("%.2f #%s", view.Fill, view.Tint:ToHex()))
end
folder.Parent = game.StarterGui
return table.concat(samples, "  ")
