--!strict
--[[
	Equip frame v2: runtime template builder (helper B, 2026-10-14; reference/equip_frame_v2/PLAN.md §3, §10.3, §11).

	Clones StarterGui.UI.Drafts.EquipScreen_Import (Figma 840:146) to StarterGui.UI.Drafts.EquipScreen_V2.
	- Every Figma part and name is kept as imported (they are the binder contract): no rename, no regrouping.
	- Attributes: Version = "EquipV2", Note, TouchNote; DesignWidth / DesignHeight stay (checked 1920 / 1080).
	- ScreenGui settings equal to the live StarterGui.UI.EquipScreen (read only here): IgnoreGuiInset true,
	  ResetOnSpawn false, ZIndexBehavior Sibling, DisplayOrder 0, Enabled false, ScreenInsets DeviceSafeInsets.
	- Phone layout (the gui under 500 px tall): TouchPosition / TouchSize (UDim2) on the Board's top-level parts, and
	  TouchSpacing (design px between tile centres) on Choices. EquipController.EquipViewV2 applies them; children
	  follow their parents (everything is Scale). Checked by phone_probe.lua.
	- Asserts every GuiObject's AnchorPoint is 0.5, 0.5. The parenting runs inside one ChangeHistory recording.

	Refuses when Drafts.EquipScreen_V2 already exists. To rebuild, set REBUILD = true: the old copy is renamed
	EquipScreen_V2_old, the new one is built and verified, then _old is destroyed (restored if verification fails).
	Returns a report string.
]]

local REBUILD = false

local W, H = 1920, 1080
local SOURCE, TARGET, OLD = "EquipScreen_Import", "EquipScreen_V2", "EquipScreen_V2_old"
local VERSION = "EquipV2"
local NOTE = "Equip frame v2 from Figma 840:146 (reference/equip_frame_v2/PLAN.md); bound by EquipController.EquipViewV2"
local TOUCH_NOTE = "Phones (gui under 500 px tall): the Board children's TouchPosition / TouchSize (UDim2), Choices"
	.. " TouchSpacing (design px between tile centres), applied by EquipViewV2"
	.. " (reference/equip_frame_v2/build/helperB/phone_probe.lua checks them)."

local SETTINGS: { [string]: any } = {
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 0,
	Enabled = false,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
}

-- Phone layout in design px (centre x, centre y, width, height) on the 1920x1080 board. On the iPhone SE (667x375)
-- 1 design px = 375 / 1080 screen px, so 128 px tiles / slots (44 screen px) become 166.4 (58 px). The centre column
-- (header, slots, tab, tiles, Save / Spawn) ends above design y 615 even with the buttons' 44 px hit areas, so it
-- clears the death card (from y 690 in x 600-1440), also when Roblox's 58 px top bar shrinks the board (from y ~619).
local STEP = 142 * 1.3 -- 184.6: slot and tile centres
local SLOT_Y, TAB_Y, ROW_Y, BUTTON_Y = 177, 277.1, 378, 540
local function slotX(i: number): number
	return 960 + (i - 2.5) * STEP
end

