--!strict
--[[
	ButtonState — the pure state machine behind every UiFx button (unit-tested).

	Flags: Hovered (pointer over), Pressed (pointer / finger down), Selected (gamepad selection),
	Disabled. Events: "PointerEnter", "PointerLeave", "PressDown", "PressUp", "TouchEnded" (a lifting
	finger leaves no pointer over the button), "SelectionGained", "SelectionLost", "Enable", "Disable",
	"Reset" (screen hidden: back to rest, Disabled kept).
	Visual state (what the button shows), by priority: "Disabled" > "Pressed" > "Hot" (hovered or
	selected) > "Idle".
	Owner: Chat 30.
]]

export type Event =
	"PointerEnter"
	| "PointerLeave"
	| "PressDown"
	| "PressUp"
	| "TouchEnded"
	| "SelectionGained"
	| "SelectionLost"
	| "Enable"
	| "Disable"
	| "Reset"

export type Visual = "Idle" | "Hot" | "Pressed" | "Disabled"

export type State = {
	Hovered: boolean,
	Pressed: boolean,
	Selected: boolean,
	Disabled: boolean,
}

local ButtonState = {}

ButtonState.Events = table.freeze({
	"PointerEnter",
	"PointerLeave",
	"PressDown",
	"PressUp",
	"TouchEnded",
	"SelectionGained",
	"SelectionLost",
	"Enable",
	"Disable",
	"Reset",
})

function ButtonState.new(): State
	return { Hovered = false, Pressed = false, Selected = false, Disabled = false }
end

function ButtonState.visual(state: State): Visual
	if state.Disabled then
		return "Disabled"
	elseif state.Pressed then
		return "Pressed"
	elseif state.Hovered or state.Selected then
		return "Hot"
	end
	return "Idle"
end

-- Applies `event` to a copy of `state`; returns the new state and its visual.
function ButtonState.apply(state: State, event: Event): (State, Visual)
	local next: State = table.clone(state)
	if event == "PointerEnter" then
		next.Hovered = true
	elseif event == "PointerLeave" then
		next.Hovered = false
		next.Pressed = false
	elseif event == "PressDown" then
		if not next.Disabled then
			next.Pressed = true
		end
	elseif event == "PressUp" then
		next.Pressed = false
	elseif event == "TouchEnded" then
		next.Hovered = false
		next.Pressed = false
	elseif event == "SelectionGained" then
		next.Selected = true
	elseif event == "SelectionLost" then
		next.Selected = false
		next.Pressed = false
	elseif event == "Enable" then
		next.Disabled = false
	elseif event == "Disable" then
		next.Disabled = true
		next.Pressed = false
	elseif event == "Reset" then
		next.Hovered = false
		next.Pressed = false
		next.Selected = false
	else
		error(string.format("ButtonState.apply: unknown event %s", tostring(event)), 2)
	end
	return next, ButtonState.visual(next)
end

-- Which designer state layer shows in a visual state ("Hover" / "StateHovered", "Pressed" / "StatePressed").
function ButtonState.layers(visual: Visual): (boolean, boolean)
	return visual == "Hot", visual == "Pressed"
end

return ButtonState
