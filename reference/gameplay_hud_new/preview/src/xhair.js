// The LIVE crosshair (UIController.MatchHud.Screens.CrosshairRig, CrosshairConfig) as drawn by the crosshair-redesign
// preview (copied from reference/crosshair_redesign/preview/xhair.js on 2026-10-16). The one change: draw() takes
// o.color, so GameplayHUDNew can tint the whole rig on your hits (white / yellow / red); and (user, 2026-10-16: "change
// the cursor to look like the video reference") the reference's look: pure white parts with only a faint soft edge in
// place of the navy outline, and the "( )" brackets as chunky as the video's.
// INKWAVE crosshair redesign: preview engine.
// Canvas 2D in the HUD's design space (1920 x 1080; on the user's 1440 x 900 Mac the HUD draws this at x0.75).
// Every size below is a design pixel. The reference numbers come from reference_video (RIVALS, 2880 x 1800
// physical px): design px = physical px x 2/3. See ../PLAN.md section 2 for the measurements.
(function (root) {
  "use strict";
  const DEG = Math.PI / 180;

  // ---------------------------------------------------------------- look
  const LOOK = {
    white: [255, 255, 255],
    outline: "rgba(10,14,24,0.26)", // the reference has no outline: a faint soft edge only, so white still reads on white floors
    outlineW: 0.7,
    hostile: [255, 76, 86], // GameplayScreen's enemy-hover red (unchanged)
    red: [255, 58, 70],
    gold: [255, 208, 70],
  };

  // ---------------------------------------------------------------- the six crosshairs
  // rest: how far the parts sit from the centre with no bloom; perDeg: px per degree of the weapon's live
  // Spread (ReticleState.Spread); kick: px added per shot (decays with the bloom).
  const STYLES = {
    Rifle: { label: "ASSAULT RIFLE", guns: "Ink AK  ·  Ink Burst Rifle", kind: "cross", len: 8, w: 2.7, dot: 2.7, rest: 25, kick: 5, perDeg: 4, max: 62 },
    SMG: { label: "SMG", guns: "ready for the first SMG", kind: "arcs", r: 17, arc: 48, w: 2.7, dot: 2.7, kick: 3, jitter: 1.4, perDeg: 3.4, max: 48 },
    Sniper: { label: "SNIPER", guns: "Ink Sniper", kind: "brackets", h: 37, sag: 4, w: 3.8, dot: 3.4, rest: 97, charged: 24, ads: 70, kick: 62, ring: 11, ringW: 2.4 },
    Explosive: { label: "EXPLOSIVE", guns: "Ink RPG", kind: "blast", r: 19, w: 2.6, notch: 6, outer: 34, dashes: 8, dot: 2.7, kick: 0.6, perDeg: 3 },
    Shotgun: { label: "SHOTGUN", guns: "Ink Shotgun", kind: "ring", r: 30, w: 2.3, tick: 7, dot: 2.7, kick: 0.24, perDeg: 3 },
    Pistol: { label: "PISTOL", guns: "Ink Pistol", kind: "cross", len: 6, w: 2.7, dot: 2.7, rest: 17, kick: 13, perDeg: 4, max: 44, pistol: true },
  };

  // ---------------------------------------------------------------- motion (all measured or chosen; PLAN.md 3)
  const MOTION = {
    bloomOpen: 30, // 1/s: opens to 85 % in ~0.06 s (reference: 38 -> 54 px in 2 frames)
    bloomClose: 14, // 1/s: closes to 85 % in ~0.13 s (reference: 54 -> 38 in ~0.11 s)
    kickClose: 14,
    sniperKickClose: 9, // reference brackets: 145 -> 241 -> 189 -> 147 over ~0.3 s
    tilt: 20, // degrees (reference: 20.0 every time). Right = clockwise, left = counter-clockwise.
    tiltIn: 0.05, // s: the reference snaps in one frame; 0.05 s keeps it from popping. Same for a side switch.
    tiltOutTau: 0.075, // s: exponential settle, 95 % back in ~0.22 s (reference: 20 -> 14 -> 10 -> 4 -> 0)
    squidPop: 27, // px: the arms burst open on the dive (reference: +40 physical px)
    squidHold: 12, // px at full swim speed
    squidSettle: 4, // 1/s: pop -> hold
    // Which way it tilts (user, 2026-10-12): toward the way the player moves, relative to the camera.
    sideDead: 0.3, // sideways movement (-1..1, camera-relative) needed to pick or change the side
    sideTurn: 45, // degrees/s of camera turn that picks the side while moving straight (D2)
    sidePop: 10, // px: the arms open a little again on a side switch
    switchOut: 0.08,
    switchIn: 0.22,
    hitPop: 0.16,
    hitTicks: 0.16,
    killTicks: 0.36,
    readyPop: 0.16,
    hostileRate: 25,
  };

  // ---------------------------------------------------------------- the ink gauge (item 2)
  // Same size and spot as the reference's recharge widget: icon centre (+95.5, +94.5) phys, 46 px;
  // bar centre (+95.5, +140) phys, 63 x 12. In design px (x 2/3):
  const GAUGE = {
    iconX: 63.7, iconY: 63, icon: 30.7,
    barX: 63.7, barY: 93.3, barW: 42, barH: 8,
    track: 0.34, // track opacity (reference: translucent white)
    ghost: 0.38, // the icon's not-yet-filled part
    fadeIn: 0.18, fadeOut: 0.45, idle: 2.0, low: 0.25, follow: 12,
  };

  const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
  const lerp = (a, b, t) => a + (b - a) * t;
  const smooth = (t) => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
  const easeOut = (t) => 1 - Math.pow(1 - clamp(t, 0, 1), 3);
  const backOut = (t) => { t = clamp(t, 0, 1); const c = 1.9; return 1 + (c + 1) * Math.pow(t - 1, 3) + c * Math.pow(t - 1, 2); };
  const approach = (v, target, rate, dt) => target + (v - target) * Math.exp(-rate * dt);
  const mix = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
  const rgba = (c, a) => `rgba(${c[0] | 0},${c[1] | 0},${c[2] | 0},${a})`;
  const hash = (n) => { const s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s); };

  // ---------------------------------------------------------------- simulation
  function create(opts) {
    opts = opts || {};
    const S = {
      t: 0,
      style: opts.style || "Rifle", prev: null, switchAt: -9,
      gap: 0, kick: 0, shots: 0, shotAt: -9,
      squid: false, squidAt: -9, surfaceAt: -9, tilt: 0, tiltFrom: 0, lean: 0, pop: 0, side: 1, sideAt: -9,
      charge: 0, fullAt: -9,
      hostile: 0, hitAt: -9, hitKind: "hit",
      reloading: false, reloadAt: -9, reloadDur: 1, reloadFrom: 0, readyAt: -9,
      ammo: opts.mag || 30, mag: opts.mag || 30, usedAt: -9,
      shown: -1, gaugeAlpha: 0, refilling: false, inkMode: false, ink: 1,
      loaded: true, armedAt: -9, ink3: opts.ink || [255, 138, 31],
    };

    function event(e) {
      const st = STYLES[S.style];
      switch (e.type) {
        case "shot": {
          S.shots++; S.shotAt = S.t; S.usedAt = S.t;
          if (st.kind === "brackets") { S.kick = st.kick; S.charge = 0; }
          else if (st.kind === "blast" || st.kind === "ring") S.kick += st.kick;
          else S.kick += st.kick;
          if (!S.inkMode) S.ammo = Math.max(0, S.ammo - 1);
          if (st.kind === "blast") S.loaded = false;
          break;
        }
        case "hit": S.hitAt = S.t; S.hitKind = e.kind || "hit"; break;
        case "switch": {
          S.prev = { style: S.style, gap: S.gap, kick: S.kick, charge: S.charge, loaded: S.loaded };
          S.style = e.style; S.switchAt = S.t; S.kick = 0; S.charge = 0;
          S.mag = e.mag || S.mag; S.ammo = e.ammo != null ? e.ammo : S.mag; S.loaded = S.ammo > 0;
          S.reloading = false; S.shown = -1;
          break;
        }
        case "reload": S.reloading = true; S.reloadAt = S.t; S.reloadDur = e.dur || 1.6; S.reloadFrom = S.ammo / S.mag; S.usedAt = S.t; break;
        case "ammo": S.ammo = e.ammo; if (e.mag) S.mag = e.mag; break;
        case "hideGauge": S.usedAt = -9; S.shown = -1; S.gaugeAlpha = 0; break;
      }
    }

    // input: { spread (deg), squid, swim (0..1), lateral (-1..1: sideways movement relative to the camera, right +),
    //   yawRate (deg/s, right +), sideBy ("both" | "move" | "turn", D2), hostile, charge (0..1), zoom (0..1) }
    function step(dt, input) {
      S.t += dt;
      const st = STYLES[S.style];
      // bloom
      const spreadPx = st.perDeg ? Math.min(st.max || 99, (input.spread || 0) * st.perDeg) : 0;
      S.gap = approach(S.gap, spreadPx, spreadPx > S.gap ? MOTION.bloomOpen : MOTION.bloomClose, dt);
      S.kick = approach(S.kick, 0, st.kind === "brackets" ? MOTION.sniperKickClose : MOTION.kickClose, dt);
      // squid tilt (item 1): toward the way the player moves. Sideways movement decides; while moving straight the
      // camera's turn decides (D2); otherwise it keeps the last side (right to start, like the reference).
      const squid = !!input.squid;
      const lat = input.lateral || 0, yaw = input.yawRate || 0, by = input.sideBy || "both";
      let side = S.side || 1;
      if (by !== "turn" && Math.abs(lat) > MOTION.sideDead) side = Math.sign(lat);
      else if (by !== "move" && Math.abs(yaw) > MOTION.sideTurn) side = Math.sign(yaw);
      if (squid && !S.squid) { S.side = side; S.squidAt = S.t; S.tiltFrom = S.tilt; S.pop = Math.max(S.pop, MOTION.squidPop); }
      else if (squid && side !== S.side) { S.side = side; S.squidAt = S.t; S.tiltFrom = S.tilt; S.pop = Math.max(S.pop, MOTION.sidePop); S.sideAt = S.t; }
      else if (!squid) S.side = side;
      if (!squid && S.squid) S.surfaceAt = S.t;
      S.squid = squid;
      S.lean = 0;
      if (squid) {
        const p = (S.t - S.squidAt) / MOTION.tiltIn;
        const target = MOTION.tilt * S.side;
        S.tilt = p < 1 ? lerp(S.tiltFrom, target, easeOut(p)) : target;
        S.pop = approach(S.pop, MOTION.squidHold * clamp(input.swim == null ? 1 : input.swim, 0, 1), MOTION.squidSettle, dt);
      } else {
        S.tilt *= Math.exp(-dt / MOTION.tiltOutTau);
        S.pop = approach(S.pop, 0, MOTION.bloomClose, dt);
      }
      // charge (sniper)
      const was = S.charge;
      S.charge = input.charge != null ? clamp(input.charge, 0, 1) : S.charge;
      if (S.charge >= 0.999 && was < 0.999) S.fullAt = S.t;
      S.zoom = input.zoom || 0;
      S.hostile = approach(S.hostile, input.hostile ? 1 : 0, MOTION.hostileRate, dt);
      // reload
      if (S.reloading && S.t - S.reloadAt >= S.reloadDur) {
        S.reloading = false; S.ammo = S.mag; S.readyAt = S.t; S.usedAt = S.t;
        if (st.kind === "blast") { S.loaded = true; S.armedAt = S.t; }
      }
      // gauge
      S.inkMode = input.inkMode != null ? input.inkMode : S.inkMode;
      let fraction;
      if (S.inkMode) {
        const ink = input.ink != null ? input.ink : S.ink;
        S.refilling = ink > S.ink + 1e-5; if (ink < S.ink - 1e-5) S.usedAt = S.t; S.ink = ink; fraction = ink;
        if (S.refilling) S.usedAt = S.t;
      } else if (S.reloading) {
        fraction = lerp(S.reloadFrom, 1, clamp((S.t - S.reloadAt) / S.reloadDur, 0, 1));
      } else fraction = S.ammo / S.mag;
      S.fraction = fraction;
      S.shown = S.shown < 0 ? fraction : approach(S.shown, fraction, GAUGE.follow, dt);
      const want = S.reloading || S.t - S.usedAt < GAUGE.idle ? 1 : 0;
      S.gaugeAlpha = want ? Math.min(1, S.gaugeAlpha + dt / GAUGE.fadeIn) : Math.max(0, S.gaugeAlpha - dt / GAUGE.fadeOut);
    }

    return { S, step, event };
  }

  // Replays a scripted timeline from 0 to t (deterministic: every video frame re-simulates).
  function replay(script, t, dt) {
    dt = dt || 1 / 240;
    const x = create(script.init);
    const events = (script.events || []).slice().sort((a, b) => a.t - b.t);
    const input = script.makeInput ? script.makeInput() : script.input;
    let i = 0;
    for (let now = 0; now < t - 1e-9; now += dt) {
      while (i < events.length && events[i].t <= now + 1e-9) x.event(events[i++]);
      x.step(Math.min(dt, t - now), input(now, Math.min(dt, t - now)));
    }
    while (i < events.length && events[i].t <= t + 1e-9) x.event(events[i++]);
    return x.S;
  }

  // ---------------------------------------------------------------- drawing
  function strokeBoth(ctx, path, w, color, alpha, outlineAlpha) {
    ctx.lineCap = "round"; ctx.lineJoin = "round";
    if (outlineAlpha > 0) {
      ctx.strokeStyle = LOOK.outline; ctx.globalAlpha = alpha * outlineAlpha;
      ctx.lineWidth = w + LOOK.outlineW * 2; path(); ctx.stroke();
    }
    ctx.strokeStyle = rgba(color, 1); ctx.globalAlpha = alpha;
    ctx.lineWidth = w; path(); ctx.stroke();
    ctx.globalAlpha = 1;
  }
  function dot(ctx, r, color, alpha) {
    ctx.globalAlpha = alpha;
    ctx.fillStyle = LOOK.outline; ctx.beginPath(); ctx.arc(0, 0, r / 2 + LOOK.outlineW, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = rgba(color, 1); ctx.beginPath(); ctx.arc(0, 0, r / 2, 0, Math.PI * 2); ctx.fill();
    ctx.globalAlpha = 1;
  }
  function seg(ctx, x1, y1, x2, y2) { return () => { ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2, y2); }; }
  function arc(ctx, cx, cy, r, a0, a1) { return () => { ctx.beginPath(); ctx.arc(cx, cy, r, a0, a1); }; }

  // One crosshair style. k: { spread (extra px), kick, charge, zoom, loaded, armed (0..1), color, alpha, shots }
  function drawStyle(ctx, name, k) {
    const st = STYLES[name];
    const c = k.color, a = k.alpha;
    if (a <= 0.002) return;
    switch (st.kind) {
      case "cross": {
        const d = st.rest + k.spread + k.kick;
        const h = st.len / 2;
        for (let q = 0; q < 4; q++) {
          const ang = q * 90 * DEG;
          const cx = Math.cos(ang), cy = Math.sin(ang);
          strokeBoth(ctx, seg(ctx, cx * (d - h), cy * (d - h), cx * (d + h), cy * (d + h)), st.w, c, a * k.armAlpha, 1);
        }
        dot(ctx, st.dot, c, a * k.dotAlpha);
        break;
      }
      case "arcs": {
        const j = k.jitter || 0;
        const r = st.r + k.spread + k.kick;
        for (let q = 0; q < 4; q++) {
          const mid = (45 + q * 90) * DEG;
          const jr = r + (hash(k.shots * 4 + q) - 0.5) * 2 * j;
          strokeBoth(ctx, arc(ctx, 0, 0, jr, mid - (st.arc / 2) * DEG, mid + (st.arc / 2) * DEG), st.w, c, a * k.armAlpha, 1);
        }
        dot(ctx, st.dot, c, a * k.dotAlpha);
        break;
      }
      case "brackets": {
        // "( )": each bracket is an arc of radius R (its own curvature) whose outer point sits at `gap`
        const charge = easeOut(k.charge || 0);
        const restGap = lerp(st.rest, st.ads, k.zoom || 0);
        const gap = lerp(restGap, st.charged, charge) + k.kick + k.spread;
        const R = (st.h * st.h) / (8 * st.sag) + st.sag / 2;
        const half = Math.asin(clamp(st.h / 2 / R, 0, 1));
        for (const side of [-1, 1]) {
          const cx = side * (gap - R);
          const a0 = side < 0 ? Math.PI - half : -half, a1 = side < 0 ? Math.PI + half : half;
          strokeBoth(ctx, arc(ctx, cx, 0, R, a0, a1), st.w, c, a * k.armAlpha, 1);
        }
        // charge ring around the dot (clockwise from the top)
        if (charge > 0.001) {
          const full = k.fullFlash || 0;
          const rr = st.ring * (1 + 0.35 * full);
          strokeBoth(ctx, arc(ctx, 0, 0, rr, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * (k.charge || 0)), st.ringW, mix(c, LOOK.gold, full), a, 1);
        }
        dot(ctx, st.dot, c, a * k.dotAlpha);
        break;
      }
      case "blast": {
        const r = st.r * (1 + k.kick) + k.spread * 0.5;
        const ringA = k.loaded ? 1 : 0.45;
        strokeBoth(ctx, arc(ctx, 0, 0, r, 0, Math.PI * 2), st.w, c, a * ringA * k.armAlpha, 1);
        for (let q = 0; q < 4; q++) {
          const ang = (45 + q * 90) * DEG;
          strokeBoth(ctx, seg(ctx, Math.cos(ang) * r, Math.sin(ang) * r, Math.cos(ang) * (r - st.notch), Math.sin(ang) * (r - st.notch)), st.w, c, a * ringA * k.armAlpha, 1);
        }
        // outer splash ring: dashed, only while a rocket is loaded; re-arms with a spin
        const armed = k.armed == null ? 1 : k.armed;
        if (k.loaded) {
          const ro = st.outer * lerp(0.6, 1, backOut(armed));
          const spin = (1 - easeOut(armed)) * 45 * DEG;
          for (let q = 0; q < st.dashes; q++) {
            const m = q * (360 / st.dashes) * DEG + spin + 22.5 * DEG;
            strokeBoth(ctx, arc(ctx, 0, 0, ro, m - 9 * DEG, m + 9 * DEG), 2, c, a * 0.55 * smooth(armed * 1.5), 0.6);
          }
        }
        dot(ctx, st.dot, c, a * k.dotAlpha);
        break;
      }
      case "ring": {
        const r = st.r * (1 + k.kick) + k.spread;
        strokeBoth(ctx, arc(ctx, 0, 0, r, 0, Math.PI * 2), st.w, c, a * k.armAlpha, 1);
        for (let q = 0; q < 4; q++) {
          const ang = q * 90 * DEG;
          strokeBoth(ctx, seg(ctx, Math.cos(ang) * (r + 3), Math.sin(ang) * (r + 3), Math.cos(ang) * (r + 3 + st.tick), Math.sin(ang) * (r + 3 + st.tick)), st.w, c, a * k.armAlpha, 1);
        }
        dot(ctx, st.dot, c, a * k.dotAlpha);
        break;
      }
    }
  }

  // The ink drop icon (white glyph, 1 unit = icon box), drawn centred on (0, 0).
  function dropPath(ctx, s) {
    ctx.beginPath();
    ctx.moveTo(0, -0.47 * s);
    ctx.bezierCurveTo(0.12 * s, -0.28 * s, 0.36 * s, -0.06 * s, 0.36 * s, 0.14 * s);
    ctx.bezierCurveTo(0.36 * s, 0.36 * s, 0.19 * s, 0.47 * s, 0, 0.47 * s);
    ctx.bezierCurveTo(-0.19 * s, 0.47 * s, -0.36 * s, 0.36 * s, -0.36 * s, 0.14 * s);
    ctx.bezierCurveTo(-0.36 * s, -0.06 * s, -0.12 * s, -0.28 * s, 0, -0.47 * s);
    ctx.closePath();
  }

  function drawGauge(ctx, S, look) {
    const a = smooth(S.gaugeAlpha);
    if (a <= 0.002) return;
    const G = GAUGE;
    const frac = clamp(S.shown, 0, 1);
    const low = !S.reloading && S.fraction <= G.low;
    const ink = look && look.fill === "ink" ? S.ink3 : LOOK.white; // D3: white (default, like the reference) or team ink
    const pulse = low ? 0.5 + 0.5 * Math.sin(S.t * 9) : 0;
    const fill = low ? mix(ink, LOOK.red, 0.5 + 0.5 * pulse) : ink;
    // the bar: translucent track, fill from the left (the right end recedes as it drains, like the reference)
    const x0 = G.barX - G.barW / 2, y0 = G.barY - G.barH / 2, r = G.barH / 2;
    const pill = (x, w) => { ctx.beginPath(); ctx.roundRect(x, y0, Math.max(w, 0.001), G.barH, r); };
    ctx.globalAlpha = a * 0.55; ctx.fillStyle = LOOK.outline;
    ctx.beginPath(); ctx.roundRect(x0 - LOOK.outlineW, y0 - LOOK.outlineW, G.barW + LOOK.outlineW * 2, G.barH + LOOK.outlineW * 2, r + LOOK.outlineW); ctx.fill();
    ctx.globalAlpha = a * G.track; ctx.fillStyle = "#fff"; pill(x0, G.barW); ctx.fill();
    if (frac > 0.001) {
      ctx.save(); pill(x0, G.barW); ctx.clip();
      ctx.globalAlpha = a; ctx.fillStyle = rgba(fill, 1); pill(x0, Math.max(G.barH, G.barW * frac)); ctx.fill();
      // gloss
      ctx.globalAlpha = a * 0.35; ctx.fillStyle = "#fff"; ctx.fillRect(x0, y0 + 1, G.barW * frac, G.barH * 0.32);
      ctx.restore();
    }
    // the icon: ghost white, the filled share solid (left to right, in step with the bar)
    ctx.save();
    ctx.translate(G.iconX, G.iconY);
    ctx.globalAlpha = a * 0.6; ctx.strokeStyle = LOOK.outline; ctx.lineWidth = LOOK.outlineW * 2; dropPath(ctx, G.icon); ctx.stroke();
    ctx.globalAlpha = a * G.ghost; ctx.fillStyle = "#fff"; dropPath(ctx, G.icon); ctx.fill();
    const left = -0.36 * G.icon, width = 0.72 * G.icon;
    ctx.save(); ctx.beginPath(); ctx.rect(left, -G.icon, width * frac, G.icon * 2); ctx.clip();
    ctx.globalAlpha = a; ctx.fillStyle = low ? rgba(mix(LOOK.white, LOOK.red, 0.55 * pulse), 1) : "#fff"; dropPath(ctx, G.icon); ctx.fill();
    ctx.restore();
    // highlight
    ctx.globalAlpha = a * 0.5; ctx.fillStyle = rgba(ink, 1);
    ctx.beginPath(); ctx.ellipse(-0.13 * G.icon, 0.12 * G.icon, 0.06 * G.icon, 0.11 * G.icon, -0.35, 0, Math.PI * 2); ctx.fill();
    ctx.restore();
    ctx.globalAlpha = 1;
  }

  // Draws the whole rig (crosshair + gauge) at the current state. o: { x, y, scale, gauge: true, look }
  function draw(ctx, S, o) {
    o = o || {};
    ctx.save();
    ctx.translate(o.x == null ? 960 : o.x, o.y == null ? 540 : o.y);
    if (o.scale) ctx.scale(o.scale, o.scale);
    ctx.rotate((S.tilt + S.lean) * DEG); // the whole rig turns about the screen centre, gauge included
    const t = S.t;
    // hit pop (kept from the HUD redesign: x1.16, heavy x1.22)
    const hp = (t - S.hitAt) / MOTION.hitPop;
    let pop = 1;
    if (hp >= 0 && hp < 1) pop *= 1 + (S.hitKind === "hit" ? 0.16 : 0.22) * Math.sin(Math.PI * hp);
    const rp = (t - S.readyAt) / MOTION.readyPop;
    if (rp >= 0 && rp < 1) pop *= 1 + 0.12 * Math.sin(Math.PI * rp);
    const color = o.color || mix(LOOK.white, LOOK.hostile, S.hostile);
    const base = {
      spread: S.gap + S.pop, kick: S.kick, charge: S.charge, zoom: S.zoom, loaded: S.loaded,
      armed: S.armedAt > -9 ? clamp((t - S.armedAt) / 0.3, 0, 1) : 1, shots: S.shots,
      jitter: t - S.shotAt < 0.12 ? STYLES[S.style].jitter || 0 : 0,
      fullFlash: S.fullAt > -9 ? Math.max(0, 1 - (t - S.fullAt) / 0.22) : 0,
      color, armAlpha: S.reloading ? 0.5 : 1, dotAlpha: 1,
    };
    // weapon switch: the old one collapses, the new one swings in from wide
    const sw = t - S.switchAt;
    if (S.prev && sw < MOTION.switchOut) {
      const p = sw / MOTION.switchOut;
      ctx.save(); ctx.scale(lerp(1, 0.45, p), lerp(1, 0.45, p));
      drawStyle(ctx, S.prev.style, Object.assign({}, base, { spread: S.prev.gap, kick: 0, charge: 0, loaded: S.prev.loaded, alpha: 1 - p }));
      ctx.restore();
    }
    let alpha = 1;
    ctx.save();
    if (sw >= 0 && sw < MOTION.switchOut * 0.5 + MOTION.switchIn) {
      const p = clamp((sw - MOTION.switchOut * 0.5) / MOTION.switchIn, 0, 1);
      alpha = smooth(p * 1.6);
      ctx.rotate(-30 * (1 - easeOut(p)) * DEG);
      base.spread += 34 * (1 - backOut(p));
    }
    ctx.scale(pop, pop);
    drawStyle(ctx, S.style, Object.assign({}, base, { alpha }));
    ctx.restore();
    // hit markers: four short diagonal ticks (new, D7). Kill: red and longer.
    const kill = S.hitKind === "kill";
    const tp = (t - S.hitAt) / (kill ? MOTION.killTicks : MOTION.hitTicks);
    if (tp >= 0 && tp < 1) {
      const tc = kill ? LOOK.red : S.hitKind === "head" ? LOOK.gold : LOOK.white;
      const r0 = 12 + 6 * easeOut(tp) + (kill ? 4 : 0), len = kill ? 11 : 8;
      for (let q = 0; q < 4; q++) {
        const ang = (45 + q * 90) * DEG;
        strokeBoth(ctx, seg(ctx, Math.cos(ang) * r0, Math.sin(ang) * r0, Math.cos(ang) * (r0 + len), Math.sin(ang) * (r0 + len)), kill ? 3.2 : 2.6, tc, 1 - smooth(tp), 1);
      }
    }
    if (o.gauge !== false) drawGauge(ctx, S, o.look);
    ctx.restore();
  }

  root.Xhair = { STYLES, MOTION, GAUGE, LOOK, create, replay, draw, drawStyle, drawGauge, clamp, lerp, smooth, easeOut, backOut };
})(typeof window !== "undefined" ? window : globalThis);
