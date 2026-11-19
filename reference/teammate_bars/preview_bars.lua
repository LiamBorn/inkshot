-- preview_bars.lua (Studio Edit, 2026-10-10): two hurt teammates (lime team) and one hurt enemy (magenta) standing in
-- front of the edit camera, with EnemyBars driven to rest, for a screen capture. Everything is non-Archivable under
-- Workspace.TeamBarsPreview; run with CLEAN = true (first line) to remove it.
local CLEAN = false
local old = workspace:FindFirstChild("TeamBarsPreview")
if old then
	old:Destroy()
end
if CLEAN then
	return "cleaned"
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local MHF = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local EnemyBars = F:Require(MHF.Screens.EnemyBars)
local Store = F:Require(MHF.Store)
local Keys = require(game.ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes
local LIME, MAGENTA = Color3.fromHex("#a6f01a"), Color3.fromHex("#e02cd8")
local camera = workspace.CurrentCamera
local root = Instance.new("Folder")
root.Name = "TeamBarsPreview"
root.Archivable = false
local look = camera.CFrame
local flat = CFrame.lookAt(look.Position, look.Position + Vector3.new(look.LookVector.X, 0, look.LookVector.Z))
local people = {
	{ Id = 3, Name = "NightKiller", Team = 1, Hp = 70, X = -7, Z = -24 },
	{ Id = 5, Name = "racerRacer599", Team = 1, Hp = 150, X = 1, Z = -30 },
	{ Id = 2, Name = "Bot Mako", Team = 2, Hp = 110, X = 9, Z = -26 },
	{ Id = 7, Name = "SquidKid", Team = 1, Hp = 200, X = -14, Z = -34 }, -- full health: no bar
}
local anchors: { [number]: Attachment } = {}
for _, person in people do
	local body = Instance.new("Part")
	body.Anchored = true
	body.CanCollide = false
	body.Size = Vector3.new(2, 5, 1.2)
	body.Color = if person.Team == 1 then LIME else MAGENTA
	body.Material = Enum.Material.SmoothPlastic
	body.CFrame = flat * CFrame.new(person.X, -2, person.Z)
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 3, 0)
	top.Parent = body
	body.Parent = root
	anchors[person.Id] = top
end
local barsFolder = Instance.new("Folder")
barsFolder.Name = "Bars"
barsFolder.Parent = root
root.Parent = workspace
local store = Store.new()
store:SetTeam(1, "Lime", LIME)
store:SetTeam(2, "Magenta", MAGENTA)
store:ApplyAttribute(1, ATTR.DisplayName, "LiamBorn")
store:ApplyAttribute(1, ATTR.TeamId, 1)
for _, person in people do
	store:ApplyAttribute(person.Id, ATTR.DisplayName, person.Name)
	store:ApplyAttribute(person.Id, ATTR.TeamId, person.Team)
	store:ApplyAttribute(person.Id, ATTR.MaxHP, 200)
	store:ApplyAttribute(person.Id, ATTR.HP, 200)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
local bars = EnemyBars.new({
	Store = store,
	Template = game.StarterGui.UI.GameplayHUDScreen.Screen.EnemyHealthbar,
	Parent = barsFolder,
	Attachment = function(id: number): Attachment?
		return anchors[id]
	end,
})
local t = 1
local function run(frames: number)
	for _ = 1, frames do
		t += 1 / 30
		bars:Step({ Now = t, Dt = 1 / 30, Camera = camera })
	end
end
run(2)
for _, person in people do
	store:ApplyAttribute(person.Id, ATTR.HP, person.Hp)
end
run(60)
local lines = {}
for _, b in bars:Inspect().Team do
	table.insert(lines, string.format("team %s %.2f", tostring(b.Name), b.Fill))
end
for _, b in bars:Inspect().Bars do
	table.insert(lines, string.format("enemy %s %.2f", tostring(b.Name), b.Fill))
end
return table.concat(lines, "\n")
