--!strict
--[[
	Catalog — display metadata the HUD needs for ids it receives (weapon/sub/special/mode/map/medal
	names, weapon archetype for icons and reticles, key hints per input device).

	Presentation only. Gameplay data (ink costs, archetypes) is read from the owning config when it
	exists (WeaponConfig / SubWeaponConfig, built in parallel by Chats 07/11/12); the tables below are
	fallbacks with the INKWAVE launch roster (Documentation/GAMEPLAY.md §3) so the HUD never shows raw
	ids. Unknown ids are prettified ("GyreSplatling" -> "Gyre Splatling").
	(weapon showroom, 2026-10-08) The 7 arsenal items (the six guns and the Ink Grenade) carry a Difficulty (1-5
	stars) and a one- or two-line Description with a match-up tip, written from their WeaponConfig /
	SubWeaponConfig numbers (200-HP combatants): Catalog.weapon(id).Difficulty / .Description (0 / "" for others).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Glyphs = require(ReplicatedStorage.Shared.Input.Glyphs)
local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)
local Deps = require(script.Parent.Internal.Deps)

export type Archetype = "Shooter" | "Roller" | "Charger" | "Blaster" | "Dualies" | "Slosher" | "Splatling"
export type Device = "KeyboardMouse" | "Gamepad" | "Touch"
-- Icon: the UI/Icons pictogram (the archetype's unless the weapon has its own). (weapon showroom) Difficulty: 1-5
-- stars, 0 when unknown; Description: one or two lines with a match-up tip, "" when unknown.
export type WeaponInfo = { Name: string, Archetype: Archetype, Icon: string, Difficulty: number, Description: string }
type WeaponEntry = { Name: string, Archetype: Archetype, Icon: string?, Difficulty: number?, Description: string? }
export type MedalInfo = { Name: string, Icon: string, Color: Color3 }

local ARCHETYPES: { [string]: boolean } = {
	Shooter = true,
	Roller = true,
	Charger = true,
	Blaster = true,
	Dualies = true,
	Slosher = true,
	Splatling = true,
}

-- (weapon showroom, 2026-10-08) Difficulty and Description: the showroom's stats card (the reference's difficulty
-- stars); numbers from WeaponConfig against 200 HP (Ink AK 34 x 6 hits, Burst Rifle 40 x 5, Shotgun 8 pellets x 16
-- within 13 studs, Sniper 210 on a charged head shot, RPG direct hit 150 + blast, Pistol 32 body / 56 head).
local WEAPONS: { [string]: WeaponEntry } = {
	InkAK = {
		Name = "Ink AK",
		Archetype = "Shooter",
		Difficulty = 1,
		Description = "Full-auto, no recoil: six body hits splat. Outrange shotguns; stay out of sniper lanes.",
	},
	SwellRoller = { Name = "Swell Roller", Archetype = "Roller" },
	InkSniper = {
		Name = "Ink Sniper",
		Archetype = "Charger",
		Difficulty = 5,
		Description = "Charge and release: a charged head shot splats. Hold long lanes; pull your pistol up close.",
	},
	InkShotgun = {
		Name = "Ink Shotgun",
		Archetype = "Shooter",
		Icon = "Shotgun",
		Difficulty = 3,
		Description = "Eight pellets a pump: two close pumps splat. Ambush corners; never chase rifles in the open.",
	},
	InkBurstRifle = {
		Name = "Ink Burst Rifle",
		Archetype = "Shooter",
		Icon = "BurstRifle",
		Difficulty = 3,
		Description = "Long-reaching 3-round bursts: five hits splat. Outrange the AK; back off when shotguns close in.",
	},
	TidebucketSlosher = { Name = "Tidebucket Slosher", Archetype = "Slosher" },
	GyreSplatling = { Name = "Gyre Splatling", Archetype = "Splatling" },
	InkRPG = {
		Name = "Ink RPG",
		Archetype = "Blaster",
		Icon = "RPG",
		Difficulty = 4,
		Description = "Slow rocket, big blast: a direct hit splats. Aim at feet and walls; reload behind cover.",
	},
	InkPistol = {
		Name = "Ink Pistol",
		Archetype = "Shooter",
		Icon = "Pistol",
		Difficulty = 2,
		Description = "Semi-auto: seven body or four head hits splat. Fastest to move with; finish what your main started.",
	},
	-- (2026-10-14, GameplayNew quick melee) the F swing's splats (WeaponId "Melee", no model): the kill feed and the
	-- splatted card name it and draw its UI/Icons pictogram
	Melee = { Name = "Quick Melee", Archetype = "Shooter", Icon = "Melee" },
}

local SPECIALS: { [string]: string } = {
	TidalSlam = "Tidal Slam",
	InkTempest = "Ink Tempest",
}

local SUBS: { [string]: { Name: string, InkCost: number, Difficulty: number?, Description: string? } } = {
	InkGrenade = {
		Name = "Ink Grenade",
		InkCost = 70,
		Difficulty = 2,
		Description = "Bounces, then bursts a second after landing (up to 140). Flush campers; costs half your ink.",
	},
}

local MODES: { [string]: string } = {
	TurfWar = "Turf War",
	TeamDeathmatch = "Team Deathmatch",
	CaptureTheFlag = "Capture the Flag",
	FreeForAll = "Free-for-all",
	GunGame = "Gun Game",
	Duel = "Duel",
	DummyMode = "Dummy Mode",
}

local MAPS: { [string]: string } = {
	TidewaterPlaza = "Tidewater Plaza",
	TestingMap = "Testing Map",
	-- (2026-10-20, matchmaking) the Duels starter arenas (DevTools/MapBuilders/Starter*, their DisplayName attributes)
	Starter1v1 = "Starter Arena 1v1",
	Starter2v2 = "Starter Arena 2v2",
	Starter3v3 = "Starter Arena 3v3",
	Starter4v4 = "Starter Arena 4v4",
}

-- Awards (INKWAVE_Systems.md §4.5). Keys are the medal ids a mode puts in CombatantResult.Medals.
local MEDALS: { [string]: MedalInfo } = {
	TurfKing = { Name = "Turf King", Icon = "Crown", Color = Color3.fromRGB(255, 198, 46) },
	TopInker = { Name = "Top Inker", Icon = "Droplet", Color = Color3.fromRGB(88, 214, 255) },
	TopSplatter = { Name = "Top Splatter", Icon = "Star", Color = Color3.fromRGB(255, 132, 64) },
	Untouchable = { Name = "Untouchable", Icon = "Shield", Color = Color3.fromRGB(196, 204, 222) },
	Survivor = { Name = "Survivor", Icon = "Heart", Color = Color3.fromRGB(222, 142, 84) },
	PurePainter = { Name = "Pure Painter", Icon = "Roller", Color = Color3.fromRGB(150, 230, 120) },
	MVP = { Name = "MVP", Icon = "Star", Color = Color3.fromRGB(255, 226, 64) },
}

-- Key hints shown in prompts, the special orb and the death screen (GAMEPLAY.md §6). Fallbacks only: Glyphs
-- reads the live InputConfig bindings first. (2026-10-07) The grenade moved to G (pad B since wave H); zoom: RMB / LS.
local KEYBOARD_KEYS: { [string]: string } =
	{ Special = "F", Squid = "SHIFT", Map = "TAB", SubWeapon = "G", Zoom = "RMB", Confirm = "Enter" }

local KEYS: { [string]: { [string]: string } } = {
	KeyboardMouse = KEYBOARD_KEYS,
	Gamepad = { Special = "Y", Squid = "LT", Map = "VIEW", SubWeapon = "B", Zoom = "LS", Confirm = "A" },
	Touch = { Special = "", Squid = "", Map = "MAP", SubWeapon = "", Confirm = "" },
}

local Catalog = {}

-- "GyreSplatling" -> "Gyre Splatling"; "turf_war" -> "Turf War". Never returns an empty string for a
-- non-empty id.
function Catalog.prettify(id: string): string
	if id == "" then
		return ""
	end
	local spaced = string.gsub(id, "[_%-]+", " ")
	spaced = string.gsub(spaced, "(%l)(%u)", "%1 %2")
	spaced = string.gsub(spaced, "(%u)(%u%l)", "%1 %2")
	spaced = string.gsub(spaced, "(%a)(%d)", "%1 %2")
	local words = {}
	for word in string.gmatch(spaced, "%S+") do
		table.insert(words, string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2))
	end
	return table.concat(words, " ")
