-- Group 364 live, before the swap: a non-Archivable preview of the NEW binder on a copy of the draft, with
-- today's catalog (real prices, no premium items) and a starter profile, for a screen capture. Destroy
-- StarterGui.Preview364Live / Preview364Backdrop afterwards.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local LC = Controllers.LobbyController
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local base = getfenv(1)
local args = ... or {}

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
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)
local UiScale = loader:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiScale)
local WeaponConfig = loader:Require(ReplicatedStorage.Shared.Config.WeaponConfig)
local ItemCatalog = loader:Require(ReplicatedStorage.Shared.Config.ItemCatalog)
local SubWeaponConfig = loader:Require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local WEAPONS = WeaponConfig.Weapons
local CATALOG = ItemCatalog.Items

for _, name in { "Preview364Live", "Preview364Backdrop" } do
	local old = game.StarterGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
local backdrop = Instance.new("ScreenGui")
backdrop.Name = "Preview364Backdrop"
backdrop.Archivable = false
backdrop.IgnoreGuiInset = true
backdrop.DisplayOrder = 199
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(34, 34, 40)
fill.BorderSizePixel = 0
fill.Parent = backdrop
backdrop.Parent = game.StarterGui

local template = args.Template or game.StarterGui.UI.Drafts.WeaponShopScreen_Group364
local gui = ScreenCloner.CloneScreen(template, nil, 200)
gui.Name = "Preview364Live"
gui.Archivable = false
gui.Parent = game.StarterGui
gui.Enabled = true
task.wait()
UiScale.ApplyAll(gui, UiScale.FactorOf(gui))

local data = ProfileAdapter.fromView({
	Level = 5,
	Currency = 4250,
	Loadouts = {
		{ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} },
	},
	SelectedLoadout = 1,
	Inventory = {
		Items = {
			{ ItemId = "InkAK", SkinId = "Ivory", Serial = 1 },
			{ ItemId = "InkPistol", SkinId = "Ivory", Serial = 1 },
			{ ItemId = "InkGrenade", SkinId = "Ivory", Serial = 1 },
		},
	},
}, { Weapons = WEAPONS, Catalog = CATALOG })
local ctx = {
	Weapons = WEAPONS,
	Catalog = CATALOG,
	Pricing = {
		ItemPrice = function(itemId)
			local entry = ItemCatalog.Arsenal[itemId]
			return if entry ~= nil then entry.Price else nil
		end,
		SkinPrice = function()
			return nil
		end,
		UnlockLevel = function(itemId)
			local item = CATALOG[itemId]
			return if item ~= nil then item.UnlockLevel else nil
		end,
	},
	SortOrder = nil,
	Stats = { Weapons = WEAPONS, Subs = SubWeaponConfig.Subs, HeadMultiplier = nil, MaxInk = 100 },
}
local binder = WeaponShopScreen.new(gui, ctx, {
	Equip = function() end,
	Buy = function() end,
	Soon = function() end,
	Back = function() end,
})
binder:Open({ Mode = args.Mode or "Shop", Slot = args.Slot, Data = data, Loadout = data.Loadouts[1], Purchase = ShopModel.idle() })
if args.Tab then
	binder:SelectTab(args.Tab)
end
if args.Item then
	binder:Select(args.Item, nil)
end
for _ = 1, 20 do
	binder:Step(1 / 60)
end
UiScale.ApplyAll(gui, UiScale.FactorOf(gui))
local images = {}
for _, d in gui:GetDescendants() do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
		table.insert(images, d)
	end
end
pcall(function()
	game:GetService("ContentProvider"):PreloadAsync(images)
end)
local info = binder:Inspect()
return HttpService:JSONEncode({ Tab = info.Tab, Item = info.Item, Grid = info.Grid, Button = info.Button, Size = { gui.AbsoluteSize.X, gui.AbsoluteSize.Y } })
