// The crate shows the inventory videos cut to: the same renderer as reference/skin_crates/preview (lobby plate),
// without the plan's captions, so the clip reads as the live game. The UI overlay (slam text, edge burst, results strip)
// is the live CrateOverlay's look.
import * as THREE from "three";
import { buildLobby, buildAvatar } from "/skin_crates/preview/src/world.js";
import { KoiSession } from "/skin_crates/preview/src/koiSession.js";
import { Session } from "/skin_crates/preview/src/session.js";
import { FxList, clamp, lerp, easeOut, easeInOut } from "/skin_crates/preview/src/fx.js";
import { findSkin, RARITY } from "/skin_crates/preview/src/data.js";
import * as UI from "/skin_crates/preview/src/ui.js";

const V = (x, y, z) => new THREE.Vector3(x, y, z);
const koi = (name, extra = {}) => ({ ...findSkin("KoiCrate", name), ...extra });
const sp = (name, extra = {}) => ({ ...findSkin("StreetPaint", name), ...extra });
function idle(av, t) { av.root.position.y = Math.sin(t * 2.2) * 0.03; }
function armRaise(av, t, t0, len = 1.2) { const k = clamp((t - t0) / 0.25), out = clamp((t - t0 - len) / 0.35); av.rightArm.rotation.x = 2.2 * easeOut(k) * (1 - easeInOut(out)); }
const ME = () => buildAvatar({ name: "Liam", ink: "#b2f02c", shirt: "#e9e9ee", pants: "#d9d9e0", skin: "#c99a74" });
const best = (list) => list.reduce((b, s) => (RARITY[s.rarity].order > RARITY[b.rarity].order ? s : b), list[0]).rarity;

