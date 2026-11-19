-- Group 364 live, before the swap: runs the NEW ShopModel + WeaponShopScreen binder (fetched from
-- localhost:8800, injected into a FreshRequire loader) on a detached copy of Drafts.WeaponShopScreen_Group364.
-- Changes nothing in the place.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local LC = Controllers.LobbyController
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local base = getfenv(1)

local function inject(module: ModuleScript, file: string)
	local source = HttpService:GetAsync("http://localhost:8800/" .. file, true)
	local chunk, err = loadstring(source, "=" .. module:GetFullName() .. " (new)")
	assert(chunk, err)
	setfenv(chunk, setmetatable({
		script = module,
		require = function(target)
			if typeof(target) == "Instance" and target:IsA("ModuleScript") then
				return loader:Require(target)
			end
			return require(target)
		end,
	}, { __index = base }))
	loader._cache[module] = { value = chunk() }
end
inject(LC.ShopModel, "ShopModel.lua")
inject(LC.Screens.WeaponShopScreen, "WeaponShopScreen.lua")

local ShopModel = loader:Require(LC.ShopModel)
local WeaponShopScreen = loader:Require(LC.Screens.WeaponShopScreen)
local ProfileAdapter = loader:Require(LC.ProfileAdapter)
local Common = loader:Require(LC.Common)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)
local UiFx = loader:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local WeaponConfig = loader:Require(ReplicatedStorage.Shared.Config.WeaponConfig)
local ItemCatalog = loader:Require(ReplicatedStorage.Shared.Config.ItemCatalog)
local SubWeaponConfig = loader:Require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WEAPONS = WeaponConfig.Weapons
local CATALOG = ItemCatalog.Items

local function mockData()
	return ProfileAdapter.fromView({
		Level = 3,
		Currency = 2000,
		Loadouts = {
			{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = { Primary = "Gold" } },
			{ Primary = "InkSniper", Secondary = "InkPistol", Utility = "InkRPG", Special = "InkTempest" },
		},
		SelectedLoadout = 2,
		Inventory = {
			Items = {
				{ ItemId = "InkAK", SkinId = "Ivory", Serial = 11 },
				{ ItemId = "InkAK", SkinId = "Gold", Serial = 4 },
				{ ItemId = "InkPistol", SkinId = "Ivory", Serial = 12 },
				{ ItemId = "InkGrenade", SkinId = "Ivory", Serial = 13 },
				{ ItemId = "InkSniper", SkinId = "Ivory", Serial = 2 },
				{ ItemId = "InkRPG", SkinId = "Ivory", Serial = 3 },
			},
		},
		NetWorth = 3500,
		Exists = { InkAK = 1200, ["InkAK/Gold"] = 90 },
	}, { Weapons = WEAPONS, Catalog = CATALOG })
end
local PRICING = {
	ItemPrice = function(itemId)
		return ({ InkBurstRifle = 900, InkShotgun = 700, InkSniper = 1500, InkRPG = 2000 })[itemId] or 0
	end,
	SkinPrice = function(_itemId, skinId)
		return if skinId == "Gold" then 500 else nil
	end,
	Premium = function(_itemId)
		return { { SkinId = "Gold", Price = 500 } }
	end,
	UnlockLevel = function(itemId)
		local item = CATALOG[itemId]
		return if item ~= nil then item.UnlockLevel else nil
	end,
}
local ctx = {
	Weapons = WEAPONS,
	Catalog = CATALOG,
	Pricing = PRICING,
	SortOrder = nil,
	Stats = { Weapons = WEAPONS, Subs = SubWeaponConfig.Subs, HeadMultiplier = nil, MaxInk = 100 },
}
local out = {}
local function note(label, value)
	table.insert(out, label .. ": " .. HttpService:JSONEncode(value))
end
local template = game.StarterGui.UI.Drafts.WeaponShopScreen_Group364
local log = {}
local actions = {
	Equip = function(itemId, skinId) table.insert(log, "Equip " .. itemId .. "/" .. skinId) end,
	Buy = function(entry) table.insert(log, "Buy " .. entry.ItemId .. "/" .. entry.SkinId) end,
	Soon = function(_button, what) table.insert(log, "Soon " .. what) end,
	Back = function() table.insert(log, "Back") end,
}
local function brief(info)
	return {
		Tab = info.Tab, Item = info.Item, Skin = info.Skin, Grid = info.Grid, Headers = info.Headers, Selected = info.Selected,
		Checks = info.Checks, Locks = info.Locks, ChestSoon = info.ChestSoon, SoonTabs = info.SoonTabs, DisabledTabs = info.DisabledTabs,
		Title = info.Title, Chip = info.Chip, Stats = info.Stats, Spread = info.Spread, Button = info.Button, Kind = info.ButtonKind,
		Coins = info.Coins, Gems = info.Gems, RenderHidden = info.DesignedRenderHidden,
		Preview = if info.Preview then { info.Preview.ItemId, info.Preview.SkinId, info.Preview.HasModel } else nil,
	}
