-- Dump Drafts.InventoryScreen_Final's tree (inv-import): every instance with its class and, for GuiObjects, the box in
-- its parent's design px (left, top, w x h; from Scale x the parent's design size), Rotation, Visible, the image key,
-- ImageColor3 / ImageTransparency / ScaleType where they are not the defaults. Lays nothing out (pure property maths).
local gui = game.StarterGui.UI.Drafts.InventoryScreen_Final
local DESIGN = { Final = { 1920, 1080 }, Background = { 1920, 1080 }, Board = { 1920, 1080 }, Templates = { 1920, 1080 } }
local size = {} -- inst -> { w, h } in design px
local out = {}
local function walk(inst, depth, pw, ph)
	local line = string.rep("  ", depth) .. inst.Name .. "  " .. inst.ClassName
	local w, h = pw, ph
	if inst:IsA("GuiObject") then
		local s, p = inst.Size, inst.Position
		w, h = s.X.Scale * pw + s.X.Offset, s.Y.Scale * ph + s.Y.Offset
		if DESIGN[inst.Name] and depth <= 2 then
			w, h = DESIGN[inst.Name][1], DESIGN[inst.Name][2]
		end
		local cx, cy = p.X.Scale * pw + p.X.Offset, p.Y.Scale * ph + p.Y.Offset
		line ..= string.format(" [%.2f, %.2f, %.2f x %.2f]", cx - w / 2, cy - h / 2, w, h)
		if inst.Rotation ~= 0 then line ..= string.format(" rot %.2f", inst.Rotation) end
		if not inst.Visible then line ..= " HIDDEN" end
		if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			if inst.Image ~= "" then line ..= " " .. inst.Image:gsub("rbxassetid://", "id ") end
			if inst.ImageColor3 ~= Color3.new(1, 1, 1) then line ..= " tint #" .. inst.ImageColor3:ToHex() end
			if inst.ImageTransparency ~= 0 then line ..= string.format(" imgT %.2f", inst.ImageTransparency) end
			if inst.ScaleType ~= Enum.ScaleType.Stretch then line ..= " " .. inst.ScaleType.Name end
		end
		if inst:IsA("TextLabel") then
			line ..= string.format(" %q", inst.Text)
			if inst.TextXAlignment ~= Enum.TextXAlignment.Center then line ..= " " .. inst.TextXAlignment.Name end
			if inst.TextColor3 ~= Color3.new(1, 1, 1) then line ..= " #" .. inst.TextColor3:ToHex() end
		end
		if inst:IsA("Frame") and inst.BackgroundTransparency < 1 then
			line ..= " bg #" .. inst.BackgroundColor3:ToHex()
		end
	elseif inst:IsA("UIStroke") then
		line ..= string.format(" %.0f px #%s", inst.Thickness, inst.Color:ToHex())
	end
	table.insert(out, line)
	for _, c in inst:GetChildren() do
		walk(c, depth + 1, w, h)
	end
end
walk(gui.Final, 0, 1920, 1080)
return table.concat(out, "\n")