export const SCENES = {
  koi1: {
    dur: 11.6,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const av = ME(); av.root.position.set(0, 0, 6); scene.add(av.root);
      const fx = new FxList();
      const results = [koi("Golden Carp")];
      const s = new KoiSession(scene, fx, { origin: V(0, 0, 6), yaw: 0, startAt: 0.5, results });
      return {
        update(t) {
          idle(av, t); armRaise(av, t, 0.25); fx.update(t);
          camera.fov = 60; camera.updateProjectionMatrix();
          camera.position.set(1.2, 3.6 + 12 * Math.sin(0.26), 6 + 12 * Math.cos(0.26)).add(s.shake(t));
          camera.lookAt(1.2, 2.6, -3);
          s.update(t, camera);
        },
        ui(g, t) { UI.slam(g, W, H, best(results), (t - s.O) / 1.6, t); },
      };
    },
  },
  koi5: {
    dur: 13.4,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const av = ME(); av.root.position.set(0, 0, 8); scene.add(av.root);
      const results = [koi("Golden Carp"), koi("Dragon Gate"), koi("Tide"), koi("Bamboo"), koi("Lotus", { dupe: 2500 })];
      const fx = new FxList();
      const s = new KoiSession(scene, fx, { origin: V(0, 0, 8), startAt: 0.5, results, compact: true, scale: 0.58, layoutScale: 1.3 });
      return {
        update(t) {
          idle(av, t); armRaise(av, t, 0.25, 1.4); fx.update(t);
          const k = easeInOut(clamp((t - 0.2) / 1.4));
          camera.fov = 60; camera.updateProjectionMatrix();
          camera.position.set(1.2, lerp(7.3, 11.5, k), lerp(20.5, 20, k)).add(s.shake(t));
          camera.lookAt(0, lerp(3, 2.4, k), lerp(-4, -3, k));
          s.update(t, camera);
        },
        ui(g, t) {
          UI.edgeBurst(g, W, H, RARITY.Legendary.color, (t - s.O) / 1.1);
          UI.slam(g, W, H, "Legendary", (t - s.O) / 1.8, t);
          UI.resultsStrip(g, W, H, results, { k: clamp((t - s.O - 1.4) / 0.6), t });
        },
      };
    },
  },
  // Inventory v2 (2026-10-14): "Use x7" (the max-crate button when you own 7 Koi Crates)
  koi7: {
    dur: 13.8,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const av = ME(); av.root.position.set(0, 0, 8); scene.add(av.root);
      const results = [koi("Koi Pond"), koi("Golden Carp"), koi("Tide"), koi("Bamboo"), koi("Lotus", { dupe: 2500 }), koi("Cherry Blossom"), koi("Rice Paper")];
      const fx = new FxList();
      const s = new KoiSession(scene, fx, { origin: V(0, 0, 8), startAt: 0.5, results, compact: true, scale: 0.5, layoutScale: 1.45 });
      return {
        update(t) {
          idle(av, t); armRaise(av, t, 0.25, 1.4); fx.update(t);
          const k = easeInOut(clamp((t - 0.2) / 1.4));
          camera.fov = 60; camera.updateProjectionMatrix();
          camera.position.set(1.2, lerp(7.3, 12.6, k), lerp(20.5, 21.5, k)).add(s.shake(t));
          camera.lookAt(0, lerp(3, 2.3, k), lerp(-4, -3, k));
          s.update(t, camera);
        },
        ui(g, t) {
          UI.edgeBurst(g, W, H, RARITY.Legendary.color, (t - s.O) / 1.1);
          UI.slam(g, W, H, "Legendary", (t - s.O) / 1.8, t);
          UI.resultsStrip(g, W, H, results, { k: clamp((t - s.O - 1.4) / 0.6), t });
        },
      };
    },
  },
  sp10: {
    dur: 13.4,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const av = ME(); av.root.position.set(0, 0, 8); scene.add(av.root);
      const results = [
        sp("Chalk", { dupe: 750 }), sp("Wildstyle"), sp("Bubble Letters"), sp("Traffic Cone"), sp("Drip Stripes"),
        sp("Primer Grey"), sp("Throw-Up"), sp("Stencil"), sp("Brick Red"), sp("Checker Tag"),
      ];
      const fx = new FxList();
      const s = new Session(scene, fx, { origin: V(0, 0, 8), yaw: 0, kind: "StreetPaint", startAt: 0.5, results, compact: true, layoutScale: 0.85 });
      return {
        update(t) {
          idle(av, t); armRaise(av, t, 0.25, 1.4); fx.update(t);
          const k = easeInOut(clamp((t - 0.2) / 1.4));
          camera.fov = 60; camera.updateProjectionMatrix();
          camera.position.set(1.2, lerp(8.5, 13.5, k), lerp(21.5, 21, k)).add(s.shake(t));
          camera.lookAt(0, lerp(3, 2.2, k), lerp(-4, -4.5, k));
          s.update(t, camera);
        },
        ui(g, t) {
          UI.edgeBurst(g, W, H, RARITY.Legendary.color, (t - s.O) / 1.1);
          UI.slam(g, W, H, "Legendary", (t - s.O) / 1.8, t);
          UI.resultsStrip(g, W, H, results, { k: clamp((t - s.O - 1.4) / 0.6), t });
        },
      };
    },
  },
  sp1: {
    dur: 10.6,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const av = ME(); av.root.position.set(0, 0, 6); scene.add(av.root);
      const fx = new FxList();
      const results = [sp("Bubble Letters")];
      const s = new Session(scene, fx, { origin: V(0, 0, 6), yaw: 0, kind: "StreetPaint", startAt: 0.5, results });
      return {
        update(t) {
          idle(av, t); armRaise(av, t, 0.25); fx.update(t);
          camera.fov = 60; camera.updateProjectionMatrix();
          camera.position.set(1.2, 3.6 + 12 * Math.sin(0.26), 6 + 12 * Math.cos(0.26)).add(s.shake(t));
          camera.lookAt(1.2, 2.6, -3);
          s.update(t, camera);
        },
        ui(g, t) {},
      };
    },
  },
};
