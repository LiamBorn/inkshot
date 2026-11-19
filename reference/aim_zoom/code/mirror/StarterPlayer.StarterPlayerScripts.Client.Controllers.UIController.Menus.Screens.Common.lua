--!strict
--[[
	Common — shared screen chrome: the BACK chip + title header, device-aware key hints (Glyphs),
	entrance motion and small layout helpers used by every menu screen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Create = require(script.Parent.Parent.Parent.UI.Create)
local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Kit = require(script.Parent.Parent.Kit)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)

type App = MenuTypes.App

local COLOR = MenuTheme.Color
local SIZE = MenuTheme.Size

export type Hint = { Action: string?, Key: string?, Text: string }

export type Header = {
	Root: Frame,
	Back: Kit.Button,
	Title: Frame,
	Layout: (self: Header, size: Vector2, compact: boolean) -> (),
	SetTitle: (self: Header, text: string) -> (),
}

export type HintRow = {
	Root: Frame,
	Refresh: (self: HintRow) -> (),
	SetHints: (self: HintRow, hints: { Hint }) -> (),
	Layout: (self: HintRow, size: Vector2, compact: boolean) -> (),
	Destroy: (self: HintRow) -> (),
}

local Common = {}

function Common.margin(compact: boolean): number
	return if compact then SIZE.MarginCompact else SIZE.Margin
end

-- Key-cap text for a menu / gameplay action on the current device ("" on touch).
function Common.key(app: App, action: string): string
	local device = app.GetDevice()
	if device == "Touch" then
		return ""
	end
	local ok, text = pcall(Glyphs.Text, action, device :: any, app.GetPadStyle())
	return if ok and type(text) == "string" then text else ""
end

-- BACK chip at the top-left and the screen title next to it.
function Common.header(app: App, parent: Frame, title: string): Header
	local root = Create.frame({ Name = "Header", Size = UDim2.new(1, 0, 0, 120), Parent = parent })
	local back = Kit.button({
		Name = "BackButton",
		Text = "BACK",
		Icon = "Back",
		Variant = "Chip",
		Size = UDim2.fromOffset(170, 62),
		Position = UDim2.fromOffset(0, 0),
		TextSize = 24,
		Parent = root,
		OnActivate = function()
			app.Cue("Back")
			app.Back()
		end,
	})
	-- Chip labels are centred; nudge the text right of the arrow.
	local label = back.Label
	if label ~= nil then
		label.Position = UDim2.new(0, 40, 0.5, 0)
		label.Size = UDim2.new(1, -52, 0, 30)
	end
	local icon = back.Icon
	if icon ~= nil then
		icon.Position = UDim2.new(0, 18, 0.5, 0)
		icon.Size = UDim2.fromOffset(26, 26)
	end
	local titleFrame = Kit.title(root, title, 84, { Position = UDim2.fromOffset(200, -14) })
	local header: Header = {
		Root = root,
		Back = back,
		Title = titleFrame,
		Layout = function(self: Header, size: Vector2, compact: boolean)
			local margin = Common.margin(compact)
			self.Root.Position = UDim2.fromOffset(margin, if compact then margin * 0.6 else margin * 0.7)
			self.Root.Size = UDim2.fromOffset(size.X - 2 * margin, 120)
			local found = self.Title:FindFirstChildOfClass("UIScale")
			local titleScale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = self.Title })
			titleScale.Scale = if compact then 0.8 else 1
			self.Title.Position = if compact then UDim2.fromOffset(236, -2) else UDim2.fromOffset(200, -14)
			-- A touch-sized BACK chip on phones (84 design px = 43 pt at the phone scale).
			self.Back.Root.Size = if compact then UDim2.fromOffset(210, 84) else UDim2.fromOffset(170, 62)
			local backLabel = self.Back.Label
			if backLabel ~= nil then
				backLabel.TextSize = if compact then 30 else 24
				backLabel.Size = UDim2.new(1, -52, 0, backLabel.TextSize + 6)
			end
		end,
		SetTitle = function(self: Header, text: string)
			Kit.setTitleText(self.Title, text)
		end,
	}
	return header
end

