--!strict
--[[
	Transition — full-screen ink wipes between menu, match and results (INKWAVE_Systems.md §10:
	"full-screen ink wipes on major transitions"): a sheet of ink with a blobby edge sweeps in,
	shows what is happening (LOADING, the mode and stage of the match about to start, BACK TO THE
	LOBBY) and sweeps out. Its own ScreenGui above everything else (no insets).
]]

local TweenService = game:GetService("TweenService")

local Common = require(script.Parent.Parent.Screens.Common)
local Create = require(script.Parent.Parent.Parent.UI.Create)
local Kit = require(script.Parent.Parent.Kit)
local MenuTheme = require(script.Parent.Parent.MenuTheme)

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

export type Info = {
	Kicker: string?,
	Title: string,
	Subtitle: string?,
	Accent: Color3?,
}

export type Transition = {
	Gui: ScreenGui,
	Show: (self: Transition, kind: string, info: Info, instant: boolean?) -> (),
	Hide: (self: Transition, instant: boolean?) -> (),
	GetKind: (self: Transition) -> string?,
	IsCovering: (self: Transition) -> boolean,
	Step: (self: Transition, dt: number) -> (),
	Destroy: (self: Transition) -> (),
	_sheet: Frame,
	_edge: Frame,
	_content: Frame,
	_kicker: TextLabel,
	_title: Frame,
	_subtitle: TextLabel,
	_dots: { Frame },
	_kind: string?,
	_tween: Tween?,
	_clock: number,
}

local Transition = {}

local COVER = UDim2.fromScale(-0.18, 0)
local BEFORE = UDim2.fromScale(-1.45, 0)
local AFTER = UDim2.fromScale(1.12, 0)

function Transition.new(parent: Instance): Transition
	local gui: ScreenGui = Create.new("ScreenGui", {
		Name = "InkMenuTransition",
		ResetOnSpawn = false,
		DisplayOrder = MenuTheme.DisplayOrder.Transition,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
		Parent = parent,
	})
	-- The sheet is wider than the screen; its blobby right edge leads the sweep.
	local sheet = Create.box(COLOR.Ink, { Name = "Sheet", Size = UDim2.fromScale(1.3, 1), Position = BEFORE, Parent = gui })
	local edge = Create.frame({ Name = "Edge", Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0), Parent = sheet })
	local rng = Random.new(27)
	for index = 0, 9 do
		local size = rng:NextInteger(120, 230)
		Create.circle(size, COLOR.Ink, {
			Position = UDim2.new(0, rng:NextInteger(-30, 20), index / 9, 0),
			Parent = edge,
		})
	end
	-- Accent splats on the sheet.
	Common.blob(sheet, COLOR.Accent, UDim2.fromScale(0.22, 0.2), 360, 0.1, 31)
	Common.blob(sheet, COLOR.Accent2, UDim2.fromScale(0.95, 0.86), 260, 0.15, 14)

	local content = Create.frame({ Name = "Content", Size = UDim2.fromScale(1, 1), Parent = gui })
	local kicker = Create.label({
		Name = "Kicker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(900, 40),
		FontFace = FONT.BodyHeavy,
		TextSize = 30,
		TextColor3 = COLOR.Accent,
		Parent = content,
	})
	local title = Kit.title(content, "", 130, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1400, 116),
	})
	for _, child in title:GetChildren() do
		if child:IsA("TextLabel") then
			child.TextXAlignment = Enum.TextXAlignment.Center
		end
	end
	local subtitle = Create.label({
		Name = "Subtitle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromOffset(1200, 44),
		FontFace = FONT.Body,
		TextSize = 34,
		TextColor3 = COLOR.White,
		Parent = content,
	})
	local dotsHolder = Create.frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.74), Size = UDim2.fromOffset(120, 30), Parent = content })
	local dots: { Frame } = {}
	for index = 1, 3 do
		table.insert(dots, Create.circle(22, COLOR.Accent, { Position = UDim2.fromOffset(20 + (index - 1) * 40, 15), Parent = dotsHolder }))
	end
	-- Scale the content like the menus (design px on a 1920x1080 reference).
	local scale: UIScale = Create.new("UIScale", { Parent = content })
	local function rescale()
		local size = gui.AbsoluteSize
		scale.Scale = if size.X > 0 and size.Y > 0 then math.clamp(math.min(size.X / 1920, size.Y / 1080), 0.45, 3) else 1
		content.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()

	local self: Transition = {
		Gui = gui,
		Show = Transition.Show,
		Hide = Transition.Hide,
		GetKind = function(self: Transition): string?
			return self._kind
		end,
		IsCovering = function(self: Transition): boolean
			return self._kind ~= nil
		end,
		Step = Transition.Step,
		Destroy = function(self: Transition)
			self.Gui:Destroy()
		end,
		_sheet = sheet,
		_edge = edge,
		_content = content,
		_kicker = kicker,
		_title = title,
		_subtitle = subtitle,
		_dots = dots,
		_kind = nil,
		_tween = nil,
		_clock = 0,
	}
	return self
