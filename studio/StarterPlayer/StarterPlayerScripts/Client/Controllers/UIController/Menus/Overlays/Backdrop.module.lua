--!strict
--[[
	Backdrop — what sits behind the menu screens (its own full-bleed ScreenGui, no insets): the
	lobby scrim (dark on the left where the buttons are, clearing towards the right so the lobby
	camera shows through, with two ink splats) or the pause dim over the running match. A camera
	BlurEffect is added while the lobby menu is up (client-local, runtime only).
	(2026-11-19, NewInkShot Settings build) "Clear": the pause layer stays up, fully transparent (it still takes the clicks),
	and no blur of its own: the Tabs Settings screen blurs the world itself (PLAN D18).
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Common = require(script.Parent.Parent.Screens.Common)
local Create = require(script.Parent.Parent.Parent.UI.Create)
local MenuTheme = require(script.Parent.Parent.MenuTheme)

local COLOR = MenuTheme.Color

local BLUR_NAME = "InkMenuBlur"
local BLUR_SIZE = 14

export type Mode = "Menu" | "Pause" | "Clear"

export type Backdrop = {
	Gui: ScreenGui,
	Set: (self: Backdrop, mode: Mode?) -> (),
	GetMode: (self: Backdrop) -> Mode?,
	Destroy: (self: Backdrop) -> (),
	_menu: Frame,
	_pause: Frame,
	_mode: Mode?,
	_blur: BlurEffect?,
}

local Backdrop = {}

local function ensureBlur(self: Backdrop): BlurEffect?
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local blur = self._blur
	if blur == nil or blur.Parent == nil then
		local existing = camera:FindFirstChild(BLUR_NAME)
		if existing ~= nil and existing:IsA("BlurEffect") then
			blur = existing
		else
			blur = Create.new("BlurEffect", { Name = BLUR_NAME, Size = 0, Enabled = false, Parent = camera }) :: BlurEffect
		end
		self._blur = blur
	elseif blur.Parent ~= camera then
		blur.Parent = camera
	end
	return blur
end

function Backdrop.new(parent: Instance): Backdrop
	local gui: ScreenGui = Create.new("ScreenGui", {
		Name = "InkMenuBackdrop",
		ResetOnSpawn = false,
		DisplayOrder = MenuTheme.DisplayOrder.Backdrop,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
	})
	local menu = Create.box(COLOR.Scrim, { Name = "MenuScrim", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, Visible = false, Parent = gui })
	Create.gradient({
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.38, 0.3),
			NumberSequenceKeypoint.new(0.62, 0.62),
			NumberSequenceKeypoint.new(1, 0.5),
		}),
		Parent = menu,
	})
	Common.blob(menu, COLOR.Accent, UDim2.new(0, -40, 1, 30), 420, 0.35, 9)
	Common.blob(menu, COLOR.Accent2, UDim2.new(1, 60, 0, -40), 360, 0.45, 2)
	local pause = Create.box(COLOR.Scrim, { Name = "PauseDim", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.42, Visible = false, Parent = gui })
	Create.gradient({
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.45, 0.35),
			NumberSequenceKeypoint.new(1, 0.1),
		}),
		Parent = pause,
	})
	local self: Backdrop = {
		Gui = gui,
		Set = Backdrop.Set,
		GetMode = function(self: Backdrop): Mode?
			return self._mode
		end,
		Destroy = function(self: Backdrop)
			local blur = self._blur
			if blur ~= nil then
				blur:Destroy()
			end
			self.Gui:Destroy()
		end,
		_menu = menu,
		_pause = pause,
		_mode = nil,
		_blur = nil,
	}
	return self
end

function Backdrop.Set(self: Backdrop, mode: Mode?)
	if self._mode == mode then
		return
	end
	self._mode = mode
	self._menu.Visible = mode == "Menu"
	self._pause.Visible = mode == "Pause" or mode == "Clear"
	self._pause.BackgroundTransparency = if mode == "Clear" then 1 else 0.42
	local blur = ensureBlur(self)
	if blur ~= nil then
		local target = if mode == "Menu" then BLUR_SIZE elseif mode == "Pause" then 6 else 0
		blur.Enabled = true
		local tween = TweenService:Create(blur, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = target })
		tween.Completed:Connect(function(state: Enum.PlaybackState)
			-- (2026-11-12, audit client_ui_hud#53) only a finished fade: one cancelled by the next Set (a close during the
			-- open's fade) must not switch the blur off before the fade-out
			if state == Enum.PlaybackState.Completed and self._mode == nil and blur.Parent ~= nil then
				blur.Enabled = false
			end
		end)
		tween:Play()
	end
end

return Backdrop
