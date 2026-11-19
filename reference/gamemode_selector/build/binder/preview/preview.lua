-- gs-binder Edit preview driver (2026-11-13). Paste the SETUP block into execute_luau (Edit), then one MOMENT block per
-- capture, then screen_capture, then CLEANUP. State lives in _G.GSB between calls. Nothing here is Archivable.

-- ===== SETUP
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController
local Selector = loader:Require(C.GamemodesSelector)
local old = game.StarterGui:FindFirstChild("GS_Preview")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "GS_Preview"
folder.Archivable = false
-- the template: the Draft until the swap (23:14Z), then the live screen itself (the lead moved the Draft into it)
local src = game.StarterGui.UI.Drafts:FindFirstChild("GamemodesScreen_Selector") or game.StarterGui.UI:FindFirstChild("GamemodesScreen")
local version = if src ~= nil then src:GetAttribute("Version") else nil
if version == nil and src ~= nil and src:FindFirstChild("Version") ~= nil then
	version = (src:FindFirstChild("Version") :: any).Value
end
if src == nil or version ~= "GamemodeSelector" then
	folder:Destroy()
	return "no GamemodeSelector gui (Version " .. tostring(version) .. ")"
end
local gui = src:Clone()
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 45
gui.Parent = folder
folder.Parent = game.StarterGui
local log = {}
local actions = {
	Queue = function(_card, q) table.insert(log, "Queue " .. tostring(q)) return true end,
	Cancel = function() table.insert(log, "Cancel") return true end,
	Join = function() end,
	Soon = function(b) table.insert(log, "Soon " .. b.Name) end,
	Back = function() table.insert(log, "Back") end,
}
local b = Selector.bind(gui, actions)
b:SetHeadshot("rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150")
_G.GSB = { b = b, gui = gui, folder = folder, log = log, now = 1000 }
_G.GSB.run = function(sec)
	local G = _G.GSB
	for _ = 1, math.floor(sec * 60 + 0.5) do
		G.now += 1 / 60
		G.b:Step(1 / 60, G.now)
	end
end
_G.GSB.open = function()
	local G = _G.GSB
	G.b:Reset()
	G.b:Prepare()
	G.b:PlayEntrance()
	G.run(0.9)
end
return { Phase = b:Inspect().Phase, Device = b:Inspect().Device, Viewport = tostring(workspace.CurrentCamera.ViewportSize) }

-- ===== MOMENT: rest after the open
local G = _G.GSB
G.gui:SetAttribute("PreviewSize", nil)
G.b:SetDevice("PC")
G.b:SetMatchmaking(nil, G.now, {})
G.open()
return G.b:Inspect()

-- ===== MOMENT: hover a card (repeat per card)
local G = _G.GSB
G.b:Hover("CaptureTheFlagCard")
G.run(0.4)
return G.b:Inspect().Cards

-- ===== MOMENT: SEARCHING 0:12 (TDM)
local G = _G.GSB
G.b:Hover(nil)
G.b:SetMatchmaking({ State = "Searching", QueueId = "QuickTeamDeathmatch", StartedAt = G.now - 12.2 }, G.now, {})
G.run(0.6)
return G.b:Inspect().Cards.TeamDeathmatchCard

-- ===== MOMENT: MATCH FOUND!
local G = _G.GSB
G.b:SetMatchmaking({ State = "Found", QueueId = "QuickTeamDeathmatch", StartedAt = G.now - 14 }, G.now, {})
G.run(0.6)
return G.b:Inspect().Cards.TeamDeathmatchCard

-- ===== MOMENT: a party of 3 (you lead)
local G = _G.GSB
G.b:SetMatchmaking(nil, G.now, {})
G.b:SetParty({ { UserId = 1, Leader = true }, { UserId = 156 }, { UserId = 261 } }, 1)
G.open()
return G.b:Inspect().Party

-- ===== MOMENT: phone (19.5:9) / tablet (4:3) / TV
local G = _G.GSB
G.gui:SetAttribute("PreviewSize", Vector2.new(1170, 540)) -- phone; tablet: Vector2.new(960, 720); TV: nil
G.b:SetDevice("Phone") -- "Tablet" / "Console"
G.open()
return G.b:Inspect()

-- ===== CLEANUP
local G = _G.GSB
if G then
	pcall(function() G.b:Destroy() end)
	G.folder:Destroy()
	_G.GSB = nil
end
return game.StarterGui:FindFirstChild("GS_Preview") == nil
