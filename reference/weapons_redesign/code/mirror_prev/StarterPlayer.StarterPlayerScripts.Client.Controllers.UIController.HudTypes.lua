--!strict
--[[
	HudTypes — types of the legacy code-built HUD context, kept for the Turf War judge widget
	(Widgets/JudgeScreen; the wave H match HUD lives in MatchHud and has its own types).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatTypes = require(ReplicatedStorage.Shared.Types.Combat)
local Directory = require(script.Parent.ViewModels.Directory)

export type Device = "KeyboardMouse" | "Gamepad" | "Touch"

export type ReticleState = CombatTypes.ReticleState

export type FrameInfo = {
	Dt: number, -- animation delta (time-scaled)
	Now: number, -- animation clock (seconds)
	ServerNow: number, -- workspace:GetServerTimeNow()
	Canvas: Vector2, -- canvas size in design px
	Scale: number, -- screen px per design px
	Camera: Camera?,
}

export type Layers = {
	Fx: Frame,
	Hud: Frame,
	Overlay: Frame, -- the judge's guis are created next to this layer's ScreenGui
}

export type Context = {
	Directory: Directory.Directory, -- team names / inks
	Layers: Layers,
	Now: number,
}

return {}
