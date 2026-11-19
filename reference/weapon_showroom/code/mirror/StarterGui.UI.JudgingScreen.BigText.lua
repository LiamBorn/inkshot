-- BigText — image-based digits for text larger than Roblox's 100px glyph cap.
-- Glyphs are Fredoka Bold exported from Figma at 150px with an 8px black outline, split into a
-- white "Line" silhouette (fill + outline) and a white "Fill" layer. All outlines are drawn under
-- all fills, like Figma's merged text stroke, and both layers tint through ImageColor3.
--
--   local BigText = require(path.to.BigText)
--   BigText.Set(container, "71.4%")          lay out the glyphs inside container
--   container:SetAttribute("Text", "71.4%")  same thing at runtime (BigTextBinder listens)
--
-- Container attributes: Text, FillColor, LineColor (Color3), Align ("Center" | "Left" | "Right"),
-- DesignSize (font px at 1920x1080, default 150), DW/DH (container size in design px).
-- Supported characters: 0-9 . % ?   (others are skipped). "?" was rendered from Fredoka Bold to the
-- same metrics (reference/judging/make_glyphs.py) for the judge's "??.?%".
-- Set reuses the glyph ImageLabels, so text that changes every frame (the judge's shuffle) does not
-- churn instances.

local BigText = {}

local SIZE, LINE_H = 150, 182 -- metrics below are for 150px, line height 182px
local G = {
	["0"] = {adv = 85, ox = -7, oy = 31, w = 99, h = 128, fill = "rbxassetid://105714387236478", line = "rbxassetid://94200017240311"},
	["1"] = {adv = 57, ox = -8, oy = 33, w = 70, h = 124, fill = "rbxassetid://77344076680337", line = "rbxassetid://91523896650352"},
	["2"] = {adv = 85, ox = -7, oy = 31, w = 100, h = 126, fill = "rbxassetid://100892382893903", line = "rbxassetid://121271720847853"},
	["3"] = {adv = 85, ox = -7, oy = 31, w = 99, h = 128, fill = "rbxassetid://79876402708026", line = "rbxassetid://91013409485432"},
	["4"] = {adv = 83, ox = -9, oy = 32, w = 97, h = 125, fill = "rbxassetid://123536534389690", line = "rbxassetid://88191463656937"},
	["5"] = {adv = 74, ox = -9, oy = 33, w = 90, h = 126, fill = "rbxassetid://86091577328204", line = "rbxassetid://87240677343759"},
	["6"] = {adv = 79, ox = -7, oy = 33, w = 93, h = 126, fill = "rbxassetid://124760893777565", line = "rbxassetid://103816248845428"},
	["7"] = {adv = 79, ox = -9, oy = 33, w = 96, h = 124, fill = "rbxassetid://86186624016553", line = "rbxassetid://128337302750946"},
	["8"] = {adv = 82, ox = -7, oy = 31, w = 96, h = 128, fill = "rbxassetid://99199741681087", line = "rbxassetid://121536310255282"},
	["9"] = {adv = 79, ox = -7, oy = 31, w = 93, h = 126, fill = "rbxassetid://112471098201516", line = "rbxassetid://123054171498650"},
	["."] = {adv = 33, ox = -7, oy = 109, w = 47, h = 48, fill = "rbxassetid://86964081540743", line = "rbxassetid://74467829688657"},
	["%"] = {adv = 117, ox = -5, oy = 26, w = 127, h = 135, fill = "rbxassetid://82065603792807", line = "rbxassetid://84859170247829"},
	["?"] = {adv = 71, ox = -8, oy = 30, w = 86, h = 126, fill = "rbxassetid://83830212485306", line = "rbxassetid://92741740251709"},
}
BigText.Glyphs = G

local function layer(container, name, z)
	local f = container:FindFirstChild(name)
	if not f then
		f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = container
	end
	f.ZIndex = z
	return f
end

function BigText.Set(container, text)
	text = tostring(text)
	container:SetAttribute("Text", text)
	local W = container:GetAttribute("DW") or 1
	local H = container:GetAttribute("DH") or 1
	local align = container:GetAttribute("Align") or "Center"
	local k = (container:GetAttribute("DesignSize") or SIZE) / SIZE

	local glyphs, total = {}, 0
	for ch in string.gmatch(text, ".") do
		local g = G[ch]
		if g then
			table.insert(glyphs, g)
			total += g.adv
		end
	end
	if total * k > W then k = W / total end -- shrink to fit, like TextScaled

	local width = total * k
	local x0 = align == "Left" and 0 or align == "Right" and (W - width) or (W - width) / 2
	local y0 = (H - LINE_H * k) / 2
	local layers = {
		{layer(container, "Outline", 1), "line", container:GetAttribute("LineColor") or Color3.new(0, 0, 0)},
		{layer(container, "Fill", 2), "fill", container:GetAttribute("FillColor") or Color3.new(1, 1, 1)},
	}
	for _, L in ipairs(layers) do
		local pen = 0
		for i, g in ipairs(glyphs) do
			local img = L[1]:FindFirstChild("Glyph" .. i)
			if not img then
				img = Instance.new("ImageLabel")
				img.Name = "Glyph" .. i
				img.BackgroundTransparency = 1
				img.Parent = L[1]
			end
			img.Image = g[L[2]]
			img.ImageColor3 = L[3]
			img.Position = UDim2.fromScale((x0 + (pen + g.ox) * k) / W, (y0 + g.oy * k) / H)
			img.Size = UDim2.fromScale(g.w * k / W, g.h * k / H)
			pen += g.adv
		end
		for _, c in ipairs(L[1]:GetChildren()) do
			local n = tonumber(string.match(c.Name, "^Glyph(%d+)$"))
			if not n or n > #glyphs then c:Destroy() end
		end
	end
end

-- recolour without rebuilding
function BigText.SetColors(container, fill, line)
	if fill then
		container:SetAttribute("FillColor", fill)
		for _, i in ipairs(container.Fill:GetChildren()) do i.ImageColor3 = fill end
	end
	if line then
		container:SetAttribute("LineColor", line)
		for _, i in ipairs(container.Outline:GetChildren()) do i.ImageColor3 = line end
	end
end

-- fade every glyph (0 = opaque, 1 = invisible)
function BigText.SetTransparency(container, transparency)
	for _, name in ipairs({"Outline", "Fill"}) do
		local f = container:FindFirstChild(name)
		if f then
			for _, i in ipairs(f:GetChildren()) do
				if i:IsA("ImageLabel") then i.ImageTransparency = transparency end
			end
		end
	end
end

return BigText
