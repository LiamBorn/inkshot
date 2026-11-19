--[[
	template_crates.lua — builds StarterGui.UI.Drafts.LobbyMinimal.CrateOpenScreen (Lobby Minimal, lm-crates,
	2026-10-29; reference/lobby_minimal/build/crates/CHANGES.md). Run once in Edit, after MinimalKit and
	CrateController.CrateOpenScreen / CrateOpenModel are pushed. Refuses to overwrite: rename an old copy "_old" first.

	CrateOpenScreen (ScreenGui, Version "CrateMinimal", Enabled false)
	  Minimal (Kit.screen) > Scrim, Canvas [Fit] > Shell (Kit.shell: Top { Back, Title, Currency }, Divider, Content, Foot)
	  Shell.Content > Tap (full-content TextButton: tap anywhere = next), Build { Crate [Pose], Line }, Cards,
	                  Line (summary, RichText), Row { Again [Row.Left], Done }, SkipRow { Skip },
	                  Templates (hidden) { Card { Edge, Ring, Pose, Down { Mark }, Up [Flip] { Rarity { Dot, Label },
	                  Picture, Name, Gun, New, Dupe { Label, Coin, Amount } } } }
	Every GuiObject anchored 0.5, 0.5 (asserted). Layout = CrateOpenScreen.layout / placeCard ("Desktop", 5 cards).
]]
local CHS = game:GetService("ChangeHistoryService")
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local Kit = F:Require(Client.UI.MinimalKit)
local Screen = F:Require(Client.Controllers.CrateController.CrateOpenScreen)
local Model = F:Require(Client.Controllers.CrateController.CrateOpenModel)

