--!strict
--[[
	Ui — small helpers the match HUD screens share to drive the designer's screens (bound by name, never
	edited in the place: these only touch the runtime clones).

	  Ui.find(root, "A.B.C") -> Instance?        Ui.gui(root, path) -> GuiObject?
	  Ui.textLabel(node) -> TextLabel?            a TextLabel, or the "Text" child of a designer text frame
	  Ui.setText(node, text)                      the label and its "Shadow" copy (UiFx.SetText)
	  Ui.setTextColor(node, color)                the visible text only (shadows stay dark)
	  Ui.scaleOf(gui, name) -> UIScale            a named UIScale child (created once)
	  Ui.pop(gui, from?, seconds?, name?)         a bounce of that UIScale (default "HudPop") back to 1 (no
	                                              motion when reduced). One UIScale per object: buttons already
	                                              carry UiFx's, so never pop a button
	  Ui.headshot(userId) -> string               rbxthumb avatar headshot (WAVE_H §4.6)
	  Ui.clamp01(x)
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

-- Client/UI (Chat 30's kit): MatchHud -> UIController -> Controllers -> Client.
local UiFx = require(script.Parent.Parent.Parent.Parent.UI.UiFx)

local Ui = {}

Ui.Fx = UiFx

function Ui.find(root: Instance?, path: string): Instance?
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(name)
	end
	return current
end

function Ui.gui(root: Instance?, path: string): GuiObject?
	local found = Ui.find(root, path)
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

function Ui.image(root: Instance?, path: string): ImageLabel?
	local found = Ui.find(root, path)
	return if found ~= nil and found:IsA("ImageLabel") then found else nil
end

-- A TextLabel itself, or the "Text" label of a designer text frame (Frame { Shadow, Text }).
function Ui.textLabel(node: Instance?): TextLabel?
	if node == nil then
		return nil
	end
	if node:IsA("TextLabel") then
		return node
	end
	local text = node:FindFirstChild("Text")
	if text ~= nil and text:IsA("TextLabel") then
		return text
	end
	local label = node:FindFirstChildOfClass("TextLabel")
	return label
end

function Ui.setText(node: Instance?, text: string)
	local label = Ui.textLabel(node)
	if label ~= nil and label.Text ~= text then
		UiFx.SetText(label, text)
	end
end

function Ui.getText(node: Instance?): string
	local label = Ui.textLabel(node)
	return if label ~= nil then label.Text else ""
end

function Ui.setTextColor(node: Instance?, color: Color3)
	local label = Ui.textLabel(node)
	if label ~= nil and label.TextColor3 ~= color then
		label.TextColor3 = color
	end
end

function Ui.scaleOf(gui: Instance, name: string): UIScale
	local existing = gui:FindFirstChild(name)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Parent = gui
	return scale
end

-- A springy bounce (from `from` back to 1) on the gui's "HudPop" UIScale (or `name`).
function Ui.pop(gui: GuiObject, from: number?, seconds: number?, name: string?)
	local scale = Ui.scaleOf(gui, name or "HudPop")
	if UiFx.IsReducedMotion() then
		scale.Scale = 1
		return
	end
	scale.Scale = from or 1.25
	TweenService:Create(
		scale,
		TweenInfo.new(seconds or 0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

function Ui.headshot(userId: number): string
	return string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", math.floor(userId))
end

function Ui.clamp01(value: number): number
	if value ~= value then
		return 0
	end
	return math.clamp(value, 0, 1)
end

-- The local Player (nil in Edit-mode specs).
function Ui.localPlayer(): Player?
	return Players.LocalPlayer
end

return Ui
