-- FinalInventory lead: Edit-viewport preview of the real template bound to IC.InventoryScreenFinal (FreshRequire).
-- Builds a non-Archivable Folder "InvLeadPreview" in StarterGui holding a clone of Drafts.InventoryScreen_Final
-- (DisplayOrder 1000), binds it, plays the open on a fixed clock and drives it to MOMENT; leave it for screen_capture,
-- then run again with MOMENT = "cleanup". Set MOMENT before pasting into execute_luau.
local MOMENT = "rest" -- "rest" | "hover" | "popup" | "contents" | "use" | "cleanup"
local SG = game:GetService("StarterGui")
local old = SG:FindFirstChild("InvLeadPreview")
if old then
	old:Destroy()
end
if MOMENT == "cleanup" then
	return "cleaned"
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local IC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local Final = F:Require(IC.InventoryScreenFinal)
local folder = Instance.new("Folder")
folder.Name = "InvLeadPreview"
folder.Archivable = false
local gui = game.StarterGui.UI.Drafts.InventoryScreen_Final:Clone()
gui.Name = "InventoryScreen"
gui.Enabled = true
gui.DisplayOrder = 1000
gui:SetAttribute("Look", "Final")
for _, name in { "Screen", "Minimal" } do
	local f = Instance.new("Frame")
	f.Name = name
	f.Visible = false
	f.Parent = gui
end
gui.Parent = folder
folder.Parent = SG
local noop = function() end
local b = Final.bind(gui, { Back = noop, Open = noop, Use = noop, Seen = noop })
local function step(total)
	local t = 0
	while t < total - 1e-9 do
		b:Step(1 / 60)
		t += 1 / 60
	end
end
b:SetState({
	Crates = { CosmicVault = 12, KoiCrate = 7, NeonArcade = 3, StreetPaint = 1 },
	Consumables = { XpBoost = 2, CoinBoost = 5, QuestReroll = 1 },
	Coins = 143879,
	Gems = 0,
	Now = os.time(),
	OwnedSkins = {},
	New = {},
})
b:PlayEntrance()
b:Step(0)
step(1.0)
if MOMENT == "hover" then
	b:_hover("Card_KoiCrate", true)
	step(0.3)
elseif MOMENT == "popup" or MOMENT == "contents" then
	b:_press("Card_KoiCrate")
	step(0.7)
	if MOMENT == "contents" then
		b:_press("Contents")
		step(0.7)
	end
elseif MOMENT == "use" then
	b:_press("Card_XpBoost")
	step(0.7)
end
local i = b:Inspect()
return string.format("%s: Mode=%s Canvas=%sx%s Cards=%d Popup.Open=%s Moment=%s Abs=%s", MOMENT, tostring(i.Mode),
	tostring(i.Canvas and i.Canvas.W), tostring(i.Canvas and i.Canvas.H), #i.Cards, tostring(i.Popup and i.Popup.Open),
	tostring(i.Moment), tostring(gui.AbsoluteSize))
