--!strict
--[[
	KeyHints — key-cap text for the HUD's hints per input device (Documentation/WAVE_H.md §4.8).

	Actions bound in Config/InputConfig read their live binding through Catalog.key (Shared/Input/Glyphs:
	keyboard, Xbox / PlayStation pads). Wave H actions that are not bound yet fall back to the WAVE_H §4.8
	table (Reload R / X, Settings K / MENU). Touch shows no key caps (the HUD hides the hints there).
	(2026-10-14, GameplayNew HUD; reference/gameplay_new_live/input) The new actions read their InputConfig bindings:
	Emote B / the d-pad's down, Slide C / LB, Melee F / the right stick click (RS on Xbox, R3 on PlayStation), the
	Special 4 (Q works too) / Y. "Board" names the Score-Board's key like "Scoreboard" (TAB, no pad key).
	(2026-10-15, key rebinding; reference/settings_inkshot/build/rebind/CHANGES.md) Bound actions follow their rebound keys
	through Glyphs; Scoreboard / Board and Lobby read Shared/Input/KeyBinds' "Leaderboard" and "Lobby" once rebound ("" when
	the row has no key), so every key cap shows the key in force.
	(2026-10-16, GameplayHUDNew HUD; reference/gameplay_hud_new/build/input/CHANGES.md) The Special reads X (pad Y; 4 with
	InputConfig's HudNewInput = false). The new HUD's names: "Menu" = "Settings" (K / MENU: LobbyController.InputRouting
	reads K, a reserved key), "Drop" = "Emote" (B drops the flag while it is carried: the word comes from
	InputController.FlagCarry.Hint()), "Grenade" = "SubWeapon" (G / B), "Ability2" = Z / no pad key (SOON: unbound).
	(2026-10-21, DeathScreenFinal D11 / E3; reference/deathscreen_final/build/hud/CHANGES.md) "DeathLobby" = the death
	screen's LOBBY: the Lobby key (L, KeyBinds' "Lobby") and pad Y / TRIANGLE, the button MatchHud reads only while the
	death screen shows (on the round HUD pad Y is the Special, so "Lobby" itself keeps no pad key).
	Pure apart from the pad-style detection (Catalog's, and Glyphs.DetectPadStyle for DeathLobby's pad button).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local InputConfig = require(ReplicatedStorage.Shared.Config.InputConfig)
local KeyBinds = require(ReplicatedStorage.Shared.Input.KeyBinds) -- (2026-10-15, key rebinding)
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
	-- (2026-10-14, GameplayNew D6) 4 (Q too); F before. (2026-10-16, GameplayHUDNew D8) X
	Special = {
		KeyboardMouse = if InputConfig.HudNew then "X" elseif InputConfig.GameplayNew then "4" else "F",
		Gamepad = "Y",
	},
	-- (2026-10-11, user request) the match HUD's "Lobby [L]" (MatchHud reads L itself, like Tab); keyboard only: every
	-- pad button is taken
	Lobby = { KeyboardMouse = "L", Gamepad = "" },
	-- (2026-10-21, DeathScreenFinal D11 / E3) the death screen's LOBBY: L as above; pad Y (TRIANGLE: PAD_BUTTONS)
	DeathLobby = { KeyboardMouse = "L", Gamepad = "Y" },
	-- (2026-10-16, GameplayHUDNew D8) the ability slot Z: Ability 2 is SOON, so nothing binds Z yet (no pad button either)
	Ability2 = { KeyboardMouse = "Z", Gamepad = "" },
}

-- (2026-10-16, GameplayHUDNew) the new HUD's names for actions that have a key already
local ALIAS: { [string]: string } = { Menu = "Settings", Drop = "Emote", Grenade = "SubWeapon" }

-- (2026-10-15, key rebinding) HUD actions MatchHud reads itself -> their KeyBinds row
local REBOUND: { [string]: string } =
	{ Scoreboard = "Leaderboard", Board = "Leaderboard", Lobby = "Lobby", DeathLobby = "Lobby" }
