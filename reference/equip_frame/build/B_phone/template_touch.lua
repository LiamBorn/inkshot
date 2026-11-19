-- (B_phone, 2026-10-13) The Equip frame's phone layout: TouchPosition / TouchSize / TouchHidden attributes on
-- StarterGui.UI.Drafts.EquipScreen (or the live StarterGui.UI.EquipScreen), applied by EquipView when the screen is under
-- 500 px tall (LobbyScreen.Hud.PhoneHeight). Design px on the 1920x1080 board. Positions, sizes, names and anchors of the
-- parts are NOT changed (attributes only). One ChangeHistory step. Re-runnable (overwrites the same attributes).
-- Pass `true` to the returned function to REMOVE the attributes again (rollback). `target` (a holder with a "Screen"
-- child, e.g. the layout probe's copy) gets the attributes instead of the template, without a ChangeHistory step.
--
-- Phone layout (design px), chosen so the frame clears the death card (SplattedScreen.SplatCard, its drawn top at
-- 703 design px without a top bar and ~625 with Roblox's 58 px top bar on a phone) and the quick loadouts never meet a tile:
--   top row y 30: Header 620x54 at x 760 | Category 680x54 at x 1430      (the Description line hidden)
--   slots 166 (x1.3) at y 200, 250 apart, centred on x 1110; names 1.45 x 0.28 of the slot
--   tiles 213 (x1.3) at y 484, 270 apart, centred on x 1110; names 260 x 47 (wider than the tile)
--   quick loadouts 350x850 at (205, 485): cards 350x155; checks kept square
--   SPAWN at (1110, 830) under the tiles; BACK 460x128 at (250, 1000)
return function(remove: boolean?, target: Instance?)
	local ChangeHistoryService = game:GetService("ChangeHistoryService")
	local UI = game.StarterGui.UI
	local gui = target or UI:FindFirstChild("EquipScreen") or UI.Drafts:FindFirstChild("EquipScreen")
	assert(gui, "no EquipScreen template")
	local board = gui.Screen.Board
	local W, H = 1920, 1080
	local function P(x, y)
		return UDim2.fromScale(x / W, y / H)
	end
	local C = 1110 -- the phone layout's centre column (the quick loadouts take the left)
	local plan = {} -- { object, attribute, value }
	local function set(object, name, value)
		assert(object, "missing part for " .. name)
		table.insert(plan, { object, name, value })
	end
	set(board.Header, "TouchPosition", P(760, 30))
	set(board.Header, "TouchSize", P(620, 54))
	for i = 1, 4 do
		local slot = board["Slot" .. i]
		set(slot, "TouchPosition", P(C + (i - 2.5) * 250, 200))
		set(slot, "TouchSize", P(166, 166))
		set(slot.ItemName, "TouchSize", UDim2.fromScale(1.45, 0.28))
	end
	set(board.Outline, "TouchPosition", P(C - 1.5 * 250, 200)) -- (the binder puts it on the active slot)
	set(board.Outline, "TouchSize", P(197, 197))
	set(board.Category, "TouchPosition", P(1430, 30))
	set(board.Category, "TouchSize", P(680, 54))
	set(board.Description, "TouchHidden", true)
	set(board.Choices, "TouchPosition", P(C, 484))
	set(board.Choices, "TouchSize", P(1400, 230))
	set(board.Choices, "TouchSpacing", 270)
	set(board.Choices.Tile, "TouchSize", UDim2.fromScale(213 / 1400, 213 / 230))
	set(board.Choices.Tile.Face.ItemName, "TouchSize", UDim2.fromScale(260 / 213, 0.22))
	set(board.QuickLoadouts, "TouchPosition", P(205, 485))
	set(board.QuickLoadouts, "TouchSize", P(350, 850))
	for i = 1, 4 do
		set(board.QuickLoadouts["Loadout" .. i].Face.Check, "TouchSize", UDim2.fromScale(0.16, 0.36))
	end
	set(board.SpawnBtn, "TouchPosition", P(C, 830))
	set(board.BackBtn, "TouchPosition", P(250, 1000))
	set(board.BackBtn, "TouchSize", P(460, 128))
	set(gui, "TouchNote", "Phones (< 500 px tall): the parts' TouchPosition / TouchSize / TouchHidden, applied by EquipView (reference/equip_frame/build/B_phone/NOTES.md).")

	if target ~= nil then
		for _, item in plan do
			item[1]:SetAttribute(item[2], if remove then nil else item[3])
		end
		return "set on " .. target:GetFullName()
	end
	local recording = ChangeHistoryService:TryBeginRecording(if remove then "EquipScreen phone layout removed" else "EquipScreen phone layout")
	local ok, err = pcall(function()
		for _, item in plan do
			item[1]:SetAttribute(item[2], if remove then nil else item[3])
		end
	end)
	if recording then
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	if not ok then
		error(err)
	end
	-- anchors stay 0.5, 0.5
	local off = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			off += 1
		end
	end
	return string.format("%s %d attributes on %s (recording %s); anchors off 0.5: %d", if remove then "removed" else "set", #plan, gui:GetFullName(), tostring(recording), off)
end
