--[[
	preview_weapons.lua (Weapons screen build, 2026-10-13): an Edit-mode viewport preview of the live WeaponsScreen
	template with the real binder (FreshRequire) and a fake profile. Nothing is saved: everything sits in a
	non-Archivable ScreenGui under StarterGui, removed by run({ Stop = true }).
	  local run = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8871/preview_weapons.lua", true))()
	  run({ Category = "Primary", ItemId = "InkSniper", Seconds = 3 })   -- then screen_capture
	  run({ Stop = true })
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local NAME = "WeaponsPreview_tmp"

return function(opts: { [string]: any }): string
	local old = StarterGui:FindFirstChild(NAME)
	if old ~= nil then
		local binder = (_G :: any).WeaponsPreviewBinder
		if binder ~= nil then
			pcall(function()
				binder:Destroy()
			end);
			(_G :: any).WeaponsPreviewBinder = nil
		end
		old:Destroy()
	end
	if opts.Stop then
		return "preview removed"
	end
	local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local fresh = F.new()
	local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
	local Lobby = Controllers.LobbyController
	local Config = ReplicatedStorage.Shared.Config
	local ScreenCloner = fresh:Require(Controllers.UiScreens.ScreenCloner)
	local WeaponsScreen = fresh:Require(Lobby.Screens.WeaponsScreen)
	local ProfileAdapter = fresh:Require(Lobby.ProfileAdapter)
	local LoadoutRules = fresh:Require(Lobby.LoadoutRules)
	local ShopModel = fresh:Require(Lobby.ShopModel)
	local WeaponStats = fresh:Require(Lobby.WeaponStats)
	local ItemCatalog = fresh:Require(Config.ItemCatalog)
	local WeaponConfig = fresh:Require(Config.WeaponConfig)
	local SubWeaponConfig = fresh:Require(Config.SubWeaponConfig)
	local PlayerConfig = fresh:Require(Config.PlayerConfig)

	local template = StarterGui.UI:FindFirstChild("WeaponsScreen")
	assert(template, "no StarterGui.UI.WeaponsScreen")
	local gui = ScreenCloner.CloneScreen(template, nil, 40)
	gui.Name = NAME
	gui.Archivable = false
	gui.Enabled = true
	gui.Parent = StarterGui

	local catalog = ItemCatalog.Items
	local ctx = {
		Catalog = catalog,
		Skins = (ItemCatalog :: any).Skins,
		Weapons = WeaponConfig.Weapons,
		Stats = {
			Weapons = WeaponConfig.Weapons,
			Subs = SubWeaponConfig.Subs,
			HeadMultiplier = opts.HeadMultiplier or 1.5,
			MaxInk = if type((PlayerConfig :: any).Ink) == "table" then (PlayerConfig :: any).Ink.Max else nil,
		},
		WeaponStats = WeaponStats,
		Passives = fresh:Require(Config.PassiveConfig),
		Rarity = fresh:Require(Config.Rarity),
		Crates = (fresh:Require(Config.CrateConfig) :: any).ById,
		Bundles = (fresh:Require(Config.BundleCatalog) :: any).Bundles,
		SpecialConfig = fresh:Require(Config.SpecialConfig),
	}
	local calls = {}
	local function record(name: string)
		return function(...)
			table.insert(calls, name)
		end
	end
	local binder = WeaponsScreen.new(gui, ctx, {
		Equip = record("Equip"),
		Buy = record("Buy"),
		SelectLoadout = record("SelectLoadout"),
		SetPassives = record("SetPassives"),
		MarkSeen = record("MarkSeen"),
		Bundle = record("Bundle"),
		Soon = record("Soon"),
		Back = record("Back"),
	});
	(_G :: any).WeaponsPreviewBinder = binder

	local data = ProfileAdapter.empty()
	data.Coins = opts.Coins or 2450
	data.Selected = 1
	-- owns the default kit, the AK with two skins, the pistol; kills spread over the mastery tiers
	for _, itemId in { "InkAK", "InkPistol", "InkGrenade", "TidalSlam" } do
		data.Owned[itemId] = data.Owned[itemId] or {}
		data.Owned[itemId][LoadoutRules.DefaultSkin] = true
	end
	data.WeaponKills = opts.Kills or { InkAK = 64, InkPistol = 12, InkGrenade = 3, InkSniper = 0, TidalSlam = 7 }
	data.Passives = opts.Passives or { InkAK = { "QuickMag" } }
	data.Seen = {}
	binder:Refresh({ Data = data, Loadout = data.Loadouts[1] or LoadoutRules.Default, Purchase = ShopModel.idle() })
	binder:SetCurrency(data.Coins, nil)
	binder:SetInkColor(opts.Ink or Color3.fromRGB(255, 120, 40))
	if opts.Category then
		binder:SetCategory(opts.Category)
	end
	if opts.ItemId then
		binder:Select(opts.ItemId, nil)
	end
	if opts.Intro ~= false then
		binder:PlayIntro()
	end
	local steps = math.floor((opts.Seconds or 3) * 60)
	for _ = 1, steps do
		binder:Step(1 / 60)
	end
	local inspect = binder:Inspect()
	local keys = {}
	for k, v in inspect do
		table.insert(keys, k .. "=" .. (if type(v) == "table" then "{...}" else tostring(v)))
	end
	table.sort(keys)
	return "preview up: " .. table.concat(keys, ", ") .. " | calls: " .. table.concat(calls, ",")
end
