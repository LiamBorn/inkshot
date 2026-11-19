--[[
	make_list.lua — the GameplayHUDScreen's WeaponPanel becomes a list of all the guns (WIP place, 2026-10-08, user
	request with a reference image: every gun listed with its key on the right, the one in hand highlighted by the dark
	plate with its name underneath). Run in Studio (Edit). Builds the new panel off-screen and swaps it in only when
	everything succeeded; the single-gun panel goes to StarterGui.UI.Drafts.Backups as WeaponPanel_Single.

	WeaponPanel (320 x 318, right edge on the KeyBar's, bottom 14 px above it)
	  Highlight     320 x 102, moved by GameplayScreen to the slot in hand
	    Plate       the design's dark plate (Rectangle 9754, its 102 x 320 picture turned -90)
	    GunName     the gun's name (FredokaOne), under the gun
	  Slot1-3       320 x 102 each, 6 px apart
	    Gun         the gun's sketch (GameplayScreen / WeaponIcon)
	    Key         the slot's key ("1" - "3"; KeyHints per device), right of the gun
	Every GuiObject is centre-anchored.
]]

local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local screen = UI.GameplayHUDScreen.Screen
local old = screen.WeaponPanel
assert(old:FindFirstChild("Slot1") == nil, "WeaponPanel is already a list")
local backups = UI.Drafts.Backups
assert(backups:FindFirstChild("WeaponPanel_Single") == nil, "a WeaponPanel_Single backup exists")

local W, H = 1920, 1080
local PW, SH, GAP = 320, 102, 6
local PH = SH * 3 + GAP * 2
local BAR_TOP = 989 -- KeyBar's top (design px)
local BOTTOM = BAR_TOP - 14
local TOP = BOTTOM - PH
local CX = 1884 - PW / 2 -- right edge on the plate's / bar's

local function centred(part: GuiObject)
	part.AnchorPoint = Vector2.new(0.5, 0.5)
end

local function setLabel(label: Instance, text: string)
	for _, child in label:GetChildren() do
		if child:IsA("TextLabel") then
			child.Text = text
			child.TextXAlignment = Enum.TextXAlignment.Center
		end
	end
end

local panel = Instance.new("Frame")
panel.Name = "WeaponPanel"
panel.BackgroundTransparency = 1
panel.BorderSizePixel = 0
centred(panel)
panel.Position = UDim2.fromScale(CX / W, (TOP + PH / 2) / H)
panel.Size = UDim2.fromScale(PW / W, PH / H)
panel.ZIndex = 1
local ratio = Instance.new("UIAspectRatioConstraint")
ratio.AspectRatio = PW / PH
ratio.Parent = panel
panel:SetAttribute("DX", CX - PW / 2)
panel:SetAttribute("DY", TOP)
panel:SetAttribute("DW", PW)
panel:SetAttribute("DH", PH)
panel:SetAttribute(
	"Note",
	"2026-10-08 (user request + reference image): every gun listed (Slot1-3: Gun sketch + Key), the one in hand white and full size with the dark plate (Highlight) behind it and its name underneath, the others faded and smaller. GameplayScreen moves Highlight. PC / console; touch keeps the Loadout slot row"
)

local highlight = Instance.new("Frame")
highlight.Name = "Highlight"
highlight.BackgroundTransparency = 1
highlight.BorderSizePixel = 0
centred(highlight)
highlight.Size = UDim2.fromScale(1, SH / PH)
highlight.Position = UDim2.fromScale(0.5, (SH / 2) / PH)
highlight.ZIndex = 1
highlight.Parent = panel
local plate = old.Plate:Clone()
plate.Position = UDim2.fromScale(0.5, 0.5)
plate.Size = UDim2.fromScale(SH / PW, PW / SH)
plate.ZIndex = 1
plate.Parent = highlight
local gunName = old.GunName:Clone()
gunName.Position = UDim2.fromScale(0.55, 0.83)
gunName.Size = UDim2.fromScale(0.66, 0.27)
gunName.ZIndex = 3
setLabel(gunName, "Ink AK")
gunName.Parent = highlight

for index = 1, 3 do
	local slot = Instance.new("Frame")
	slot.Name = "Slot" .. index
	slot.BackgroundTransparency = 1
	slot.BorderSizePixel = 0
	centred(slot)
	slot.Size = UDim2.fromScale(1, SH / PH)
	slot.Position = UDim2.fromScale(0.5, (SH / 2 + (index - 1) * (SH + GAP)) / PH)
	slot.ZIndex = 2
	local gun = Instance.new("Frame")
	gun.Name = "Gun"
	gun.BackgroundTransparency = 1
	gun.BorderSizePixel = 0
	centred(gun)
	gun.Position = UDim2.fromScale(0.55, 0.4)
	gun.Size = UDim2.fromScale(0.62, 0.62)
	gun.ZIndex = 2
	gun.Parent = slot
	local key = old.GunName:Clone()
	key.Name = "Key"
	key.Position = UDim2.fromScale(0.93, 0.4)
	key.Size = UDim2.fromScale(0.09, 0.3)
	key.ZIndex = 3
	setLabel(key, tostring(index))
	key.Parent = slot
	slot.Parent = panel
end

-- anchors
for _, d in panel:GetDescendants() do
	if d:IsA("GuiObject") then
		assert(d.AnchorPoint == Vector2.new(0.5, 0.5), d:GetFullName() .. " is not centre-anchored")
	end
end

-- swap
old.Name = "WeaponPanel_Single"
old.Parent = backups
panel.Parent = screen
return string.format("WeaponPanel list: (%d, %d)..(%d, %d); single panel -> %s", CX - PW / 2, TOP, CX + PW / 2, BOTTOM, old:GetFullName())