end
local ok, err = pcall(function()
	local gui = ScreenCloner.CloneScreen(template, nil, 40)
	local binder = WeaponShopScreen.new(gui, ctx, actions)
	local data = mockData()
	binder:Open({ Mode = "Shop", Slot = nil, Data = data, Loadout = data.Loadouts[2], Purchase = ShopModel.idle() })
	note("open", brief(binder:Inspect()))
	binder:SelectTab("Rifles")
	note("rifles", brief(binder:Inspect()))
	binder:Select("InkBurstRifle", nil)
	note("burst", brief(binder:Inspect()))
	UiFx.Activate(Common.find(gui, "Screen.StatsCard.Panel.EquipBtn"))
	binder:Select("InkAK", nil)
	note("cycleSkin", binder:CycleSkin())
	note("ak gold", brief(binder:Inspect()))
	UiFx.Activate(Common.find(gui, "Screen.StatsCard.Panel.EquipBtn"))
	binder:CycleTab(1)
	note("cycle", binder:Inspect().Tab)
	binder:SelectTab("SMGs")
	UiFx.Activate(Common.find(gui, "Screen.Tabs.SmgsBtn"))
	for _, path in { "Categories.ContractsBtn", "Categories.SkinsBtn", "Currency.Gems.AddBtn", "Currency.Coins.AddBtn", "WeaponList.Content.NormalChest.NormalChest1Btn", "BackBtn" } do
		UiFx.Activate(Common.find(gui, "Screen." .. path))
	end
	binder:SelectTab("Misc")
	note("misc", brief(binder:Inspect()))
	local third = Common.find(gui, "Screen.WeaponList.Content.Owned.Owned3Btn")
	note("third", if third then { third.Position.X.Scale, third.Position.Y.Scale, third.Size.X.Scale, third:GetAttribute("LobbyRuntime") } else "missing")
	local holder = Common.find(gui, "Screen.WeaponList.Content.Owned")
	note("owned holder", { holder.Position.Y.Scale * 700, holder.Size.X.Scale * 344, holder.Size.Y.Scale * 700 })
	binder:Destroy()
	gui:Destroy()
	-- picker
	local gui2 = ScreenCloner.CloneScreen(template, nil, 40)
	local picker = WeaponShopScreen.new(gui2, ctx, actions)
	picker:Open({ Mode = "Picker", Slot = "Utility", Data = data, Loadout = data.Loadouts[1], Purchase = ShopModel.idle() })
	note("picker", brief(picker:Inspect()))
	picker:Select("InkRPG", nil)
	UiFx.Activate(Common.find(gui2, "Screen.StatsCard.Panel.EquipBtn"))
	note("picker cycle", picker:CycleSkin())
	picker:Destroy()
	gui2:Destroy()
	-- today's catalog: no premium offers
	local plain = table.clone(ctx)
	plain.Pricing = { ItemPrice = PRICING.ItemPrice, SkinPrice = PRICING.SkinPrice, UnlockLevel = PRICING.UnlockLevel }
	local gui3 = ScreenCloner.CloneScreen(template, nil, 40)
	local today = WeaponShopScreen.new(gui3, plain, actions)
	today:Open({ Mode = "Shop", Slot = nil, Data = data, Loadout = data.Loadouts[1], Purchase = ShopModel.idle() })
	note("today", brief(today:Inspect()))
	today:Destroy()
	gui3:Destroy()
	-- the template is untouched
	local runtime = 0
	for _, d in template:GetDescendants() do
		if d:GetAttribute("LobbyRuntime") ~= nil or d.Name == "LobbyIcon" then
			runtime += 1
		end
	end
	note("template runtime parts", runtime)
end)
table.insert(out, "log: " .. table.concat(log, " | "))
if not ok then
	table.insert(out, "ERROR: " .. tostring(err))
end
return table.concat(out, "\n")
