-- Edit-mode preview: the real HUD (all widgets) in a non-Archivable StarterGui folder, fed through
-- HudBindings like Tests/UI/HudSmoke, then hits fired and the clock frozen at `T` for a screenshot.
local T = ... or 0.42
local old = game.StarterGui:FindFirstChild("HitPopsPreview")
if old then old:Destroy() end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local RS = game:GetService("ReplicatedStorage")
local UIC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local Hud = loader:Require(UIC.Hud)
local HudBindings = loader:Require(UIC.HudBindings)
local Sources = loader:Require(UIC.Sources)
local Keys = loader:Require(RS.Shared.Types.Keys)
local ATTR, MATCH = Keys.CombatantAttributes, Keys.MatchAttributes

local root = Instance.new("Folder")
root.Name = "HitPopsPreview"
root.Archivable = false
root.Parent = game.StarterGui
local hud = Hud.new({ Parent = root, AutoStep = false, WorldEffects = false })
local folder = Sources.ensurePreviewFolder(root)
local teams = folder:FindFirstChild(Keys.Instances.TeamsFolder)
for teamId, name in { "Lime", "Magenta" } do
	local team = Instance.new("Folder")
	team.Name = tostring(teamId)
	team:SetAttribute(Keys.TeamAttributes.DisplayName, name)
	team:SetAttribute(Keys.TeamAttributes.Color, if teamId == 1 then Color3.fromRGB(178, 240, 44) else Color3.fromRGB(214, 38, 206))
	team.Parent = teams
end
local combatants = folder:FindFirstChild(Keys.Instances.CombatantsFolder)
for _, member in { { 1, "Kelp", 1 }, { 3, "Liam", 1 }, { 7, "Juno", 2 }, { 8, "Suki", 2 } } do
	local record = Instance.new("Folder")
	record.Name = tostring(member[1])
	record:SetAttribute(ATTR.DisplayName, member[2])
	record:SetAttribute(ATTR.TeamId, member[3])
	record:SetAttribute(ATTR.PaintOwnerId, member[3])
	record:SetAttribute(ATTR.WeaponId, "Spritzer")
	record:SetAttribute(ATTR.Alive, true)
	record:SetAttribute(ATTR.HP, 100)
	record:SetAttribute(ATTR.MaxHP, 100)
	record:SetAttribute(ATTR.Ink, 80)
	record:SetAttribute(ATTR.MaxInk, 100)
	record:SetAttribute(ATTR.State, 1)
	record:SetAttribute(ATTR.TurfPoints, 382)
	record.Parent = combatants
end
folder:SetAttribute(Sources.PREVIEW_LOCAL_ID, 3)
local match = folder:FindFirstChild("Match")
match:SetAttribute(MATCH.MatchId, "preview")
match:SetAttribute(MATCH.MatchEndsAt, workspace:GetServerTimeNow() + 28.5)
match:SetAttribute(MATCH.MatchPhase, "Playing")
local binding = HudBindings.bind(hud, Sources.preview(folder))
local events = folder:FindFirstChild("Events")
task.wait()
hud:Step(1 / 60)

local cf = workspace.CurrentCamera.CFrame
local target = cf.Position + cf.LookVector * 34 + cf.RightVector * 4 - Vector3.new(0, 5, 0)
local schedule = {
	{ 0.00, { VictimId = 7, Amount = 36, Killed = false, Blocked = false, Position = target } },
	{ 0.10, { VictimId = 7, Amount = 36, Killed = false, Blocked = false, Position = target } },
	{ 0.22, { VictimId = 7, Amount = 125, Killed = true, Blocked = false, Position = target } },
}
local t, nextEvent = 0, 1
while t <= T + 1e-9 do
	while schedule[nextEvent] and schedule[nextEvent][1] <= t + 1e-9 do
		events:Fire("CombatFeedback", schedule[nextEvent][2])
		task.wait()
		nextEvent += 1
	end
	hud:Step(1 / 60)
	t += 1 / 60
end
local view = hud:Inspect().HitPops
binding:Destroy() -- keep the HUD as it is for the screenshot (no more updates)
return game:GetService("HttpService"):JSONEncode(view)
