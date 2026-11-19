-- Edit-mode preview of the strip feed at 2x (design px -> 2 screen px): a non-Archivable ScreenGui in StarterGui with a
-- copy of the live HUD template (FeedStyle = "Strip" set on the copy), bound by the SANDBOX (or LIVE) GameplayScreen,
-- stepped to `AT` seconds after the last row; everything but KillFeed hidden; a sky-blue backdrop. preview_close.lua removes it.
local LIVE = false
local AT = tonumber("{{AT}}") or 2
local INSET = tonumber("{{INSET}}") or 0
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local client = if LIVE then game.StarterPlayer.StarterPlayerScripts.Client else game.ServerStorage.FeedSandbox_tmp.Client
local mh = client.Controllers.UIController.MatchHud
local GameplayScreen = F:Require(mh.Screens.GameplayScreen)
local Store = F:Require(mh.Store)
local ScreenCloner = F:Require(client.Controllers.UiScreens.ScreenCloner)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes
local old = StarterGui:FindFirstChild("FeedPreview_tmp")
if old then old:Destroy() end
local holder = Instance.new("Folder")
local gui = ScreenCloner.CloneScreen(game.StarterGui.UI.GameplayHUDScreen, holder)
gui.Name = "FeedPreview_tmp"
gui.Archivable = false
gui.DisplayOrder = 200
gui.Enabled = true
local screen = gui:FindFirstChild("Screen") :: Frame
screen.AnchorPoint = Vector2.new(0, 0)
screen.Size = UDim2.fromOffset(3840, 2160)
local viewport = if Workspace.CurrentCamera then Workspace.CurrentCamera.ViewportSize else Vector2.new(1920, 1080)
local offX = math.floor(viewport.X - 24 - 2 * 1890)
screen.Position = UDim2.fromOffset(offX, 40 - 2 * 200)
local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.BackgroundColor3 = Color3.fromRGB(90, 160, 220)
backdrop.BorderSizePixel = 0
backdrop.Position = UDim2.fromOffset(offX + 2 * 1500, 0)
backdrop.Size = UDim2.new(1, -(offX + 2 * 1500), 1, 0)
backdrop.ZIndex = 0
backdrop.Parent = gui
local feedFrame = screen:FindFirstChild("KillFeed") :: Frame
feedFrame:SetAttribute("FeedStyle", "Strip")
feedFrame:SetAttribute("LeadInset", INSET)
local store = Store.new()
store:SetTeam(1, "Pink", Color3.fromHex("#fd3ae4"))
store:SetTeam(2, "Lime", Color3.fromHex("#a2f00c"))
local names = { "Liam", "VEXA", "MARLO", "SABLE", "OKKO", "FROND", "TIDE-9", "RIPTIDE" }
for id = 1, 8 do
	store:ApplyAttribute(id, ATTR.DisplayName, names[id])
	store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
gui.Parent = StarterGui
local hud = GameplayScreen.new({ Gui = gui, Store = store })
local function frame(now)
	return { Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
end
local function kill(k, v, weapon, at, kind)
	hud:OnElimination({ VictimId = v, KillerId = k, AssistIds = {}, SourceKind = kind or "Weapon", WeaponId = weapon, SpecialId = if kind == "Special" then weapon else nil, Position = Vector3.zero, ServerTime = at }, at)
end
local ORDER = "{{ORDER}}"
local t = 1
local pushes = {}
if ORDER == "killlast" then
	pushes = {
		function(at) hud:OnFeedEvent({ Kind = "Special", CombatantId = 5, SpecialId = "TidalSlam" }, at) end,
		function(at) hud:OnFeedEvent({ Kind = "Flag", Id = "FlagTaken", CombatantId = 6, TeamId = 2, FlagTeamId = 1 }, at) end,
		function(at) kill(3, 4, "InkAK", at) end,
		function(at) kill(6, 1, "InkSniper", at) end,
		function(at) kill(1, 8, "InkShotgun", at) end,
	}
else
	pushes = {
		function(at) kill(3, 4, "InkAK", at) end,
		function(at) kill(1, 8, "InkShotgun", at) end,
		function(at) kill(6, 1, "InkSniper", at) end,
		function(at) hud:OnFeedEvent({ Kind = "Special", CombatantId = 5, SpecialId = "TidalSlam" }, at) end,
		function(at) hud:OnFeedEvent({ Kind = "Flag", Id = "FlagTaken", CombatantId = 6, TeamId = 2, FlagTeamId = 1 }, at) end,
	}
end
local now = 1
local nextPush = 1
local last = 1 + 0.3 * (#pushes - 1)
while now < last + AT - 1e-9 do
	while nextPush <= #pushes and now >= 1 + 0.3 * (nextPush - 1) - 1e-9 do
		pushes[nextPush](now)
		nextPush += 1
	end
	now += 1 / 60
	hud:Step(frame(now))
end
for _, child in screen:GetChildren() do
	if child:IsA("GuiObject") and child ~= feedFrame then
		child.Visible = false
	end
end
local view = hud:Inspect()
local out = { "viewport " .. tostring(viewport) .. " gui " .. tostring(gui.AbsoluteSize) .. " rows " .. #view.StripFeed.Rows .. " font " .. view.StripFeed.Font }
for _, r in view.StripFeed.Rows do
	table.insert(out, string.format("%s %s top %.1f right %.1f w %.1f | %s", r.Name, r.Look, r.Top, r.Right, r.Width, r.Drawn))
end
return table.concat(out, "\n")
