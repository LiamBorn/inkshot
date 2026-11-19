--!strict
--[[
	Equip frame v2: Edit-mode preview of the phone layout (helper B, 2026-10-14), for ONE screen_capture.

	An unsaved, non-archivable copy of StarterGui.UI.Drafts.EquipScreen_V2 goes in StarterGui as EquipScreen_V2_PhonePreview
	(DisplayOrder 1000, Enabled), with every Board child at its TouchPosition / TouchSize, the Scaler's stroke math
	applied for the viewport (Edit mode runs no scripts), the images given up to 3 s to load, and a red outline where
	the death screen's card sits at respawn (x 600-1440, y 696-1060 design px). The layout is all Scale, so the
	viewport shows the same geometry a phone gets, only larger.
	It destroys itself 25 s after it shows; call again with `true` to destroy it at once. Returns a report.
]]

return function(destroyNow: boolean?): string
	local StarterGui = game:GetService("StarterGui")
	local NAME = "EquipScreen_V2_PhonePreview"
	local old = StarterGui:FindFirstChild(NAME)
	if old ~= nil then
		old:Destroy()
	end
	if destroyNow then
		return "preview destroyed: " .. tostring(old ~= nil)
	end
	local template = StarterGui.UI.Drafts:FindFirstChild("EquipScreen_V2")
	assert(template ~= nil, "no StarterGui.UI.Drafts.EquipScreen_V2")
	local gui = template:Clone() :: ScreenGui
	gui.Name = NAME
	gui.Archivable = false
	gui.DisplayOrder = 1000
	gui.Enabled = true
	local scaler = gui:FindFirstChild("Scaler")
	if scaler ~= nil then
		scaler:Destroy()
	end
	local board = (gui :: any).Screen.Board
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") then
			local position, size = child:GetAttribute("TouchPosition"), child:GetAttribute("TouchSize")
			if typeof(position) == "UDim2" then
				child.Position = position
			end
			if typeof(size) == "UDim2" then
				child.Size = size
			end
			if child:GetAttribute("TouchHidden") == true then
				child.Visible = false
			end
		end
	end
	-- the death card's place at respawn
	local zone = Instance.new("Frame")
	zone.Name = "DeathCardZone"
	zone.AnchorPoint = Vector2.new(0.5, 0.5)
	zone.Position = UDim2.fromScale(1020 / 1920, 878 / 1080)
	zone.Size = UDim2.fromScale(840 / 1920, 364 / 1080)
	zone.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
	zone.BackgroundTransparency = 0.85
	zone.ZIndex = 50
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(255, 40, 40)
	edge.Thickness = 3
	edge.Parent = zone
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 0.2)
	label.BackgroundTransparency = 1
	label.Text = "death card at respawn (x 600-1440, y 696-1060)"
	label.TextColor3 = Color3.fromRGB(255, 90, 90)
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	label.ZIndex = 51
	label.Parent = zone
	zone.Parent = board
	-- (PreloadAsync blocked past the MCP timeout once: the viewport loads the images itself; wait up to 3 s for them)
	local images: { string } = {}
	for _, d in gui:GetDescendants() do
		if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
			table.insert(images, d.Image)
		end
	end
	gui.Parent = StarterGui
	task.delay(25, function()
		if gui.Parent ~= nil then
			gui:Destroy()
		end
	end)
	local ContentProvider = game:GetService("ContentProvider")
	local started = os.clock()
	local loaded = 0
	repeat
		task.wait(0.25)
		loaded = 0
		for _, id in images do
			if ContentProvider:GetAssetFetchStatus(id) == Enum.AssetFetchStatus.Success then
				loaded += 1
			end
		end
	until loaded == #images or os.clock() - started > 3
	local loadTime = os.clock() - started
	local s = gui.AbsoluteSize
	local f = math.min(s.X / 1920, s.Y / 1080)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") then
			d.Thickness = math.max((d:GetAttribute("BaseThickness") :: number) * f, 0.75)
		end
	end
	return string.format("preview %dx%d shown (factor %.3f, %d / %d images loaded after %.1f s); self-destroys 25 s after it showed",
		s.X, s.Y, f, loaded, #images, loadTime)
end
