--!strict
--[[
	BigText — image-based digits for text larger than Roblox's 100 px glyph cap. A port of the designer's
	StarterGui.UI.JudgingScreen.BigText module into client code (same glyphs, metrics and layout; specs
	compare both on the same containers), plus Bind, which replaces the screen's BigTextBinder LocalScript.

	Glyphs are Fredoka Bold exported from Figma at 150 px with an 8 px black outline, split into a white
	"Line" silhouette (fill + outline) and a white "Fill" layer. All outlines are drawn under all fills,
	like Figma's merged text stroke, and both layers tint through ImageColor3.

	  BigText.Set(container, "71.4%")           lay out the glyphs inside container
	  container:SetAttribute("Text", "71.4%")   the same at runtime once the screen is bound (Bind)
	  BigText.SetColors(container, fill?, line?) recolour without rebuilding
	  BigText.SetTransparency(container, t)      fade every glyph (0 opaque .. 1 invisible)
	  BigText.Bind(root) -> () -> ()             re-lays out every container (attribute BigText = true) below
	                                             root when its "Text" attribute changes; returns a cleanup

	Container attributes (Keys.UiAttributes): Text, FillColor, LineColor (Color3), Align ("Center" |
	"Left" | "Right"), DesignSize (font px at 1920x1080, default 150), DW / DH (container size in design
	px). Supported characters: 0-9 . % ? (others are skipped). Set reuses the glyph ImageLabels, so text
	that changes every frame (the judge's shuffle) does not churn instances.
	Differences from the designer module: SetColors / SetTransparency skip a missing layer instead of
	erroring (before the first Set).
	Owner: Chat 30 (port; glyph art and metrics by the designer).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local ATTR = Keys.UiAttributes

export type Glyph = {
	adv: number,
	ox: number,
	oy: number,
	w: number,
	h: number,
	fill: string,
	line: string,
}

local SIZE, LINE_H = 150, 182 -- metrics below are for 150px, line height 182px

-- stylua: ignore
local G: { [string]: Glyph } = {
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
for _, glyph in G do
	table.freeze(glyph)
end
table.freeze(G)

local OUTLINE_LAYER = "Outline"
local FILL_LAYER = "Fill"

local BigText = {}

BigText.Glyphs = G
BigText.Size = SIZE
BigText.LineHeight = LINE_H

local function layer(container: Instance, name: string, z: number): Instance
	local found = container:FindFirstChild(name)
	local frame: GuiObject
	if found ~= nil and found:IsA("GuiObject") then
		frame = found
	else
		local created = Instance.new("Frame")
		created.Name = name
		created.BackgroundTransparency = 1
		created.Size = UDim2.fromScale(1, 1)
		created.Parent = container
		frame = created
	end
	frame.ZIndex = z
	return frame
end

local function numberAttribute(container: Instance, name: string, default: number): number
	local value = container:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function colorAttribute(container: Instance, name: string, default: Color3): Color3
	local value = container:GetAttribute(name)
	return if typeof(value) == "Color3" then value else default
end

function BigText.IsContainer(instance: Instance): boolean
	return instance:GetAttribute(ATTR.BigText) == true
end

function BigText.Set(container: Instance, value: any)
	local text = tostring(value)
	container:SetAttribute(ATTR.Text, text)
	local W = numberAttribute(container, ATTR.DW, 1)
	local H = numberAttribute(container, ATTR.DH, 1)
	local alignValue = container:GetAttribute(ATTR.Align)
	local align = if type(alignValue) == "string" then alignValue else "Center"
	local k = numberAttribute(container, ATTR.DesignSize, SIZE) / SIZE

	local glyphs: { Glyph } = {}
	local total = 0
	for ch in string.gmatch(text, ".") do
		local g = G[ch]
		if g then
			table.insert(glyphs, g)
			total += g.adv
		end
	end
	if total * k > W then
		k = W / total -- shrink to fit, like TextScaled
	end

	local width = total * k
	local x0 = if align == "Left" then 0 elseif align == "Right" then (W - width) else (W - width) / 2
	local y0 = (H - LINE_H * k) / 2
	local lineColor = colorAttribute(container, ATTR.LineColor, Color3.new(0, 0, 0))
	local fillColor = colorAttribute(container, ATTR.FillColor, Color3.new(1, 1, 1))
	local layers: { { Frame: Instance, Key: string, Color: Color3 } } = {
		{ Frame = layer(container, OUTLINE_LAYER, 1), Key = "line", Color = lineColor },
		{ Frame = layer(container, FILL_LAYER, 2), Key = "fill", Color = fillColor },
	}
	for _, L in layers do
		local pen = 0
		for i, g in glyphs do
			local found = L.Frame:FindFirstChild("Glyph" .. i)
			local img: ImageLabel
			if found ~= nil and found:IsA("ImageLabel") then
				img = found
			else
				img = Instance.new("ImageLabel")
				img.Name = "Glyph" .. i
				img.BackgroundTransparency = 1
				img.Parent = L.Frame
			end
			img.Image = if L.Key == "line" then g.line else g.fill
			img.ImageColor3 = L.Color
			img.Position = UDim2.fromScale((x0 + (pen + g.ox) * k) / W, (y0 + g.oy * k) / H)
			img.Size = UDim2.fromScale(g.w * k / W, g.h * k / H)
			pen += g.adv
		end
		for _, c in L.Frame:GetChildren() do
			local n = tonumber(string.match(c.Name, "^Glyph(%d+)$"))
			if not n or n > #glyphs then
				c:Destroy()
			end
		end
	end
end

-- Recolour without rebuilding.
function BigText.SetColors(container: Instance, fill: Color3?, line: Color3?)
	if fill then
		container:SetAttribute(ATTR.FillColor, fill)
		local frame = container:FindFirstChild(FILL_LAYER)
		if frame ~= nil then
			for _, child in frame:GetChildren() do
				if child:IsA("ImageLabel") then
					child.ImageColor3 = fill
				end
			end
		end
	end
	if line then
		container:SetAttribute(ATTR.LineColor, line)
		local frame = container:FindFirstChild(OUTLINE_LAYER)
		if frame ~= nil then
			for _, child in frame:GetChildren() do
				if child:IsA("ImageLabel") then
					child.ImageColor3 = line
				end
			end
		end
	end
end

-- Fade every glyph (0 = opaque, 1 = invisible).
function BigText.SetTransparency(container: Instance, transparency: number)
	for _, name in { OUTLINE_LAYER, FILL_LAYER } do
		local f = container:FindFirstChild(name)
		if f then
			for _, i in f:GetChildren() do
				if i:IsA("ImageLabel") then
					i.ImageTransparency = transparency
				end
			end
		end
	end
end

--[[
	Replaces the designer's BigTextBinder: every BigText container below `root` (now or later) re-lays
	out when its "Text" attribute changes. Returns a function that disconnects everything.
]]
function BigText.Bind(root: Instance): () -> ()
	local connections: { RBXScriptConnection } = {}
	local bound: { [Instance]: boolean } = {}
	local busy: { [Instance]: boolean } = {}
	local function layout(container: Instance)
		if busy[container] then
			return
		end
		busy[container] = true
		local value = container:GetAttribute(ATTR.Text)
		local ok, err = pcall(function(): string?
			BigText.Set(container, if value ~= nil then value else "")
			return nil
		end)
		busy[container] = nil
		if not ok then
			warn("[BigText] " .. tostring(err))
		end
	end
	local function bind(container: Instance)
		if bound[container] or not BigText.IsContainer(container) then
			return
		end
		bound[container] = true
		table.insert(
			connections,
			container:GetAttributeChangedSignal(ATTR.Text):Connect(function()
				layout(container)
			end)
		)
		-- A container that got its Text before it was bound (added at runtime, events deferred) and has no
		-- glyphs yet is laid out now; authored containers that already have their glyphs are left as they are.
		if container:GetAttribute(ATTR.Text) ~= nil and container:FindFirstChild(FILL_LAYER) == nil then
			layout(container)
		end
	end
	for _, descendant in root:GetDescendants() do
		bind(descendant)
	end
	table.insert(connections, root.DescendantAdded:Connect(bind))
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		table.clear(bound)
	end
end

return BigText
