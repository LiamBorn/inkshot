-- FinalInventory lead: Edit-viewport preview of ONE item's pop-up on the real template + live binder (FreshRequire).
-- Builds the non-Archivable folder StarterGui.InvLeadPreview (DisplayOrder 1000), opens ITEM's pop-up at rest; then
-- screen_capture; run again with the next ITEM, and once with ITEM = "cleanup". (2026-11-05, the count under its picture)
local ITEM = "XpBoost" -- "KoiCrate" | "NeonArcade" | "StreetPaint" | "CosmicVault" | "XpBoost" | "CoinBoost" | "QuestReroll" | "cleanup"
local SG = game:GetService("StarterGui")
local old = SG:FindFirstChild("InvLeadPreview")
if old then
	old:Destroy()
end
if ITEM == "cleanup" then
	return "cleaned"
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local IC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local Final = F:Require(IC.InventoryScreenFinal)
local folder = Instance.new("Folder")
folder.Name = "InvLeadPreview"
folder.Archivable = false
local gui = game.StarterGui.UI.InventoryScreen:Clone()
gui.Enabled = true
gui.DisplayOrder = 1000
gui.Parent = folder
folder.Parent = SG
local noop = function() end
local b = Final.bind(gui, { Back = noop, Open = noop, Use = noop, Seen = noop })
b:SetDevice("Mouse")
b:SetState({
	Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 },
	Consumables = { XpBoost = 4, CoinBoost = 5, QuestReroll = 2 },
	Coins = 147600,
	Gems = 0,
	Now = os.time(),
	OwnedSkins = {},
	New = {},
})
b:PlayEntrance()
for _ = 1, 60 do
	b:Step(1 / 60)
end
b:OpenCard(ITEM)
for _ = 1, 90 do
	b:Step(1 / 60)
end
local P = gui.Final.Board.Popup
return string.format("%s: open=%s Art %s / %s | Owned %s", ITEM, tostring(b:IsCardOpen()), tostring(P.Art.Position), tostring(P.Art.Size), tostring(P.Owned.Position))
