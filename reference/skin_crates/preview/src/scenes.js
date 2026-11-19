// The demo videos. Each scene: { dur, build({scene,camera,W,H}) -> { update(t), ui(g,t,camera) } }.
import * as THREE from "three";
import { buildWorld, buildAvatar, INK } from "./world.js";
import { Session } from "./session.js";
import { FxList, clamp, lerp, easeOut, easeInOut, backOut } from "./fx.js";
import { findSkin, RARITY, CRATES } from "./data.js";
import * as UI from "./ui.js";

const V = (x, y, z) => new THREE.Vector3(x, y, z);
const sk = (crate, name, extra = {}) => ({ ...findSkin(crate, name), ...extra });
const ME = "LiamBorn";

function project(v, camera, W, H) { const p = v.clone().project(camera); return { x: (p.x + 1) / 2 * W, y: (1 - p.y) / 2 * H, behind: p.z > 1 }; }

// third-person match camera (ShoulderCam offsets measured for the showroom: (1.6, 9.8, 9.9) → (0, 4, -8))
function shoulderCam(camera, at, shake) {
  camera.position.set(at.x + 1.6, 9.8, at.z + 9.9).add(shake || V(0, 0, 0));
  camera.lookAt(at.x, 4, at.z - 8);
}
function armRaise(av, t, t0, len = 1.1) {
  const k = clamp((t - t0) / 0.25), out = clamp((t - t0 - len) / 0.35);
  av.rightArm.rotation.x = 2.2 * easeOut(k) * (1 - easeInOut(out));
  av.rightArm.rotation.z = 0.25 * easeOut(k) * (1 - out);
}
function idle(av, t) { av.root.position.y = 0.6 + Math.sin(t * 2.2) * 0.03; av.leftArm.rotation.x = Math.sin(t * 2.2) * 0.04; }

function opener(scene, t0, kind, results, extra = {}) {
  const fx = new FxList();
  const s = new Session(scene, fx, { origin: V(0, 0, 0), yaw: 0, kind, startAt: t0, results, ...extra });
  return { fx, s };
}

