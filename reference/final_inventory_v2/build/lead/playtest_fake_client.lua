-- FinalInventory PAGES lead: CLIENT execute_luau during a playtest (the client VM can't require / loadstring). Builds the
-- 80-thing test profile (= fake_full.lua) and hands it to the Inventory's DevBridge FakeData (InventoryController:SetFakeData).
-- Run again with CLEAR = true to go back to the server's view. Nothing here touches the save.
local CLEAR = false
local Players = game:GetService("Players")
local PS = Players.LocalPlayer:WaitForChild("PlayerScripts")
local ic = PS:FindFirstChild("InventoryController", true)
local bridge = ic and ic:FindFirstChild("DevBridge")
assert(bridge ~= nil and bridge:IsA("BindableFunction"), "no InventoryController.DevBridge")
if CLEAR then
	bridge:Invoke("FakeData", nil)
	return "fake data cleared"
end
local SKINS = {
	"InkPistol_PrimerGrey", "InkShotgun_TrafficCone", "InkBurstRifle_BrickRed", "InkAK_Chalk", "InkAK_DripStripes",
	"InkSniper_CheckerTag", "InkPistol_Stencil", "InkShotgun_BubbleLetters", "InkRPG_HazardTape", "InkBurstRifle_ThrowUp",
	"InkAK_Wildstyle", "InkSniper_Masterpiece", "InkPistol_CabinetBlack", "InkAK_ButtonBlue", "InkShotgun_JoystickRed",
	"InkSniper_TokenGold", "InkBurstRifle_Scanline", "InkAK_PixelCamo", "InkRPG_GridRunner", "InkShotgun_NeonTube",
	"InkPistol_HoloChip", "InkSniper_Synthwave", "InkAK_HiScore", "InkBurstRifle_Overclock", "InkPistol_MoonDust",
	"InkShotgun_NightSky", "InkAK_CometGrey", "InkRPG_Satellite", "InkBurstRifle_Starfield", "InkSniper_OrbitRings",
	"InkPistol_Aurora", "InkAK_Meteorite", "InkShotgun_GildedComet", "InkPistol_Supernova", "InkSniper_Nebula",
	"InkAK_EventHorizon", "InkPistol_RiverStone", "InkShotgun_Bamboo", "InkAK_RicePaper", "InkRPG_InkWash",
	"InkBurstRifle_CherryBlossom", "InkSniper_Tide", "InkPistol_PaperLantern", "InkAK_TidePool", "InkShotgun_Lotus",
	"InkSniper_GoldenCarp", "InkAK_KoiPond", "InkBurstRifle_DragonGate", "InkAK_Koi", "InkPistol_Koi",
}
local TITLES = {
	"FreshInk", "BubblegumPop", "FrostGlint", "TidalWave", "ToxicOoze", "Inferno", "GoldVolt", "Glitch", "HoloFoil",
	"CosmicOrbit", "NebulaDrift", "HighRoller", "RoyalFireworks", "GoldRush", "FangCrest", "BloodMoon", "Eclipse",
	"Hexfire", "VoidShards", "AcidSplat", "SwampGas", "StormVortex", "ShadowAura",
}
local now = os.time()
local fake = {
	Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 },
	Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
	Boosts = {},
	Skins = {},
	SkinByGun = { InkAK = "InkAK_Wildstyle", InkBurstRifle = "InkBurstRifle_ThrowUp" },
	Titles = {},
	EquippedTitle = "TidalWave",
	Seen = {},
}
for i, id in SKINS do
	fake.Skins[id] = { SkinId = id, ItemId = string.match(id, "^[^_]+"), AcquiredAt = now - (i - 1) * 3600 }
	if i > 8 then
		fake.Seen["Skin:" .. id] = true
	end
end
for i, id in TITLES do
	fake.Titles[id] = true
	if i > 3 then
		fake.Seen["Title:" .. id] = true
	end
end
local r = bridge:Invoke("FakeData", fake)
local b = r and r.Binder
return "fake data set: " .. tostring(b and b.Design) .. " page " .. tostring(b and b.Page) .. "/" .. tostring(b and b.Pages)
