-- preview_open.lua (lm-weapons): binds a non-Archivable copy of the live WeaponsScreen ScreenGui holding the draft
-- Minimal frame, in StarterGui (drawn in the Edit viewport), with the example profile; parks it in _G.WeaponsMinPreview
-- ({ B = binder, Gui = gui, View = view, Calls = calls }). ALWAYS run preview_close.lua afterwards.
local Http = game:GetService("HttpService")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local LC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local NAME = "WeaponsMinPreview"
local old = game.StarterGui:FindFirstChild(NAME)
if old then old:Destroy() end
local gui = game.StarterGui.UI.WeaponsScreen:Clone()
gui.Name = NAME
gui.Archivable = false
for _, d in gui:GetDescendants() do
	if d:IsA("LocalScript") then d:Destroy() end
end
local mini = game.StarterGui.UI.Drafts.LobbyMinimal.WeaponsScreen.Minimal:Clone()
mini.Parent = gui
gui.Enabled = true
gui.DisplayOrder = 100
gui.Parent = game.StarterGui
task.wait(0.1)
local Config = game.ReplicatedStorage.Shared.Config
local WeaponStats = F:Require(LC.WeaponStats)
local ItemCatalog = F:Require(Config.ItemCatalog)
local player = F:Require(Config.PlayerConfig)
local ctx = {
	Catalog = ItemCatalog.Items, Skins = ItemCatalog.Skins, Weapons = F:Require(Config.WeaponConfig).Weapons,
	Stats = { Weapons = F:Require(Config.WeaponConfig).Weapons, Subs = F:Require(Config.SubWeaponConfig).Subs, HeadMultiplier = 1.75,
		MaxInk = if type(player.Ink) == "table" then player.Ink.Max else 100 },
	WeaponStats = WeaponStats, Passives = F:Require(Config.PassiveConfig), Rarity = F:Require(Config.Rarity),
	Crates = F:Require(Config.CrateConfig).ById, Bundles = F:Require(Config.BundleCatalog).Bundles, SpecialConfig = F:Require(Config.SpecialConfig),
}
local calls = {}
local actions = {}
for _, name in { "Equip", "Buy", "SetPassives", "MarkSeen", "Bundle", "Soon", "Preview", "Back", "WearSkin" } do
	actions[name] = function(...) table.insert(calls, name .. " " .. Http:JSONEncode({ ... })) end
end
local loadoutT = { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} }
local data = { Coins = 2600, Owned = { InkAK = { Default = true, InkAK_RicePaper = true, InkAK_Chalk = true }, InkShotgun = { Default = true },
	InkPistol = { Default = true }, InkGrenade = { Default = true } }, Loadouts = { loadoutT }, Selected = 1,
	WeaponKills = { InkAK = 38, InkPistol = 163, InkShotgun = 12 }, Passives = { InkAK = { "QuickMag" } }, Seen = {} }
local view = { Data = data, Loadout = loadoutT, Purchase = { Phase = "Idle" } }
local b = F:Require(LC.Screens.WeaponsScreen).new(gui, ctx, actions)
b:Refresh(view)
b:SetCurrency(2600, 0)
b:PlayIntro()
for _ = 1, 60 do b:Step(1 / 30) end
_G.WeaponsMinPreview = { B = b, Gui = gui, View = view, Calls = calls }
return "preview bound: " .. tostring(gui.AbsoluteSize) .. " design=" .. tostring(b.Design) .. " mode=" .. b:Inspect().Mode .. " scale=" .. string.format("%.3f", b:Inspect().Scale)
