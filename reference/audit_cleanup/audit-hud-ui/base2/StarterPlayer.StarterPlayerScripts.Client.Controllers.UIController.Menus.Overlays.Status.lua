--!strict
--[[
	Status — the always-on layer above the menus and the HUD results screen (its own ScreenGui,
	safe insets): the matchmaking panel (searching clock, estimated wait, MATCH FOUND, CANCEL) at
	the top centre, and short toasts under it ("InkAK equipped!", "This mode isn't available
	yet"). Hidden during matches except for toasts, so nothing overlaps the HUD top bar.
]]

local Workspace = game:GetService("Workspace")

local Create = require(script.Parent.Parent.Parent.UI.Create)
local Kit = require(script.Parent.Parent.Kit)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local PlaylistModel = require(script.Parent.Parent.Model.PlaylistModel)
local QueueModel = require(script.Parent.Parent.Model.QueueModel)

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

local PANEL_W, PANEL_H = 640, 84
local TOAST_H = 52
local MAX_TOASTS = 3

type Toast = { Root: Frame, Label: TextLabel, BornAt: number, Y: number }

export type Status = {
	Canvas: Kit.CanvasHandle,
	Panel: Frame,
	Cancel: Kit.Button,
	SetQueueVisible: (self: Status, visible: boolean) -> (),
	UpdateQueue: (self: Status, queue: QueueModel.Queue, studio: boolean, cancelKey: string) -> (),
	Toast: (self: Status, text: string, kind: string?) -> (),
	Step: (self: Status, dt: number, now: number) -> (),
	GetToasts: (self: Status) -> { string },
	Destroy: (self: Status) -> (),
	_title: TextLabel,
	_detail: TextLabel,
	_spinner: Frame,
	_toasts: { Toast },
	_toastHolder: Frame,
	_clock: number,
	_queueVisible: boolean,
}

local Status = {}

local TOAST_COLORS: { [string]: Color3 } = {
	Info = COLOR.White,
	Good = COLOR.Accent,
	Error = COLOR.Accent2,
}

function Status.new(parent: Instance, onCancel: () -> ()): Status
	local canvas = Kit.canvas(parent, "InkMenuStatus", MenuTheme.DisplayOrder.Status, Enum.ScreenInsets.CoreUISafeInsets)
	local panel = Kit.panel({
		Name = "QueuePanel",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.fromOffset(PANEL_W, PANEL_H),
		Visible = false,
		Parent = canvas.Canvas,
	}, 999)
	local spinner = Create.frame({ Name = "Spinner", Position = UDim2.fromOffset(22, 22), Size = UDim2.fromOffset(40, 40), Parent = panel })
	for index = 1, 3 do
		Create.circle(12, COLOR.Accent, { Name = "Dot" .. index, Position = UDim2.fromOffset(6 + (index - 1) * 14, 20), Parent = spinner })
	end
	local title = Create.label({
		Name = "Title",
		Position = UDim2.fromOffset(80, 10),
		Size = UDim2.fromOffset(PANEL_W - 290, 36),
		FontFace = FONT.Display,
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	local detail = Create.label({
		Name = "Detail",
		Position = UDim2.fromOffset(80, 44),
		Size = UDim2.fromOffset(PANEL_W - 290, 28),
		FontFace = FONT.BodyHeavy,
		TextSize = 20,
		TextColor3 = COLOR.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = panel,
	})
	local cancel = Kit.button({
		Name = "CancelSearch",
		Text = "CANCEL",
		Icon = "Cross",
		Variant = "Chip",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 0),
		Size = UDim2.fromOffset(190, 56),
		TextSize = 22,
		Parent = panel,
		OnActivate = function()
			Kit.cue("Back")
			onCancel()
		end,
	})
	local cancelIcon, cancelLabel = cancel.Icon, cancel.Label
	if cancelIcon ~= nil and cancelLabel ~= nil then
		cancelIcon.Position = UDim2.new(0, 16, 0.5, 0)
		cancelIcon.Size = UDim2.fromOffset(22, 22)
		cancelLabel.Position = UDim2.new(0, 44, 0.5, 0)
		cancelLabel.Size = UDim2.new(1, -52, 0, 26)
	end
	local toastHolder = Create.frame({
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, PANEL_H + 30),
		Size = UDim2.fromOffset(900, MAX_TOASTS * (TOAST_H + 10)),
		Parent = canvas.Canvas,
	})
	local self: Status = {
		Canvas = canvas,
		Panel = panel,
		Cancel = cancel,
		SetQueueVisible = function(self: Status, visible: boolean)
			self._queueVisible = visible
			self.Panel.Visible = visible
			self._toastHolder.Position = UDim2.new(0.5, 0, 0, if visible then PANEL_H + 30 else 18)
		end,
		UpdateQueue = Status.UpdateQueue,
		Toast = Status.Toast,
		Step = Status.Step,
		GetToasts = function(self: Status): { string }
			local texts = {}
			for _, toast in self._toasts do
				table.insert(texts, toast.Label.Text)
			end
			return texts
		end,
		Destroy = function(self: Status)
			self.Canvas:Destroy()
		end,
		_title = title,
		_detail = detail,
		_spinner = spinner,
		_toasts = {},
		_toastHolder = toastHolder,
		_clock = 0,
		_queueVisible = false,
	}
	return self
end

function Status.UpdateQueue(self: Status, queue: QueueModel.Queue, studio: boolean, cancelKey: string)
	local view = QueueModel.view(queue, Workspace:GetServerTimeNow())
	local name = "MATCH"
	if view.QueueId ~= nil then
		local playlist = PlaylistModel.get(view.QueueId, studio)
		if playlist ~= nil then
			name = string.upper(playlist.Name)
		end
	end
	local phase = view.Phase
	if phase == "Found" or phase == "Joining" then
		self._title.Text = "MATCH FOUND!"
		self._title.TextColor3 = COLOR.Accent
		local found = queue.Found
		self._detail.Text = if found ~= nil then string.upper(found.ModeId) .. "  ·  get ready" else "get ready"
	elseif phase == "Requesting" then
		self._title.Text = "STARTING SEARCH..."
		self._title.TextColor3 = COLOR.White
		self._detail.Text = name
	elseif phase == "Cancelling" then
		self._title.Text = "CANCELLING..."
		self._title.TextColor3 = COLOR.Muted
		self._detail.Text = name
	else
		self._title.Text = "SEARCHING  " .. name
		self._title.TextColor3 = COLOR.White
		self._detail.Text = if view.WaitText ~= "" then view.ElapsedText .. "  ·  " .. view.WaitText else view.ElapsedText
	end
	self.Cancel.Root.Visible = view.CanCancel
	self.Cancel:SetText(if cancelKey ~= "" then "CANCEL  " .. cancelKey else "CANCEL")
end

function Status.Toast(self: Status, text: string, kind: string?)
	if text == "" then
		return
	end
	-- Drop the oldest beyond the cap.
	while #self._toasts >= MAX_TOASTS do
		local oldest = table.remove(self._toasts, 1)
		if oldest ~= nil then
			oldest.Root:Destroy()
		end
	end
	local color = TOAST_COLORS[kind or "Info"] or COLOR.White
	local root = Kit.panel({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, #self._toasts * (TOAST_H + 10)),
		Size = UDim2.fromOffset(0, TOAST_H),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = self._toastHolder,
	}, 999)
	Create.new("UIPadding", { PaddingLeft = UDim.new(0, 24), PaddingRight = UDim.new(0, 24), Parent = root })
	local label = Create.label({
		Size = UDim2.fromOffset(0, TOAST_H),
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = FONT.BodyHeavy,
		TextSize = 24,
		TextColor3 = color,
		Text = text,
		Parent = root,
	})
	table.insert(self._toasts, { Root = root, Label = label, BornAt = self._clock, Y = #self._toasts * (TOAST_H + 10) })
end

function Status.Step(self: Status, dt: number, _now: number)
	self._clock += dt
	local clock = self._clock
	-- Spinner dots bounce while searching.
	if self._queueVisible then
		for index, dot in self._spinner:GetChildren() do
			if dot:IsA("Frame") then
				local phase = clock * 7 - index * 0.8
				dot.Position = UDim2.fromOffset(dot.Position.X.Offset, 14 - math.max(0, math.sin(phase)) * 10)
			end
		end
	end
	-- Toasts: hold, then fade and restack.
	local hold, fade = MenuTheme.Time.ToastHold, MenuTheme.Time.ToastFade
	local index = 1
	while index <= #self._toasts do
		local toast = self._toasts[index]
		local age = clock - toast.BornAt
		if age >= hold + fade then
			toast.Root:Destroy()
			table.remove(self._toasts, index)
		else
			local alpha = if age > hold then (age - hold) / fade else 0
			toast.Root.BackgroundTransparency = 0.06 + alpha * 0.94
			toast.Label.TextTransparency = alpha
			local stroke = toast.Root:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Transparency = 0.2 + alpha * 0.8
			end
			local targetY = (index - 1) * (TOAST_H + 10)
			toast.Y += (targetY - toast.Y) * math.min(1, dt * 14)
			local enter = math.min(1, age / 0.18)
			toast.Root.Position = UDim2.new(0.5, 0, 0, toast.Y - (1 - enter) * 16)
			index += 1
		end
	end
end

return Status
