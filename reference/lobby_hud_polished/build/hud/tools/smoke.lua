-- lhp-hud smoke test (Edit): binds LobbyScreen.HudPolished to the fake tree (tools/fake_tree.lua) on a fake clock,
-- drives the flows, returns a report. Everything it makes is non-Archivable and destroyed at the end.
local Http = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local base = "http://127.0.0.1:8721/"
local build = loadstring(Http:GetAsync(base .. "tools/fake_tree.lua?t=" .. os.clock(), true))()
local DevTools = game:GetService("ServerStorage").DevTools
local Fresh = loadstring(DevTools.FreshRequire.Source)().new()
local LobbyScreen = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen
local HudPolished = Fresh:Require(LobbyScreen.HudPolished)
local UiFx = Fresh:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)

local out = {}
local function log(...)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, tostring((select(i, ...))))
	end
	table.insert(out, table.concat(parts, " "))
end
local now = 1000
local calls = { Open = {}, Soon = {}, Deploys = 0, Settings = 0, Votes = 0 }
local env = { Focus = false, Has = true, SpawnAction = "Deploy" }
local actions = {
	Open = function(s) table.insert(calls.Open, s) end,
	Deploy = function() calls.Deploys += 1 end,
	Settings = function() calls.Settings += 1 end,
	Soon = function(_b, what) table.insert(calls.Soon, what) end,
	Vote = function() calls.Votes += 1 end,
	Has = function() return env.Has end,
	Focus = function() return env.Focus end,
	SpawnAction = function() return env.SpawnAction end,
}

local function run(binder, seconds)
	local frames = math.max(1, math.ceil(seconds * 60))
	for _ = 1, frames do
		now += seconds / frames
		binder:Step(now)
	end
end

local ok, problem = pcall(function()
	local gui = build("_lhp_hud_smoke")
	gui.Archivable = false
	gui.Enabled = true
	local screen = gui:FindFirstChild("Screen")
	screen.Size = UDim2.fromOffset(1920, 1080)
	gui.Parent = StarterGui
	task.wait()
	local binder = HudPolished.new(gui, actions, nil, { Clock = function() return now end, Corner = false, Players = false })
	local info = binder:Inspect()
	log("bind: device", info.Device, "measured", info.Info.Measured, "unit", info.Info.Unit, "light home", info.Light.Home)
	binder:SetSpawn("Ready", true, "Press F")
	binder:SetCurrency(143879, 15)
	binder:Step(now)
	binder:PlayIntro()
	local shop = screen.Hotbar.Categories.ShopBtn
	local loadout = screen.Hotbar.Categories.LoadoutBtn
	local function sc(inst)
		local s = inst:FindFirstChild("LobbyMotion")
		return if s then string.format("%.3f", s.Scale) else "-"
	end
	for _, at in { 0.05, 0.15, 0.3, 0.5, 0.7, 0.9, 1.2, 2.0 } do
		local target = 1000 + at
		run(binder, target - now)
		local i = binder:Inspect()
		log(string.format("open +%.2f", at), "shop icon", sc(shop.Icon), "loadout icon", sc(loadout.Icon), "spawn size", tostring(screen.SpawnBtn.Size), "title", sc(screen.SpawnBtn.Title), "coins", i.Currency.Coins, "me", sc(screen.Party.Me), "hotbar pos", tostring(screen.Hotbar.Position))
	end
	log("openingEnd", HudPolished.Motion.openingEnd(), "exitEnd", HudPolished.Motion.exitEnd())
	-- hover Shop: the light glides
	local handle = UiFx.Get(shop)
	handle.StateChanged:Fire("Hot")
	local t0 = now
	for _, at in { 0.05, 0.13, 0.26, 0.4 } do
		run(binder, t0 + at - now)
		local i = binder:Inspect()
		log(string.format("glide +%.2f", at), "x", string.format("%.1f", i.Light.X), "stretch", tostring(i.Light.Stretch), "w", table.concat(i.Light.Weights, ","), "color", tostring(i.Light.Color), "lit", i.Light.Tab, "shopLit", string.format("%.2f", i.Lit.Shop))
	end
	handle.StateChanged:Fire("Idle")
	run(binder, 0.3)
	log("off bar 0.3 s: tab", binder:Inspect().Light.Tab)
	run(binder, 0.3)
	log("off bar 0.6 s: tab", binder:Inspect().Light.Tab)
	-- presses
	for _, name in { "LoadoutBtn", "InventoryBtn", "ShopBtn", "GamemodesBtn", "PassBtn" } do
		UiFx.Activate(screen.Hotbar.Categories[name])
	end
	log("opens", table.concat(calls.Open, ","))
	UiFx.Activate(screen.SpawnBtn)
	log("deploys", calls.Deploys)
	binder:SetBadge("Shop", 3)
	run(binder, 1)
	log("badge shop visible", screen.Hotbar.Categories.ShopBtn.Badge.Visible, "text", screen.Hotbar.Categories.ShopBtn.Badge.Count.Text)
	binder:SetCurrency(144129, 15)
	run(binder, 0.3)
	log("coins mid", binder:Inspect().Currency.Coins, "fx", binder:Inspect().Fx.Live)
	run(binder, 0.6)
	log("coins end", binder:Inspect().Currency.Coins)
	-- layouts
	for _, d in { { "PC", Vector2.new(1920, 1080) }, { "Phone", Vector2.new(844, 390) }, { "Tablet", Vector2.new(1024, 768) }, { "TV", Vector2.new(1920, 1080) } } do
		gui:SetAttribute("ForceDevice", d[1])
		screen.Size = UDim2.fromOffset(d[2].X, d[2].Y)
		binder:Refit(d[2])
		run(binder, 0.05)
		local i = binder:Inspect()
		local targets = {}
		for name, size in i.Targets do
			table.insert(targets, name .. "=" .. math.floor(size.X) .. "x" .. math.floor(size.Y))
		end
		table.sort(targets)
		log(d[1], "unit", string.format("%.3f", i.Info.Unit), "F bottom", i.Sections.Hotbar.Factor, "F cur", i.Sections.Currency.Factor, "shift", i.CoinShift, "hotbar abs", tostring(screen.Hotbar.AbsolutePosition), tostring(screen.Hotbar.AbsoluteSize), "cur abs", tostring(screen.Currency.AbsolutePosition), tostring(screen.Currency.AbsoluteSize))
		log("  targets", table.concat(targets, " "))
	end
	gui:SetAttribute("ForceDevice", nil)
	binder:Refit(Vector2.new(1920, 1080))
	binder:PlayExit()
	local e0 = now
	for _, at in { 0.1, 0.3, 0.5, 0.7 } do
		run(binder, e0 + at - now)
		log(string.format("exit ~+%.1f", at), "loadout pos", tostring(screen.Hotbar.Categories.LoadoutBtn.Position), "shop pos", tostring(screen.Hotbar.Categories.ShopBtn.Position), "spawn size", tostring(screen.SpawnBtn.Size))
	end
	binder:Destroy()
	task.wait()
	local left = 0
	for _, d in gui:GetDescendants() do
		if d:GetAttribute("LobbyRuntime") ~= nil then
			left += 1
		end
	end
	log("leftovers", left)
	gui:Destroy()
end)
if not ok then
	log("ERROR", problem)
	local stale = StarterGui:FindFirstChild("_lhp_hud_smoke")
	if stale then
		stale:Destroy()
	end
end
return table.concat(out, "\n")