end

local function configWeapon(weaponId: string): any
	local config = Deps.config("WeaponConfig")
	if config == nil then
		return nil
	end
	local weapons = if type(config.Weapons) == "table" then config.Weapons else config
	local entry = weapons[weaponId]
	return if type(entry) == "table" then entry else nil
end

function Catalog.weapon(weaponId: string?): WeaponInfo
	if weaponId == nil or weaponId == "" then
		return { Name = "", Archetype = "Shooter", Icon = "Shooter", Difficulty = 0, Description = "" }
	end
	local known = WEAPONS[weaponId]
	local sub = SUBS[weaponId] -- (weapon showroom) the Ink Grenade is an arsenal item too (the Utility slot)
	local fromConfig = configWeapon(weaponId)
	local archetype: Archetype = if known then known.Archetype else "Shooter"
	local name = if known then known.Name elseif sub then sub.Name else Catalog.prettify(weaponId)
	if fromConfig ~= nil then
		if type(fromConfig.Archetype) == "string" and ARCHETYPES[fromConfig.Archetype] then
			archetype = (fromConfig.Archetype :: any) :: Archetype
		end
		if type(fromConfig.DisplayName) == "string" and fromConfig.DisplayName ~= "" then
			name = fromConfig.DisplayName
		end
	end
	local difficulty = if known and known.Difficulty then known.Difficulty elseif sub and sub.Difficulty then sub.Difficulty else 0
	local description = if known and known.Description then known.Description elseif sub and sub.Description then sub.Description else ""
	return {
		Name = name,
		Archetype = archetype,
		Icon = if known and known.Icon then known.Icon else archetype,
		Difficulty = difficulty,
		Description = description,
	}
