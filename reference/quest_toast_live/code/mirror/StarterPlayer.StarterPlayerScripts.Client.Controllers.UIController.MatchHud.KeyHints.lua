--!strict
--[[
	KeyHints — key-cap text for the HUD's hints per input device (Documentation/WAVE_H.md §4.8).

	Actions bound in Config/InputConfig read their live binding through Catalog.key (Shared/Input/Glyphs:
	keyboard, Xbox / PlayStation pads). Wave H actions that are not bound yet fall back to the WAVE_H §4.8
	table (Reload R / X, Settings K / MENU). Touch shows no key caps (the HUD hides the hints there).
	Pure apart from Catalog's pad-style detection.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Catalog = require(script.Parent.Parent.Catalog)

export type Device = "KeyboardMouse" | "Gamepad" | "Touch"

local KeyHints = {}

-- WAVE_H §4.8 for actions without an InputConfig binding yet.
local FALLBACK: { [string]: { KeyboardMouse: string, Gamepad: string } } = {
	Reload = { KeyboardMouse = "R", Gamepad = "X" },
	Settings = { KeyboardMouse = "K", Gamepad = "MENU" },
	Scoreboard = { KeyboardMouse = "TAB", Gamepad = "" }, -- (2026-10-10) keyboard only for now (VIEW holds the map)
	Map = { KeyboardMouse = "M", Gamepad = "VIEW" },
	Jump = { KeyboardMouse = "SPACE", Gamepad = "A" },
	Special = { KeyboardMouse = "F", Gamepad = "Y" },
	-- (2026-10-11, user request) the match HUD's "Lobby [L]" (MatchHud reads L itself, like Tab); keyboard only: every
	-- pad button is taken
	Lobby = { KeyboardMouse = "L", Gamepad = "" },
}

local bound: { [string]: boolean } = {}
for _, action in Glyphs.Actions do
	bound[action] = true
end

function KeyHints.isBound(action: string): boolean
	return bound[action] == true
end

-- The key-cap text of `action` on `device` ("" on touch or when nothing is known).
function KeyHints.text(action: string, device: Device): string
	if device == "Touch" then
		return ""
	end
	if bound[action] then
		local text = Catalog.key(device, action)
		if text ~= "" then
			return text
		end
	end
	local row = FALLBACK[action]
	if row == nil then
		return ""
	end
	return if device == "Gamepad" then row.Gamepad else row.KeyboardMouse
end

return KeyHints
