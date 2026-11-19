--!strict
--[[
	DebugOverlay — MovementController's developer overlay (state, speed, grounded, ink, timers).
	Toggle with F6 or MovementController:SetDebugOverlay(enabled). The ScreenGui only exists while
	enabled; nothing is created or updated otherwise.
	Owner: Chat 03.
]]

local Players = game:GetService("Players")

export type Overlay = {
	SetEnabled: (enabled: boolean) -> (),
	IsEnabled: () -> boolean,
	SetText: (text: string) -> (),
	Destroy: () -> (),
}

local GUI_NAME = "InkwaveMovementDebug"

local DebugOverlay = {}

function DebugOverlay.new(): Overlay
	local gui: ScreenGui? = nil
	local label: TextLabel? = nil

	local function destroyGui()
		if gui ~= nil then
			gui:Destroy()
		end
		gui = nil
		label = nil
	end

	local function createGui()
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if playerGui == nil then
			return
		end
		local screen = Instance.new("ScreenGui")
		screen.Name = GUI_NAME
		screen.ResetOnSpawn = false
		screen.IgnoreGuiInset = false
		screen.DisplayOrder = 1000
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.AnchorPoint = Vector2.new(0, 0)
		text.Position = UDim2.fromOffset(12, 12)
		text.Size = UDim2.fromOffset(470, 200)
		text.BackgroundColor3 = Color3.new(0, 0, 0)
		text.BackgroundTransparency = 0.35
		text.TextColor3 = Color3.new(1, 1, 1)
		text.FontFace = Font.fromEnum(Enum.Font.Code) -- (audit 2026-11-14, cg#69: FontFace, the same font)
		text.TextSize = 15
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextYAlignment = Enum.TextYAlignment.Top
		text.Text = ""
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 8)
		padding.PaddingTop = UDim.new(0, 6)
		padding.Parent = text
		text.Parent = screen
		screen.Parent = playerGui
		gui = screen
		label = text
	end

	return {
		SetEnabled = function(enabled: boolean)
			if enabled and gui == nil then
				createGui()
			elseif not enabled then
				destroyGui()
			end
		end,
		IsEnabled = function(): boolean
			return gui ~= nil
		end,
		SetText = function(text: string)
			if label ~= nil then
				label.Text = text
			end
		end,
		Destroy = destroyGui,
	}
end

return DebugOverlay