-- (2026-10-21, DeathScreenFinal) pad buttons MatchHud reads itself: their text follows the pad's style (Y / TRIANGLE)
local PAD_BUTTONS: { [string]: Enum.KeyCode } = { DeathLobby = Enum.KeyCode.ButtonY }
local MOUSE_TEXT: { [string]: string } = { MouseButton1 = "LMB", MouseButton2 = "RMB", MouseButton3 = "MMB" }

-- The key cap of a rebound HUD action ("" when it has no key), or nil while it keeps its shipped key.
local function reboundText(action: string): string?
	local id = REBOUND[action]
	local keys = if id ~= nil then KeyBinds.Rebound(id) else nil
	if keys == nil then
		return nil
	end
	local first = keys[1]
	if first == nil then
		return ""
	end
	local mouse = MOUSE_TEXT[first]
	if mouse ~= nil then
		return mouse
	end
	local keyCode = KeyBinds.InputOf(first)
	local glyph = if keyCode ~= nil and keyCode.EnumType == Enum.KeyCode then Glyphs.ForKeyCode(keyCode :: any) else nil
	return if glyph ~= nil then glyph.Text else string.upper(first)
end

local bound: { [string]: boolean } = {}
for _, action in Glyphs.Actions do
	bound[action] = true
end

function KeyHints.isBound(action: string): boolean
	return bound[ALIAS[action] or action] == true
end

-- The key-cap text of `action` on `device` ("" on touch or when nothing is known).
local function resolve(action: string, device: Device): string
	if device == "Touch" then
		return ""
	end
	action = ALIAS[action] or action -- (2026-10-16, GameplayHUDNew)
	if device == "KeyboardMouse" then
		local rebound = reboundText(action) -- (2026-10-15, key rebinding)
		if rebound ~= nil then
			return rebound
		end
	end
	if bound[action] then
		local text = Catalog.key(device, action)
		if text ~= "" then
			return text
		end
	end
	local button = if device == "Gamepad" then PAD_BUTTONS[action] else nil
	if button ~= nil then
		local ok, glyph = pcall(function(): Glyphs.Glyph?
			local style = Glyphs.DetectPadStyle(function(keyCode: Enum.KeyCode): string
				return UserInputService:GetStringForKeyCode(keyCode)
			end)
			return Glyphs.ForKeyCode(button, style)
		end)
		if ok and glyph ~= nil and glyph.Text ~= "" then
			return glyph.Text
		end
	end
	local row = FALLBACK[action]
	if row == nil then
		return ""
	end
	return if device == "Gamepad" then row.Gamepad else row.KeyboardMouse
end

-- (2026-11-12, audit client_ui_hud#1) The HUD asks for about 20 key caps a frame. Each answer is kept until the keys can
-- have changed: KeyBinds.Changed (a rebind in Settings), KeyBinds' Enabled switch, a pad connected / disconnected (its
-- style), and at most CacheSeconds in any case (a backstop for anything else the glyphs read). Touch is never cached.
KeyHints.CacheSeconds = 0.5
local cache: { [string]: { [string]: { Text: string, At: number } } } = { KeyboardMouse = {}, Gamepad = {} }
local cacheEnabled: boolean? = nil
local function forget()
	for _, entries in cache do
		table.clear(entries)
	end
end
KeyBinds.Changed:Connect(forget)
UserInputService.GamepadConnected:Connect(forget)
UserInputService.GamepadDisconnected:Connect(forget)

-- The key-cap text of `action` on `device` ("" on touch or when nothing is known).
function KeyHints.text(action: string, device: Device): string
	local entries = cache[device]
	if entries == nil then
		return resolve(action, device)
	end
	local enabled = KeyBinds.IsEnabled()
	if enabled ~= cacheEnabled then
		cacheEnabled = enabled
		forget()
	end
	local now = os.clock()
	local hit = entries[action]
	if hit ~= nil and now >= hit.At and now - hit.At < KeyHints.CacheSeconds then
		return hit.Text
	end
	local text = resolve(action, device)
	if hit ~= nil then
		hit.Text, hit.At = text, now
	else
		entries[action] = { Text = text, At = now }
	end
	return text
end
return KeyHints
