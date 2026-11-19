-- (2026-10-18, user: "Remove the "Spawn" button within the Deathscreen that I made, and replace it with the "Spawn"
-- button from the lobby") Swaps the InkShot death screen's SpawnButton (the Figma face: Face / Label / Shine / KeyCap)
-- for a copy of the lobby's SpawnBtn (StarterGui.UI.LobbyScreen.Screen.SpawnBtn: Blob {Bubble1-6, Body, Rim, Swirls,
-- Shine}, Title, Keycap), in place on the live StarterGui.UI.SplattedScreen.
--   * A copy of the screen as it was is parked first as Drafts.SplattedScreen_InkShotFigmaSpawn (the rollback).
--   * Name kept (SpawnButton), same ZIndex, centred where the old one was, the lobby's aspect (2.204), 300 design px wide.
--   * Title -> Label, Keycap -> KeyCap (the binder's names); the key cap on SPAWN's left end (PLAN D10), the corner
--     number (today's Seconds) moved over at the top right (PLAN D2).
--   * Every jelly picture gets a "Grey" child (the same picture in grey, art/spawn_grey) that the binder fades out once
--     SPAWN can be pressed (PLAN D3).
-- Run through the checksum loader (serve.py on this folder). Refuses to run twice.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ui = game:GetService("StarterGui"):FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
local live = ui:FindFirstChild("SplattedScreen")
assert(live ~= nil and live:GetAttribute("Layout") == "InkShot", "UI.SplattedScreen is not the InkShot death screen")
assert(drafts:FindFirstChild("SplattedScreen_InkShotFigmaSpawn") == nil, "Drafts.SplattedScreen_InkShotFigmaSpawn already exists")
local card = live.Screen.Board.SplatCard
local old = card:FindFirstChild("SpawnButton")
assert(old ~= nil and old:FindFirstChild("Face") ~= nil and old:FindFirstChild("Blob") == nil, "SpawnButton is not the Figma one")
local lobbyButton = ui.LobbyScreen.Screen:FindFirstChild("SpawnBtn")
assert(lobbyButton ~= nil and lobbyButton:FindFirstChild("Blob") ~= nil, "no lobby SpawnBtn")

local GREY = {
	Body = "rbxassetid://109941820514060",
	Rim = "rbxassetid://124861695589093",
	Swirls = "rbxassetid://115924923418625",
	Shine = "rbxassetid://134347139975557",
	Bubble1 = "rbxassetid://102456444908609",
	Bubble2 = "rbxassetid://105266827628851",
	Bubble3 = "rbxassetid://87516837299070",
	Bubble4 = "rbxassetid://103675433922940",
	Bubble5 = "rbxassetid://103675433922940",
	Bubble6 = "rbxassetid://103675433922940",
}
local CARD_W, CARD_H = 821, 411 -- SplatCard DesignW / DesignH
local WIDTH = 300 -- design px
local ASPECT = 2.2040302753448486 -- the lobby button's
local HEIGHT = WIDTH / ASPECT
local CENTRE_Y_PX = 929 - 578 -- design px from the card's top (the old face's centre was 939; up 10 to clear the border)

local function build()
	-- the rollback copy
	local parked = live:Clone()
	parked.Name = "SplattedScreen_InkShotFigmaSpawn"
	parked.Enabled = false
	parked:SetAttribute("Note", "(2026-10-18) The InkShot death screen with the Figma SPAWN face, parked when the lobby SPAWN button replaced it. SplattedScreenV2 still binds it (Face mode). reference/deathscreen_inkshot/build/CHANGES.md")

	local seconds = old:FindFirstChild("Seconds") :: TextLabel
	local oldW, oldH = old.Size.X.Scale * CARD_W, old.Size.Y.Scale * CARD_H
	local oldCentre = Vector2.new(old.Position.X.Scale * CARD_W, old.Position.Y.Scale * CARD_H)
	-- the number's centre and size in design px (kept where it was, 10 px higher with the button)
	local secPx = Vector2.new(oldCentre.X + (seconds.Position.X.Scale - 0.5) * oldW, oldCentre.Y + (seconds.Position.Y.Scale - 0.5) * oldH - 6)
	local secSize = Vector2.new(seconds.Size.X.Scale * oldW, seconds.Size.Y.Scale * oldH)

	local button = lobbyButton:Clone()
	button.Name = "SpawnButton"
	for _, d in button:GetDescendants() do
		if d:IsA("UIScale") then
			d:Destroy() -- runtime scales never belong in a template
		end
	end
	local aspect = button:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect then
		aspect:Destroy() -- the card is laid out in its board's 16:9: plain scale keeps the lobby's shape
	end
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(oldCentre.X / CARD_W, CENTRE_Y_PX / CARD_H)
	button.Size = UDim2.fromScale(WIDTH / CARD_W, HEIGHT / CARD_H)
	button.ZIndex = old.ZIndex
	button.Rotation = 0
	button.AutoButtonColor = false
	button.Selectable = false
	local centre = Vector2.new(oldCentre.X, CENTRE_Y_PX)

	local title = button:FindFirstChild("Title")
	title.Name = "Label"
	local keyCap = button:FindFirstChild("Keycap")
	keyCap.Name = "KeyCap"
	keyCap.Position = UDim2.fromScale(0.03, 0.58) -- SPAWN's left end (PLAN D10), clear of the top-left bubbles
	keyCap.Rotation = -8
	keyCap.Visible = false
	keyCap.ZIndex = 5
	local key = keyCap:FindFirstChild("Key") :: TextLabel
	key.Text = "SPACE"

	seconds.Parent = button
	seconds.Position = UDim2.fromScale(0.5 + (secPx.X - centre.X) / WIDTH, 0.5 + (secPx.Y - centre.Y) / HEIGHT)
	seconds.Size = UDim2.fromScale(secSize.X / WIDTH, secSize.Y / HEIGHT)
	seconds.ZIndex = 4

	-- the grey look while SPAWN waits: a grey copy over each jelly picture
	local blob = button:FindFirstChild("Blob")
	for name, image in GREY do
		local part = blob:FindFirstChild(name)
		assert(part ~= nil and part:IsA("ImageLabel"), "Blob." .. name .. " missing")
		local grey = Instance.new("ImageLabel")
		grey.Name = "Grey"
		grey.AnchorPoint = Vector2.new(0.5, 0.5)
		grey.Position = UDim2.fromScale(0.5, 0.5)
		grey.Size = UDim2.fromScale(1, 1)
		grey.BackgroundTransparency = 1
		grey.Image = image
		grey.ScaleType = part.ScaleType
		grey.ZIndex = part.ZIndex
		grey.Parent = part
	end
	button:SetAttribute("Note", "(2026-10-18) The lobby's SPAWN button (LobbyScreen.Screen.SpawnBtn), copied: grey while it waits (Blob.*.Grey fade out), lime once it can be pressed; breathes, bubbles float, drips while hovered, a shine every 2 s, as in the lobby (SplattedScreenV2 Jelly mode)")
	button:SetAttribute("From", "StarterGui.UI.LobbyScreen.Screen.SpawnBtn")

	-- anchors
	local off = {}
	for _, d in button:GetDescendants() do
		if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
			table.insert(off, d:GetFullName())
		end
	end
	assert(#off == 0, "anchors not 0.5: " .. table.concat(off, ", "))
	return parked, button
end

local recording = ChangeHistoryService:TryBeginRecording("Death screen: the lobby SPAWN button")
local ok, parked, button = pcall(build)
if ok then
	parked.Parent = drafts
	old:Destroy()
	button.Parent = card
end
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, parked)
local count = 0
for _ in button:GetDescendants() do
	count += 1
end
return string.format("SpawnButton replaced: %d descendants, pos %s size %s; parked %s", count, tostring(button.Position), tostring(button.Size), parked:GetFullName())