-- Bottom-right key hints; rebuilt when the device or pad style changes. Hidden on touch.
function Common.hintRow(app: App, parent: Frame, hints: { Hint }): HintRow
	local holder = Create.frame({
		Name = "HintHolder",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(1000, 44),
		Parent = parent,
	})
	local current: { Hint } = hints
	local row: HintRow
	local connection = app.DeviceChanged:Connect(function()
		row:Refresh()
	end)
	row = {
		Root = holder,
		Refresh = function(self: HintRow)
			for _, child in holder:GetChildren() do
				child:Destroy()
			end
			local touch = app.GetDevice() == "Touch"
			holder.Visible = not touch
			if touch then
				return
			end
			local resolved: { { Key: string, Text: string } } = {}
			for _, hint in current do
				local key = hint.Key or (if hint.Action ~= nil then Common.key(app, hint.Action) else "")
				if key ~= "" then
					table.insert(resolved, { Key = key, Text = hint.Text })
				end
			end
			local shown = Kit.hints(holder, resolved, {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.fromScale(1, 1),
				Size = UDim2.fromScale(1, 1),
			})
			shown.Name = "Hints"
		end,
		SetHints = function(self: HintRow, newHints: { Hint })
			current = newHints
			self:Refresh()
		end,
		Layout = function(self: HintRow, size: Vector2, compact: boolean)
			local margin = Common.margin(compact)
			self.Root.Position = UDim2.fromOffset(size.X - margin, size.Y - margin * 0.55)
		end,
		Destroy = function(self: HintRow)
			connection:Disconnect()
			holder:Destroy()
		end,
	}
	row:Refresh()
	return row
end

-- The laid-out ("home") position of an object animated by enter / stagger.
local HOME_X = "MenuHomeX"
local HOME_Y = "MenuHomeY"

-- Records where Layout put `object`, so entrance tweens never start from a half-finished tween.
function Common.place(object: GuiObject, position: UDim2)
	object.Position = position
	object:SetAttribute(HOME_X, position.X.Offset)
	object:SetAttribute(HOME_Y, position.Y.Offset)
end

local function home(object: GuiObject): UDim2
	local x = object:GetAttribute(HOME_X)
	local y = object:GetAttribute(HOME_Y)
	local current = object.Position
	if type(x) == "number" and type(y) == "number" then
		return UDim2.new(current.X.Scale, x, current.Y.Scale, y)
	end
	return current
end

-- A short slide-in for a screen element when it appears (back to its placed position).
function Common.enter(root: GuiObject, fromOffset: Vector2?)
	local offset = fromOffset or Vector2.new(48, 0)
	local target = home(root)
	root.Position = target + UDim2.fromOffset(offset.X, offset.Y)
	local tween = TweenService:Create(
		root,
		TweenInfo.new(MenuTheme.Time.Enter, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = target }
	)
	tween:Play()
end

-- Staggered slide-in for a list of objects (INKWAVE's iw-in--left), each back to its own position.
function Common.stagger(objects: { GuiObject }, fromX: number)
	for index, object in objects do
		local target = home(object)
		object.Position = target + UDim2.fromOffset(fromX, 0)
		local tween = TweenService:Create(
			object,
			TweenInfo.new(MenuTheme.Time.Enter, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, (index - 1) * MenuTheme.Time.Stagger),
			{ Position = target }
		)
		tween:Play()
	end
end

-- A decorative ink blob (a few overlapping circles) in `color`.
function Common.blob(parent: Instance, color: Color3, center: UDim2, diameter: number, transparency: number?, seed: number?): Frame
	local holder = Create.frame({
		Name = "Blob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(diameter, diameter),
		Parent = parent,
	})
	local rng = Random.new(seed or 7)
	local alpha = transparency or 0
	Create.circle(diameter, color, { Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = alpha, Parent = holder })
	for _ = 1, 5 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(0.38, 0.55)
		local size = diameter * rng:NextNumber(0.16, 0.34)
		Create.circle(size, color, {
			Position = UDim2.fromScale(0.5 + math.cos(angle) * distance, 0.5 + math.sin(angle) * distance),
			BackgroundTransparency = alpha,
			Parent = holder,
		})
	end
	return holder
end

-- A rounded "chip" label (mode tags, badges).
function Common.chip(parent: Instance, text: string, color: Color3, textColor: Color3?, props: Create.Props?): TextLabel
	local chip = Create.label({
		Name = "Chip",
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		FontFace = MenuTheme.Font.BodyHeavy,
		TextSize = 20,
		TextColor3 = textColor or COLOR.Ink,
		Text = text,
		Parent = parent,
	})
	if props ~= nil then
		for key, value in props do
			(chip :: any)[key] = value
		end
	end
	Create.corner(10).Parent = chip
	Create.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = chip })
	return chip
end

return Common
