--!strict
--[[
	InputRouting — the lobby's keys and prompts per device (Documentation/WAVE_H.md §4.8), pure:
	  Deploy    F / gamepad X / tap the SPAWN plate     (lobby screen only, while spawning is possible)
	            (and between rounds when the lobby's SPAWN queues the press: Context.SpawnQueue, Lobby HUD 2026-10-12)
	  Back      Backspace / gamepad B / the close button (loadout, editor, shop, inventory; 2026-10-19: gamemodes, pass)
	  TabPrev   Q / LB, TabNext E / RB                   (shop / picker category tabs; the Weapons screen's categories;
	                                                    2026-11-04: Missions' REWARDS / CHALLENGES on the Pass screen)
	  Skin      R / gamepad Y                            (cycle the previewed weapon's skin)
	  Settings  K / gamepad Start                        (the settings panel, in the lobby and in a round)
	Escape is never bound (Roblox's menu only). Mouse, touch and gamepad A use the buttons themselves
	(UiFx), so every action also has an on-screen button.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)

local InputRouting = {}

export type Device = "KeyboardMouse" | "Gamepad" | "Touch"
export type PadStyle = Glyphs.PadStyle
export type Action = string -- "Deploy" | "Back" | "TabPrev" | "TabNext" | "Skin" | "Settings"

export type Context = {
	Screen: string?, -- "Lobby" | "Loadouts" | "LoadoutEdit" | "Shop" | nil (no lobby screen shown)
	SpawnEnabled: boolean,
	SpawnQueue: boolean?, -- (Lobby HUD, 2026-10-12) SPAWN takes a press between rounds and deploys when it can
	SettingsOpen: boolean,
	Busy: boolean, -- deploying (request or splatter in flight)
}

InputRouting.Keys = table.freeze({
	Deploy = table.freeze({ Enum.KeyCode.F, Enum.KeyCode.ButtonX }),
	Back = table.freeze({ Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB }),
	TabPrev = table.freeze({ Enum.KeyCode.Q, Enum.KeyCode.ButtonL1 }),
	TabNext = table.freeze({ Enum.KeyCode.E, Enum.KeyCode.ButtonR1 }),
	Skin = table.freeze({ Enum.KeyCode.R, Enum.KeyCode.ButtonY }),
	Settings = table.freeze({ Enum.KeyCode.K, Enum.KeyCode.ButtonStart }),
} :: { [Action]: { Enum.KeyCode } })

InputRouting.Actions = table.freeze({ "Deploy", "Back", "TabPrev", "TabNext", "Skin", "Settings" } :: { Action })

local BY_KEY: { [Enum.KeyCode]: Action } = {}
for _, action in InputRouting.Actions do
	for _, key in InputRouting.Keys[action] do
		BY_KEY[key] = action
	end
end

function InputRouting.actionOf(keyCode: Enum.KeyCode): Action?
	return BY_KEY[keyCode]
end

-- Whether an action may run now (its key is sunk only then; otherwise it passes to the game).
function InputRouting.allowed(action: Action, ctx: Context): boolean
	if action == "Settings" then
		return not ctx.Busy
	end
	if ctx.SettingsOpen or ctx.Busy then
		return false
	end
	local screen = ctx.Screen
	if action == "Deploy" then
		return screen == "Lobby" and (ctx.SpawnEnabled or ctx.SpawnQueue == true)
	elseif action == "Back" then
		return screen == "Loadouts"
			or screen == "LoadoutEdit"
			or screen == "Shop"
			or screen == "Inventory"
			or screen == "Gamemodes" -- (2026-10-19, LobbyHUDNew build)
			or screen == "Pass"
	elseif action == "TabPrev" or action == "TabNext" then
		-- (2026-10-13) the Weapons screen's categories too; (Inventory build) the Inventory's ALL / CRATES / CONSUMABLES
		-- (2026-11-04, Missions build) Missions' REWARDS / CHALLENGES (the Pass screen)
		return screen == "Shop" or screen == "Loadouts" or screen == "Inventory" or screen == "Pass"
	elseif action == "Skin" then
		return screen == "Shop" or screen == "LoadoutEdit"
	end
	return false
end

-- The key-cap text of an action on a device ("" on touch: the button itself is the prompt).
function InputRouting.keyText(action: Action, device: Device, style: PadStyle?): string
	if device == "Touch" then
		return ""
	end
	local keys = InputRouting.Keys[action]
	local key = if device == "Gamepad" then keys[2] else keys[1]
	local glyph = Glyphs.ForKeyCode(key, style)
	if glyph ~= nil then
		return glyph.Text
	end
	return key.Name
end

-- The SPAWN plate's prompt: "Press F", "Press X" / "Press SQUARE", "Tap to Spawn".
function InputRouting.spawnPrompt(device: Device, style: PadStyle?): string
	if device == "Touch" then
		return "Tap to Spawn"
	end
	return "Press " .. InputRouting.keyText("Deploy", device, style)
end

return InputRouting
