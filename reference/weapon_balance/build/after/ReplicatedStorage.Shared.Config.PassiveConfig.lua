--!strict
--[[
	PassiveConfig — the weapons' passive abilities (Weapons screen build, 2026-10-13; reference/weapons_redesign/PLAN.md
	§5, the user's decisions D5-D7: all recommendations).

	Every arsenal weapon has three passives (tiers I, II, III). A passive unlocks once the player's all-time kills with
	that weapon (profile WeaponKills[ItemId], counted at match end) reach `Unlocks[tier]`; unlocks are derived from the
	kills and never stored. Up to `Slots` passives are equipped per weapon (profile v9 `Passives[ItemId]`, saved with
	RequestSetPassives, checked by InventoryService), and a weapon keeps them in every loadout.

	`Mods` describe the change to the weapon's numbers ({ Path, Op, Value }: Op "*" multiplies, "+" adds; Path is a
	dotted path into the weapon's WeaponConfig / SubWeaponConfig entry, except `SwitchTime`, a per-weapon field the
	gameplay layer adds). The Weapons screen shows them, and (2026-10-13, the user: "turn on the passive effects now")
	combat applies them through Shared.Weapons.WeaponTuning while `EffectsEnabled` is true. The WeaponTuning module's
	"Enabled" attribute overrides it live (false = plain numbers everywhere). Names are original
	(reference/ip_safe_redesign).

	  PassiveConfig.get(itemId) -> { Passive }?            the weapon's three passives, tier order
	  PassiveConfig.find(itemId, passiveId) -> (Passive?, tier?)
	  PassiveConfig.unlockedCount(kills) -> number          tiers unlocked by that many kills (0..3)
	  PassiveConfig.isUnlocked(itemId, passiveId, kills) -> boolean
	  PassiveConfig.seenKey(kind, id) -> string             the profile's Seen keys: "Skin:<SkinId>", "Passive:<Item>.<Id>"
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type Mod = { Path: string, Op: string, Value: number }

export type Passive = {
	Id: string,
	Name: string,
	Text: string, -- the short effect line ("Reloads 15% faster")
	Detail: string, -- the exact change ("Reload 1.6 s -> 1.36 s")
	Icon: string, -- the glyph the Weapons screen draws (reload, grip, ammo, bolt, scope, cone, reach, timer, blast)
	Mods: { Mod },
}

local function p(id: string, name: string, icon: string, text: string, detail: string, mods: { Mod }): Passive
	return { Id = id, Name = name, Icon = icon, Text = text, Detail = detail, Mods = mods }
end

local function mod(path: string, op: string, value: number): Mod
	return { Path = path, Op = op, Value = value }
end

local Config = {
	Unlocks = { 10, 50, 150 }, -- kills with the weapon that unlock tiers I, II, III
	Slots = 2, -- passives equipped per weapon
	EffectsEnabled = true, -- (2026-10-13) combat applies the mods (Shared.Weapons.WeaponTuning); was false (D6)
	MaxSeen = 256, -- profile Seen keys kept
	MaxSeenPerRequest = 32, -- RequestMarkSeen keys per request

	Weapons = {
		InkAK = {
			p("QuickMag", "Quick Mag", "reload", "Reloads 15% faster", "Reload 1.6 s -> 1.36 s", { mod("Magazine.ReloadTime", "*", 0.85) }),
			p("SteadyGrip", "Steady Grip", "grip", "Spray stays tighter", "Bloom per shot -25%", { mod("Spread.BloomPerShot", "*", 0.75) }),
			p("DeepMag", "Deep Mag", "ammo", "+6 rounds per magazine", "Magazine 30 -> 36", { mod("Magazine.Size", "+", 6) }),
		},
		InkBurstRifle = {
			p("SnapBurst", "Snap Burst", "bolt", "10% less time between bursts", "Burst gap 0.3 s -> 0.27 s", { mod("FireInterval", "*", 0.9) }),
			p("TightGroup", "Tight Group", "grip", "Bursts land closer together", "Spread -25%", { mod("Spread.Ground", "*", 0.75), mod("Spread.Air", "*", 0.75) }),
			p("QuickScope", "Quick Scope", "scope", "Zooms in 40% faster", "Zoom 0.22 s -> 0.13 s", { mod("Zoom.InTime", "*", 0.6) }),
		},
		InkShotgun = {
			p("Choke", "Choke", "cone", "Pellet cone 15% tighter", "Cone 7 -> 6 degrees", { mod("Pellets.Cone", "*", 0.85) }),
			p("SlugReach", "Slug Reach", "reach", "Full damage 4 studs further", "Falloff starts 13 -> 17 studs", { mod("Falloff.Start", "+", 4) }),
			p("FastPump", "Fast Pump", "reload", "Reloads 15% faster", "Reload 2.2 s -> 1.87 s", { mod("Magazine.ReloadTime", "*", 0.85) }),
		},
		InkSniper = {
			p("HairTrigger", "Hair Trigger", "bolt", "Charges 10% faster", "Charge 0.55 s -> 0.5 s", { mod("Charger.ChargeTime", "*", 0.9) }),
			p("FastScope", "Fast Scope", "scope", "Zooms in 40% faster", "Zoom 0.25 s -> 0.15 s", { mod("Zoom.InTime", "*", 0.6) }),
			p("BoltOil", "Bolt Oil", "reload", "Reloads 15% faster", "Reload 2.4 s -> 2.04 s", { mod("Magazine.ReloadTime", "*", 0.85) }),
		},
		InkPistol = {
			p("QuickDraw", "Quick Draw", "bolt", "Pulls out twice as fast", "Switch 0.3 s -> 0.15 s", { mod("SwitchTime", "*", 0.5) }),
			p("ExtendedClip", "Extended Clip", "ammo", "+4 rounds per magazine", "Magazine 12 -> 16", { mod("Magazine.Size", "+", 4) }),
			p("SteadyAim", "Steady Aim", "grip", "Spread 30% tighter", "Spread 2 -> 1.4 degrees", { mod("Spread.Ground", "*", 0.7), mod("Spread.Air", "*", 0.7) }),
		},
		InkGrenade = {
			p("LongThrow", "Long Throw", "reach", "Throws 12% further", "Throw speed 72 -> 81", { mod("Throw.Speed", "*", 1.12) }),
			p("ShortFuse", "Short Fuse", "timer", "Bursts 25% sooner", "Fuse 0.95 s -> 0.71 s", { mod("Fuse", "*", 0.75) }),
			p("BigSplash", "Big Splash", "blast", "Blast 10% wider", "Blast radius 12 -> 13.2 studs", { mod("Blast.Radius", "*", 1.1) }),
		},
		InkRPG = {
			p("BigBang", "Big Bang", "blast", "Blast 12% wider", "Splash radius 10 -> 11.2 studs", { mod("Blaster.SplashRadius", "*", 1.12) }),
			-- (2026-11-03, weapon balance D11) the RPG's new cooldown, not its reload; the Detail is written from the numbers
			p("HotLoader", "Hot Loader", "reload", "Recharges 15% faster", "Cooldown 8 s -> 6.8 s", { mod("Cooldown", "*", 0.85) }),
			p("LongFlight", "Long Flight", "reach", "Rockets fly 20% further", "Range 98 -> 118 studs", { mod("Projectile.Lifetime", "*", 1.2), mod("Range", "*", 1.2) }),
		},
	} :: { [string]: { Passive } },
}

local Api = Config :: any

function Api.get(itemId: string): { Passive }?
	return Config.Weapons[itemId]
end

function Api.find(itemId: string, passiveId: string): (Passive?, number?)
	local list = Config.Weapons[itemId]
	if list == nil then
		return nil, nil
	end
	for tier, passive in list do
		if passive.Id == passiveId then
			return passive, tier
		end
	end
	return nil, nil
end

function Api.unlockedCount(kills: number?): number
	local count = 0
	local have = if type(kills) == "number" then kills else 0
	for _, need in Config.Unlocks do
		if have >= need then
			count += 1
		end
	end
	return count
end

function Api.isUnlocked(itemId: string, passiveId: string, kills: number?): boolean
	local _, tier = Api.find(itemId, passiveId)
	return tier ~= nil and tier <= Api.unlockedCount(kills)
end

function Api.seenKey(kind: string, id: string): string
	return kind .. ":" .. id
end

-- (2026-11-03, weapon balance; reference/weapon_balance) Shared.Config.BalanceConfig overrides the numbers above while
-- this module loads (the passives' values and Unlocks / Slots); a passive whose numbers moved gets its Detail written
-- from the numbers. Its attribute Enabled = false restores these numbers.
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
	(require :: any)(balanceApply).apply("PassiveConfig", Config)
end
return Immutable.deepFreeze(Config)
