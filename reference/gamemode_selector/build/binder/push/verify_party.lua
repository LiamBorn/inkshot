-- gs-binder: Edit re-check of the party row after push/patch_party.lua (2026-11-13). SETUP as preview/preview.lua, then
-- repeated SetParty calls; every X must sit on the bind pitch (108 / 208 = 0.5192 Scale from Me at 0.2404). Leaves the
-- preview up for one capture: run preview.lua's CLEANUP after.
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
local actions = {
	Queue = function() return true end,
	Cancel = function() return true end,
	Join = function() end,
	Soon = function() end,
	Back = function() end,
}
local b = Selector.bind(gui, actions)
b:SetHeadshot("rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150")
_G.GSB = { b = b, gui = gui, folder = folder, log = {}, now = 1000 }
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
local party = gui:FindFirstChild("Party", true)
local function xs()
	local t = {}
	for _, c in party:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			t[c.Name] = math.floor(c.Position.X.Scale * 10000 + 0.5) / 10000
		end
	end
	return t
end
local function memberScales()
	local n = 0
	for _, c in party:GetChildren() do
		if string.sub(c.Name, 1, 11) == "PartyMember" then
			for _, d in c:GetChildren() do
				if d:IsA("UIScale") then
					n += 1
				end
			end
		end
	end
	return n
end
local three = { { UserId = 1, Leader = true }, { UserId = 156 }, { UserId = 261 } }
local out = {}
b:SetParty(three, 1)
_G.GSB.open()
out.three_a = xs()
b:SetParty(three, 1)
_G.GSB.open()
out.three_b = xs()
b:SetParty({ { UserId = 1, Leader = true }, { UserId = 156 }, { UserId = 261 }, { UserId = 2 } }, 1)
_G.GSB.open()
out.four = xs()
b:SetParty({ { UserId = 1, Leader = true } }, 1)
_G.GSB.open()
out.solo = xs()
b:SetParty(three, 1)
_G.GSB.open()
out.three_c = xs()
out.memberUIScales = memberScales()
out.Party = b:Inspect().Party
return out
