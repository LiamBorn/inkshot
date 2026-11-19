-- FinalInventory PAGES lead: Edit-viewport preview of the real template bound to IC.InventoryScreenPages (FreshRequire).
-- Builds a non-Archivable Folder "InvPagesPreview" in StarterGui holding a clone of Drafts.InventoryScreen_Pages
-- (DisplayOrder 1000) with the 80-thing test profile (Flow.merge of lead/fake_full.lua's shape), plays the open on a
-- fixed clock and drives it to MOMENT; leave it for screen_capture, then run again with MOMENT = "cleanup".
-- Set MOMENT (and N for a smaller profile) before pasting into execute_luau. Edit only; nothing is saved.
local MOMENT = "rest" -- rest | hover | turn | page2 | page6 | crate | use | skin | title | phone | tablet | console | empty | cleanup
local SG = game:GetService("StarterGui")
local old = SG:FindFirstChild("InvPagesPreview")
if old then
	old:Destroy()
end
if MOMENT == "cleanup" then
	return "cleaned"
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local IC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local Pages = F:Require(IC.InventoryScreenPages)
local Flow = F:Require(IC.Flow)

-- the 80-thing profile (as lead/fake_full.lua): 4 crates, 3 consumables, 50 skins (newest first), 23 titles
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
if MOMENT == "empty" then
	fake = { Crates = {}, Consumables = {}, Boosts = {}, Skins = {}, SkinByGun = {}, Titles = {}, Seen = {} }
end
local synced = Flow.merge(Flow.readView({ Inventory = { Coins = 143879 }, Gems = 2400 }), fake)
local state = Flow.buildState(synced, { Now = now })

local folder = Instance.new("Folder")
folder.Name = "InvPagesPreview"
folder.Archivable = false
local gui = game.StarterGui.UI.Drafts.InventoryScreen_Pages:Clone()
gui.Name = "InventoryScreen"
gui.Enabled = true
gui.DisplayOrder = 1000
gui:SetAttribute("Look", "Pages")
for _, name in { "Screen", "Minimal", "Final" } do
	local f = Instance.new("Frame")
	f.Name = name
	f.Visible = false
	f.Parent = gui
end
gui.Parent = folder
folder.Parent = SG
local noop = function() end
local b = Pages.bind(gui, {
	Back = noop, Open = noop, Use = noop, Seen = noop, Equip = noop, Inspect = noop, Shop = noop, MarkNew = noop,
})
if MOMENT == "phone" then
	b:SetDevice("Touch")
	b:SetViewport(Vector2.new(844, 390))
elseif MOMENT == "tablet" then
	b:SetDevice("Touch")
	b:SetViewport(Vector2.new(1024, 768))
elseif MOMENT == "console" then
	b:SetDevice("Gamepad")
	b:SetViewport(Vector2.new(1920, 1080))
else
	b:SetViewport(Vector2.new(1920, 1080))
end
local function step(total)
	local t = 0
	while t < total - 1e-9 do
		b:Step(1 / 60)
		t += 1 / 60
	end
end
b:SetState(state)
b:PlayEntrance()
b:Step(0)
step(1.2)
local note = ""
if MOMENT == "hover" then
	b:_hover("Card_Crate:KoiCrate", true)
	step(0.12) -- the Selected look mid-pop (~1.5 % past)
	note = "hover +0.12 s"
elseif MOMENT == "turn" then
	b:_press("Next")
	step(0.15) -- mid-slide: the edge fades
	note = "mid-slide"
elseif MOMENT == "page2" then
	b:_press("Next")
	step(0.6)
elseif MOMENT == "page6" then
	b:_press("Prev") -- wraps to the last page
	step(0.6)
elseif MOMENT == "crate" then
	note = tostring(b:_press("Card_Crate:KoiCrate"))
	step(0.7)
elseif MOMENT == "use" then
	note = tostring(b:_press("Card_Use:CoinBoost"))
	step(0.7)
elseif MOMENT == "skin" then
	note = tostring(b:_press("Card_Skin:InkBurstRifle_DragonGate"))
	step(0.9)
elseif MOMENT == "title" then
	b:GoPage(6, true)
	step(0.2)
	note = tostring(b:_press("Card_Title:GoldVolt"))
	step(0.9)
end
local i = b:Inspect()
return string.format("%s %s: Mode=%s Page=%s/%s PerPage=%s Cards=%d Popup=%s Pager=%s Abs=%s", MOMENT, note,
	tostring(i.Mode), tostring(i.Page), tostring(i.Pages), tostring(i.PerPage), i.Cards and #i.Cards or -1,
	tostring(i.Popup and i.Popup.Open and i.Popup.Kind), tostring(i.Pager and i.Pager.Text), tostring(gui.AbsoluteSize))