local ui = game.StarterGui:FindFirstChild("UI")
assert(ui, "StarterGui.UI missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts, "StarterGui.UI.Drafts missing")
local folder = drafts:FindFirstChild("LobbyMinimal")
if folder ~= nil and folder:FindFirstChild("CrateOpenScreen") then
	error("Drafts.LobbyMinimal.CrateOpenScreen exists: rename it CrateOpenScreen_old first", 0)
end

local gui = Instance.new("ScreenGui")
gui.Name = "CrateOpenScreen"
gui.Enabled = false
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui:SetAttribute("Version", Screen.Version)
gui:SetAttribute("Design", "Minimal")
gui:SetAttribute("Note", "Lobby Minimal crate frame (lm-crates 2026-10-29): CrateController.CrateOpenScreen binds it")

local s = Kit.screen(gui)
local shell = Kit.shell(s.Canvas, {
	Title = "Koi Crate ×5",
	Hints = {
		{ Keys = { "Backspace" }, Pad = { "B" }, Label = "Skip" },
		{ Keys = { "Space" }, Pad = { "A" }, Label = "Next" },
	},
})
local content = shell.Content

-- tap anywhere = next (under everything else in the content)
local tap = Kit.make("TextButton", { Name = "Tap", Text = "", Selectable = false, ZIndex = 1 }, content)
Kit.place(tap, 0, 0, 1792, 832)

local build = Kit.make("Frame", { Name = "Build", ZIndex = 2 }, content)
Kit.place(build, 0, 0, 1792, 832)
local crate = Kit.image(build, { Name = "Crate", Image = Model.crateIcon("KoiCrate"), X = 656, Y = 159, W = 480, H = 305 })
crate.ZIndex = 2
Kit.make("UIScale", { Name = "Pose" }, crate)
local buildLine = Kit.text(build, { Name = "Line", Text = "Opening 5 Koi Crates", Role = "Body", Color = "T2", AlignX = "Center", X = 0, Y = 496, W = 1792, H = 24 })
buildLine.ZIndex = 2

local cards = Kit.make("Frame", { Name = "Cards", ZIndex = 2 }, content)
Kit.place(cards, 0, 0, 1792, 832)

local line = Kit.text(content, { Name = "Line", Text = "5 opened", Role = "Body", Color = "T2", AlignX = "Center", X = 0, Y = 580, W = 1792, H = 24 })
line.RichText = true
line.ZIndex = 3

local row = Kit.make("Frame", { Name = "Row", ZIndex = 3 }, content)
Kit.place(row, 0, 640, 1792, 56)
local again = Kit.button(row, { Name = "Again", Kind = "Secondary", Text = "Open ×2", X = 658, Y = 4, W = 220, H = 48 })
local againRow = again:FindFirstChild("Row")
local left = Kit.make("TextLabel", {
	Name = "Left",
	Text = "2 left",
	TextSize = 15,
	AutomaticSize = Enum.AutomaticSize.X,
	Size = UDim2.new(0, 0, 1, 0),
	LayoutOrder = 5,
}, againRow)
left.FontFace = Kit.Style.font("Medium")
left.TextColor3 = Kit.Style.Color.T3
local done = Kit.button(row, { Name = "Done", Kind = "Primary", Text = "Done", X = 894, Y = 0, W = 240, H = 56 })

local skipRow = Kit.make("Frame", { Name = "SkipRow", ZIndex = 3 }, content)
Kit.place(skipRow, 0, 640, 1792, 56)
Kit.button(skipRow, { Name = "Skip", Kind = "Ghost", Text = "Skip", IconRight = "arrow", X = 836, Y = 4, W = 120, H = 48 })

-- the card the binder copies (one per item)
local templates = Kit.make("Frame", { Name = "Templates", Visible = false }, content)
Kit.place(templates, 0, 0, 1792, 832)
local card = Kit.card(templates, { Name = "Card", X = 0, Y = 0, W = 296, H = 400, Rarity = "Common" })
card.Active = false
local down = Kit.make("Frame", { Name = "Down" }, card)
Kit.place(down, 0, 0, 296, 400)
Kit.icon(down, { Name = "Mark", Icon = "crate", Size = 36, Color = "T3", X = 130, Y = 182 })
local up = Kit.make("Frame", { Name = "Up" }, card)
Kit.place(up, 0, 0, 296, 400)
Kit.make("UIScale", { Name = "Flip" }, up)
local rarity = Kit.make("Frame", { Name = "Rarity" }, up)
Kit.place(rarity, 24, 24, 248, 16)
local dot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = Kit.Style.rarity("Common") }, rarity)
Kit.place(dot, 0, 4, 8, 8)
Kit.corner(dot, 999)
Kit.text(rarity, { Name = "Label", Text = "COMMON", Role = "Label", Color = Kit.Style.rarity("Common"), X = 16, Y = 0, W = 232, H = 16 })
local picture = Kit.make("Frame", { Name = "Picture" }, up)
Kit.place(picture, 24, 56, 248, 180)
Kit.text(up, { Name = "Name", Text = "River Stone", Role = "H3", X = 24, Y = 256, W = 248, H = 29 })
Kit.text(up, { Name = "Gun", Text = "Ink Pistol", Role = "Small", Color = "T2", X = 24, Y = 290, W = 248, H = 20 })
local new = Kit.chip(up, { Name = "New", Text = "New", Color = "T1", X = 24, Y = 350, W = 52, H = 26 })
local dupe = Kit.make("Frame", { Name = "Dupe" }, up)
Kit.place(dupe, 24, 350, 248, 26)
Kit.text(dupe, { Name = "Label", Text = "Duplicate", Role = "Small", Color = "T2", X = 0, Y = 0, W = 74, H = 26 })
Kit.image(dupe, { Name = "Coin", Image = Kit.Coin, X = 80, Y = 3, W = 20, H = 20 })
Kit.text(dupe, { Name = "Amount", Text = "+2,500", Role = "Number", Color = "Coin", X = 106, Y = 0, W = 142, H = 26 })
dupe.Visible = false
new.Visible = true

-- the shared layout code (the binder runs the same functions)
local refs, shellRefs = Screen.refs(gui)
local L = Screen.layout(refs, shellRefs, "Desktop", 5, true)
Screen.placeCard(Screen.cardRefs(card), { X = 0, Y = 0, W = 296, H = 400 }, L.Dims, false)

-- every GuiObject anchored 0.5, 0.5
local bad = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(bad, d:GetFullName())
	end
end
assert(#bad == 0, "anchors not 0.5: " .. table.concat(bad, ", "))

local recording = CHS:TryBeginRecording("Lobby Minimal: CrateOpenScreen draft")
local ok, err = pcall(function()
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "LobbyMinimal"
		folder.Parent = drafts
	end
	gui.Parent = folder
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
local n = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") then
		n += 1
	end
end
return string.format("built %s: %d GuiObjects", gui:GetFullName(), n)