end

function Catalog.isArchetype(value: any): boolean
	return type(value) == "string" and ARCHETYPES[value] == true
end

function Catalog.specialName(specialId: string?): string
	if specialId == nil or specialId == "" then
		return "Special"
	end
	return SPECIALS[specialId] or Catalog.prettify(specialId)
end

function Catalog.subName(subId: string?): string
	if subId == nil or subId == "" then
		return ""
	end
	local known = SUBS[subId]
	return if known then known.Name else Catalog.prettify(subId)
end

-- Ink cost of a sub weapon: SubWeaponConfig when present (InkCost / Cost field), else the fallback.
function Catalog.subInkCost(subId: string?): number
	if subId == nil or subId == "" then
		return 70
	end
	local config = Deps.config("SubWeaponConfig")
	if config ~= nil then
		local subs = if type(config.Subs) == "table" then config.Subs else config
		local entry = subs[subId]
		if type(entry) == "table" then
			local cost = entry.InkCost or entry.Cost
			if type(cost) == "number" and cost == cost and cost > 0 then
				return cost
			end
		end
	end
	local known = SUBS[subId]
	return if known then known.InkCost else 70
end

function Catalog.modeName(modeId: string?): string
	if modeId == nil or modeId == "" then
		return ""
	end
	-- Shared/Modes/ModeCatalog (Chat 09) is the source of mode display names when present.
	local modeCatalog = Deps.shared({ "Modes", "ModeCatalog" })
	if modeCatalog ~= nil and type(modeCatalog.Get) == "function" then
		local ok, entry = pcall(modeCatalog.Get, modeId)
		if ok and type(entry) == "table" and type(entry.DisplayName) == "string" then
			return entry.DisplayName
		end
	end
	return MODES[modeId] or Catalog.prettify(modeId)
end

function Catalog.mapName(mapId: string?): string
	if mapId == nil or mapId == "" then
		return ""
	end
	return MAPS[mapId] or Catalog.prettify(mapId)
end

function Catalog.medal(medalId: string): MedalInfo
	return MEDALS[medalId] or { Name = Catalog.prettify(medalId), Icon = "Star", Color = Color3.fromRGB(196, 204, 222) }
end

-- Pad face-button style (Xbox / PlayStation), detected once from the connected pad's key strings.
local playStationPad: boolean? = nil

local function currentPadStyle(): Glyphs.PadStyle
	if playStationPad == nil then
		local ok, detected = pcall(Glyphs.DetectPadStyle, function(keyCode: Enum.KeyCode): string
			return UserInputService:GetStringForKeyCode(keyCode)
		end)
		playStationPad = ok and detected == "PlayStation"
	end
	return if playStationPad then "PlayStation" else "Xbox"
end

-- Forget the detected pad style (a pad was connected); the next gamepad key hint re-detects it.
function Catalog.resetPadStyle()
	playStationPad = nil
end

--[[
	Key-cap text for a gameplay/menu action on a device, from Shared/Input/Glyphs (so prompts follow
	InputConfig and PlayStation pads read CROSS / TRIANGLE / L2 ...). Touch has no key caps: prompts
	use touch wording there (Chat 23), so the minimap label reads "MAP", not "[MAP] MAP".
]]
function Catalog.key(device: Device, action: string): string
	if device == "Touch" then
		return ""
	end
	local style: Glyphs.PadStyle? = if device == "Gamepad" then currentPadStyle() else nil
	local ok, text = pcall(Glyphs.Text, action, device, style)
	if ok and type(text) == "string" and text ~= "" then
		return text
	end
	local row = KEYS[device] or KEYBOARD_KEYS
	return row[action] or ""
end

return Immutable.deepFreeze(Catalog)
