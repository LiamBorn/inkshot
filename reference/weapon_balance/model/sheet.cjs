/*
  sheet.cjs - the Balance Sheet: every number you can tune, where it lives in the game, and the plan's pick.

  One row per knob:
    id       the key in the Balance Sheet (and the future ReplicatedStorage.Shared.Config.BalanceConfig)
    item     the weapon / ability it belongs to (groups the editor)
    label    what it does, in plain words
    path     where the number lives today ("WeaponConfig.Weapons.InkAK.Damage"); "Extra.*" = not in the game yet
    unit, min, max, step
    rec      the plan's recommended value (omitted = keep today's)
    why      the reason (shown in the plan and the editor)
    code     true: the knob needs a small code change before the game reads it (plan §7, build B2)
    owner    a past decision of yours this knob touches (the plan must say so when it changes)
  apply(current, values) builds the full config set the model (and the export) uses, with the derived numbers:
    shooters: StraightTime = Range / Speed (your 2026-10-12 straight-shot rule), Lifetime keeps its tail;
    RPG: Range = Speed x Lifetime; Sniper: Range = RangeMax; Slide: Server.Cooldown = Cooldown - 0.3.
*/
(function (root) {
  "use strict";
  const M = typeof module !== "undefined" && module.exports ? require("./balance.cjs") : root.BalanceModel;

  const W = "WeaponConfig.Weapons.";
  const SUB = "SubWeaponConfig.Subs.InkGrenade.";
  const SP = "SpecialConfig.Specials.";

  const ITEMS = [
    { id: "Rules", name: "Match rules", section: "Rules", blurb: "Health, headshots, ink and the numbers every weapon shares." },
    { id: "InkAK", name: "Ink AK", section: "Primary", blurb: "The all-rounder and the yardstick: everything else is tuned against it." },
    { id: "InkBurstRifle", name: "Ink Burst Rifle", section: "Primary", blurb: "Three-round bursts; the mid-to-long-range precision rifle." },
    { id: "InkShotgun", name: "Ink Shotgun", section: "Primary", blurb: "Eight pellets per pump; owns close range." },
    { id: "InkSniper", name: "Ink Sniper", section: "Primary", blurb: "Hold to charge, hitscan on release; one-shot headshots." },
    { id: "InkPistol", name: "Ink Pistol", section: "Secondary", blurb: "Semi-auto sidearm: one shot per click." },
    { id: "InkRPG", name: "Ink RPG", section: "Utility", blurb: "A slow rocket: direct hits splat, the blast softens." },
    { id: "InkGrenade", name: "Ink Grenade", section: "Utility", blurb: "Thrown from the ink tank on G, with a cooldown." },
    { id: "Specials", name: "Specials (shared)", section: "Ability", blurb: "The lock after a spawn and after each use (the X ability)." },
    { id: "TidalSlam", name: "Tidal Slam", section: "Ability", blurb: "Leap and ground-pound shockwave, armoured while airborne." },
    { id: "InkTempest", name: "Ink Tempest", section: "Ability", blurb: "A thrown rain cloud that drips damage on whoever stands under it." },
    { id: "Melee", name: "Quick Melee", section: "Always on", blurb: "F: swing the gun butt at whoever is right in front of you." },
    { id: "Slide", name: "Slide", section: "Always on", blurb: "C: a short speed burst along the ground." },
    { id: "Passives", name: "Passives", section: "Passives", blurb: "Unlocked by kills with a weapon, two equipped per weapon." },
    { id: "Shop", name: "Shop prices", section: "Shop", blurb: "Coins to buy each weapon (wins pay ~200, splats 5 each)." },
  ];

  const K = [];
  function k(item, id, label, path, unit, min, max, step, extra) {
    K.push(Object.assign({ item, id: `${item}.${id}`, label, path, unit, min, max, step }, extra || {}));
  }

  // ---------------------------------------------------------------- rules
  k("Rules", "HP", "Health of every player and bot", "PlayerConfig.Health.Max", "HP", 100, 400, 10, { help: "Every breakpoint moves with it. Wave H set 200." });
  k("Rules", "HeadMult", "Headshot multiplier", "WeaponConfig.Framework.HitZones.Multipliers.Head", "x", 1, 3, 0.05, { help: "Direct hits above 4.6 studs. A weapon's own Head override wins." });
  k("Rules", "LimbMult", "Leg-shot multiplier", "WeaponConfig.Framework.HitZones.Multipliers.Limb", "x", 0.5, 1, 0.05, { help: "Direct hits below 2.4 studs." });
  k("Rules", "RegenDelay", "Regen starts after (no damage)", "PlayerConfig.Health.RegenDelay", "s", 0.5, 5, 0.1);
  k("Rules", "RegenRate", "Regen speed", "PlayerConfig.Health.RegenRate", "HP/s", 10, 120, 2);
  k("Rules", "RegenSwim", "Regen speed while swimming in your ink", "PlayerConfig.Health.RegenRateSubmerged", "HP/s", 20, 300, 5);
  k("Rules", "SwitchTime", "Weapon switch time", "WeaponConfig.Framework.Slots.SwitchTime", "s", 0.05, 1, 0.05, { help: "From a switch until the new slot can fire. The Quick Draw passive halves it." });
  k("Rules", "AutoReload", "Auto reload starts after the last round", "WeaponConfig.Framework.Magazine.AutoReloadDelay", "s", 0, 1, 0.05);
  k("Rules", "TopUpDelay", "Gun refills by itself after you stop firing", "WeaponConfig.Framework.Magazine.TopUpDelay", "s", 0.1, 3, 0.1, { code: true, help: "Was hard-coded in Shared.Weapons.Arsenal (0.5); the build moved it to WeaponConfig.Framework.Magazine.", owner: "2026-10-12: the gun refills when you stop shooting (your pick)" });
  k("Rules", "InkMax", "Ink tank size", "PlayerConfig.Ink.Max", "ink", 50, 200, 5, { help: "Reloads, grenades and rockets all draw from it." });
  k("Rules", "InkSwim", "Ink refill while swimming", "PlayerConfig.Ink.RefillSubmerged", "ink/s", 10, 100, 1);
  k("Rules", "InkKid", "Ink refill standing up", "PlayerConfig.Ink.RefillKid", "ink/s", 0, 40, 0.5);
  k("Rules", "InkKidDelay", "Standing refill waits after ink use", "PlayerConfig.Ink.RefillKidDelay", "s", 0, 3, 0.1);
  k("Rules", "EnemyInkDPS", "Damage per second on enemy ink", "PlayerConfig.EnemyInk.DamagePerSecond", "HP/s", 0, 100, 2, { help: "Never splats on its own (stops at 1 HP)." });
  k("Rules", "SpawnProtection", "Spawn protection", "PlayerConfig.Respawn.SpawnProtection", "s", 0, 5, 0.1);
  k("Rules", "AssistWindow", "Assist window", "PlayerConfig.Health.AssistWindow", "s", 1, 10, 0.5);

  // ---------------------------------------------------------------- shooters
  function shooter(id, o) {
    const p = W + id + ".";
    k(id, "Damage", o.dmgLabel || "Damage per hit (body)", p + "Damage", "HP", 1, o.dmgMax || 200, 1, o.Damage);
    if (o.head !== false) k(id, "HeadMult", "Headshot multiplier (this gun)", p + "Zones.Head", "x", 1, 3, 0.05, Object.assign({ help: "Empty = the shared multiplier.", optional: true }, o.Head));
    k(id, "FireInterval", o.fiLabel || "Time between shots", p + "FireInterval", "s", 0.03, 3, 0.01, o.FireInterval);
    if (o.burst) {
      k(id, "BurstShots", "Rounds per burst", p + "Burst.Shots", "rounds", 2, 6, 1, o.BurstShots);
      k(id, "BurstGap", "Time between rounds in a burst", p + "Burst.ShotInterval", "s", 0.03, 0.2, 0.01, o.BurstGap);
    }
    if (o.pellets) {
      k(id, "Pellets", "Pellets per pump", p + "Pellets.Count", "pellets", 1, 16, 1, o.Pellets);
      k(id, "Cone", "Pellet cone", p + "Pellets.Cone", "deg", 1, 20, 0.5, o.Cone);
      k(id, "FalloffStart", "Full damage up to", p + "Falloff.Start", "studs", 0, 60, 1, o.FalloffStart);
      k(id, "FalloffEnd", "Weakest at", p + "Falloff.End", "studs", 5, 100, 1, o.FalloffEnd);
      k(id, "FalloffMin", "Weakest damage share", p + "Falloff.MinScale", "x", 0.05, 1, 0.05, o.FalloffMin);
    }
    k(id, "MagSize", "Magazine", p + "Magazine.Size", "rounds", 1, 100, 1, o.MagSize);
    k(id, "Reload", "Reload time", p + "Magazine.ReloadTime", "s", 0.2, 8, 0.05, o.Reload);
    k(id, "InkPerRound", "Ink per round reloaded", p + "Magazine.InkPerRound", "ink", 0, 60, 0.05, o.InkPerRound);
    if (o.range !== false) {
      k(id, "Range", "Straight-shot range", p + "Range", "studs", 10, 200, 1, Object.assign({ help: "Rounds fly dead straight this far, then drop a little. Order must stay Shotgun < Pistol < AK < Burst < Sniper.", owner: "2026-10-12 straight shots / 10-04 longer range (your picks)" }, o.Range));
      k(id, "Speed", "Round speed", p + "Projectile.Speed", "studs/s", 30, 400, 1, o.Speed);
    }
    if (o.spread !== false) {
      k(id, "SpreadGround", "Spread at full bloom (on the ground)", p + "Spread.Ground", "deg", 0, 20, 0.1, o.SpreadGround);
      k(id, "SpreadAir", "Spread in the air", p + "Spread.Air", "deg", 0, 30, 0.1, o.SpreadAir);
      if (o.bloom !== false) {
        k(id, "FirstShot", "First-shot spread share", p + "Spread.FirstShotScale", "x", 0, 1, 0.05, o.FirstShot);
        k(id, "BloomPerShot", "Bloom per shot", p + "Spread.BloomPerShot", "x", 0, 1, 0.05, o.BloomPerShot);
        k(id, "BloomRecovery", "Bloom recovers in", p + "Spread.BloomRecoveryTime", "s", 0.05, 2, 0.01, o.BloomRecovery);
      }
    }
    k(id, "MoveFiring", "Move speed while firing", p + "MoveSpeedFiring", "studs/s", 4, 30, 0.2, Object.assign({ help: "Running is 24." }, o.MoveFiring));
    k(id, "ZoomSpread", "Zoomed spread share", p + "Zoom.SpreadScale", "x", 0.05, 1, 0.05, o.ZoomSpread);
    if (o.pellets) k(id, "ZoomPellets", "Zoomed pellet cone share", p + "Zoom.PelletScale", "x", 0.1, 1, 0.05, o.ZoomPellets);
    k(id, "ZoomIn", "Zoom-in time", p + "Zoom.InTime", "s", 0.05, 1, 0.01, o.ZoomIn);
    k(id, "ZoomMove", "Move speed while zoomed", p + "Zoom.MoveSpeed", "studs/s", 4, 30, 0.5, o.ZoomMove);
  }

  shooter("InkAK", {});
  shooter("InkBurstRifle", {
    burst: true,
    Damage: { rec: 36, why: "A whole burst of headshots (3 x 70 = 210) splats in 0.14 s today, and its body kill (0.51 s) ties the AK while it out-ranges it. At 36: no one-burst kill (3 heads = 189), body 0.58 s, so the AK wins up close and the rifle wins past ~60 studs." },
  });
  shooter("InkShotgun", {
    pellets: true, dmgLabel: "Damage per pellet (body)",
    Damage: { rec: 21, why: "Two pumps of 128 (0.60 s) lose to the AK (0.50 s) even at 5 studs, so the shotgun wins nowhere. 21 x 8 = 168 a pump: still two pumps, now with a faster pump." },
    FireInterval: { rec: 0.45, why: "Two pumps in 0.45 s beat the AK (0.50 s) inside ~20 studs, the shotgun's job." },
    Head: { rec: 1.2, why: "With 21 a pellet, the old 1.5 (32 a head pellet) would splat with any 5 head pellets of 8, even zoomed at 15 studs. 1.2 (25) needs all 8 on the head: a one-pump kill only for a point-blank headshot." },
    MoveFiring: { rec: 20, why: "The close-range gun was slower than the AK while firing (17.6 vs 18.4). 20 lets it chase." },
  });
  shooter("InkPistol", {
    Damage: { rec: 35, why: "Seven clicks (0.90 s) is slow even for a sidearm. 35 splats in six (0.75 s), so switching to it beats reloading the AK (1.8 s)." },
    bloom: true,
  });

  // ---------------------------------------------------------------- sniper (Charger)
  (function () {
    const id = "InkSniper", p = W + id + ".";
    k(id, "Damage", "Full-charge damage (body)", p + "Damage", "HP", 30, 300, 1, { help: "Head x1.75 = 210: a one-shot headshot." });
    k(id, "HeadMult", "Headshot multiplier (this gun)", p + "Zones.Head", "x", 1, 3, 0.05, { help: "Empty = the shared multiplier.", optional: true });
    k(id, "ChargeTime", "Charge time to full", p + "Charger.ChargeTime", "s", 0.2, 2, 0.05, { rec: 0.65, why: "0.55 s from scoping to a one-shot headshot leaves almost no time to react to the laser. 0.65 keeps it snappy." });
    k(id, "Bolt", "Bolt time after a shot", p + "FireInterval", "s", 0.1, 2, 0.05);
    k(id, "PartialMin", "Quick-shot damage (no charge)", p + "Charger.DamageMin", "HP", 0, 200, 1);
    k(id, "PartialMax", "Quick-shot damage (almost full)", p + "Charger.DamagePartialMax", "HP", 0, 200, 1, { help: "Partial charges never one-shot." });
    k(id, "RangeMin", "Range of a tap", p + "Charger.RangeMin", "studs", 10, 200, 1);
    k(id, "RangeMax", "Range at full charge", p + "Charger.RangeMax", "studs", 30, 300, 1, { owner: "2026-10-04 longer range (your pick)" });
    k(id, "MagSize", "Magazine", p + "Magazine.Size", "rounds", 1, 20, 1);
    k(id, "Reload", "Reload time", p + "Magazine.ReloadTime", "s", 0.2, 8, 0.05);
    k(id, "InkPerRound", "Ink per round reloaded", p + "Magazine.InkPerRound", "ink", 0, 60, 0.5);
    k(id, "MoveCharging", "Move speed while charged", p + "Charger.MoveSpeedCharging", "studs/s", 2, 24, 0.2);
    k(id, "ZoomIn", "Scope-in time", p + "Zoom.InTime", "s", 0.05, 1, 0.01);
    k(id, "ZoomMove", "Move speed while scoped", p + "Zoom.MoveSpeed", "studs/s", 2, 24, 0.5);
  })();

  // ---------------------------------------------------------------- RPG (Blaster + Rocket)
  (function () {
    const id = "InkRPG", p = W + id + ".";
    k(id, "Damage", "Direct-hit damage", p + "Damage", "HP", 0, 400, 5, { rec: 140, why: "A direct rocket bursts ~2.7 studs from the blast's victim point, so it adds ~65 of the 80 blast: 140 + ~65 still splats (130 would not). The softer blast keeps the rocket a skill shot, not a cannon." });
    k(id, "SplashNear", "Blast damage at the centre", p + "Blaster.SplashDamageNear", "HP", 0, 300, 5, { rec: 80, why: "Two near-misses (2 x 90) plus any hit were splats every 4.4 s." });
    k(id, "SplashFar", "Blast damage at the edge", p + "Blaster.SplashDamageFar", "HP", 0, 200, 5);
    k(id, "SplashRadius", "Blast radius", p + "Blaster.SplashRadius", "studs", 2, 30, 0.5);
    k(id, "Cooldown", "Cooldown after each rocket (like the grenade's)", p + "Cooldown", "s", 0, 30, 0.5, { code: true, rec: 8, why: "Today the RPG has no cooldown: a rocket every 2.2 s (27 a minute) in the slot where the grenade waits 10 s. 8 s makes it a choice against the grenade, not a better grenade.", help: "New: the RPG shares the grenade's G-slot cooldown (GrenadeLockedUntil), so the HUD's countdown just works." });
    k(id, "Speed", "Rocket speed", p + "Projectile.Speed", "studs/s", 20, 300, 1, { help: "Slow enough to dodge is the point." });
    k(id, "Lifetime", "Rocket flight time", p + "Projectile.Lifetime", "s", 0.2, 5, 0.05, { help: "Range = speed x flight time (bursts mid-air at the end)." });
    k(id, "Reload", "Reload time", p + "Magazine.ReloadTime", "s", 0.2, 8, 0.05);
    k(id, "InkPerRound", "Ink per rocket", p + "Magazine.InkPerRound", "ink", 0, 100, 1);
    k(id, "FireInterval", "Time between rockets", p + "FireInterval", "s", 0.2, 5, 0.05);
    k(id, "MoveFiring", "Move speed while firing", p + "MoveSpeedFiring", "studs/s", 4, 30, 0.2);
    k(id, "Spread", "Aim error (on the ground)", p + "Spread.Ground", "deg", 0, 10, 0.1);
    k(id, "ZoomIn", "Zoom-in time", p + "Zoom.InTime", "s", 0.05, 1, 0.01);
  })();

  // ---------------------------------------------------------------- grenade
  k("InkGrenade", "InkCost", "Ink per throw", SUB + "InkCost", "ink", 0, 100, 1, { owner: "2026-10-10: unlimited grenades paid with half the tank (your pick)" });
  k("InkGrenade", "Cooldown", "Cooldown after each throw", "SubWeaponConfig.GrenadeCooldown", "s", 0, 30, 0.5, { owner: "2026-10-16 GameplayHUDNew D10: 10 s per throw (your pick)" });
  k("InkGrenade", "ThrowSpeed", "Throw speed (range)", SUB + "Throw.Speed", "studs/s", 20, 150, 1, { owner: "2026-10-10: longer throw, 72 (your pick)" });
  k("InkGrenade", "Fuse", "Fuse after it lands", SUB + "Fuse", "s", 0.1, 3, 0.05);
  k("InkGrenade", "Radius", "Blast radius", SUB + "Blast.Radius", "studs", 2, 30, 0.5);
  k("InkGrenade", "FullRadius", "Full damage inside", SUB + "Blast.FullDamageRadius", "studs", 0, 10, 0.5);
  k("InkGrenade", "Max", "Damage at the centre", SUB + "Blast.DamageMax", "HP", 0, 400, 5);
  k("InkGrenade", "Min", "Damage at the edge", SUB + "Blast.DamageMin", "HP", 0, 200, 5);

  // ---------------------------------------------------------------- specials
  k("Specials", "SpawnLock", "Locked after every spawn", "SpecialConfig.Lock.Seconds", "s", 0, 30, 0.5, { owner: "2026-10-07: unlocked only by waiting out the countdown (your rule)" });
  k("Specials", "Cooldown", "Locked after every use (both specials)", "SpecialConfig.Lock.UseSeconds", "s", 0, 60, 0.5, { owner: "2026-10-16 GameplayHUDNew D9: 10 s after each use (your pick)", help: "Each special can override it below (new)." });

  k("TidalSlam", "Cooldown", "Cooldown after a Slam (overrides the shared one)", SP + "TidalSlam.Cooldown", "s", 0, 60, 0.5, { code: true, rec: 20, owner: "2026-10-16 D9: 10 s for both specials (your pick)", why: "A guaranteed splat inside 12.8 studs every ~11 s, with 75% damage taken off while airborne, beats every gun up close. Reverses your 10 s pick for the Slam only; set it back to 10 any time." });
  k("TidalSlam", "KillRadius", "Splats everyone inside", SP + "TidalSlam.Blast.KillRadius", "studs", 0, 30, 0.2, { rec: 8, why: "12.8 studs is a third of the shotgun's whole range. 8 still splats anyone you land on." });
  k("TidalSlam", "Max", "Damage inside the kill radius", SP + "TidalSlam.Blast.DamageMax", "HP", 0, 500, 5, { rec: 220, why: "360 was 1.8 x the health bar; 220 still splats (200 HP) with a little room for armour rules later." });
  k("TidalSlam", "Radius", "Shockwave radius", SP + "TidalSlam.Blast.Radius", "studs", 2, 40, 0.2, { rec: 16 });
  k("TidalSlam", "Min", "Damage at the shockwave edge", SP + "TidalSlam.Blast.DamageMin", "HP", 0, 300, 5, { rec: 60, why: "110 at the very edge plus one AK burst was a splat from 20 studs away." });
  k("TidalSlam", "OuterScale", "Ring damage curve", SP + "TidalSlam.Blast.OuterScale", "x", 0, 1, 0.05, { rec: 0.5, help: "Ring damage = Min + (Max - Min) x this x (1 - how far out)." });
  k("TidalSlam", "Armor", "Damage taken while leaping", SP + "TidalSlam.ArmorMultiplier", "x", 0, 1, 0.05, { rec: 0.5, why: "x0.25 made the leap nearly untouchable; x0.5 lets a focused enemy shoot it down." });
  k("TidalSlam", "Invulnerable", "Untouchable after landing", SP + "TidalSlam.InvulnerableAfter", "s", 0, 2, 0.05, { rec: 0.15 });
  k("TidalSlam", "BotRange", "Bots slam when an enemy is within", SP + "TidalSlam.Bots.Range", "studs", 2, 40, 0.5, { rec: 9, why: "Bots should only slam when the target is inside the new kill radius." });

  k("InkTempest", "Cooldown", "Cooldown after a Tempest (overrides the shared one)", SP + "InkTempest.Cooldown", "s", 0, 60, 0.5, { code: true, rec: 16, owner: "2026-10-16 D9: 10 s for both specials (your pick)", why: "A 6.5 s cloud every ~10 s keeps one over the fight 60% of the time per player. 16 s: about 38%." });
  k("InkTempest", "DPS", "Damage per second under the cloud", SP + "InkTempest.Damage.PerSecond", "HP/s", 0, 200, 1, { rec: 76, why: "With fewer clouds, each one should matter: a splat in 2.6 s standing under it." });
  k("InkTempest", "Duration", "Cloud lasts", SP + "InkTempest.Cloud.Duration", "s", 1, 15, 0.1);
  k("InkTempest", "Radius", "Cloud radius", SP + "InkTempest.Cloud.Radius", "studs", 2, 30, 0.2);
  k("InkTempest", "Drift", "Cloud drift speed", SP + "InkTempest.Cloud.DriftSpeed", "studs/s", 0, 20, 0.2);
  k("InkTempest", "ThrowSpeed", "Throw speed", SP + "InkTempest.Throw.Speed", "studs/s", 20, 150, 1);

  // ---------------------------------------------------------------- always on
  k("Melee", "Damage", "Damage per swing", "MeleeConfig.Damage", "HP", 0, 200, 1, { help: "With the new shotgun, a pump (168) + a swing splats; today a pump + a swing leaves 2 HP." });
  k("Melee", "Range", "Reach", "MeleeConfig.Range", "studs", 0.5, 10, 0.1);
  k("Melee", "HalfAngle", "Cone (each side of the aim)", "MeleeConfig.HalfAngle", "deg", 10, 90, 1);
  k("Melee", "WindUp", "Wind-up before the hit", "MeleeConfig.WindUp", "s", 0, 1, 0.01);
  k("Melee", "Cooldown", "Time between swings", "MeleeConfig.Cooldown", "s", 0.2, 3, 0.05);
  k("Slide", "Duration", "Slide length", "SlideConfig.Duration", "s", 0.1, 1.5, 0.05);
  k("Slide", "Peak", "Speed boost at the start", "SlideConfig.PeakScale", "x", 1, 3, 0.05);
  k("Slide", "Cooldown", "Cooldown", "SlideConfig.Cooldown", "s", 0.3, 5, 0.1);

  // ---------------------------------------------------------------- passives (generated from the live list)
  const PASSIVE_REC = {
    // RPG Hot Loader: once the RPG has a cooldown, a faster reload alone barely matters; it should shorten the cooldown.
    "InkRPG.HotLoader": { why: "With the new 8 s RPG cooldown, Hot Loader should shorten the cooldown (x0.85 = 6.8 s), not the reload.", note: "the build points its Mod at the cooldown" },
  };
  function passives(current) {
    const list = current.PassiveConfig.Weapons;
    for (const weapon of Object.keys(list)) {
      list[weapon].forEach((ps, i) => {
        ps.Mods.forEach((m, j) => {
          const extra = PASSIVE_REC[`${weapon}.${ps.Id}`] || {};
          const last = m.Path.split(".").pop();
          k("Passives", `${weapon}.${ps.Id}${ps.Mods.length > 1 ? "." + last : ""}`, `${M.SHORT[weapon] || weapon}: ${ps.Name}${ps.Mods.length > 1 ? " (" + last + ")" : ""}`,
            `PassiveConfig.Weapons.${weapon}.${i}.Mods.${j}.Value`, m.Op === "*" ? "x" : "+", m.Op === "*" ? 0.3 : -10, m.Op === "*" ? 2 : 20, m.Op === "*" ? 0.01 : 1,
            Object.assign({ help: ps.Text, passive: { weapon, id: ps.Id, name: ps.Name, tier: i + 1, path: m.Path, op: m.Op } }, extra));
        });
      });
    }
    k("Passives", "Unlock1", "Kills to unlock tier I", "PassiveConfig.Unlocks.0", "kills", 0, 1000, 1);
    k("Passives", "Unlock2", "Kills to unlock tier II", "PassiveConfig.Unlocks.1", "kills", 0, 2000, 1);
    k("Passives", "Unlock3", "Kills to unlock tier III", "PassiveConfig.Unlocks.2", "kills", 0, 5000, 1);
    k("Passives", "Slots", "Passives equipped per weapon", "PassiveConfig.Slots", "slots", 0, 3, 1, { owner: "2026-10-13: passives on, 2 per weapon (your pick)" });
  }

  // ---------------------------------------------------------------- shop
  ["InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG"].forEach((id) =>
    k("Shop", id, `${M.SHORT[id]} price`, `ItemCatalog.Arsenal.${id}.Price`, "coins", 0, 50000, 50));

  // ---------------------------------------------------------------- building the list (passives need the live data)
  let built = null;
  function knobs(current) {
    if (built) return built;
    passives(current);
    built = K.slice();
    return built;
  }

  // fields the build added (absent from configs read before it): their behaviour before the build
  const BEFORE_BUILD = {
    "Rules.TopUpDelay": (c) => (c["Arsenal.TopUpDelay"] != null ? c["Arsenal.TopUpDelay"] : 0.5),
    "InkRPG.Cooldown": () => 0,
    "TidalSlam.Cooldown": (c) => c.SpecialConfig.Lock.UseSeconds,
    "InkTempest.Cooldown": (c) => c.SpecialConfig.Lock.UseSeconds,
  };
  function currentValue(current, knob) {
    const v = M.get(current, knob.path);
    if (v === undefined && BEFORE_BUILD[knob.id]) return BEFORE_BUILD[knob.id](current);
    return v === undefined ? null : v;
  }

  // values(name, current): { [id]: value } for "Current" or "Recommended"
  function values(name, current) {
    const out = {};
    for (const knob of knobs(current)) {
      const cur = currentValue(current, knob);
      out[knob.id] = name === "Recommended" && knob.rec !== undefined ? knob.rec : cur;
    }
    return out;
  }

  // apply(current, values) -> a full config set with the values written in and the derived numbers updated
  function apply(current, vals) {
    const cfg = M.clone(current);
    cfg.Extra = cfg.Extra || {};
    for (const knob of knobs(current)) {
      if (!(knob.id in vals)) continue;
      const v = vals[knob.id];
      if (v === null || v === undefined || v === "") continue;
      M.set(cfg, knob.path, v);
    }
    const weapons = cfg.WeaponConfig.Weapons, base = current.WeaponConfig.Weapons;
    // shooters: straight across Range (StraightTime = Range / Speed), the drop tail kept
    // (only when a source number moved, so today's values stay byte-for-byte today's)
    for (const id of ["InkAK", "InkBurstRifle", "InkShotgun", "InkPistol"]) {
      const w = weapons[id], b = base[id];
      if (!w || !w.Projectile) continue;
      if (w.Range === b.Range && w.Projectile.Speed === b.Projectile.Speed) continue;
      const tail = b.Projectile.Lifetime - b.Projectile.StraightTime;
      w.Projectile.StraightTime = Math.round((w.Range / w.Projectile.Speed) * 1000) / 1000;
      w.Projectile.Lifetime = Math.round((w.Projectile.StraightTime + tail) * 1000) / 1000;
    }
    const rpg = weapons.InkRPG, rpgBase = base.InkRPG;
    if (rpg && (rpg.Projectile.Speed !== rpgBase.Projectile.Speed || rpg.Projectile.Lifetime !== rpgBase.Projectile.Lifetime)) {
      rpg.Range = Math.round(rpg.Projectile.Speed * rpg.Projectile.Lifetime);
    }
    if (weapons.InkSniper) weapons.InkSniper.Range = weapons.InkSniper.Charger.RangeMax;
    if (cfg.SlideConfig && cfg.SlideConfig.Server && cfg.SlideConfig.Cooldown !== current.SlideConfig.Cooldown) {
      cfg.SlideConfig.Server.Cooldown = Math.max(0, Math.round((cfg.SlideConfig.Cooldown - 0.3) * 100) / 100);
    }
    return cfg;
  }

  // ---------------------------------------------------------------- the in-game Balance file (BalanceConfig.lua)
  function luaNumber(v) {
    if (typeof v === "boolean") return v ? "true" : "false";
    if (typeof v !== "number" || !isFinite(v)) return "nil";
    const r = Math.round(v * 1e6) / 1e6;
    return String(r);
  }
  function luaKey(key) { return /^[A-Za-z_][A-Za-z0-9_]*$/.test(key) ? key : `["${key}"]`; }
  // values -> the module text; meta = { source: "Plan" | "Yours" | "Today", stamp: string }
  function toLua(current, vals, meta) {
    meta = meta || {};
    const list = knobs(current);
    const lines = [];
    lines.push("--!strict");
    lines.push("--[[");
    lines.push("\tBalanceConfig - every weapon and ability balance number of InkShot in one place.");
    lines.push(`\tWritten by the Balance Editor page (reference/weapon_balance), ${meta.source || "Plan"} values${meta.stamp ? ", " + meta.stamp : ""}.`);
    lines.push("\tEdit a number, then press Play. Each value overrides the number at its path in WeaponConfig,");
    lines.push("\tSubWeaponConfig, SpecialConfig, PlayerConfig, MeleeConfig, SlideConfig, PassiveConfig or ItemCatalog");
    lines.push("\t(the map lives in BalanceConfig.Paths). Worked out on load, never typed here: a shooter's");
    lines.push("\tProjectile.StraightTime = Range / Speed and its Lifetime keeps its drop tail; the RPG's Range = Speed x Lifetime;");
    lines.push("\tthe Sniper's Range = RangeMax; the Slide's server cooldown = Cooldown - 0.3; passive texts from the numbers.");
    lines.push("\tRollback: set this ModuleScript's attribute Enabled = false (every config keeps its own numbers).");
    lines.push("]]");
    lines.push("");
    lines.push("return {");
    lines.push("\tVersion = 1,");
    lines.push(`\tSource = "${(meta.source || "Plan") + (meta.stamp ? " " + meta.stamp : "")}",`);
    for (const item of ITEMS) {
      const rows = list.filter((kn) => kn.item === item.id);
      if (!rows.length) continue;
      lines.push("");
      lines.push(`\t-- ${item.name}: ${item.blurb}`);
      lines.push(`\t${luaKey(item.id)} = {`);
      // nest the rest of the id (Passives.InkAK.QuickMag -> InkAK = { QuickMag = ... }); Maps keep the order
      const root = new Map();
      for (const kn of rows) {
        const rest = kn.id.slice(item.id.length + 1).split(".");
        let node = root;
        for (let i = 0; i < rest.length - 1; i++) {
          if (!node.has(rest[i])) node.set(rest[i], new Map());
          node = node.get(rest[i]);
        }
        node.set(rest[rest.length - 1], kn);
      }
      function emit(node, depth) {
        const tabs = "\t".repeat(depth);
        for (const [key, entry] of node) {
          if (entry instanceof Map) {
            lines.push(`${tabs}${luaKey(key)} = {`);
            emit(entry, depth + 1);
            lines.push(`${tabs}},`);
            continue;
          }
          const kn = entry;
          const v = vals[kn.id];
          const today = currentValue(current, kn);
          const note = `${kn.label}${kn.unit ? " (" + kn.unit + ")" : ""}${today !== v && today != null ? ", today " + luaNumber(today) : ""}${kn.code ? " [new: needs the build's code change]" : ""}`;
          if (v === null || v === undefined || v === "") lines.push(`${tabs}-- ${luaKey(key)} = nil, -- ${note}; unset = the shared value`);
          else lines.push(`${tabs}${luaKey(key)} = ${luaNumber(v)}, -- ${note}`);
        }
      }
      emit(root, 2);
      lines.push("\t},");
    }
    lines.push("}");
    return lines.join("\n") + "\n";
  }

  // knob id -> { module, path } for BalanceConfig.Paths (generated, never hand-edited)
  function pathsLua(current) {
    const lines = ["--!strict", "-- BalanceConfig.Paths - generated from reference/weapon_balance/model/sheet.cjs. Do not edit by hand.", "return {"];
    for (const kn of knobs(current)) {
      const dot = kn.path.indexOf(".");
      const luaPath = kn.path.slice(dot + 1).split(".").map((seg) => (/^\d+$/.test(seg) ? String(Number(seg) + 1) : seg)).join(".");
      lines.push(`\t["${kn.id}"] = { "${kn.path.slice(0, dot)}", "${luaPath}" },`);
    }
    lines.push("}");
    return lines.join("\n") + "\n";
  }

  const api = { ITEMS, knobs, currentValue, values, apply, toLua, pathsLua };
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  else root.BalanceSheet = api;
})(typeof globalThis !== "undefined" ? globalThis : this);