type Spec = { X: number, Y: number, W: number, H: number }
local TOUCH: { [string]: Spec } = {
	Header = { X = 960, Y = 43, W = 612, H = 66 }, -- 0.88 x, higher; centred on 960
	Slot1 = { X = slotX(1), Y = SLOT_Y, W = 166.4, H = 166.4 }, -- 1.3 x
	Slot2 = { X = slotX(2), Y = SLOT_Y, W = 166.4, H = 166.4 },
	Slot3 = { X = slotX(3), Y = SLOT_Y, W = 166.4, H = 166.4 },
	Slot4 = { X = slotX(4), Y = SLOT_Y, W = 166.4, H = 166.4 },
	Outline = { X = slotX(1) + 0.4, Y = SLOT_Y, W = 189.8, H = 195 }, -- 1.3 x, on slot 1 (the binder slides it)
	Tab = { X = slotX(1), Y = TAB_Y, W = 166.4, H = 31.2 }, -- 1.3 x, just under slot 1 (moves with the ring)
	SkipTag = { X = slotX(2), Y = TAB_Y, W = 192, H = 31.2 }, -- 1.2 x, so it never meets the Tab one slot away
	Choices = { X = 960, Y = ROW_Y, W = 696 * 1.3, H = 128 * 1.3 }, -- tiles 1.3 x (166.4), TouchSpacing below
	QuickLoadouts = { X = 250, Y = 520, W = 374 * 1.18, H = 572 * 1.18 }, -- 1.18 x: cards stay >= 44 px under the top bar
	SaveBtn = { X = 960 - 179 * 1.2, Y = BUTTON_Y, W = 330.3 * 1.2, H = 71.8 * 1.2 }, -- 1.2 x, under the tiles
	SpawnBtn = { X = 960 + 179 * 1.2, Y = BUTTON_Y, W = 330.3 * 1.2, H = 71.8 * 1.2 }, -- join only
	BackBtn = { X = 250, Y = 1000, W = 220 * 1.2, H = 64 * 1.2 }, -- join only, bottom left
}
local CHOICES_SPACING = STEP

local function scaled(x: number, y: number): UDim2
	return UDim2.fromScale(x / W, y / H)
end

-- every descendant as "path ClassName", sorted (the name contract the binder relies on)
local function shape(root: Instance): { string }
	local list: { string } = {}
	local function visit(object: Instance, path: string)
		for _, child in object:GetChildren() do
			local p = path .. "/" .. child.Name
			table.insert(list, p .. " " .. child.ClassName)
			visit(child, p)
		end
	end
	visit(root, "")
	table.sort(list)
	return list
end

local function settingsOff(gui: ScreenGui, against: ScreenGui?): { string }
	local off: { string } = {}
	for prop, want in SETTINGS do
		local have = (gui :: any)[prop]
		if have ~= want then
			table.insert(off, prop .. "=" .. tostring(have) .. " (want " .. tostring(want) .. ")")
		end
		if against ~= nil and (against :: any)[prop] ~= want then
			table.insert(off, "live " .. prop .. "=" .. tostring((against :: any)[prop]) .. " (want " .. tostring(want) .. ")")
		end
	end
	table.sort(off)
	return off
end

