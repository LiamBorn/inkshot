--!strict
--[[
	Onboarding — the first-time control tips (also the HOW TO PLAY screen): fire, squid, jump, bomb,
	special, map / super jump, worded for the player's device with key caps from
	Shared/Input/Glyphs (keyboard/mouse, Xbox / PlayStation pads, touch buttons).

	"Shown once" (Chat 27B): PlayerSettings.OnboardingDone (a Hidden SettingsConfig field) persists the
	dismissal through SettingsController (the existing RequestSaveSettings path). The profile's own
	Settings.OnboardingDone decides on arrival (the migration to profile schema v2 marks players who
	already finished a match as done); a dismissal is also remembered for the session. Without the
	field (older config) a profile with no finished match (Stats.Matches == 0) is a first-timer.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local PlayerTypes = require(ReplicatedStorage.Shared.Types.Player)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)

export type Device = "KeyboardMouse" | "Gamepad" | "Touch"
export type PadStyle = Glyphs.PadStyle

export type Tip = {
	Action: string,
	Title: string,
	Body: string, -- may contain {key}, replaced by the key cap in the UI
	Key: string, -- key-cap text for this device ("" on touch when the body names the button)
	KeyLabel: string, -- long name ("Left Mouse Button", "Right Trigger", "Fire button")
	Icon: string, -- HUD / menu pictogram name
}

type TipSpec = {
	Action: string,
	Title: string,
	Icon: string,
	Body: string,
	Touch: string,
}

local TIPS: { TipSpec } = {
	{
		Action = "Fire",
		Title = "SHOOT INK",
		Icon = "Shooter",
		Body = "Press {key} to fire. Ink the ground: the team with the most turf wins.",
		Touch = "Hold the FIRE button to shoot; drag it to aim. Ink the ground to win turf.",
	},
	{
		Action = "Squid",
		Title = "SWIM AS A SQUID",
		Icon = "Squid",
		Body = "Hold {key} to turn into a squid: swim fast through your ink, refill it, and climb inked walls.",
		Touch = "Hold SQUID to swim through your own ink, refill your tank and climb inked walls.",
	},
	{
		Action = "Jump",
		Title = "JUMP",
		Icon = "Jump",
		Body = "Press {key} to jump. Squid-jump out of ink to leap higher.",
		Touch = "Tap JUMP to hop; jump out of your ink as a squid to leap higher.",
	},
	{
		Action = "SubWeapon",
		Title = "THROW A BOMB",
		Icon = "Bomb",
		Body = "Hold {key} to aim your bomb, release to throw. Bombs use a big chunk of ink.",
		Touch = "Hold BOMB, drag to aim and let go to throw. Bombs use a big chunk of ink.",
	},
	{
		Action = "Special",
		Title = "UNLEASH YOUR SPECIAL",
		Icon = "InkTempest",
		Body = "Inking fills your special gauge. When it glows, press {key}!",
		Touch = "Inking fills your special gauge. When SPECIAL glows, tap it!",
	},
	{
		Action = "Map",
		Title = "MAP AND SUPER JUMP",
		Icon = "Pin",
		Body = "Hold {key} to open the map, then pick a teammate or your base to Super Jump there.",
		Touch = "Tap the minimap to open the map, then tap a teammate to Super Jump there.",
	},
}

local Onboarding = {}

-- The PlayerSettings field that persists "tips seen" (Chat 27B).
Onboarding.FlagKey = "OnboardingDone"

function Onboarding.tips(device: Device, style: PadStyle?): { Tip }
	local list: { Tip } = {}
	for _, spec in TIPS do
		local glyph = Glyphs.For(spec.Action, device, style)
		local touch = device == "Touch"
		table.insert(list, {
			Action = spec.Action,
			Title = spec.Title,
			Body = if touch then spec.Touch else spec.Body,
			Key = if touch then "" else glyph.Text,
			KeyLabel = glyph.Label,
			Icon = spec.Icon,
		})
	end
	return list
end

-- Text with {key} replaced by `keyText` (used when the UI cannot draw an inline key cap).
function Onboarding.plain(tip: Tip): string
	local key = if tip.Key ~= "" then "[" .. tip.Key .. "]" else tip.KeyLabel
	return (string.gsub(tip.Body, "{key}", key))
end

-- True when SettingsConfig carries the persisted flag.
function Onboarding.hasPersistentFlag(fields: { [string]: any }?): boolean
	local source = fields or SettingsConfig.Fields
	local spec = source[Onboarding.FlagKey]
	return type(spec) == "table" and spec.Kind == "boolean"
end

--[[
	(Chat 27B) The persisted OnboardingDone value for a freshly arrived profile: the profile's own
	Settings (authoritative, straight from PlayerDataSync) win over `controllerValue` (the
	SettingsController, which may not have applied that sync yet). nil when the field does not exist.
]]
function Onboarding.persistedFlag(profile: any, controllerValue: boolean?, fields: { [string]: any }?): boolean?
	if not Onboarding.hasPersistentFlag(fields) then
		return nil
	end
	local settings = if type(profile) == "table" then profile.Settings else nil
	local stored = if type(settings) == "table" then settings[Onboarding.FlagKey] else nil
	if type(stored) == "boolean" then
		return stored
	end
	return controllerValue
end

--[[
	Whether the tips should open by themselves. `flag` is the persisted OnboardingDone value (nil
	when the field does not exist), `seenThisSession` a dismissal earlier in this session.
]]
function Onboarding.shouldShow(profile: PlayerTypes.ProfileView?, flag: boolean?, seenThisSession: boolean): boolean
	if seenThisSession then
		return false
	end
	if flag ~= nil then
		return flag == false
	end
	if profile == nil then
		return false
	end
	local stats = profile.Stats
	local matches = if type(stats) == "table" and type(stats.Matches) == "number" then stats.Matches else 0
	return matches <= 0
end

return table.freeze(Onboarding)