export const SCENES = {
  // 1 — the demo crate, opened once (Epic)
  single: {
    dur: 9.4,
    build({ scene, camera, W, H }) {
      buildWorld(scene);
      const av = buildAvatar({ name: ME }); av.root.position.set(0, 0.6, 0); scene.add(av.root);
      const { fx, s } = opener(scene, 0.9, "Demo", [sk("StreetPaint", "Throw-Up")], { crateSize: 4.0 });
      return {
        update(t) { idle(av, t); armRaise(av, t, 0.55); fx.update(t); shoulderCam(camera, V(0, 0, 0), s.shake(t)); s.update(t, camera); },
        ui(g, t) {
          UI.caption(g, W, H, "Demo crate · OPEN ×1", "placeholder model — swap for the real crate later", 1 - clamp((t - 2.2) / 0.4));
          UI.slam(g, W, H, "Epic", (t - s.O) / 1.6, t);
        },
      };
    },
  },

  // 1b — the demo crate up close, orbiting camera, phase names along the bottom (Legendary)
  closeup: {
    dur: 9.6,
    build({ scene, camera, W, H }) {
      buildWorld(scene, { pad: false });
      const { fx, s } = opener(scene, 0.4, "Demo", [sk("StreetPaint", "Wildstyle")], { positions: [V(0, 0, 0)], origin: V(0, 0, 13), crateSize: 3.8, gunLen: 5.4, cardWidth: 7.2 });
      const it = s.items[0];
      const phases = [
        ["MARKER", it.d], ["FALL", it.d + 0.1], ["LAND", it.land], ["CHARGE", s.C], ["OPEN", s.O], ["REVEAL", s.O + 0.08], ["HOLD", s.O + 0.7], ["COLLECT", s.H], ["MELT", s.H + 0.2],
      ];
      return {
        update(t) {
          fx.update(t);
          const a = 0.55 - t * 0.085, r = lerp(13.5, 11, easeInOut(clamp((t - 2) / 3)));
          const lookY = lerp(2.4, 4.6, easeInOut(clamp((t - s.O + 0.3) / 0.8)));
          camera.position.set(Math.sin(a) * r, lerp(4.2, 6.2, easeInOut(clamp((t - s.O) / 1.2))), Math.cos(a) * r);
          camera.lookAt(0, lookY, 0);
          s.update(t, camera);
        },
        ui(g, t) {
          UI.phaseBar(g, W, H, phases, t);
          UI.caption(g, W, H, "Demo crate · close up", "placeholder model: Body · Lid · Seam · RevealAt", clamp(t / 0.3) * (1 - clamp((t - 3.4) / 0.4)));
        },
      };
    },
  },

  // 2 — ten Cosmic Vault crates at once (best: Legendary), with the results strip
  x10: {
    dur: 15.6,
    build({ scene, camera, W, H }) {
      buildWorld(scene);
      const av = buildAvatar({ name: ME }); av.root.position.set(0, 0.6, 0); scene.add(av.root);
      const C = "CosmicVault";
      const results = [
        sk(C, "Moon Dust"), sk(C, "Nebula"), sk(C, "Meteorite"), sk(C, "Night Sky"), sk(C, "Starfield"),
        sk(C, "Comet Grey", { dupe: 100 }), sk(C, "Supernova"), sk(C, "Aurora", { dupe: 250 }), sk(C, "Gilded Comet"), sk(C, "Satellite"),
      ];
      const { fx, s } = opener(scene, 2.0, C, results, { compact: true });
      const camAt = (t) => { const k = easeInOut(clamp((t - 1.6) / 1.2)); return V(0, 0, lerp(0, 3.5, k)); };
      return {
        update(t) {
          idle(av, t); armRaise(av, t, 1.7, 1.4); fx.update(t);
          const a = camAt(t), sh = s.shake(t);
          const kc = easeInOut(clamp((t - 1.6) / 1.2));
          camera.position.set(1.6, lerp(9.8, 14.5, kc), lerp(9.9, 8.5, kc)).add(sh);
          camera.lookAt(0, lerp(4, 2.5, kc), lerp(-8, -12, kc));
          s.update(t, camera);
        },
        ui(g, t) {
          const pk = clamp(t / 0.25) * (1 - clamp((t - 1.75) / 0.2));
          const cx = W / 2 - 590 * 0.95 + 40 + 2 * 375 * 0.95 + 160 * 0.95 + 85 * 0.95;
          UI.cratePanel(g, W, H, { k: pk, counts: { StreetPaint: 0, NeonArcade: 3, CosmicVault: 10 }, selected: C, openN: 10, press: t > 1.45 && t < 1.65 ? 1 : 0 });
          if (pk > 0) { const kk = easeInOut(clamp((t - 0.45) / 0.8)); UI.cursor(g, lerp(W / 2 + 120, 1395, kk), lerp(H / 2 + 300, 726, kk), t > 1.45 && t < 1.65 ? 1 : 0); }
          UI.edgeBurst(g, W, H, RARITY.Legendary.color, (t - s.O) / 1.1);
          UI.slam(g, W, H, "Legendary", (t - s.O) / 1.8, t);
          UI.resultsStrip(g, W, H, results, { k: clamp((t - s.O - 1.4) / 0.6), t });
          UI.caption(g, W, H, "OPEN ×10 · Cosmic Vault Crate", "all ten drop, then open together · 2 duplicates paid out as coins", clamp((t - 2.0) / 0.3) * (1 - clamp((t - 5.2) / 0.4)));
        },
      };
    },
  },

  // 3 — the three crate types side by side, with their odds
  types: {
    dur: 11.5,
    build({ scene, camera, W, H }) {
      buildWorld(scene, { splats: true, pad: false });
      const kinds = ["StreetPaint", "NeonArcade", "CosmicVault"], xs = [-11, 0, 11];
      const res = [sk("StreetPaint", "Throw-Up"), sk("NeonArcade", "Holo Chip"), sk("CosmicVault", "Nebula")];
      const O = 0.3 + 2 * 0.28 + 0.65 + 0.55 + 1.9; // last crate's natural open time; all three open together
      const sessions = kinds.map((k, i) => { const fx = new FxList(); const s = new Session(scene, fx, { origin: V(xs[i], 0, 8.5), kind: k, startAt: 0.3 + i * 0.28, results: [res[i]], collect: false, positions: [V(xs[i], 0, 0)], crateSize: 3.6, openAt: O, holdExtra: 4 }); return { fx, s }; });
      return {
        update(t) {
          const a = Math.sin(t * 0.25) * 0.1;
          camera.position.set(Math.sin(a) * 18, 8.2 - t * 0.08, Math.cos(a) * 18); camera.lookAt(0, 4.4, 0);
          sessions.forEach(({ fx, s }) => { fx.update(t); s.update(t, camera); });
        },
        ui(g, t, cam) {
          kinds.forEach((k, i) => {
            const p = project(V(xs[i], 0, 3.2), cam, W, H);
            UI.worldLabel(g, p.x, p.y + 24, CRATES[k].name.toUpperCase(), CRATES[k].accent, 32, clamp((t - 1.3) / 0.4) * (1 - clamp((t - O - 1.5) / 0.3)));
            UI.oddsCard(g, p.x, H - 318, k, clamp((t - O - 1.6) / 0.6));
          });
          UI.caption(g, W, H, "3 crate types", "Street Paint · Neon Arcade · Cosmic Vault — same drop + open, own look and odds", clamp(t / 0.3) * (1 - clamp((t - O + 0.4) / 0.4)));
        },
      };
    },
  },

  // 4 — one crate per rarity, opening one after another (Common → Mythic)
  rarities: {
    dur: 15.0,
    build({ scene, camera, W, H }) {
      buildWorld(scene, { pad: false });
      const list = [sk("StreetPaint", "Traffic Cone"), sk("NeonArcade", "Pixel Camo"), sk("NeonArcade", "Neon Tube"), sk("CosmicVault", "Supernova"), sk("StreetPaint", "Wildstyle"), sk("CosmicVault", "Event Horizon")];
      const xs = list.map((_, i) => (i - 2.5) * 6.4);
      const O0 = 0.2 + 5 * 0.12 + 0.65 + 0.55 + 1.9 + 0.3;
      const opens = list.map((_, i) => O0 + i * 1.3 + (i === 5 ? 0.5 : 0));
      const sessions = list.map((skin, i) => { const fx = new FxList(); const s = new Session(scene, fx, { origin: V(xs[i], 0, 12), kind: "Demo", startAt: 0.2 + i * 0.12, results: [skin], collect: false, positions: [V(xs[i], 0, 0)], crateSize: 3.0, openAt: opens[i], holdExtra: 9, gunLen: 4.2, cardWidth: 5.6 }); return { fx, s, skin }; });
      const pan = (t) => { // follow the crate that is about to open, then settle in the middle
        let x = 0;
        for (let i = 0; i < 6; i++) { const w = clamp((t - (opens[i] - 0.9)) / 0.7); x = lerp(x, xs[i] * 0.55, easeInOut(w)); }
        return lerp(x, 0, easeInOut(clamp((t - opens[5] - 1.6) / 1.2)));
      };
      return {
        update(t) {
          const x = pan(t), back = lerp(19, 23, easeInOut(clamp((t - opens[5] - 1.6) / 1.2)));
          camera.position.set(x, 7.6, back); camera.lookAt(x * 0.85, 4.6, 0);
          sessions.forEach(({ fx, s }) => { fx.update(t); s.update(t, camera); });
        },
        ui(g, t, cam) {
          sessions.forEach(({ s, skin }, i) => {
            const p = project(V(xs[i], 0, 2.4), cam, W, H); if (p.behind) return;
            const rar = RARITY[skin.rarity];
            UI.worldLabel(g, p.x, p.y + 22, rar.label, rar.color, 30, clamp((t - s.O) / 0.3));
          });
          UI.slam(g, W, H, "Mythic", (t - opens[5]) / 2.0, t);
          UI.edgeBurst(g, W, H, RARITY.Mythic.color, (t - opens[5]) / 1.3);
          UI.caption(g, W, H, "Rarity reveals", "bigger rarity = bigger beam, sparkles, confetti · Mythic is the new 6th tier", clamp(t / 0.3) * (1 - clamp((t - 4.0) / 0.4)));
        },
      };
    },
  },

  // 5 — what other players see: a teammate watches LiamBorn open 5 Street Paint crates
  spectator: {
    dur: 12.8,
    build({ scene, camera, W, H }) {
      buildWorld(scene);
      const av = buildAvatar({ name: ME }); av.root.position.set(0, 0.6, 0); scene.add(av.root);
      const mate = buildAvatar({ skin: "#8a5a3c", shirt: "#2b2b38", pants: "#3a3a46", ink: INK.orange }); mate.root.position.set(14, 0, 6.5); mate.root.rotation.y = -0.8; // the viewer (NightKiller); own name hidden scene.add(mate.root);
      const P = "StreetPaint";
      const results = [sk(P, "Chalk"), sk(P, "Drip Stripes"), sk(P, "Wildstyle"), sk(P, "Primer Grey"), sk(P, "Hazard Tape")];
      const { fx, s } = opener(scene, 1.0, P, results, { compact: true });
      return {
        update(t) {
          idle(av, t); idle(mate, t + 1); mate.root.position.y = 0; armRaise(av, t, 0.7, 1.4); fx.update(t);
          const k = easeInOut(clamp(t / 12));
          camera.position.set(lerp(8.5, 7.5, k), 8.6, lerp(7.5, 6.5, k)); camera.lookAt(lerp(-2, -3, k), 3.2, -10);
          s.update(t, camera);
        },
        ui(g, t) {
          UI.feedPill(g, W, H, ME, results[2], (t - s.O - 0.35) / 4.0);
          UI.caption(g, W, H, "What other players see (NightKiller's screen)", "same drop, open and reveal for everyone nearby · Legendary+ also posts a server-wide line", clamp(t / 0.3) * (1 - clamp((t - 4.6) / 0.4)));
        },
      };
    },
  },

  // 6 — admin test path: "\" → crate → me → Cosmic Vault → 10, then OPEN ×10 (rolls a Mythic)
  admin: {
    dur: 19.4,
    build({ scene, camera, W, H }) {
      buildWorld(scene);
      const av = buildAvatar({ name: ME }); av.root.position.set(0, 0.6, 0); scene.add(av.root);
      const C = "CosmicVault";
      const results = [
        sk(C, "Satellite"), sk(C, "Orbit Rings"), sk(C, "Night Sky"), sk(C, "Event Horizon"), sk(C, "Moon Dust"),
        sk(C, "Comet Grey"), sk(C, "Meteorite"), sk(C, "Starfield"), sk(C, "Aurora"), sk(C, "Gilded Comet"),
      ];
      const T0 = 7.0;
      const { fx, s } = opener(scene, T0, C, results, { compact: true });
      const steps = [
        { at: 0.5, prompt: "", typed: "", list: ["fly", "bring", "to", "tp", "freeze", "kill", "heal", "give"], sel: 0 },
        { at: 0.85, prompt: "", typed: "c", list: ["charge", "clearink", "crate", "craterig"], sel: 0 },
        { at: 1.0, prompt: "", typed: "cr", list: ["crate", "craterig"], sel: 0 },
        { at: 1.15, prompt: "", typed: "cra", list: ["crate", "craterig"], sel: 0 },
        { at: 1.3, prompt: "", typed: "crat", list: ["crate", "craterig"], sel: 0 },
        { at: 1.45, prompt: "", typed: "crate", list: ["crate", "craterig"], sel: 0 },
        { at: 1.95, prompt: "crate  ›  player:", typed: "", list: ["me", "all", "others", "NightKiller"], sel: 0 },
        { at: 2.6, prompt: "crate  ›  crate:", typed: "", list: ["Street Paint", "Neon Arcade", "Cosmic Vault", "all three"], sel: 0 },
        { at: 2.95, prompt: "crate  ›  crate:", typed: "", list: ["Street Paint", "Neon Arcade", "Cosmic Vault", "all three"], sel: 1 },
        { at: 3.15, prompt: "crate  ›  crate:", typed: "", list: ["Street Paint", "Neon Arcade", "Cosmic Vault", "all three"], sel: 2 },
        { at: 3.65, prompt: "crate  ›  count:", typed: "", list: ["1", "5", "10", "25"], sel: 0 },
        { at: 3.95, prompt: "crate  ›  count:", typed: "1", list: ["1", "10"], sel: 0 },
        { at: 4.1, prompt: "crate  ›  count:", typed: "10", list: ["10"], sel: 0 },
      ];
      const barEnd = 4.55;
      return {
        update(t) {
          idle(av, t); armRaise(av, t, T0 - 0.3, 1.4); fx.update(t);
          const k = easeInOut(clamp((t - T0 + 0.4) / 1.2));
          camera.position.set(1.6, lerp(9.8, 14.5, k), lerp(9.9, 8.5, k)).add(s.shake(t)); camera.lookAt(0, lerp(4, 2.5, k), lerp(-8, -12, k));
          s.update(t, camera);
        },
        ui(g, t) {
          const st = [...steps].reverse().find((x) => t >= x.at);
          const bk = st ? clamp((t - 0.5) / 0.15) * (1 - clamp((t - barEnd) / 0.12)) : 0;
          UI.adminBar(g, W, H, { k: bk, typed: st?.typed || "", prompt: st?.prompt || "", list: st?.list || [], sel: st?.sel || 0, result: "Gave 10 × Cosmic Vault Crate to LiamBorn", resultK: (t - barEnd) / 2.2 });
          const pk = clamp((t - 5.0) / 0.25) * (1 - clamp((t - 6.75) / 0.2));
          UI.cratePanel(g, W, H, { k: pk, counts: { StreetPaint: 0, NeonArcade: 0, CosmicVault: 10 }, selected: C, openN: 10, press: t > 6.45 && t < 6.65 ? 1 : 0 });
          if (pk > 0) { const kk = easeInOut(clamp((t - 5.35) / 0.9)); UI.cursor(g, lerp(W / 2 - 200, 1395, kk), lerp(H / 2 + 320, 726, kk), t > 6.45 && t < 6.65 ? 1 : 0); }
          UI.edgeBurst(g, W, H, RARITY.Mythic.color, (t - s.O) / 1.3);
          UI.slam(g, W, H, "Mythic", (t - s.O) / 2.0, t);
          UI.resultsStrip(g, W, H, results, { k: clamp((t - s.O - 1.8) / 0.6), t });
          UI.caption(g, W, H, "Admin test: give yourself crates", "\\  →  crate  →  me  →  Cosmic Vault  →  10   (shop comes later)", clamp(t / 0.3) * (1 - clamp((t - 7.4) / 0.4)));
        },
      };
    },
  },
};