local function verify(gui: ScreenGui, source: ScreenGui, live: ScreenGui?): (boolean, { string })
	local lines: { string } = {}
	local ok = true
	local a, b = shape(source), shape(gui)
	local same = #a == #b
	if same then
		for i = 1, #a do
			if a[i] ~= b[i] then
				same = false
				table.insert(lines, "first difference: " .. a[i] .. " vs " .. b[i])
				break
			end
		end
	end
	ok = ok and same
	local parts, off = 0, 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			parts += 1
			if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				off += 1
			end
		end
	end
	ok = ok and off == 0
	table.insert(lines, string.format("parts: %d GuiObjects, %d descendants (source %d); names and classes identical: %s",
		parts, #b, #a, tostring(same)))
	table.insert(lines, "anchors off 0.5,0.5: " .. off)
	local settings = settingsOff(gui, live)
	ok = ok and #settings == 0
	table.insert(lines, "ScreenGui settings vs live EquipScreen: " .. (if #settings == 0 then "equal" else table.concat(settings, "; ")))
	local attrs = gui:GetAttribute("Version") == VERSION and gui:GetAttribute("Note") == NOTE
		and gui:GetAttribute("DesignWidth") == W and gui:GetAttribute("DesignHeight") == H
	ok = ok and attrs
	table.insert(lines, "attributes Version / Note / DesignWidth / DesignHeight: " .. (if attrs then "ok" else "WRONG"))
	local board = (gui :: any).Screen.Board
	local touched, missing = 0, {}
	for name in TOUCH do
		local part = board:FindFirstChild(name)
		if part ~= nil and typeof(part:GetAttribute("TouchPosition")) == "UDim2" and typeof(part:GetAttribute("TouchSize")) == "UDim2" then
			touched += 1
		else
			table.insert(missing, name)
		end
	end
	ok = ok and #missing == 0 and board.Choices:GetAttribute("TouchSpacing") == CHOICES_SPACING
	table.insert(lines, string.format("Touch* on %d top-level parts%s; Choices.TouchSpacing %s", touched,
		if #missing > 0 then " (MISSING " .. table.concat(missing, ", ") .. ")" else "",
		tostring(board.Choices:GetAttribute("TouchSpacing"))))
	return ok, lines
end

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI ~= nil, "no StarterGui.UI")
local drafts = UI:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
local source = drafts:FindFirstChild(SOURCE)
assert(source ~= nil and source:IsA("ScreenGui"), "no Drafts." .. SOURCE)
local liveGui = UI:FindFirstChild("EquipScreen")
local live: ScreenGui? = if liveGui ~= nil and liveGui:IsA("ScreenGui") then liveGui else nil
assert(live ~= nil, "no live StarterGui.UI.EquipScreen to compare the settings with")
local existing = drafts:FindFirstChild(TARGET)
if existing ~= nil and not REBUILD then
	return "refused: Drafts." .. TARGET .. " already exists (set REBUILD = true to rebuild through " .. OLD .. ")"
end
assert(drafts:FindFirstChild(OLD) == nil, "Drafts." .. OLD .. " exists: finish or undo the last rebuild first")
assert(source:GetAttribute("DesignWidth") == W and source:GetAttribute("DesignHeight") == H, "the draft is not 1920x1080")

-- build outside the DataModel
local gui = source:Clone() :: ScreenGui
gui.Name = TARGET
for prop, value in SETTINGS do
	(gui :: any)[prop] = value
end
gui:SetAttribute("Version", VERSION)
gui:SetAttribute("Note", NOTE)
gui:SetAttribute("TouchNote", TOUCH_NOTE)
local board = (gui :: any).Screen.Board
for name, spec in TOUCH do
	local part = board:FindFirstChild(name)
	assert(part ~= nil and part:IsA("GuiObject"), "Board." .. name .. " is missing")
	part:SetAttribute("TouchPosition", scaled(spec.X, spec.Y))
	part:SetAttribute("TouchSize", scaled(spec.W, spec.H))
end
board.Choices:SetAttribute("TouchSpacing", CHOICES_SPACING)

local recording = ChangeHistoryService:TryBeginRecording("Equip v2 template")
local parented, parentError = pcall(function()
	if existing ~= nil then
		existing.Name = OLD
	end
	gui.Parent = drafts
end)
if recording then
	ChangeHistoryService:FinishRecording(recording,
		if parented then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not parented then
	gui:Destroy()
	if existing ~= nil then
		existing.Name = TARGET
	end
	error(parentError)
end

local ok, lines = verify(gui, source, live)
local tail = ""
local cleanup = ChangeHistoryService:TryBeginRecording(if ok then "Equip v2 template verified" else "Equip v2 template refused")
local cleaned, cleanError = pcall(function()
	if ok then
		if existing ~= nil then
			existing:Destroy()
			tail = "; old copy destroyed"
		end
	else
		gui:Destroy()
		if existing ~= nil then
			existing.Name = TARGET
			tail = "; old copy restored"
		end
	end
end)
if cleanup then
	ChangeHistoryService:FinishRecording(cleanup,
		if cleaned then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(cleaned, cleanError)
local untouched: { string } = {}
if ok then
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") and TOUCH[child.Name] == nil then
			table.insert(untouched, child.Name)
		end
	end
end
return string.format("%s %s (recording %s)%s\n%s\nno Touch* (hidden template parts): %s",
	if ok then "built" else "FAILED, removed", "StarterGui.UI.Drafts." .. TARGET, tostring(recording), tail,
	table.concat(lines, "\n"), table.concat(untouched, ", "))
