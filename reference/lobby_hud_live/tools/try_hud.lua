--[[ try_hud.lua (Edit mode): drives LobbyScreen.Hud on a non-archivable copy of Drafts.LobbyHUDScreen in StarterGui
	("LobbyHudTry", left enabled for a capture; run with ARG.Keep = false to remove it). Returns a report. ]]
local ARG = ARG or {}
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local LC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local Hud = loader:Require(LC.Screens.LobbyScreen.Hud)
local old = game.StarterGui:FindFirstChild("LobbyHudTry")
if old then old:Destroy() end
local gui = game.StarterGui.UI.Drafts.LobbyHUDScreen:Clone()
gui.Name = "LobbyHudTry"
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 1000
local scaler = gui:FindFirstChild("Scaler")
if scaler then scaler:Destroy() end
gui.Parent = game.StarterGui
task.wait()
local calls = {}
local actions = {
	Open = function(s) table.insert(calls, "Open " .. s) end,
	Deploy = function() table.insert(calls, "Deploy") end,
	Settings = function() table.insert(calls, "Settings") end,
	Soon = function(_, what) table.insert(calls, "Soon " .. what) end,
	Vote = function() table.insert(calls, "Vote") end,
}
local report = {}
local function check(name, ok, detail)
	table.insert(report, (ok and "ok   " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local hud = Hud.new(gui, actions, nil, { Players = false })
local S = gui.Screen
hud:SetCurrency(2229879, 21966)
hud:SetSpawn("Ready", true, "Press F")
hud:SetHints("K")
hud:SetRoster({
	{ Key = "1", Name = "matt766", Wins = 58, You = false, Order = 1 },
	{ Key = "2", Name = "Yeti_og", Wins = 47, You = false, Order = 2 },
	{ Key = "3", Name = "xX_SplatMaster2000_Xx", Wins = 41, You = false, Order = 3 },
	{ Key = "4", Name = "Liam", Wins = 41, You = true, Order = 4 },
	{ Key = "5", Name = "wild_spark", Wins = 22, You = false, Order = 5 },
	{ Key = "6", Name = "levi", Wins = 15, You = false, Order = 6 },
	{ Key = "7", Name = "cosmicfox", Wins = 3, You = false, Order = 7 },
})
hud:SetBadge("Shop", 2)
hud:SetOwned({ InkAK = { Default = true } })
local t0 = os.clock()
hud:PlayIntro()
local function scaleOf(inst)
	local s = inst:FindFirstChild("LobbyMotion")
	return s and s.Scale or 1
end
hud:Step(t0 + 0.05)
check("opening: SPAWN hidden at 0.05 s", scaleOf(S.SpawnBtn.Blob) < 0.01, scaleOf(S.SpawnBtn.Blob))
check("opening: Shop jelly hidden at 0.05 s", scaleOf(S.Hotbar.Categories.ShopBtn.Blob) < 0.01)
hud:Step(t0 + 0.12 + 0.36)
check("opening: Shop jelly at its peak (~1.12)", math.abs(scaleOf(S.Hotbar.Categories.ShopBtn.Blob) - 1.12) < 0.02, scaleOf(S.Hotbar.Categories.ShopBtn.Blob))
local endT = t0 + 3
hud:Step(endT)
check("opening: everything at rest after 3 s", scaleOf(S.SpawnBtn.Blob) == 1 and scaleOf(S.Hotbar.Categories.PassBtn.Blob) == 1 and scaleOf(S.Players.Heading) == 1, scaleOf(S.SpawnBtn.Blob))
local info = hud:Inspect()
check("rows: 6 shown, you included", #info.Rows == 6, #info.Rows)
check("rows: you in slot 3 (0-based), name Liam", info.Rows[4] and info.Rows[4].Name == "Liam" and info.Rows[4].You == true)
check("rows: the 7th player is not shown", (function() for _, r in info.Rows do if r.Name == "cosmicfox" then return false end end return true end)())
check("badges: Shop 2, Loadout 0", info.Badges.Shop == 2 and info.Badges.Loadout == 0)
check("Shop badge visible, Loadout hidden", S.Hotbar.Categories.ShopBtn.Badge.Visible and not S.Hotbar.Categories.LoadoutBtn.Badge.Visible)
check("keycap shows F", S.SpawnBtn.Keycap.Visible and S.SpawnBtn.Keycap.Key.Text == "F")
check("coins counter", info.Currency.Coins == "2,229,879", info.Currency.Coins)
-- a new item: the Loadout badge counts it; Loadout press clears it
hud:SetOwned({ InkAK = { Default = true, Neon = true } })
check("Loadout badge 1 after a new skin", hud:Inspect().Badges.Loadout == 1)
-- the queue: between rounds a press waits
hud:SetSpawn("Loading", false, "Press F")
local UiFx = loader:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
UiFx.Activate(S.SpawnBtn)
task.wait()
check("queued between rounds (no deploy yet)", hud:Inspect().SpawnQueued == true and #calls == 0, table.concat(calls, ","))
check("title SPAWNING... while queued", hud:Inspect().SpawnTitle == "SPAWNING...")
hud:SetSpawn("Ready", true, "Press F")
task.wait()
task.wait()
check("deploys once the round lets it", table.find(calls, "Deploy") ~= nil, table.concat(calls, ","))
-- vote
hud:SetVote(true, "12s")
check("vote: Gamemodes reads Vote, badge 12", hud:Inspect().Vote.Title == "Vote" and S.Hotbar.Categories.GamemodesBtn.Badge.Count.Text == "12")
hud:SetVote(false, nil)
check("vote over: Gamemodes back", hud:Inspect().Vote.Title ~= "Vote")
-- soon buttons
UiFx.Activate(S.Hotbar.Categories.InventoryBtn)
task.wait()
check("Inventory = coming soon", table.find(calls, "Soon Inventory") ~= nil)
-- the drip, sampled
local Motion = loader:Require(LC.Screens.LobbyScreen.Hud.Motion)
local sx, sy = Motion.dripPose(6, 0, nil, 0.1 + 0.55)
check("drip: the left drop is stretched x1.6 at 0.65 s", sy ~= nil and math.abs(sy - 1.6) < 0.01, sy)
local falls = Motion.dripFalls(6, 0, nil, 0.1 + 0.55 + 0.2)
check("drip: a droplet in the air 0.2 s after it let go", #falls == 1 and math.abs(falls[1] - 0.2) < 1e-6)
-- rest: put SPAWN state back and leave the screen at rest for a capture
hud:SetSpawn("Ready", true, "Press F")
hud:Step(os.clock() + 5)
if ARG.Keep == false then
	hud:Destroy()
	gui:Destroy()
end
return table.concat(report, "\n")
