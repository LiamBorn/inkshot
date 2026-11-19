--!strict
--[[
	InkWarning — the low-ink / no-ink / reload message beside the crosshair's ink gauge (Chat 38, user request
	2026-10-04), drawn with the HUD's own text style: a runtime copy of the crosshair's Points label (FredokaOne,
	white fill over the dark shadow copy, the designer's dark strokes scaled by UiScale) and, for RELOAD, a
	copy of the Actions.ReloadKey key cap showing the device's reload key (none on touch: the reload button
	is the prompt). Runtime additions in the GameplayHUDScreen clone only.

	  LOW INK  yellow, a slow gentle pulse          NO INK  red, a quicker pulse
	  RELOAD   white + key cap
	Each message pops in once when it appears; hidden while the stage map is open.

		InkWarning.new(screenRoot) -> Warning (nil when the crosshair is missing)
		:Show(kind, frame)   frame = { Now, Device }      :SetVisible(visible)   :Inspect()   :Destroy()
]]

local InkWarningModel = require(script.Parent.Parent.Models.InkWarningModel)
local KeyHints = require(script.Parent.Parent.KeyHints)
local Ui = require(script.Parent.Parent.Ui)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)

type Device = KeyHints.Device

export type FrameInfo = { Now: number, Device: Device }

export type Warning = {
	Show: (self: Warning, kind: InkWarningModel.Kind, frame: FrameInfo) -> (),
	SetVisible: (self: Warning, visible: boolean) -> (),
	Inspect: (self: Warning) -> { [string]: any },
	Destroy: (self: Warning) -> (),
}

local InkWarning = {}

local YELLOW = Color3.fromRGB(255, 226, 64)
local RED = Color3.fromRGB(238, 42, 70)
local WHITE = Color3.new(1, 1, 1)

-- Layout in the Crosshair frame's scale (the frame is square: 200 x 200 px at 1080p; the gauge spans
-- x 0.84-0.97): the message starts just right of the gauge, level with its lower half (where the ink is).
InkWarning.Layout = table.freeze({
	Left = 1.02,
	Y = 0.62,
	TextWidth = 0.66,
	Height = 0.13,
	KeySize = 0.15, -- the key cap (square)
	Gap = 0.03,
})

local L = InkWarning.Layout

local COLORS: { [string]: Color3 } = { Low = YELLOW, NoInk = RED, Reload = WHITE }

function InkWarning.new(screenRoot: Instance): Warning?
	local crosshair = Ui.gui(screenRoot, "Crosshair")
	local source = Ui.gui(screenRoot, "Crosshair.Points.Label")
	if crosshair == nil or source == nil then
		return nil
	end
	local label = source:Clone()
	label.Name = "InkWarning"
	-- (Group 356) the "+Np" text it copies has a colour gradient; the warning sets its own colours
	for _, descendant in label:GetDescendants() do
		if descendant:IsA("UIGradient") then
			descendant:Destroy()
		end
	end
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.fromScale(L.Left, L.Y)
	label.Size = UDim2.fromScale(L.TextWidth, L.Height)
	label.Visible = false
	label.ZIndex = 4
	label:SetAttribute("HudRuntime", true)
	for _, child in label:GetChildren() do
		if child:IsA("TextLabel") then
			child.TextXAlignment = Enum.TextXAlignment.Left
			child.TextScaled = true
		end
	end
	label.Parent = crosshair
	local pulse = Ui.scaleOf(label, "InkPulse")

	local keycap: GuiObject? = nil
	local keyText: TextLabel? = nil
	local keySource = Ui.gui(screenRoot, "Actions.ReloadKey.Keycap")
	if keySource ~= nil then
		local copy = keySource:Clone()
		copy.Name = "InkWarningKey"
		copy.AnchorPoint = Vector2.new(0, 0.5)
		copy.Position = UDim2.fromScale(L.Left, L.Y)
		copy.Size = UDim2.fromScale(L.KeySize, L.KeySize)
		copy.Visible = false
		copy.ZIndex = 4
		copy:SetAttribute("HudRuntime", true)
		local aspect = copy:FindFirstChildOfClass("UIAspectRatioConstraint") or Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = copy
		copy.Parent = crosshair
		keycap = copy
		local key = copy:FindFirstChild("Key")
		keyText = if key ~= nil and key:IsA("TextLabel") then key else nil
	end

	local kind: InkWarningModel.Kind = "None"
	local visible = true
	local self = {} :: Warning

	local function place(withKey: boolean)
		local x = L.Left
		if withKey then
			x += L.KeySize + L.Gap
		end
		label.Position = UDim2.fromScale(x, L.Y)
	end

	function self.Show(_self: Warning, newKind: InkWarningModel.Kind, frame: FrameInfo)
		local text = InkWarningModel.text(newKind)
		local wantKey = newKind == "Reload" and frame.Device ~= "Touch" and keycap ~= nil
		if newKind ~= kind then
			kind = newKind
			if text ~= nil then
				Ui.setText(label, text)
				Ui.setTextColor(label, COLORS[newKind] or WHITE)
				place(wantKey)
				if visible then
					Ui.pop(label, 1.35, 0.25)
				end
			end
		end
		local shown = text ~= nil and visible
		if label.Visible ~= shown then
			label.Visible = shown
		end
		if keycap ~= nil then
			local keyShown = shown and wantKey
			if keycap.Visible ~= keyShown then
				keycap.Visible = keyShown
				place(keyShown)
			end
			if keyShown and keyText ~= nil then
				local glyph = KeyHints.text("Reload", frame.Device)
				if keyText.Text ~= glyph then
					keyText.Text = glyph
				end
			end
		end
		if not shown then
			return
		end
		-- the pulse: LOW gently breathes, NO INK beats faster; RELOAD stays still
		local reduced = UiFx.IsReducedMotion()
		local text0 = Ui.textLabel(label)
		if newKind == "Low" then
			if text0 ~= nil then
				text0.TextTransparency = 0.3 * (0.5 + 0.5 * math.sin(frame.Now * 2 * math.pi * 1.1))
			end
			if not reduced then
				pulse.Scale = 1 + 0.03 * math.sin(frame.Now * 2 * math.pi * 1.1)
			end
		elseif newKind == "NoInk" then
			if text0 ~= nil then
				text0.TextTransparency = 0
			end
			if not reduced then
				pulse.Scale = 1 + 0.07 * math.max(0, math.sin(frame.Now * 2 * math.pi * 2.4))
			end
		else
			if text0 ~= nil then
				text0.TextTransparency = 0
			end
			pulse.Scale = 1
		end
	end

	function self.SetVisible(_self: Warning, shown: boolean)
		visible = shown
		if not shown then
			label.Visible = false
			if keycap ~= nil then
				keycap.Visible = false
			end
		end
	end

	function self.Inspect(_self: Warning): { [string]: any }
		return {
			Kind = kind,
			Text = if label.Visible then Ui.getText(label) else nil,
			Key = if keycap ~= nil and keycap.Visible and keyText ~= nil then keyText.Text else nil,
		}
	end

	function self.Destroy(_self: Warning)
		label:Destroy()
		if keycap ~= nil then
			keycap:Destroy()
		end
	end

	return self
end

return InkWarning
