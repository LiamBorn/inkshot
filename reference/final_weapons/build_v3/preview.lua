-- (2026-11-10) Edit-mode preview of Drafts.WeaponsScreen_V4 with the live binder (fresh-required): a non-Archivable copy of
-- UI.WeaponsScreen with the draft's Final in it, bound with a test profile (4 owned guns, the rest locked), intro played.
-- _G.WFP = { Gui, Binder, Step(seconds), Clean() }. Clean it before a playtest.
local function sum(src) local h = 0 for i = 1, #src do h = (h * 31 + string.byte(src, i)) % 4294967296 end return h end
local RS = game:GetService("ReplicatedStorage")
local SG = game:GetService("StarterGui")
local LC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local src = LC.Screens.WeaponsScreenFinal.Source
if _G.WFP ~= nil and _G.WFP.Clean ~= nil then pcall(_G.WFP.Clean) end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local fr = F.new()
local Binder = fr:Require(LC.Screens.WeaponsScreenFinal)
local gui = SG.UI.WeaponsScreen:Clone()
gui.Name = "WFPreview_WeaponsScreen"
gui.Archivable = false
gui.Enabled = true
gui.DisplayOrder = 60
local scaler = gui:FindFirstChild("Scaler")
if scaler then scaler:Destroy() end
local draft = SG.UI.Drafts:FindFirstChild("WeaponsScreen_V4")
if draft ~= nil then
	gui.Final:Destroy()
	draft.Final:Clone().Parent = gui
end
gui.Parent = SG
local ItemCatalog = fr:Require(RS.Shared.Config.ItemCatalog)
local WeaponConfig = fr:Require(RS.Shared.Config.WeaponConfig)
local SubWeaponConfig = fr:Require(RS.Shared.Config.SubWeaponConfig)
local subs = SubWeaponConfig.Subs or SubWeaponConfig.Weapons or SubWeaponConfig
local ctx = {
	Catalog = ItemCatalog.Items, Skins = ItemCatalog.Skins, Weapons = WeaponConfig.Weapons,
	Stats = { Weapons = WeaponConfig.Weapons, Subs = subs, HeadMultiplier = 1.75, MaxInk = 100 },
	WeaponStats = fr:Require(LC.WeaponStats), Passives = fr:Require(RS.Shared.Config.PassiveConfig),
	Rarity = fr:Require(RS.Shared.Config.Rarity), Crates = fr:Require(RS.Shared.Config.CrateConfig).ById,
	Bundles = fr:Require(RS.Shared.Config.BundleCatalog).Bundles, SpecialConfig = fr:Require(RS.Shared.Config.SpecialConfig),
}
local data = {
	Coins = 3620, Gems = 77, Level = 12,
	Owned = { InkAK = { Default = true }, InkBurstRifle = { Default = true }, InkPistol = { Default = true }, InkGrenade = { Default = true } },
	Loadouts = { { Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade", Special = "TidalSlam", Skins = {} } },
	Selected = 1, Passives = {}, Seen = {}, SkinByGun = {}, Favorites = { InkAK = true },
	WeaponKills = { InkAK = 196, InkBurstRifle = 38, InkPistol = 61, InkGrenade = 17, TidalSlam = 9, InkTempest = 4 },
}
local log = {}
local function rec(name) return function(...) table.insert(log, name) end end
local actions = { Equip = rec("Equip"), Buy = rec("Buy"), SelectLoadout = rec("SelectLoadout"), SetPassives = rec("SetPassives"), MarkSeen = rec("MarkSeen"), Bundle = rec("Bundle"), Soon = rec("Soon"), WearSkin = rec("WearSkin"), Preview = rec("Preview"), Back = rec("Back"), Favorite = rec("Favorite") }
local binder = Binder.new(gui, ctx, actions)
binder:Refresh({ Data = data, Loadout = data.Loadouts[1], Purchase = { Phase = "Idle" } })
binder:SetCurrency(data.Coins, data.Gems)
binder:PlayIntro()
_G.WFP = { Gui = gui, Binder = binder, Data = data, Ctx = ctx, Log = log,
	Step = function(seconds, dt) local t = 0 local d = dt or 1 / 60 while t < seconds - 1e-6 do binder:Step(math.min(d, seconds - t)) t += d end end,
	Clean = function() pcall(function() binder:Destroy() end) gui:Destroy() _G.WFP = nil end,
}
_G.WFP.Step(2.5)
local s = binder:Inspect()
local cards = {}
for _, c in gui.Final.Board.Grid:GetChildren() do
	if string.sub(c.Name, 1, 5) == "Card_" then
		local n = c:FindFirstChild("Name")
		local t = c:FindFirstChild("Texture")
		table.insert(cards, c.Name .. "=" .. (n and (n.Text .. "/" .. n.TextColor3:ToHex() .. "/" .. string.format("%.1f", n.Rotation)) or "-") .. (t and ("/" .. t.ImageColor3:ToHex()) or ""))
	end
end
return "binder " .. #src .. " " .. sum(src) .. " | mode " .. tostring(s.Mode) .. " | cards " .. table.concat(cards, ", ")
