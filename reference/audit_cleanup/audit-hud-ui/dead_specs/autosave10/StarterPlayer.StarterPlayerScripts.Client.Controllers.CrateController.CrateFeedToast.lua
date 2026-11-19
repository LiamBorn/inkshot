--!strict
--[[
	CrateFeedToast — the lobby's "X unboxed Ink AK | Koi Pond" line (CrateFeed, Legendary+) in the Lobby Minimal look
	(decision C13, 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md, build/crates/CHANGES.md): the kit's toast
	(S2, 1 px line, one soft shadow-free panel) at the top centre, a star in the rarity colour, K7 in / out, 4 s.
	CrateController uses it for the "Lobby" feed target while MinimalStyle.isMinimal(); otherwise CrateOverlay's pill.
	A code-built ScreenGui "CrateFeedMinimal" (DisplayOrder 45, under the menus' popups, over the lobby HUD), scaled
	by the kit's fit (desktop 1920 x 1080 / phone 1097 x 507).

	  CrateFeedToast.new(parent) -> Toast    :Show(text, rarity?)  :Step(dt)  :IsShowing()  :Inspect()  :Destroy()
]]

local Client = script.Parent.Parent.Parent
local Kit = require(Client.UI.MinimalKit) :: any

local Style = Kit.Style

local CrateFeedToast = {}
CrateFeedToast.GuiName = "CrateFeedMinimal"
CrateFeedToast.DisplayOrder = 45
CrateFeedToast.Hold = 4 -- s on screen (the old pill's time)

local Toast = {}
Toast.__index = Toast

local function place(self: any, mode: string)
	local phone = mode == "Phone"
	local d = if phone then Style.Design.Phone else Style.Design.Desktop
	local w, h = (if phone then 600 else 720), 56
	Kit.place(self.Panel, (d.X - w) / 2, if phone then 12 else 24, w, h)
	Kit.place(self.Icon, 16, 17, 22, 22)
	Kit.place(self.Message, 50, 0, w - 66, h)
	self.Base = self.Panel.Position
end

function CrateFeedToast.new(parent: Instance): any
	local gui = Kit.make("ScreenGui", {
		Name = CrateFeedToast.GuiName,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = CrateFeedToast.DisplayOrder,
	}) :: ScreenGui
	Kit.mark(gui)
	local root = Kit.make("Frame", { Name = "Root", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, gui) :: Frame
	local canvas = Kit.make("Frame", { Name = "Canvas", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1920, 1080) }, root) :: Frame
	Kit.design(canvas, 1920, 1080)
	Kit.make("UIScale", { Name = "Fit" }, canvas)
	local panel = Kit.make("Frame", { Name = "Toast", BackgroundColor3 = Style.Color.S2, ZIndex = 50 }, canvas) :: Frame
	Kit.place(panel, 600, 24, 720, 56)
	Kit.corner(panel, 12)
	Kit.stroke(panel, "Line", Style.Line2Transparency, 1)
	local icon = Kit.icon(panel, { Name = "Icon", Icon = "star", Size = 22, Color = "Accent", X = 16, Y = 17 })
	local message = Kit.text(panel, { Name = "Message", Text = "", Role = "Body", Weight = "Bold", X = 50, Y = 0, W = 654, H = 56 })
	panel.Visible = false
	local m = Kit.motion()
	local self: any = setmetatable({
		Gui = gui,
		Panel = panel,
		Icon = icon,
		Message = message,
		Base = panel.Position,
		Text = "",
		_m = m,
		_a = m:val(0),
		_y = m:val(Style.Motion.K7.Rise),
	}, Toast)
	self._fader = Kit.fader(panel)
	self._fit = Kit.fit(root, canvas, function(mode: string)
		place(self, mode)
	end)
	place(self, self._fit.Mode)
	m:each(function()
		local a = self._a.V
		panel.Visible = a > 0.001
		self._fader:Apply(a)
		panel.Position = self.Base + UDim2.fromOffset(0, -self._y.V) -- from the top: rises in from above
	end)
	gui.Parent = parent
	return self
end

function Toast.Show(self: any, text: string, rarity: string?)
	local k = Style.Motion.K7
	self.Text = text
	Kit.setText(self.Message, text)
	self.Icon.ImageColor3 = Style.rarity(rarity or "Legendary")
	self._fader:Refresh()
	self._a:set(0)
	self._y:set(k.Rise)
	self._a:to(1, k.In)
	self._y:to(0, k.In)
	self._a:to(0, k.Out, "inCubic", k.In + CrateFeedToast.Hold)
	self._y:to(8, k.Out, "inCubic", k.In + CrateFeedToast.Hold)
end

function Toast.Step(self: any, dt: number)
	self._m:Step(dt)
end

function Toast.IsShowing(self: any): boolean
	return self._a.V > 0.01 or self._a:rest() > 0
end

function Toast.Inspect(self: any): { [string]: any }
	return { Text = self.Text, Showing = self:IsShowing(), Alpha = self._a.V, Mode = self._fit.Mode }
end

function Toast.Destroy(self: any)
	self._fit:Destroy()
	self._m:Clear()
	self.Gui:Destroy()
end

return table.freeze(CrateFeedToast)