end

local function play(self: Transition, target: UDim2, duration: number, style: Enum.EasingStyle, onDone: (() -> ())?)
	local previous = self._tween
	if previous ~= nil then
		previous:Cancel()
	end
	local tween = TweenService:Create(self._sheet, TweenInfo.new(duration, style, Enum.EasingDirection.Out), { Position = target })
	self._tween = tween
	if onDone ~= nil then
		tween.Completed:Connect(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and self._tween == tween then
				onDone()
			end
		end)
	end
	tween:Play()
end

local function setContentAlpha(self: Transition, alpha: number)
	self._kicker.TextTransparency = alpha
	self._subtitle.TextTransparency = alpha
	for _, child in self._title:GetChildren() do
		if child:IsA("TextLabel") then
			child.TextTransparency = if child.Name == "Shadow" then math.max(alpha, 0.2) else alpha
			local stroke = child:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Transparency = if child.Name == "Shadow" then math.max(alpha, 0.2) else alpha
			end
		end
	end
	for _, dot in self._dots do
		dot.BackgroundTransparency = alpha
	end
end

function Transition.Show(self: Transition, kind: string, info: Info, instant: boolean?)
	local accent = info.Accent or COLOR.Accent
	self._kicker.Text = info.Kicker or ""
	self._kicker.TextColor3 = accent
	Kit.setTitleText(self._title, info.Title)
	self._subtitle.Text = info.Subtitle or ""
	for _, dot in self._dots do
		dot.BackgroundColor3 = accent
	end
	local wasCovering = self._kind ~= nil
	self._kind = kind
	self.Gui.Enabled = true
	if instant or wasCovering then
		local previous = self._tween
		if previous ~= nil then
			previous:Cancel()
			self._tween = nil
		end
		self._sheet.Position = COVER
		setContentAlpha(self, 0)
		return
	end
	self._sheet.Position = BEFORE
	setContentAlpha(self, 1)
	play(self, COVER, MenuTheme.Time.WipeIn, Enum.EasingStyle.Quart, function()
		for step = 1, 6 do
			task.delay(step * 0.03, function()
				if self._kind == kind then
					setContentAlpha(self, 1 - step / 6)
				end
			end)
		end
	end)
end

function Transition.Hide(self: Transition, instant: boolean?)
	if self._kind == nil then
		return
	end
	self._kind = nil
	if instant then
		self.Gui.Enabled = false
		self._sheet.Position = BEFORE
		return
	end
	setContentAlpha(self, 1)
	play(self, AFTER, MenuTheme.Time.WipeOut, Enum.EasingStyle.Quad, function()
		if self._kind == nil then
			self.Gui.Enabled = false
			self._sheet.Position = BEFORE
		end
	end)
end

function Transition.Step(self: Transition, dt: number)
	if not self.Gui.Enabled then
		return
	end
	self._clock += dt
	for index, dot in self._dots do
		local phase = self._clock * 6 - index * 0.9
		dot.Position = UDim2.fromOffset(20 + (index - 1) * 40, 15 - math.max(0, math.sin(phase)) * 12)
	end
end

return Transition
