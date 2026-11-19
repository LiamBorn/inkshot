--!strict
--[[
	Common — small helpers shared by the lobby screen binders: finding designer parts by path, writing
	the designer's label pairs (a Frame with "Text" + "Shadow" TextLabels), runtime labels in the designer
	style, transparent hit buttons over designer frames (grid slots), a "soon" wobble, the notice line,
	and the item names. Runtime additions only ever go into the PlayerGui clones (never the templates).
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Layout = require(script.Parent.Layout)
local UiFx = require(script.Parent.Parent.Parent.UI.UiFx)

local Common = {}

-- (Chat 38) the authored placement of everything fitTopbar moves (weak keys: clones come and go)
local authored: { [GuiObject]: { Position: UDim2, Size: UDim2 } } = setmetatable({}, { __mode = "k" }) :: any

--[[
	(Chat 38) Keeps a lobby screen clone clear of Roblox's top bar: the lobby screens ignore the GUI inset
	(full-screen art), so whatever would sit under the top GuiService:GetGuiInset() pixels moves down —
	the small top-anchored elements (`tops`: close / settings buttons, tabs, headers) just enough, or the
	whole content (`root`, the screen's "Screen" frame) when a big element reaches up there too (a tall
	panel on a phone): Layout.topbarPlan, from the authored layout, re-checked whenever the screen size
	changes. `insetTop` overrides the inset (specs). Returns a function that stops it.
]]
function Common.fitTopbar(gui: ScreenGui, root: GuiObject, tops: { GuiObject }, insetTop: (() -> number)?): () -> ()
	local moved: { GuiObject } = { root }
	for _, element in tops do
		table.insert(moved, element)
	end
	for _, element in moved do
		if authored[element] == nil then
			authored[element] = { Position = element.Position, Size = element.Size }
		end
	end
	local function inset(): number
		if insetTop ~= nil then
			return insetTop()
		end
		local ok, topLeft = pcall(function(): Vector2
			return (GuiService:GetGuiInset())
		end)
		return if ok then topLeft.Y else 0
	end
	local function update()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		for _, element in moved do
			local saved = authored[element]
			element.Position = saved.Position
			element.Size = saved.Size
		end
		-- AbsolutePosition is measured from below the top bar (Roblox's GUI inset space: a screen that
		-- ignores the inset starts at -inset); the plan works in screen pixels from the very top
		local insetY = inset()
		local origin = gui.AbsolutePosition + Vector2.new(0, insetY)
		local rootPos, rootSize = Layout.rect(root, origin, size)
		local plan = Layout.topbarPlan(root, rootPos, rootSize, tops, insetY)
		if plan.Root > 0 then
			-- the top edge moves down by plan.Root and the bottom edge stays: a centre-anchored root (the Figma
			-- imports since Group 356) moves by the part of the shrink above its anchor
			local position, extent = authored[root].Position, authored[root].Size
			root.Position = position + UDim2.fromOffset(0, math.ceil(plan.Root * (1 - root.AnchorPoint.Y)))
			root.Size = extent - UDim2.fromOffset(0, plan.Root)
		end
		for element, offset in plan.Offsets do
			element.Position = authored[element].Position + UDim2.fromOffset(0, offset)
		end
	end
	update()
	local connection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	return function()
		connection:Disconnect()
	end
end

-- (Chat 38) fitTopbar for a designer screen clone: its "Screen" root and the top elements at `paths`; a
-- connection-like handle for the binders' clean-up lists (nil without a root).
function Common.fitScreenTopbar(gui: ScreenGui, paths: { string }): { Disconnect: (self: any) -> () }?
	local root = gui:FindFirstChild("Screen")
	if root == nil or not root:IsA("GuiObject") then
		return nil
	end
	local tops: { GuiObject } = {}
	for _, path in paths do
		local element = Common.find(gui, path)
		if element ~= nil and element:IsA("GuiObject") then
			table.insert(tops, element)
		end
	end
	local stop = Common.fitTopbar(gui, root, tops)
	return {
		Disconnect = function(_self: any)
			stop()
		end,
	}
end

Common.LobbyInk = Color3.fromRGB(178, 240, 44) -- the SPAWN plate's lime: the lobby's ink
Common.Outline = Color3.fromRGB(10, 7, 18) -- the designer's text outline
Common.Font = Font.new("rbxasset://fonts/families/FredokaOne.json")
Common.RuntimeAttribute = "LobbyRuntime" -- marks instances the lobby added to a clone

-- stylua: ignore
local SKIN_NAMES: { [string]: string } = { Default = "Default" }

function Common.find(root: Instance?, path: string): Instance?
	local current: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

-- Writes a designer label: a TextLabel / TextButton (and its "<Name>Shadow" copy), or a Frame holding a
-- "Text" TextLabel (and its "Shadow" copy).
function Common.setLabel(target: Instance?, text: string)
	if target == nil then
		return
	end
	if target:IsA("TextLabel") or target:IsA("TextButton") then
		UiFx.SetText(target, text)
		return
	end
	local inner = target:FindFirstChild("Text")
	if inner ~= nil and (inner:IsA("TextLabel") or inner:IsA("TextButton")) then
		UiFx.SetText(inner, text)
	end
end

function Common.labelText(target: Instance?): string?
	if target == nil then
		return nil
	end
	if target:IsA("TextLabel") or target:IsA("TextButton") then
		return (target :: any).Text
	end
	local inner = target:FindFirstChild("Text")
	if inner ~= nil and (inner:IsA("TextLabel") or inner:IsA("TextButton")) then
		return (inner :: any).Text
	end
	return nil
end

-- The text colour of a designer label (both copies' fill stays; only "Text" changes).
function Common.setLabelColor(target: Instance?, color: Color3)
	if target == nil then
		return
	end
	local inner = if target:IsA("TextLabel") then target else target:FindFirstChild("Text")
	if inner ~= nil and inner:IsA("TextLabel") then
		inner.TextColor3 = color
	end
end

function Common.itemName(itemId: string?, catalog: { [string]: any }?): string
	if itemId == nil or itemId == "" then
		return "Empty"
	end
	local item = if catalog ~= nil then catalog[itemId] else nil
	if type(item) == "table" and type(item.DisplayName) == "string" then
		return item.DisplayName
	end
	-- "InkBurstRifle" -> "Ink Burst Rifle"
	return (string.gsub(itemId, "(%l)(%u)", "%1 %2"))
end

function Common.skinName(skinId: string?): string
	if skinId == nil or skinId == "" then
		return SKIN_NAMES.Default
	end
	return SKIN_NAMES[skinId] or (string.gsub(skinId, "(%l)(%u)", "%1 %2"))
end

local function mark(instance: Instance): Instance
	instance:SetAttribute(Common.RuntimeAttribute, true)
	return instance
end

export type LabelOptions = {
	Name: string,
	Text: string?,
	Position: UDim2,
	Size: UDim2,
	AnchorPoint: Vector2?,
	Color: Color3?,
	ZIndex: number?,
	Stroke: number?, -- BaseThickness at 1080p (UiScale scales it); default 2
	Alignment: Enum.TextXAlignment?,
	MaxTextSize: number?,
}

-- A runtime TextLabel in the designer's style (FredokaOne, white, dark outline that UiScale scales).
function Common.label(parent: Instance, options: LabelOptions): TextLabel
	local existing = parent:FindFirstChild(options.Name)
	if existing ~= nil and existing:IsA("TextLabel") then
		return existing
	end
	local label = Instance.new("TextLabel")
	label.Name = options.Name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.AnchorPoint = options.AnchorPoint or Vector2.new(0.5, 0.5)
	label.Position = options.Position
	label.Size = options.Size
	label.FontFace = Common.Font
	label.Text = options.Text or ""
	label.TextColor3 = options.Color or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextXAlignment = options.Alignment or Enum.TextXAlignment.Center
	label.ZIndex = options.ZIndex or 10
	label.Active = false
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = options.MaxTextSize or 100
	constraint.MinTextSize = 1
	constraint.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = Common.Outline
	stroke.Thickness = options.Stroke or 2
	stroke:SetAttribute("BaseThickness", options.Stroke or 2)
	stroke.Parent = label
	mark(label)
	label.Parent = parent
	return label
end

--[[
	A transparent button covering a designer frame (grid slots are Frames): UiScreens binds it with UiFx
	(sounds, gamepad ring, touch size); the frame itself shows the hover / selected looks.
]]
function Common.hitButton(frame: GuiObject, name: string?): TextButton
	local buttonName = name or "LobbyHit"
	local existing = frame:FindFirstChild(buttonName)
	if existing ~= nil and existing:IsA("TextButton") then
		return existing
	end
	local button = Instance.new("TextButton")
	button.Name = buttonName
	button.Text = ""
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Size = UDim2.fromScale(1, 1)
	button.Position = UDim2.fromScale(0, 0)
	local top = 1
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			top = math.max(top, child.ZIndex)
		end
	end
	button.ZIndex = top + 1
	button.Selectable = true
	mark(button)
	button.Parent = frame
	UiFx.Button(button, { HoverScale = 1, PressScale = 1 })
	return button
end

-- A short shake for buttons whose screen does not exist yet ("soon"), no error sound.
function Common.wobble(gui: GuiObject)
	if UiFx.IsReducedMotion() then
		return
	end
	local base = gui:GetAttribute("LobbyRotation")
	if type(base) ~= "number" then
		base = gui.Rotation
		gui:SetAttribute("LobbyRotation", base)
	end
	local rest = base :: number
	local steps = { 7, -6, 4, -2, 0 }
	task.spawn(function()
		for _, angle in steps do
			if gui.Parent == nil then
				return
			end
			local tween = TweenService:Create(gui, TweenInfo.new(0.06, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Rotation = rest + angle })
			tween:Play()
			tween.Completed:Wait()
		end
	end)
end

--[[
	The notice line of a screen: one runtime label that fades in, holds and fades out.
	notice:Show(text, kind?)  kind "Error" tints it red, "Good" lime, else white.
]]
export type Notice = {
	Label: TextLabel,
	Show: (self: Notice, text: string?, kind: string?, seconds: number?) -> (),
	Destroy: (self: Notice) -> (),
}

local NOTICE_COLORS: { [string]: Color3 } = {
	Error = Color3.fromRGB(255, 120, 120),
	Good = Common.LobbyInk,
}

function Common.notice(parent: Instance, position: UDim2, size: UDim2): Notice
	local label = Common.label(parent, {
		Name = "LobbyNotice",
		Text = "",
		Position = position,
		Size = size,
		ZIndex = 40,
		Stroke = 2.5,
	})
	label.TextTransparency = 1
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Transparency = 1
	end
	local token = 0
	local self = {} :: Notice
	self.Label = label
	function self.Show(_self: Notice, text: string?, kind: string?, seconds: number?)
		token += 1
		local mine = token
		if text == nil or text == "" then
			label.TextTransparency = 1
			if stroke ~= nil then
				stroke.Transparency = 1
			end
			return
		end
		label.Text = text
		local tint: Color3? = if kind ~= nil then NOTICE_COLORS[kind] else nil
		label.TextColor3 = tint or Color3.new(1, 1, 1)
		UiFx.Tween(label, 0.15, { TextTransparency = 0 })
		if stroke ~= nil then
			UiFx.Tween(stroke, 0.15, { Transparency = 0 })
		end
		task.delay(seconds or 2.6, function()
			if token ~= mine or label.Parent == nil then
				return
			end
			UiFx.Tween(label, 0.35, { TextTransparency = 1 })
			if stroke ~= nil then
				UiFx.Tween(stroke, 0.35, { Transparency = 1 })
			end
		end)
	end
	function self.Destroy(_self: Notice)
		token += 1
		label:Destroy()
	end
	return self
end

-- The designer's weapon model folder (ReplicatedStorage.WeaponModels).
function Common.weaponModels(): Instance?
	return ReplicatedStorage:FindFirstChild("WeaponModels")
end

return Common
