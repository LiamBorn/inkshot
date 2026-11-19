--!strict
--[[
	KeyHints — key-cap text for the HUD's hints per input device (Documentation/WAVE_H.md §4.8).

	Actions bound in Config/InputConfig read their live binding through Catalog.key (Shared/Input/Glyphs:
	keyboard, Xbox / PlayStation pads). Wave H actions that are not bound yet fall back to the WAVE_H §4.8
	table (Reload R / X, Settings K / MENU). Touch shows no key caps (the HUD hides the hints there).
	(2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) The new actions read their InputConfig bindings:
	Emote B / the d-pad's down, Slide C / LB, Melee F / the right stick click (RS on Xbox, R3 on PlayStation), the
	Special 4 (Q works too) / Y. "Board" names the Score-Board's key like "Scoreboard" (TAB, no pad key).
	Pure apart from Catalog's pad-style detection.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local Catalog = require(script.Parent.Parent.Catalog)

export type Device = "KeyboardMouse" | "Gamepad" | "Touch"

local KeyHints = {}

-- WAVE_H §4.8 for actions without an InputConfig binding yet.
local FALLBACK: { [string]: { KeyboardMouse: string, Gamepad: string } } = {
	Reload = { KeyboardMouse = "R", Gamepad = "X" },
	Settings = { KeyboardMouse = "K", Gamepad = "MENU" },
	Scoreboard = { KeyboardMouse = "TAB", Gamepad = "" }, -- (2026-10-10) keyboard only for now (VIEW holds the map)
	Board = { KeyboardMouse = "TAB", Gamepad = "" }, -- (2026-10-14, GameplayNew) the key bar's Score-Board (= Scoreboard)
	Map = { KeyboardMouse = "M", Gamepad = "VIEW" },
	Jump = { KeyboardMouse = "SPACE", Gamepad = "A" },
	-- (2026-10-14, GameplayNew D6) 4 (Q too); F before
	Special = { KeyboardMouse = if InputConfig.GameplayNew then "4" else "F", Gamepad = "Y" },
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
