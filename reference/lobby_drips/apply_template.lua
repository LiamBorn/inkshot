--!nocheck
-- Lobby plate drips (2026-10-05): each bottom plate of StarterGui.UI.LobbyScreen (GAMEMODES, SPAWN, PASS)
-- gets its two bottom droplets as separate pictures, Drip1 (left) and Drip2 (right), behind its Plate art;
-- the Plate art becomes the same picture without them; and the plate gets DripStyle = "Ooze", so UiFx drips
-- the droplets while it is hovered / selected (DripMath.Ooze). All anchors 0.5, 0.5 (UiFx re-expresses the
-- drips top-anchored at runtime). Checks everything first and refuses to run twice or on unexpected art.
-- Undo: rollback_template.lua.
local CHS = game:GetService("ChangeHistoryService")
local plates = game.StarterGui.UI.LobbyScreen.Screen.BottomPlates
-- per plate: its design rect, the live art, the art without the droplets, and the droplets
-- { name, image, x, y, w, h } in design px from the plate's top-left (Figma Group 367, exported at 2x)
local SPEC = {
	OrangePlate = {
		rect = { 396, 872, 355, 174 },
		old = "rbxassetid://132291729845612",
		new = "rbxassetid://119276754036954",
		drips = {
			{ "Drip1", "rbxassetid://89656146933831", 52, 133, 34, 40 },
			{ "Drip2", "rbxassetid://114849517067418", 250, 139, 30, 35 },
		},
	},
	LimePlate = {
		rect = { 757, 862, 401, 185.5 },
		old = "rbxassetid://120166179812716",
		new = "rbxassetid://109943828845699",
		drips = {
			{ "Drip1", "rbxassetid://123665284243723", 66, 146, 33, 40 },
			{ "Drip2", "rbxassetid://117940882854195", 269, 146, 33, 40 },
		},
	},
	PurplePlate = {
		rect = { 1169, 885, 352, 161 },
		old = "rbxassetid://85691217590469",
		new = "rbxassetid://117199994293615",
		drips = {
			{ "Drip1", "rbxassetid://104650450036499", 48, 119, 34, 40 },
			{ "Drip2", "rbxassetid://129096221082579", 257, 126, 30, 35 },
		},
	},
}
for name, spec in SPEC do
	local plate = plates:FindFirstChild(name)
	assert(plate ~= nil and plate:IsA("ImageButton"), name .. " is missing")
	local art = plate:FindFirstChild("Plate")
	assert(art ~= nil and art:IsA("ImageLabel"), name .. ".Plate is missing")
	assert(art.Image == spec.old, name .. ".Plate has unexpected art " .. art.Image)
	for _, d in spec.drips do
		assert(plate:FindFirstChild(d[1]) == nil, name .. "." .. d[1] .. " already exists")
	end
	assert(plate:GetAttribute("DX") == spec.rect[1] and plate:GetAttribute("DY") == spec.rect[2], name .. " is not at its design rect")
end
local recording = CHS:TryBeginRecording("Lobby plate drips")
for name, spec in SPEC do
	local plate = plates[name]
	local art = plate.Plate
	local w, h = spec.rect[3], spec.rect[4]
	for _, d in spec.drips do
		local x, y, dw, dh = d[3], d[4], d[5], d[6]
		local image = Instance.new("ImageLabel")
		image.Name = d[1]
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Image = d[2]
		image.ScaleType = Enum.ScaleType.Stretch
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale((x + dw / 2) / w, (y + dh / 2) / h)
		image.Size = UDim2.fromScale(dw / w, dh / h)
		image.ZIndex = art.ZIndex - 1 -- behind the plate art: the top of the drop tucks under the body
		image.Active = false
		image:SetAttribute("DX", spec.rect[1] + x)
		image:SetAttribute("DY", spec.rect[2] + y)
		image:SetAttribute("DW", dw)
		image:SetAttribute("DH", dh)
		image.Parent = plate
	end
	art.Image = spec.new
	plate:SetAttribute("DripStyle", "Ooze")
end
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return "lobby plate drips applied"
