// The preview videos' timelines. Scene time t (video seconds) maps to simulation time (slow motion = 0.25x).
(function (root) {
  "use strict";
  const X = root.Xhair;
  const TEAM = [255, 138, 31]; // the player's team ink in the captures (orange)

  // n shots from `start`, `gap` apart
  const shots = (start, n, gap) => Array.from({ length: n }, (_, i) => ({ t: +(start + i * gap).toFixed(4), type: "shot" }));

  // A stateful input maker: weapon bloom from the shots (ShooterRules: +BloomPerShot per shot, full recovery in
  // BloomRecoveryTime), spread above the first-shot cone, plus scene-specific extras.
  function makeInput(events, cone, firstScale, perShot, recovery, extra) {
    return () => {
      let b = 0, i = 0, last = 0;
      const list = events.filter((e) => e.type === "shot").map((e) => e.t);
      return (now, dt) => {
        b = Math.max(0, b - (now - last) / recovery); last = now;
        while (i < list.length && list[i] <= now + 1e-9) { b = Math.min(1, b + perShot); i++; }
        const spread = cone * (X.lerp(firstScale, 1, b) - firstScale);
        return Object.assign({ spread }, extra ? extra(now) : {});
      };
    };
  }

  // ------------------------------------------------------------------ 1. squid mode (item 1)
  // The tilt follows the way the player moves (user, 2026-10-12): right = 20° clockwise, left = 20° the other way.
  const DIVE = 2.6, LEFT = 4.0, RIGHT = 5.3, SURFACE = 6.4;
  const squidEvents = [
    ...shots(1.0, 9, 0.1),
    { t: 1.5, type: "hit" }, { t: 1.8, type: "hit", kind: "head" },
    ...shots(6.9, 8, 0.1),
    { t: 7.3, type: "hit" }, { t: 7.6, type: "hit", kind: "kill" },
  ];
  // sideways movement relative to the camera (A / D): right before the dive, left at 4.0 s, right again at 5.3 s
  const lateralAt = (now) => (now >= 2.0 && now < LEFT ? 1 : now >= LEFT && now < RIGHT ? -1 : now >= RIGHT && now < SURFACE ? 1 : 0);
  const squidInput = (now) => ({
    squid: now >= DIVE && now < SURFACE,
    swim: now < 3.4 ? 0.6 : 1,
    lateral: lateralAt(now),
    hostile: now > 7.0 && now < 7.7,
  });
  // the 3-D view drifts against the movement (moving right slides the world left), smoothed like a follow camera
  function panAt(s) {
    let dx = 0;
    for (let u = 0; u < s; u += 1 / 120) dx += (-34 * lateralAt(u) - dx) * (1 - Math.exp(-5 / 120));
    return dx;
  }
  const squid = {
    dur: 8.6 + 3.0 + 3.0 + 3.0,
    title: "1 · SQUID MODE",
    sub: "the crosshair tilts toward the way you move",
    script: { init: { style: "Rifle", mag: 30, ink: TEAM }, events: squidEvents, makeInput: makeInput(squidEvents, 5.5, 0.45, 0.3, 0.28, squidInput) },
    // 0-8.6 real time, then at 1/4 speed: 8.6-11.6 the dive (sim 2.45-3.2), 11.6-14.6 the switch to the left
    // (sim 3.9-4.65), 14.6-17.6 the pop-out (sim 6.25-7.0)
    sim(t) {
      if (t < 8.6) return t;
      if (t < 11.6) return 2.45 + (t - 8.6) * 0.25;
      if (t < 14.6) return 3.9 + (t - 11.6) * 0.25;
      return 6.25 + (t - 14.6) * 0.25;
    },
    slow(t) { return t >= 8.6; },
    // the reference's matching moments: its slide snaps at 8.239 s and starts easing back at 8.807 s. It never tilts
    // left, so the switch has no reference (refNote).
    ref(t) {
      if (t >= 8.6 && t < 11.6) return 8.239 + (this.sim(t) - DIVE);
      if (t >= 14.6) return 8.807 + (this.sim(t) - SURFACE);
      return null;
    },
    refNote(t) { return t >= 11.6 && t < 14.6 ? ["Your video only tilts one way.", "New: moving left tilts it left."] : null; },
    keys(s) { const l = lateralAt(s); return { left: l < 0, right: l > 0, shift: s >= DIVE && s < SURFACE }; },
    background(s) {
      // kid -> squid: the real kid frame cross-fades to the real submerged frame while the camera dips into the ink
      const into = X.clamp((s - DIVE) / 0.12, 0, 1), out = X.clamp((s - SURFACE) / 0.12, 0, 1);
      const sq = s < SURFACE ? into : 1 - out;
      const dip = (u) => (u <= 0 || u >= 1 ? 0 : Math.sin(Math.PI * Math.pow(u, 0.6)) * (1 - u));
      const dy = -46 * dip((s - DIVE) / 0.45) + 40 * dip((s - SURFACE) / 0.45);
      const swim = X.clamp((s - DIVE) / (SURFACE - DIVE), 0, 1);
      const zoom = 1.06 + 0.03 * X.smooth(swim) * (s < SURFACE ? 1 : 1 - X.clamp((s - SURFACE) / 0.3, 0, 1));
      return { layers: [{ img: "kid", alpha: 1 }, { img: "squid", alpha: sq }], dy, dx: panAt(s), zoom, hud: "squid" };
    },
    captions(s) {
      if (s < 2.0) return ["Kid form: assault rifle crosshair, upright"];
      if (s < DIVE) return ["Moving right (D)"];
      if (s < DIVE + 0.6) return ["Dive while moving right: snaps 20° to the right in 0.05 s"];
      if (s < LEFT) return ["Swimming right: holds at 20° right, the gauge turns with it"];
      if (s < LEFT + 0.6) return ["Move left (A): snaps across to 20° left, just as fast"];
      if (s < RIGHT) return ["Swimming left"];
      if (s < RIGHT + 0.6) return ["Move right again (D): snaps back to the right"];
      if (s < SURFACE) return ["Swimming right"];
      if (s < SURFACE + 0.5) return ["Pop out: eases back upright in 0.22 s"];
      return ["Kid form again: shooting, enemy under the crosshair, splat"];
    },
  };

  // ------------------------------------------------------------------ 2. ink gauge (item 2)
  const gaugeEvents = [
    ...shots(1.0, 30, 0.1),
    { t: 1.9, type: "hit" },
    { t: 4.1, type: "reload", dur: 1.6 },
    ...shots(6.2, 10, 0.1),
    { t: 10.0, type: "switch", style: "Explosive", mag: 1, ammo: 1 },
    { t: 10.7, type: "shot" },
    { t: 10.9, type: "reload", dur: 2.0 },
  ];
  const gauge = {
    dur: 14.2,
    title: "2 · INK GAUGE",
    sub: "same size and spot as your video's recharge bar",
    script: { init: { style: "Rifle", mag: 30, ink: TEAM }, events: gaugeEvents, makeInput: makeInput(gaugeEvents, 5.5, 0.45, 0.3, 0.28) },
    sim: (t) => t,
    slow: () => false,
    ref(t) { return t < 10 ? 4.0 + ((t * 0.55) % 1.25) : 11.35 + ((t - 10) * 0.12) % 0.5; },
    background: () => ({ layers: [{ img: "kid", alpha: 1 }], dy: 0, dx: 0, zoom: 1, hud: "squid" }),
    ghost: (t) => (t > 0.2 && t < 2.6 ? Math.min(1, (t - 0.2) / 0.3, (2.6 - t) / 0.3) : 0),
    captions(s) {
      if (s < 1.0) return ["Hidden until the gun is used"];
      if (s < 3.4) return ["Each round drains the bar from the right; the drop fills in step"];
      if (s < 4.1) return ["Low (25 % or less): bar and drop pulse red"];
      if (s < 5.8) return ["Reload: refills left to right with the reload's progress"];
      if (s < 7.3) return ["Ready pop, then firing again"];
      if (s < 10) return ["Fades out 2 s after the last shot (0.45 s fade)"];
      return ["Rocket launcher: one round, so one shot empties it"];
    },
  };

  // ------------------------------------------------------------------ 3. one crosshair per weapon class (item 3)
  const ORDER = [
    { style: "Rifle", mag: 30, bg: "kidfull" },
    { style: "SMG", mag: 40, bg: "tp1" },
    { style: "Sniper", mag: 5, bg: "tp2" },
    { style: "Explosive", mag: 1, bg: "tp1" },
    { style: "Shotgun", mag: 6, bg: "tp2" },
    { style: "Pistol", mag: 12, bg: "tp1" },
  ];
  const BLOCK = 4.4, START = 0.6;
  const classEvents = [];
  const charge = [];
  const zoom = [];
  const hostile = [];
  ORDER.forEach((o, i) => {
    const b = START + i * BLOCK;
    if (i > 0) classEvents.push({ t: b, type: "switch", style: o.style, mag: o.mag });
    const at = (dt) => +(b + dt).toFixed(4);
    switch (o.style) {
      case "Rifle":
        classEvents.push(...shots(at(0.7), 9, 0.1), { t: at(1.2), type: "hit" }, { t: at(1.5), type: "hit", kind: "head" }, ...shots(at(2.5), 6, 0.1), { t: at(3.0), type: "hit", kind: "kill" });
        hostile.push([at(2.3), at(3.1)]);
        break;
      case "SMG":
        classEvents.push(...shots(at(0.6), 20, 0.065), { t: at(1.0), type: "hit" }, { t: at(1.3), type: "hit" }, ...shots(at(2.6), 12, 0.065), { t: at(3.2), type: "hit", kind: "kill" });
        hostile.push([at(2.4), at(3.3)]);
        break;
      case "Sniper":
        charge.push([at(0.5), at(1.15), at(1.6)]); // charge from, full at, fire at
        classEvents.push({ t: at(1.6), type: "shot" }, { t: at(1.65), type: "hit", kind: "head" });
        zoom.push([at(2.2), at(4.2)]);
        charge.push([at(2.6), at(3.15), at(3.5)]);
        classEvents.push({ t: at(3.5), type: "shot" }, { t: at(3.55), type: "hit", kind: "kill" });
        hostile.push([at(3.0), at(3.6)]);
        break;
      case "Explosive":
        classEvents.push({ t: at(0.8), type: "shot" }, { t: at(1.15), type: "hit", kind: "kill" }, { t: at(1.0), type: "reload", dur: 2.0 });
        break;
      case "Shotgun":
        classEvents.push({ t: at(0.8), type: "shot" }, { t: at(0.85), type: "hit" }, { t: at(1.75), type: "shot" }, { t: at(2.7), type: "shot" }, { t: at(2.75), type: "hit", kind: "kill" });
        hostile.push([at(2.4), at(2.8)]);
        break;
      case "Pistol":
        classEvents.push(...[0.7, 1.0, 1.3, 1.6, 1.9, 2.2].map((d) => ({ t: at(d), type: "shot" })), { t: at(1.35), type: "hit" }, { t: at(2.25), type: "hit", kind: "kill" });
        hostile.push([at(1.1), at(2.3)]);
        break;
    }
  });
  const within = (list, now) => list.some(([a, b]) => now >= a && now < b);
  const classInput = (now) => {
    let c = 0;
    for (const [a, full, fire] of charge) if (now >= a && now < fire) c = X.clamp((now - a) / (full - a), 0, 1);
    // SMG sprays wider and faster than the rifle; the shotgun / RPG have no bloom
    return { charge: c, zoom: within(zoom, now) ? 1 : 0, hostile: within(hostile, now) };
  };
  function blockAt(t) { return Math.max(0, Math.min(ORDER.length - 1, Math.floor((t - START) / BLOCK))); }
  const classes = {
    dur: START + ORDER.length * BLOCK + 0.4,
    title: "3 · CROSSHAIR PER CLASS",
    sub: "",
    script: { init: { style: "Rifle", mag: 30, ink: TEAM }, events: classEvents, makeInput: makeInput(classEvents, 6.5, 0.4, 0.22, 0.32, classInput) },
    sim: (t) => t,
    slow: () => false,
    ref: () => null,
    block: blockAt,
    order: ORDER,
    background(s) {
      const i = blockAt(s), b = START + i * BLOCK;
      const prev = i > 0 ? ORDER[i - 1].bg : ORDER[0].bg;
      const a = X.clamp((s - b) / 0.2, 0, 1);
      return { layers: [{ img: prev, alpha: 1 }, { img: ORDER[i].bg, alpha: a }], dy: 0, dx: 0, zoom: 1, hud: null };
    },
    captions(s) {
      const o = ORDER[blockAt(s)];
      const lines = {
        Rifle: "Cross + dot. Bloom opens the arms, each shot kicks them",
        SMG: "Four arcs + dot. Opens wide and shakes while spraying",
        Sniper: "( · ) Brackets close in as it charges, ring fills, gold flash at full",
        Explosive: "Blast ring. Dashed splash ring shows only while a rocket is loaded",
        Shotgun: "Pellet ring. Each pump kicks the ring out",
        Pistol: "Compact cross. Every click kicks hard and snaps back",
      };
      return [lines[o.style]];
    },
  };

  root.Scenes = { squid, gauge, classes, TEAM };
})(typeof window !== "undefined" ? window : globalThis);
