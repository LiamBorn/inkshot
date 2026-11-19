-- MatchHud smoke (sandbox copy unless LIVE): a preview source + a fake UiScreens; the HUD template copy with
-- KillFeed FeedStyle = "Strip": a teammate's SpecialReady edge and a CTF banner become event rows; the new actions exist.
local LIVE = false
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local client = if LIVE then game.StarterPlayer.StarterPlayerScripts.Client else game.ServerStorage.FeedSandbox_tmp.Client
local mhFolder = client.Controllers.UIController.MatchHud
local MatchHud = F:Require(mhFolder)
local Bindings = F:Require(mhFolder.Bindings)
local ScreenCloner = F:Require(client.Controllers.UiScreens.ScreenCloner)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes
local SCREENS = Keys.UiScreens
local out = {}
local ui = {
	Guis = {}, Calls = {}, Ready = Signal.new(), Bound = Signal.new(),
	WaitFor = function(self, name) return self.Guis[name] end,
	Get = function(self, name) return self.Guis[name] end,
	IsReady = function() return true end,
	Show = function(self, name) local g = self.Guis[name] if g then g.Enabled = true end return g ~= nil end,
	Hide = function(self, name) local g = self.Guis[name] if g then g.Enabled = false end return g ~= nil end,
	SetDefaultSelection = function() end,
}
local host = Instance.new("Folder")
local hud = ScreenCloner.CloneScreen(StarterGui.UI.GameplayHUDScreen, host)
hud.Screen.KillFeed:SetAttribute("FeedStyle", "Strip")
ui.Guis[SCREENS.GameplayHUDScreen] = hud
local root = Instance.new("Folder")
local preview = Bindings.ensurePreviewFolder(root)
local combatants = preview:FindFirstChild(Keys.Instances.CombatantsFolder)
local function record(id, attributes)
	local entry = Instance.new("Folder")
	entry.Name = tostring(id)
	for name, value in attributes do entry:SetAttribute(name, value) end
	entry.Parent = combatants
	return entry
end
record(1, { [ATTR.DisplayName] = "Me", [ATTR.TeamId] = 1, [ATTR.Alive] = true, [ATTR.HP] = 200, [ATTR.MaxHP] = 200 })
local mate = record(3, { [ATTR.DisplayName] = "OKKO", [ATTR.TeamId] = 1, [ATTR.Alive] = true, [ATTR.SpecialId] = "TidalSlam", [ATTR.SpecialReady] = false })
local foe = record(2, { [ATTR.DisplayName] = "FROND", [ATTR.TeamId] = 2, [ATTR.Alive] = true, [ATTR.SpecialId] = "InkTempest", [ATTR.SpecialReady] = false })
local player = preview:FindFirstChild("Player")
player:SetAttribute(Keys.PlayerAttributes.CombatantId, 1)
player:SetAttribute(Keys.PlayerAttributes.Deployed, true)
local match = preview:FindFirstChild("Match")
match:SetAttribute(Keys.MatchAttributes.MatchId, "m1")
match:SetAttribute(Keys.MatchAttributes.MatchPhase, "Playing")
local pressed, released = Signal.new(), Signal.new()
local presses = 0
pressed:Connect(function() presses += 1 end)
local hudObj = MatchHud.new({ AutoStep = false, Source = Bindings.preview(preview), UiScreens = ui, Input = { SubWeaponPressed = pressed, SubWeaponReleased = released } })
for _ = 1, 120 do
	if hudObj:Inspect().Ready then break end
	task.wait()
end
task.wait()
hudObj:Step(1 / 60)
local function feed()
	local view = hudObj:Inspect()
	local g = view.Gameplay
	return if g ~= nil then table.concat(g.Feed, " | ") else "(no gameplay)"
end
table.insert(out, "ready " .. tostring(hudObj:Inspect().Ready) .. " feed: " .. feed())
-- a teammate's special becomes ready; an enemy's too (no row for the enemy)
mate:SetAttribute(ATTR.SpecialReady, true)
foe:SetAttribute(ATTR.SpecialReady, true)
task.wait()
hudObj:Step(1 / 60)
hudObj:Step(1 / 60)
table.insert(out, "after ready: " .. feed())
-- the same value again: nothing new
mate:SetAttribute(ATTR.SpecialReady, true)
task.wait()
hudObj:Step(1 / 60)
table.insert(out, "after repeat: " .. feed())
-- a CTF banner (twice: one row)
local events = preview:FindFirstChild("Events")
local banner = { Kind = "Banner", Text = "FLAG TAKEN!", Data = { Id = "FlagTaken", Text = "FLAG TAKEN!", TeamId = 2, CombatantId = 2, FlagTeamId = 1 } }
events:Fire("Notify", banner)
events:Fire("Notify", banner)
task.wait()
hudObj:Step(1 / 60)
table.insert(out, "after banner: " .. feed())
-- the new actions
local actions = MatchHud.hudNewActions(hudObj)
table.insert(out, "actions Lobby " .. type(actions.Lobby) .. " SubWeapon " .. type(actions.SubWeapon) .. " Settings " .. type(actions.Settings) .. " Board " .. type(actions.Board))
actions.SubWeapon()
task.wait(0.1)
table.insert(out, "SubWeapon presses " .. presses)
local okLobby, errLobby = pcall(actions.Lobby)
table.insert(out, "Lobby call ok " .. tostring(okLobby) .. " " .. tostring(errLobby))
local history = hudObj:Inspect().History
local tail = {}
for i = math.max(1, #history - 8), #history do table.insert(tail, history[i]) end
table.insert(out, "history: " .. table.concat(tail, ", "))
hudObj:Destroy()
root:Destroy()
host:Destroy()
return table.concat(out, "\n")
