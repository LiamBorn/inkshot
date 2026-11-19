-- wf-screen Edit preview of WeaponsScreenFinal on a NON-ARCHIVABLE copy of StarterGui.UI.Drafts.WeaponsScreen_Import
-- (never saved with the place). Paste inline into execute_luau (Edit). State lives in _G.WFP; cleanup: _G.WFP.Clean().
-- Demo profile = the plan's tour (3,620 coins, the Ink AK / Burst / Pistol / Grenade owned, 196 / 38 / 61 / 17 kills).
local RS = game:GetService("ReplicatedStorage")
local SG = game:GetService("StarterGui")
local LC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController

if _G.WFP ~= nil and _G.WFP.Clean ~= nil then
	pcall(_G.WFP.Clean)
end

local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fr = F.new()
local Binder = fr:Require(LC.Screens.WeaponsScreenFinal)

local draft = SG.UI.Drafts.WeaponsScreen_Import
local gui = draft:Clone()
gui.Name = "WFPreview_WeaponsScreen"
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 60
local scaler = gui:FindFirstChild("Scaler")
if scaler ~= nil then
	scaler:Destroy() -- (Edit runs no scripts; the binder sizes its own clones)
end
gui.Parent = SG

local ItemCatalog = fr:Require(RS.Shared.Config.ItemCatalog)
local WeaponConfig = fr:Require(RS.Shared.Config.WeaponConfig)
local SubWeaponConfig = fr:Require(RS.Shared.Config.SubWeaponConfig)
local subs = SubWeaponConfig.Subs or SubWeaponConfig.Weapons or SubWeaponConfig
local ctx = {
	Catalog = ItemCatalog.Items,
	Skins = ItemCatalog.Skins,
	Weapons = WeaponConfig.Weapons,
	Stats = { Weapons = WeaponConfig.Weapons, Subs = subs, HeadMultiplier = 1.75, MaxInk = 100 },
	WeaponStats = fr:Require(LC.WeaponStats),
	Passives = fr:Require(RS.Shared.Config.PassiveConfig),
	Rarity = fr:Require(RS.Shared.Config.Rarity),
	Crates = fr:Require(RS.Shared.Config.CrateConfig).ById,
	Bundles = fr:Require(RS.Shared.Config.BundleCatalog).Bundles,
	SpecialConfig = fr:Require(RS.Shared.Config.SpecialConfig),
}

-- a few owned Ink AK skins (whatever the catalog has), the plan's demo kills
local akSkins = { Default = true }
local n = 0
for id, skin in ItemCatalog.Skins do
	if type(skin) == "table" and skin.ItemId == "InkAK" and n < 4 then
		akSkins[id] = true
		n += 1
	end
end
local data = {
	Coins = 3620,
	Level = 12,
	Owned = { InkAK = akSkins, InkBurstRifle = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } },
	Loadouts = { { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} } },
	Selected = 1,
	Passives = {},
	Seen = {},
	SkinByGun = {},
	WeaponKills = { InkAK = 196, InkBurstRifle = 38, InkPistol = 61, InkGrenade = 17, TidalSlam = 9, InkTempest = 4 },
}

local log = {}
local function rec(name)
	return function(...)
		local parts = {}
		for _, v in { ... } do
			table.insert(parts, if type(v) == "table" then "{" .. tostring(v.ItemId or v[1] or "") .. "}" else tostring(v))
		end
		table.insert(log, name .. "(" .. table.concat(parts, ", ") .. ")")
	end
end
local actions = {
	Equip = rec("Equip"),
	Buy = rec("Buy"),
	SelectLoadout = rec("SelectLoadout"),
	SetPassives = rec("SetPassives"),
	MarkSeen = rec("MarkSeen"),
	Bundle = rec("Bundle"),
	Soon = rec("Soon"),
	WearSkin = rec("WearSkin"),
	Preview = rec("Preview"),
	Back = rec("Back"),
}

local ok, binder = pcall(Binder.new, gui, ctx, actions)
if not ok then
	gui:Destroy()
	return "BIND FAILED: " .. tostring(binder)
end
binder:Refresh({ Data = data, Loadout = data.Loadouts[1], Purchase = { Phase = "Idle" } })
binder:SetCurrency(data.Coins, 0)
binder:Step(0)

_G.WFP = {
	Gui = gui,
	Binder = binder,
	Data = data,
	Ctx = ctx,
	Log = log,
	Step = function(seconds, dt)
		local t = 0
		local d = dt or 1 / 60
		while t < seconds - 1e-6 do
			binder:Step(math.min(d, seconds - t))
			t += d
		end
	end,
	Clean = function()
		pcall(function()
			binder:Destroy()
		end)
		gui:Destroy()
		_G.WFP = nil
	end,
}
local insp = binder:Inspect()
local cards = {}
for _, c in insp.Cards do
	table.insert(cards, c.Id .. (if c.Selected then "*" else "") .. (if c.Locked then "(L " .. c.Price .. ")" else "") .. " " .. c.Lvl)
end
return "bound: mode " .. insp.Mode .. " tab " .. insp.Tab .. " item " .. tostring(insp.Item) .. " | " .. table.concat(cards, ", ")
	.. " | name " .. insp.Name .. " kills " .. insp.Kills .. " | side B" .. tostring(insp.Side.Buy) .. " S" .. tostring(insp.Side.Skins)
	.. " P" .. tostring(insp.Side.Passives) .. " | coins " .. insp.Coins .. " | layout " .. tostring(insp.Layout)
