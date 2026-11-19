-- smoke.lua (lm-weapons): builds a throw-away Minimal (template_min.lua into ServerStorage), puts it in a non-Archivable
-- clone of StarterGui.UI.WeaponsScreen, binds the dispatcher with a fake ctx view + recorded actions, drives the main
-- flows, returns Inspect() snapshots, then destroys everything.
local Http = game:GetService("HttpService")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local LC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local holder = Instance.new("Folder")
holder.Name = "WeaponsMinSmoke"
holder.Archivable = false
holder.Parent = game.ServerStorage
_G.WeaponsMinTarget = holder
local built = loadstring(Http:GetAsync("http://127.0.0.1:8903/template_min.lua?t=" .. os.clock(), true))()
if typeof(built) ~= "Instance" then
	holder:Destroy()
	return "build failed: " .. tostring(built)
end
local gui = game.StarterGui.UI.WeaponsScreen:Clone()
gui.Archivable = false
for _, d in gui:GetDescendants() do
	if d:IsA("LocalScript") then d:Destroy() end
end
built.Minimal.Parent = gui
gui.Parent = holder
local out = {}
local ok, err = pcall(function()
	local Dispatcher = F:Require(LC.Screens.WeaponsScreen)
	local ItemCatalog = F:Require(game.ReplicatedStorage.Shared.Config.ItemCatalog)
	local Config = game.ReplicatedStorage.Shared.Config
	local WeaponStats = F:Require(LC.WeaponStats)
	local ctx = {
		Catalog = ItemCatalog.Items, Skins = ItemCatalog.Skins, Weapons = F:Require(Config.WeaponConfig).Weapons,
		Stats = { Weapons = F:Require(Config.WeaponConfig).Weapons, Subs = F:Require(Config.SubWeaponConfig).Subs, HeadMultiplier = 1.75,
			MaxInk = (F:Require(Config.PlayerConfig) :: any).Ink and (F:Require(Config.PlayerConfig) :: any).Ink.Max or 100 },
		WeaponStats = WeaponStats, Passives = F:Require(Config.PassiveConfig),
		Rarity = F:Require(Config.Rarity), Crates = F:Require(Config.CrateConfig).ById,
		Bundles = F:Require(Config.BundleCatalog).Bundles, SpecialConfig = F:Require(Config.SpecialConfig),
	}
	local calls = {}
	local actions = {}
	for _, name in { "Equip", "Buy", "SetPassives", "MarkSeen", "Bundle", "Soon", "Preview", "Back" } do
		actions[name] = function(...) table.insert(calls, name .. " " .. Http:JSONEncode({ ... })) end
	end
	local owned = { InkAK = { Default = true, InkAK_RicePaper = true, InkAK_Chalk = true }, InkShotgun = { Default = true }, InkPistol = { Default = true },
		InkGrenade = { Default = true } }
	local loadoutT = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
	local data = { Coins = 2600, Owned = owned, Loadouts = { loadoutT }, Selected = 1, WeaponKills = { InkAK = 38, InkPistol = 163 },
		Passives = { InkAK = { "QuickMag" } }, Seen = {} }
	local view = { Data = data, Loadout = loadoutT, Purchase = { Phase = "Idle" } }
	local b = Dispatcher.new(gui, ctx, actions)
	table.insert(out, "Design=" .. tostring(b.Design))
	b:Refresh(view)
	b:SetCurrency(2600, 0)
	b:PlayIntro()
	for _ = 1, 30 do b:Step(1 / 30) end
	local function snap(tag)
		local s = b:Inspect()
		local bt = {}
		for _, x in s.Buttons do table.insert(bt, tostring(x.Role) .. ":" .. tostring(x.Text) .. ":" .. tostring(x.Kind)) end
		local st = {}
		for _, x in s.Stats do if x.Visible then table.insert(st, x.Label .. "=" .. x.Value .. (if x.Delta ~= "" then "(" .. x.Delta .. ")" else "")) end end
		table.insert(out, string.format("[%s] tab=%s item=%s view=%s rows=%s count=%s | %s | %s | chip=%s | cap=%s | line=%s | btn=%s | stats=%s | toast=%s",
			tag, tostring(s.Tab), tostring(s.Item), tostring(s.View), table.concat(s.Rows, ","), s.Count, s.Name, s.Meta, s.Chip, s.Caption,
			s.Line, table.concat(bt, " "), table.concat(st, " "), tostring(s.Toast)))
	end
	snap("open")
	b:_pick("InkBurstRifle"); for _ = 1, 15 do b:Step(1 / 30) end; snap("burst")
	b:_press("Buy"); for _ = 1, 5 do b:Step(1 / 30) end; snap("buy1")
	b:_pick("InkSniper"); for _ = 1, 15 do b:Step(1 / 30) end; snap("sniper")
	b:_press("Buy"); for _ = 1, 5 do b:Step(1 / 30) end; snap("deny")
	b:CycleTab(1); for _ = 1, 10 do b:Step(1 / 30) end; snap("tab2")
	b:CycleTab(1); for _ = 1, 10 do b:Step(1 / 30) end; snap("tab3")
	b:_pick("InkRPG"); for _ = 1, 10 do b:Step(1 / 30) end; snap("rpg")
	b:CycleTab(1); for _ = 1, 10 do b:Step(1 / 30) end; snap("tab4")
	b:SetCategory("Primary"); for _ = 1, 10 do b:Step(1 / 30) end
	b:_press("View2"); for _ = 1, 10 do b:Step(1 / 30) end; snap("skins")
	b:_pick("InkAK_RicePaper"); for _ = 1, 10 do b:Step(1 / 30) end; snap("wear")
	b:_press("View3"); for _ = 1, 10 do b:Step(1 / 30) end; snap("passives")
	b:_press("Passive2"); for _ = 1, 5 do b:Step(1 / 30) end; snap("passive2")
	b:_search("rpg"); task.wait(); for _ = 1, 5 do b:Step(1 / 30) end; snap("search")
	table.insert(out, "HandleBack=" .. tostring(b:HandleBack()) .. " then " .. tostring(b:HandleBack()))
	table.insert(out, "calls: " .. table.concat(calls, " | "))
	b:Destroy()
	local left = 0
	for _, d in gui:GetDescendants() do if d:GetAttribute("MinimalRuntime") then left += 1 end end
	table.insert(out, "runtime left after Destroy: " .. left)
end)
holder:Destroy()
if not ok then table.insert(out, "ERROR " .. tostring(err)) end
return table.concat(out, "\n")
