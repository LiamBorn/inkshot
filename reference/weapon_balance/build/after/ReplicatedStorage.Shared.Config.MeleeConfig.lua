--!strict
--[[
	MeleeConfig — Quick Melee, the GameplayNew HUD's "Quick Melee F" (plan D7 ★ A, reference/gameplay_new/PLAN.md;
	records in reference/gameplay_new_live/melee/CHANGES.md). F / pad R3 / touch MELEE swings the gun butt at whatever
	is right in front of you.

	Rules (the client predicts them in WeaponController:TryMelee, the server decides in WeaponService RequestMelee; the
	cone, the gate and the timing are the pure Shared/Weapons/MeleeMath):
	  * kid form only: alive, in a CanFire state (no squid, swim, roll, Super Jump or special), the match controls
	    unlocked; the client also refuses while the Map is held, a menu or the grenade aim is up, or a charge builds;
	  * WindUp s after the press the hit lands on the NEAREST hostile combatant whose hurtbox is within Range studs of
	    the attacker's chest and inside a HalfAngle-degree cone around the aim, with no wall in between (MaxTargets 1);
	  * Damage through the existing pipeline (ProjectileService:ApplyDamage -> DamageService:ApplyDamage) as a weapon
	    hit: SourceKind "Weapon", WeaponId "Melee", Tags { "Melee" }; splats, assists, the kill feed (Catalog "Quick
	    Melee" pictogram), points, quests and bots work as for any gun. Teammates are never candidates;
	  * Cooldown s from one swing start to the next; no ink.
	Server tolerance (the shots' lag compensation, WeaponService): the start is latency-bounded like a shot's ClientTime,
	victims are rewound by the shots' view delay at the strike, the attacker's chest is also tried carried forward along
	its observed velocity (the shots' origin lead), plus Server.RangeSlack studs and Server.AngleSlack degrees.
	Rollback: the module's attribute Enabled = false (the client never swings, the server refuses every request).
	Owner: GameplayNew melee session (2026-10-14).
]]

export type Config = {
	WeaponId: string,
	Tags: { string },
	Damage: number,
	Range: number,
	HalfAngle: number,
	WindUp: number,
	Cooldown: number,
	InkCost: number,
	MaxTargets: number,
	Attribute: string,
	Server: { RangeSlack: number, AngleSlack: number, CooldownSlack: number },
	Motion: { Strike: number, Hold: number, Recover: number, HoldsTrigger: number },
	Vfx: { SplatSize: number, Globs: number, GlobScale: number, MissGlobs: number, WallReach: number },
	Sounds: { Swing: string, HitBody: string, HitWall: string, Volume: number },
	Enabled: () -> boolean,
}

local MeleeConfig: Config = {
	WeaponId = "Melee", -- the DamageRequest / EliminationEvent weapon id (kill feed: UIController Catalog WEAPONS.Melee)
	Tags = { "Melee" },
	Damage = 70, -- 3 hits from full (200 HP)
	Range = 2.6, -- studs from the attacker's chest to the victim's hurtbox surface
	HalfAngle = 60, -- degrees around the aim
	WindUp = 0.25, -- s from the press to the hit
	Cooldown = 0.9, -- s from one swing start to the next
	InkCost = 0,
	MaxTargets = 1,
	-- combatant record attribute: the server time the latest accepted swing started (other clients play the swing)
	Attribute = "MeleeAt",
	Server = {
		RangeSlack = 0.75, -- studs: positions still differ a little after the rewind
		AngleSlack = 15, -- degrees: the server's aim is the request's or the relayed one, a few frames old
		CooldownSlack = 0.05, -- s: client and server round their clocks differently
	},
	-- the swing (Shared/Characters/MeleeMotion): wind-up = WindUp, then the strike, a hold and the recovery (s)
	Motion = {
		Strike = 0.07,
		Hold = 0.08,
		Recover = 0.28,
		HoldsTrigger = 0.4, -- s from the press the trigger stays up (no shot while the gun swings)
	},
	-- the smack (ProjectileRenderer's pack ink): a body splat + globs at the hit, a wall splat, or a small spray
	Vfx = {
		SplatSize = 1.1,
		Globs = 5,
		GlobScale = 0.55,
		MissGlobs = 3,
		WallReach = 0.6, -- studs past Range a wall in front still takes the splat
	},
	Sounds = {
		Swing = "RollerFlick",
		HitBody = "InkHitBody",
		HitWall = "InkHitWall",
		Volume = 0.8,
	},
	-- the rollback switch: the module's attribute Enabled (nil = on)
	Enabled = function(): boolean
		return script:GetAttribute("Enabled") ~= false
	end,
}

-- (2026-11-03, weapon balance; reference/weapon_balance) Shared.Config.BalanceConfig overrides the numbers above while
-- this module loads: one file for every weapon and ability. Its attribute Enabled = false restores these numbers.
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder, e.g. the rollback spec's, keeps its own numbers)
	(require :: any)(balanceApply).apply("MeleeConfig", MeleeConfig)
end

table.freeze(MeleeConfig.Tags)
table.freeze(MeleeConfig.Server)
table.freeze(MeleeConfig.Motion)
table.freeze(MeleeConfig.Vfx)
table.freeze(MeleeConfig.Sounds)
return table.freeze(MeleeConfig)
