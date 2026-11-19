/*
  balance.cjs - the InkShot balance model (2026-11-03, reference/weapon_balance).

  ONE copy of the maths, used by:
    * node model/run.cjs      -> the plan's tables (plan/metrics_*.json)
    * site/index.html          -> the Balance Editor (this file is inlined, so the page and the plan agree)

  It mirrors the live rules read from the WIP place (all byte-identical to live on 2026-11-03):
    damage zones   Shared/Weapons/HitZones   (zone by shot height: Head >= 4.6, Limb < 2.4; round(x * mult))
    falloff        HitZones.Falloff           (scale by distance flown, then the zone)
    hurtbox        Shared/Weapons/Hurtbox      (capsule axis feet+1.52 .. feet+4.28, hit = 1.52*0.95 + round radius)
    spread         Shared/Weapons/Spread       (r = cone*sqrt(U), vertical x0.55, bloom BEFORE the shot sets the cone)
    bursts         Archetypes/Common/ShooterRules
    magazines      Shared/Weapons/Magazine + Arsenal (auto reload 0.2 s after the emptying shot)
    flight         Shared/Weapons/Ballistics (straight for StraightTime, then gravity + v *= (1 - drag*dt))
    sniper         Archetypes/Common/ChargerRules (hitscan, full charge = Damage, else lerp(DamageMin, PartialMax, c))
    rocket splash  WeaponService/Archetypes/Common/ServerKit.Splash (linear Near -> Far over Radius from feet+2.8)
    grenade        SubWeaponConfig Blast: lerp(Min, Max, k^2), k = 1 - clamp((d - Full)/(Radius - Full))
    tidal slam     SpecialConfig Blast: Max inside KillRadius, else Min + (Max - Min)*OuterScale*(1 - u)
    ink tempest    PerSecond in a Radius column for Duration - RainStopsBefore
  Not modelled: movement, strafing, latency, aim assist, terrain. The target stands still; the shooter is
  grounded and holds the trigger (semi-auto: the fastest legal pull). Monte Carlo is seeded: same input, same output.
*/
(function (root) {
  "use strict";

  // ---------------------------------------------------------------- helpers
  function clone(o) { return JSON.parse(JSON.stringify(o)); }
  function get(obj, path) {
    let node = obj;
    for (const part of path.split(".")) {
      if (node == null) return undefined;
      node = node[part];
    }
    return node;
  }
  function set(obj, path, value) {
    const parts = path.split(".");
    let node = obj;
    for (let i = 0; i < parts.length - 1; i++) {
      if (node[parts[i]] == null || typeof node[parts[i]] !== "object") node[parts[i]] = {};
      node = node[parts[i]];
    }
    node[parts[parts.length - 1]] = value;
  }
  function lerp(a, b, t) { return a + (b - a) * t; }
  function clamp(x, a, b) { return Math.max(a, Math.min(b, x)); }
  function roundHp(x) { return x <= 0 ? 0 : Math.max(1, Math.floor(x + 0.5)); }
  function num(v, fallback) { return typeof v === "number" && isFinite(v) ? v : fallback; }
  // mulberry32: a small seeded generator so Node and the browser draw the same numbers
  function rng(seed) {
    let a = seed >>> 0;
    return function () {
      a = (a + 0x6d2b79f5) >>> 0;
      let t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  // ---------------------------------------------------------------- the items the model knows
  const GUNS = ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkRPG"];
  const PRIMARIES = ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper"];
  const DISTANCES = [5, 10, 15, 20, 25, 30, 40, 50, 60, 70, 80, 100, 120, 140];
  const SHORT = {
    InkAK: "AK", InkBurstRifle: "Burst Rifle", InkShotgun: "Shotgun", InkSniper: "Sniper",
    InkPistol: "Pistol", InkRPG: "RPG", InkGrenade: "Grenade", TidalSlam: "Tidal Slam",
    InkTempest: "Ink Tempest", Melee: "Quick Melee", Slide: "Slide",
  };

  // ---------------------------------------------------------------- world built from the configs
  function world(cfg) {
    const P = cfg.PlayerConfig, F = cfg.WeaponConfig.Framework;
    return {
      HP: P.Health.Max,
      RegenDelay: P.Health.RegenDelay,
      RegenRate: P.Health.RegenRate,
      RegenSwim: P.Health.RegenRateSubmerged,
      InkMax: P.Ink.Max,
      InkSwim: P.Ink.RefillSubmerged,
      InkKid: P.Ink.RefillKid,
      InkKidDelay: P.Ink.RefillKidDelay,
      RunSpeed: P.Movement.Run.TopSpeed,
      SwimSpeed: P.Movement.Swim.TopSpeed,
      Hurt: { Radius: P.Hurtbox.Radius, Scale: P.Hurtbox.ProjectileRadiusScale, Height: P.Hurtbox.KidHeight },
      HeadMin: F.HitZones.HeadMin,
      LimbMax: F.HitZones.LimbMax,
      Mult: F.HitZones.Multipliers,
      VerticalScale: F.SpreadVerticalScale,
      SwitchTime: F.Slots.SwitchTime,
      AutoReload: F.Magazine.AutoReloadDelay,
      TopUpDelay: num(F.Magazine.TopUpDelay, num(cfg["Arsenal.TopUpDelay"], 0.5)),
    };
  }

  // ---------------------------------------------------------------- zones and damage
  function zoneMult(W, def, zone) {
    if (def.Zones && typeof def.Zones[zone] === "number") return def.Zones[zone];
    return W.Mult[zone] != null ? W.Mult[zone] : 1;
  }
  function falloffScale(def, distance) {
    const f = def.Falloff;
    if (!f || distance <= f.Start) return 1;
    const t = clamp((distance - f.Start) / (f.End - f.Start), 0, 1);
    return 1 + (f.MinScale - 1) * t;
  }
  function hitDamage(W, def, zone, distance, base) {
    let amount = (base != null ? base : def.Damage) * falloffScale(def, distance);
    return roundHp(amount * zoneMult(W, def, zone));
  }
  function zoneDamages(W, def, distance) {
    if (def.Archetype === "Blaster") {
      const d = roundHp(def.Damage);
      return { Head: d, Body: d, Limb: d }; // rockets ignore hit zones (WeaponConfig InkRPG)
    }
    return {
      Head: hitDamage(W, def, "Head", distance || 0),
      Body: hitDamage(W, def, "Body", distance || 0),
      Limb: hitDamage(W, def, "Limb", distance || 0),
    };
  }

  // ---------------------------------------------------------------- cadence: when does the k-th shot leave?
  // Holds the trigger from t = 0 (sniper: starts charging at 0). Returns { times, reloads } for n shots.
  function shotSchedule(W, def, n, opts) {
    opts = opts || {};
    const times = [];
    const mag = def.Magazine;
    let ammo = mag ? mag.Size : Infinity;
    let t = 0;
    let burstCount = 0;
    let reloads = 0;
    const isCharger = def.Archetype === "Charger";
    const burst = def.Burst && def.Burst.Shots >= 2 ? def.Burst : null;
    const pull = def.SemiAuto ? Math.max(def.FireInterval, opts.SemiAutoPull || def.FireInterval) : def.FireInterval;
    if (isCharger) t = def.Charger.ChargeTime;
    for (let k = 0; k < n; k++) {
      if (ammo <= 0) {
        const last = times[times.length - 1];
        t = Math.max(t, last + W.AutoReload + mag.ReloadTime);
        if (isCharger) t += def.Charger.ChargeTime;
        ammo = mag.Size;
        burstCount = 0;
        reloads++;
      }
      times.push(t);
      ammo--;
      if (burst) {
        burstCount = burstCount >= burst.Shots ? 1 : burstCount + 1;
        t += burstCount < burst.Shots ? burst.ShotInterval : def.FireInterval;
        if (burstCount >= burst.Shots) burstCount = 0;
      } else if (isCharger) {
        t += def.FireInterval + def.Charger.ChargeTime;
      } else {
        t += pull;
      }
    }
    return { times, reloads };
  }

  // (2026-11-04) where a direct rocket bursts: on contact, the rocket's centre sits hurtbox reach + its own radius from
  // the body's axis, ~0.6 studs above the blast's victim point (feet + 2.8): ~2.7 studs for the Ink RPG
  function directBlastDistance(W, def) {
    const r = W.Hurt.Radius * W.Hurt.Scale + (def.Projectile ? def.Projectile.Radius : 0);
    return Math.hypot(r, 0.6);
  }

  // rounds per shot (pellets) and the per-round body damage at point blank
  function pelletsOf(def) { return def.Pellets && def.Pellets.Count >= 1 ? def.Pellets.Count : 1; }

  // ---------------------------------------------------------------- perfect aim (every round lands in the zone)
  function perfect(W, def, zone, distance) {
    const per = hitDamage(W, def, zone, distance || 0) * pelletsOf(def);
    if (def.Archetype === "Blaster") {
      // a direct rocket: Damage (no zones) + the blast at the impact (~2.7 studs from feet + 2.8)
      const b = def.Blaster;
      const splash = b.DirectSplash ? lerp(b.SplashDamageNear, b.SplashDamageFar, clamp(directBlastDistance(W, def) / b.SplashRadius, 0, 1)) : 0;
      const hit = def.Damage + splash;
      const shots = Math.ceil(W.HP / hit);
      const sched = shotSchedule(W, def, shots);
      return { PerShot: Math.round(hit), Shots: shots, TTK: sched.times[shots - 1], Reloads: sched.reloads };
    }
    const shots = Math.ceil(W.HP / per);
    const sched = shotSchedule(W, def, shots);
    return { PerShot: per, Shots: shots, TTK: sched.times[shots - 1], Reloads: sched.reloads };
  }

  // ---------------------------------------------------------------- flight past the straight phase
  // Vertical drop (studs) of a round reaching `distance`, or null when it cannot get there.
  function dropAt(def, distance) {
    const p = def.Projectile;
    if (!p) return def.Archetype === "Charger" ? (distance <= def.Charger.RangeMax + 1e-6 ? 0 : null) : 0;
    const straightTime = p.StraightTime === "math.huge" ? Infinity : p.StraightTime;
    const straight = p.Speed * straightTime;
    if (distance <= straight) {
      return distance / p.Speed <= p.Lifetime + 1e-9 ? 0 : null;
    }
    const s = distance - straight;
    const k = p.Drag;
    let t;
    if (k > 1e-9) {
      const arg = 1 - (s * k) / p.Speed;
      if (arg <= 0) return null;
      t = -Math.log(arg) / k;
    } else {
      t = s / p.Speed;
    }
    if (straightTime + t > p.Lifetime + 1e-9) return null;
    const g = p.Gravity;
    if (k > 1e-9) return (g / k) * (t - (1 - Math.exp(-k * t)) / k);
    return 0.5 * g * t * t;
  }
  // The furthest a level shot travels before it ends (straight + drag tail, capped by Lifetime).
  function maxReach(def) {
    const p = def.Projectile;
    if (!p) return def.Archetype === "Charger" ? def.Charger.RangeMax : 0;
    const st = p.StraightTime === "math.huge" ? Infinity : p.StraightTime;
    if (st >= p.Lifetime) return p.Speed * p.Lifetime;
    const tail = p.Lifetime - st;
    const k = p.Drag;
    const s = k > 1e-9 ? (p.Speed * (1 - Math.exp(-k * tail))) / k : p.Speed * tail;
    return p.Speed * st + s;
  }

  // ---------------------------------------------------------------- the capsule hit test (a level shot)
  function hitZone(W, x, y, roundRadius) {
    const H = W.Hurt;
    const reach = H.Radius * H.Scale + roundRadius;
    const bottom = H.Radius, top = Math.max(H.Radius, H.Height - H.Radius);
    const cy = clamp(y, bottom, top);
    const d = Math.hypot(x, y - cy);
    if (d >= reach) return null;
    const h = clamp(y, 0, H.Height);
    if (h >= W.HeadMin) return "Head";
    if (h < W.LimbMax) return "Limb";
    return "Body";
  }

  // ---------------------------------------------------------------- Monte Carlo duel at a distance
  // opts: { aim: "Chest"|"Head", zoom: bool, trials, seed, cap (s), semiPull }
  function simulate(W, def, distance, opts) {
    opts = opts || {};
    const trials = opts.trials || 400;
    const rand = rng((opts.seed || 1) * 7919 + Math.round(distance * 13) + (def.Id ? def.Id.length * 101 : 0));
    const cap = opts.cap || 6;
    const wobble = ((opts.wobble || 0) * Math.PI) / 180;
    const aimY = opts.aim === "Head" ? 5.2 : 3.4;
    const zoomP = def.Zoom || null;
    const spreadScale = opts.zoom && zoomP ? zoomP.SpreadScale : 1;
    const pelletScale = opts.zoom && zoomP && zoomP.PelletScale != null ? zoomP.PelletScale : 1;
    const isCharger = def.Archetype === "Charger";
    const isBlaster = def.Archetype === "Blaster";
    const pellets = def.Pellets && def.Pellets.Count >= 1 ? def.Pellets : null;
    const spread = def.Spread || { Ground: 0, Air: 0, FirstShotScale: 1, BloomPerShot: 0, BloomRecoveryTime: 1 };
    const roundRadius = isCharger ? Math.max(0, def.Charger.HitRadius - W.Hurt.Radius * W.Hurt.Scale) : (def.Projectile ? def.Projectile.Radius : 0.6);
    const drop = dropAt(def, distance);
    const sched = shotSchedule(W, def, 200, { SemiAutoPull: opts.semiPull });
    const ttks = [];
    let shotsFired = 0, roundsLanded = 0, roundsFired = 0, heads = 0, inkUsed = 0;
    const inkPer = def.Magazine ? def.Magazine.InkPerRound : def.InkCost || 0;
    for (let trial = 0; trial < trials; trial++) {
      let hp = W.HP;
      let bloomAfter = 0, last = null, ttk = null;
      for (let k = 0; k < sched.times.length; k++) {
        const t = sched.times[k];
        if (t > cap) break;
        shotsFired++;
        inkUsed += inkPer;
        const bloom = last == null ? 0 : (function () {
          const idle = t - last - def.FireInterval;
          return idle <= 0 ? clamp(bloomAfter, 0, 1) : Math.max(0, Math.min(1, bloomAfter) - idle / spread.BloomRecoveryTime);
        })();
        const cone = isCharger ? 0 : spread.Ground * (spread.FirstShotScale + (1 - spread.FirstShotScale) * bloom) * spreadScale;
        bloomAfter = clamp(bloom + spread.BloomPerShot, 0, 1);
        last = t;
        // the shot's own aim error
        const r = (cone * Math.PI / 180) * Math.sqrt(rand());
        const th = rand() * 2 * Math.PI;
        let yaw = r * Math.cos(th), pitch = r * Math.sin(th) * W.VerticalScale;
        if (wobble > 0) {
          // Box-Muller: the player's own tracking error against a moving target (not a game rule)
          const u1 = Math.max(1e-12, rand()), u2 = rand();
          const mag = Math.sqrt(-2 * Math.log(u1)) * wobble;
          yaw += mag * Math.cos(2 * Math.PI * u2);
          pitch += mag * Math.sin(2 * Math.PI * u2);
        }
        if (drop == null) { continue; } // out of reach: the round never arrives
        let damage = 0;
        const n = pellets ? pellets.Count : 1;
        for (let i = 0; i < n; i++) {
          let py = pitch, px = yaw;
          if (pellets && i > 0) {
            const pr = (pellets.Cone * pelletScale * Math.PI / 180) * Math.sqrt(rand());
            const pt = rand() * 2 * Math.PI;
            px += pr * Math.cos(pt);
            py += pr * Math.sin(pt) * (pellets.VerticalScale != null ? pellets.VerticalScale : W.VerticalScale);
          }
          const x = distance * Math.tan(px);
          const y = aimY + distance * Math.tan(py) - drop;
          roundsFired++;
          const zone = hitZone(W, x, y, roundRadius);
          if (isBlaster) {
            // direct hit: Damage + blast at the impact; a miss bursts behind/under the target: blast by miss distance
            const b = def.Blaster;
            if (zone) {
              roundsLanded++;
              damage += def.Damage + (b.DirectSplash ? lerp(b.SplashDamageNear, b.SplashDamageFar, clamp(directBlastDistance(W, def) / b.SplashRadius, 0, 1)) : 0);
            } else {
              const miss = Math.hypot(x, Math.max(0, y - 2.8)) + 1.0; // it lands a little behind the target
              if (miss <= b.SplashRadius) damage += lerp(b.SplashDamageNear, b.SplashDamageFar, clamp(miss / b.SplashRadius, 0, 1));
            }
            continue;
          }
          if (!zone) continue;
          roundsLanded++;
          if (zone === "Head") heads++;
          const base = isCharger ? def.Damage : def.Damage;
          damage += hitDamage(W, def, zone, distance, base);
        }
        hp -= damage;
        if (hp <= 0) { ttk = t - (isCharger ? 0 : 0); break; }
      }
      ttks.push(ttk);
    }
    const kills = ttks.filter((v) => v != null).sort((a, b) => a - b);
    const median = kills.length >= trials / 2 ? kills[Math.floor(trials / 2)] : null;
    const within = (s) => ttks.filter((v) => v != null && v <= s).length / trials;
    return {
      Distance: distance,
      Median: median,
      Mean: kills.length ? kills.reduce((a, b) => a + b, 0) / kills.length : null,
      KillRate: kills.length / trials,
      Within1s: within(1.0),
      Within06: within(0.6),
      HitRate: roundsFired ? roundsLanded / roundsFired : 0,
      HeadShare: roundsLanded ? heads / roundsLanded : 0,
      InkPerKill: kills.length ? (inkUsed / trials) / Math.max(1e-9, kills.length / trials) : null,
      Reach: drop != null,
    };
  }

  // ---------------------------------------------------------------- per-gun summary
  function gunSummary(W, def, opts) {
    opts = opts || {};
    const zones = zoneDamages(W, def, 0);
    const out = {
      Id: def.Id, Name: SHORT[def.Id] || def.DisplayName, Slot: def.Slot, Archetype: def.Archetype,
      Zones: zones,
      PerShotBody: zones.Body * pelletsOf(def),
      PerShotHead: zones.Head * pelletsOf(def),
      Body: perfect(W, def, "Body", 0),
      Head: perfect(W, def, "Head", 0),
      Range: def.Archetype === "Charger" ? def.Charger.RangeMax : def.Range,
      Reach: Math.round(maxReach(def)),
      MoveSpeedFiring: def.Archetype === "Charger" ? def.Charger.MoveSpeedCharging : def.MoveSpeedFiring,
    };
    // sustained body DPS over a magazine and its reload
    const mag = def.Magazine;
    if (mag) {
      const sched = shotSchedule(W, def, mag.Size);
      const isCharger = def.Archetype === "Charger";
      const span = sched.times[mag.Size - 1] - sched.times[0]; // first shot -> last shot of a full magazine
      const after = isCharger ? def.FireInterval + def.Charger.ChargeTime : def.FireInterval; // owed after the last shot
      const magDamage = out.PerShotBody * mag.Size;
      // the next magazine's first shot: AutoReloadDelay + ReloadTime after the last shot (+ a fresh charge)
      const cycle = span + Math.max(after, W.AutoReload + mag.ReloadTime + (isCharger ? def.Charger.ChargeTime : 0));
      out.MagDamage = magDamage;
      out.MagKills = magDamage / W.HP;
      out.MagTime = span + after;
      out.BurstDPS = magDamage / Math.max(1e-6, span + after);
      out.SustainDPS = magDamage / cycle;
      out.FullReloadInk = mag.Size * mag.InkPerRound;
      out.InkPerBodyKill = out.Body.Shots * mag.InkPerRound;
      out.KillsPerTank = W.InkMax / out.InkPerBodyKill;
      out.Cycle = cycle;
    }
    if (def.Archetype === "Blaster") {
      const b = def.Blaster;
      out.Splash = { Radius: b.SplashRadius, Near: b.SplashDamageNear, Far: b.SplashDamageFar };
      out.RocketCycle = Math.max(def.FireInterval, W.AutoReload + (mag ? mag.ReloadTime : 0), num(def.Cooldown, 0));
      out.UtilityCooldown = num(def.Cooldown, 0);
      out.RocketsPerMinute = 60 / out.RocketCycle;
      out.SplashOnlyHits = Math.ceil(W.HP / b.SplashDamageNear);
    }
    if (opts.curves !== false) {
      const trials = opts.trials || 400;
      const dist = opts.distances || DISTANCES;
      const wobble = opts.wobble != null ? opts.wobble : 0;
      out.Hip = dist.map((d) => simulate(W, def, d, { aim: "Chest", zoom: false, trials, seed: opts.seed, wobble }));
      out.Ads = dist.map((d) => simulate(W, def, d, { aim: "Chest", zoom: true, trials, seed: opts.seed, wobble }));
      out.AdsHead = dist.map((d) => simulate(W, def, d, { aim: "Head", zoom: true, trials, seed: opts.seed, wobble }));
      // effective range: the furthest distance whose zoomed chest-aim median stays within 1.5x the point-blank perfect TTK
      // (and at least 0.25 s more, so instant guns are not judged on a few ms)
      const limit = Math.max(out.Body.TTK * 1.5, out.Body.TTK + 0.25);
      let eff = 0;
      out.Ads.forEach((s) => { if (s.Median != null && s.Median <= limit + 1e-9) eff = s.Distance; });
      out.EffectiveRange = eff;
    }
    return out;
  }

  // ---------------------------------------------------------------- explosives and abilities
  function grenadeDamage(g, d) {
    const b = g.Blast;
    if (d > b.Radius) return 0;
    const k = 1 - clamp((d - b.FullDamageRadius) / (b.Radius - b.FullDamageRadius), 0, 1);
    return lerp(b.DamageMin, b.DamageMax, k * k);
  }
  function slamDamage(s, d) {
    const b = s.Blast;
    if (d > b.Radius) return 0;
    if (d <= b.KillRadius) return b.DamageMax;
    const u = clamp((d - b.KillRadius) / (b.Radius - b.KillRadius), 0, 1);
    return b.DamageMin + (b.DamageMax - b.DamageMin) * b.OuterScale * (1 - u);
  }
  function rocketSplash(def, d) {
    const b = def.Blaster;
    if (d > b.SplashRadius) return 0;
    return lerp(b.SplashDamageNear, b.SplashDamageFar, clamp(d / b.SplashRadius, 0, 1));
  }
  function radiusWhere(fn, maxR, threshold) {
    let r = -1;
    for (let d = 0; d <= maxR + 1e-9; d += 0.1) if (fn(d) >= threshold) r = d;
    return r < 0 ? 0 : Math.round(r * 10) / 10;
  }

  function abilities(W, cfg) {
    const subs = cfg.SubWeaponConfig, sp = cfg.SpecialConfig, melee = cfg.MeleeConfig, slide = cfg.SlideConfig;
    const g = subs.Subs.InkGrenade;
    const slam = sp.Specials.TidalSlam, storm = sp.Specials.InkTempest;
    const lock = sp.Lock;
    const slamCd = num(slam.Cooldown, lock.UseSeconds), stormCd = num(storm.Cooldown, lock.UseSeconds);
    // Tidal Slam timing: rise, hang, then a fall at Fall.Speed from the apex
    const rise = slam.Rise, hang = slam.Hang;
    const apex = rise.Speed * rise.Time - 0.5 * rise.Gravity * rise.Time * rise.Time + hang.EntrySpeed * 0 + hang.Speed * hang.Time;
    const slamTime = rise.Time + hang.Time + Math.max(0, apex) / slam.Fall.Speed;
    const stormRain = storm.Cloud.Duration - storm.Cloud.RainStopsBefore;
    const escape = storm.Cloud.Radius / W.RunSpeed;
    const meleeHits = Math.ceil(W.HP / melee.Damage);
    const out = {
      Grenade: {
        InkCost: g.InkCost, Cooldown: subs.GrenadeCooldown, Fuse: g.Fuse,
        Max: g.Blast.DamageMax, Min: g.Blast.DamageMin, Radius: g.Blast.Radius, Full: g.Blast.FullDamageRadius,
        R100: radiusWhere((d) => grenadeDamage(g, d), g.Blast.Radius, 100),
        R70: radiusWhere((d) => grenadeDamage(g, d), g.Blast.Radius, 70),
        PerMinute: 60 / Math.max(subs.GrenadeCooldown, 0.25),
        InkPerMinuteCap: (60 / Math.max(subs.GrenadeCooldown, 0.25)) * g.InkCost,
        Curve: [0, 2, 4, 6, 8, 10, 12].map((d) => ({ d, dmg: Math.round(grenadeDamage(g, d)) })),
        ThrowSpeed: g.Throw.Speed,
      },
      TidalSlam: {
        Cooldown: slamCd, SpawnLock: lock.Seconds, Duration: slamTime,
        KillRadius: slam.Blast.KillRadius, Radius: slam.Blast.Radius, Max: slam.Blast.DamageMax, Min: slam.Blast.DamageMin,
        EdgeOfKill: Math.round(slamDamage(slam, slam.Blast.KillRadius + 0.001)),
        Lethal: radiusWhere((d) => slamDamage(slam, d), slam.Blast.Radius, W.HP),
        Armor: slam.ArmorMultiplier, Invulnerable: slam.InvulnerableAfter,
        UsesPerMinute: 60 / (slamCd + slamTime),
        LethalArea: Math.PI * Math.pow(radiusWhere((d) => slamDamage(slam, d), slam.Blast.Radius, W.HP), 2),
        Curve: [0, 4, 8, 12, 12.8, 14, 16, 18, 20.8].map((d) => ({ d, dmg: Math.round(slamDamage(slam, d)) })),
      },
      InkTempest: {
        Cooldown: stormCd, SpawnLock: lock.Seconds, DPS: storm.Damage.PerSecond, Radius: storm.Cloud.Radius,
        Duration: stormRain, TTKUnder: W.HP / storm.Damage.PerSecond, EscapeTime: escape,
        EscapeDamage: Math.round(storm.Damage.PerSecond * escape),
        MaxDamage: Math.round(storm.Damage.PerSecond * stormRain),
        UsesPerMinute: 60 / (stormCd + storm.ThrowLock),
        Uptime: Math.min(1, stormRain / (stormCd + storm.ThrowLock)),
      },
      Melee: {
        Damage: melee.Damage, Range: melee.Range, Cooldown: melee.Cooldown, WindUp: melee.WindUp,
        Hits: meleeHits, TTK: melee.WindUp + (meleeHits - 1) * melee.Cooldown, FromFirstHit: (meleeHits - 1) * melee.Cooldown,
      },
      Slide: {
        Duration: slide.Duration, Peak: slide.PeakScale, Cooldown: slide.Cooldown,
        Distance: Math.round(W.RunSpeed * slide.Duration * (1 + (slide.PeakScale - 1) / (1 + slide.DecayPower)) * 10) / 10,
        ExtraDistance: Math.round(W.RunSpeed * slide.Duration * ((slide.PeakScale - 1) / (1 + slide.DecayPower)) * 10) / 10,
      },
    };
    return out;
  }

  // what finishes a target after a first hit: e.g. a grenade at its centre then AK body hits
  function combos(W, cfg, guns) {
    const g = cfg.SubWeaponConfig.Subs.InkGrenade;
    const melee = cfg.MeleeConfig;
    const rpg = guns.InkRPG;
    const firsts = [
      { Id: "GrenadeCentre", Name: "Grenade (centre)", Damage: Math.round(grenadeDamage(g, 0)) },
      { Id: "GrenadeEdge", Name: "Grenade (6 studs)", Damage: Math.round(grenadeDamage(g, 6)) },
      { Id: "RocketSplash", Name: "RPG splash (3 studs)", Damage: rpg ? Math.round(rocketSplash(rpg, 3)) : 0 },
      { Id: "Melee", Name: "Quick Melee", Damage: melee.Damage },
      { Id: "ShotgunPump", Name: "Shotgun pump (all pellets)", Damage: guns.InkShotgun ? hitDamage(W, guns.InkShotgun, "Body", 0) * pelletsOf(guns.InkShotgun) : 0 },
      { Id: "SniperBody", Name: "Sniper body (full)", Damage: guns.InkSniper ? hitDamage(W, guns.InkSniper, "Body", 0) : 0 },
    ];
    const finishers = [
      { Id: "AK", def: guns.InkAK }, { Id: "Burst Rifle", def: guns.InkBurstRifle }, { Id: "Pistol", def: guns.InkPistol },
      { Id: "Melee", melee: melee.Damage },
    ];
    return firsts.map((f) => {
      const left = W.HP - f.Damage;
      const row = { Id: f.Id, Name: f.Name, Damage: f.Damage, Left: Math.max(0, left), Finish: {} };
      finishers.forEach((fin) => {
        if (left <= 0) { row.Finish[fin.Id] = 0; return; }
        const per = fin.melee != null ? fin.melee : hitDamage(W, fin.def, "Body", 0);
        row.Finish[fin.Id] = Math.ceil(left / per);
      });
      return row;
    });
  }

  // which primary wins (lowest zoomed chest-aim median) at each distance
  function winners(summaries, ids, key) {
    key = key || "Ads";
    return DISTANCES.map((d, i) => {
      let best = null;
      ids.forEach((id) => {
        const s = summaries[id];
        if (!s || !s[key]) return;
        const m = s[key][i].Median;
        if (m == null) return;
        if (!best || m < best.ttk) best = { id, ttk: m };
      });
      return { d, best: best ? best.id : null, ttk: best ? best.ttk : null };
    });
  }

  // ---------------------------------------------------------------- the whole report for one config set
  function report(cfg, opts) {
    opts = opts || {};
    const W = world(cfg);
    const defs = cfg.WeaponConfig.Weapons;
    const guns = {};
    GUNS.forEach((id) => { if (defs[id]) guns[id] = defs[id]; });
    const summaries = {};
    GUNS.forEach((id) => { if (guns[id]) summaries[id] = gunSummary(W, guns[id], opts); });
    return {
      World: W,
      Guns: summaries,
      Abilities: abilities(W, cfg),
      Combos: combos(W, cfg, guns),
      Winners: opts.curves === false ? null : winners(summaries, PRIMARIES, "Ads"),
      WinnersHip: opts.curves === false ? null : winners(summaries, PRIMARIES, "Hip"),
    };
  }

  const api = {
    GUNS, PRIMARIES, DISTANCES, SHORT,
    clone, get, set, lerp, clamp, roundHp, rng,
    world, zoneDamages, hitDamage, falloffScale, shotSchedule, perfect, dropAt, maxReach, hitZone, simulate,
    gunSummary, grenadeDamage, slamDamage, rocketSplash, abilities, combos, winners, report,
  };
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  else root.BalanceModel = api;
})(typeof globalThis !== "undefined" ? globalThis : this);
