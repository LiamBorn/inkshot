// Koi Crate preview scenes (PLAN §14): anatomy, close-up, the opener's lobby view, five at once.
import * as THREE from "three";
import { buildLobby, buildAvatar } from "./world.js";
import { buildKoi, KOI } from "./koi.js";
import { KoiSession } from "./koiSession.js";
import { FxList, clamp, lerp, easeOut, easeInOut, backOut } from "./fx.js";
import { findSkin, RARITY } from "./data.js";
import * as UI from "./ui.js";

const V = (x, y, z) => new THREE.Vector3(x, y, z);
const sk = (name, extra = {}) => ({ ...findSkin("KoiCrate", name), ...extra });
function project(v, camera, W, H) { const p = v.clone().project(camera); return { x: (p.x + 1) / 2 * W, y: (1 - p.y) / 2 * H, behind: p.z > 1 }; }
function idle(av, t) { av.root.position.y = Math.sin(t * 2.2) * 0.03; }
function armRaise(av, t, t0, len = 1.2) { const k = clamp((t - t0) / 0.25), out = clamp((t - t0 - len) / 0.35); av.rightArm.rotation.x = 2.2 * easeOut(k) * (1 - easeInOut(out)); }

function label(g, from, to, text, color = "#ffffff", k = 1) {
  if (k <= 0) return;
  g.save(); g.globalAlpha = clamp(k); g.strokeStyle = "rgba(255,255,255,0.85)"; g.lineWidth = 3;
  g.beginPath(); g.moveTo(from.x, from.y); g.lineTo(to.x, to.y); g.stroke();
  g.fillStyle = "#ffffff"; g.beginPath(); g.arc(from.x, from.y, 7, 0, 7); g.fill();
  g.restore();
  UI.worldLabel(g, to.x, to.y - 22, text, color, 32, k);
}

export const KOI_SCENES = {
  // how the model is split: Body / Lid (rear hinge) / Latch (bottom hinge)
  koi_anatomy: {
    dur: 10,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const c = buildKoi(1); scene.add(c.root);
      // hinge axes as glowing rods
      const rod = (p, len, col) => { const m = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, len, 12), new THREE.MeshBasicMaterial({ color: col, toneMapped: false })); m.rotation.z = Math.PI / 2; m.position.set(...p); c.inner.add(m); return m; };
      const lidAxis = rod(KOI.Lid.hinge, 9.2, "#3df0ff"), latchAxis = rod(KOI.Latch.hinge, 1.4, "#ffd23a");
      return {
        update(t) {
          const a = -0.9 + t * 0.14;
          camera.position.set(Math.sin(a) * 9.6, 4.4, -Math.cos(a) * 9.6); camera.lookAt(0, 1.9, 0);
          const k = easeInOut(clamp((t - 2.6) / 1.4)) * (1 - easeInOut(clamp((t - 7.6) / 1.2)));
          const kl = easeInOut(clamp((t - 2.2) / 0.8)) * (1 - easeInOut(clamp((t - 8.4) / 0.6)));
          c.lidPivot.rotation.x = 1.85 * k; c.latchPivot.rotation.x = -1.95 * kl;
          const vis = clamp((t - 1.4) / 0.4) * (1 - clamp((t - 9.2) / 0.4));
          lidAxis.visible = latchAxis.visible = vis > 0.05;
          for (const m of c.mats) m.emissiveIntensity = 0.35 + 0.25 * Math.sin(t * 3);
        },
        ui(g, t, cam) {
          const k = clamp((t - 1.0) / 0.4) * (1 - clamp((t - 9.2) / 0.4));
          const P = (x, y, z) => project(V(x, y, z), cam, W, H);
          const body = P(3.2, 0.9, -1.7), lid = P(0, 2.9, 0.4), latch = P(0, 1.2, -1.75), hinge = P(-4.4, 1.93, 1.77);
          label(g, body, { x: body.x + 230, y: body.y + 200 }, "BODY  8.3 × 2.3 × 3.5 studs", "#ffffff", k);
          label(g, lid, { x: lid.x - 60, y: lid.y - 170 }, "LID  swings on its back edge", "#3df0ff", k);
          label(g, latch, { x: latch.x - 330, y: latch.y + 230 }, "LATCH  flips down on its bottom edge", "#ffd23a", k);
          label(g, hinge, { x: hinge.x + 200, y: hinge.y - 60 }, "LID HINGE (back edge)", "#3df0ff", k * clamp((t - 2.6) / 0.6));
          UI.caption(g, W, H, "Koi Crate: how it comes apart", "your model: 3 MeshParts (Body · Lid · Latch), one texture; pivots already sit on the hinges", clamp(t / 0.3) * (1 - clamp((t - 9.4) / 0.4)));
        },
      };
    },
  },

  // the full opening, orbiting close-up with the phase names
  koi_closeup: {
    dur: 11.8,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const fx = new FxList();
      const s = new KoiSession(scene, fx, { origin: V(0, 0, -16), startAt: 0.4, results: [sk("Koi Pond")], positions: [V(0, 0, 0)], scale: 0.8 });
      const phases = s.phases();
      return {
        update(t) {
          fx.update(t);
          const a = 0.55 - t * 0.07, r = lerp(12, 9.6, easeInOut(clamp((t - 1.5) / 3)));
          const lookY = lerp(1.8, 4.2, easeInOut(clamp((t - s.O + 0.2) / 0.9)));
          camera.position.set(Math.sin(a) * r, lerp(4.2, 6.2, easeInOut(clamp((t - s.O) / 1.2))), -Math.cos(a) * r).add(s.shake(t).multiplyScalar(0.5));
          camera.lookAt(0, lookY, 0);
          s.update(t, camera);
        },
        ui(g, t) {
          UI.phaseBar(g, W, H, phases, t);
          UI.caption(g, W, H, "Koi Crate · close up", "its own opening: latch flips, lid swings on its hinge, two koi spirits leap out", clamp(t / 0.3) * (1 - clamp((t - 3.6) / 0.4)));
        },
      };
    },
  },

  // what the opener sees in the lobby (follow camera behind the walker)
  koi_lobby: {
    dur: 13.4,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const av = buildAvatar({ name: "Liam", ink: "#b2f02c", shirt: "#e9e9ee", pants: "#d9d9e0", skin: "#c99a74" }); av.root.position.set(0, 0, 6); scene.add(av.root);
      const fx = new FxList();
      const s = new KoiSession(scene, fx, { origin: V(0, 0, 6), yaw: 0, startAt: 0.9, results: [sk("Dragon Gate")] });
      return {
        update(t) {
          idle(av, t); armRaise(av, t, 0.6); fx.update(t);
          const sh = s.shake(t);
          camera.fov = 60; camera.updateProjectionMatrix();
          camera.position.set(1.2, 3.6 + 12 * Math.sin(0.26), 6 + 12 * Math.cos(0.26)).add(sh);
          camera.lookAt(1.2, 2.6, -3);
          s.update(t, camera);
        },
        ui(g, t) {
          UI.edgeBurst(g, W, H, RARITY.Legendary.color, (t - s.O) / 1.1);
          UI.slam(g, W, H, "Legendary", (t - s.O) / 1.8, t);
          UI.caption(g, W, H, "Koi Crate in the lobby · OPEN ×1", "opener's camera on the shared lobby plate; everyone on the plate sees the same show", clamp(t / 0.3) * (1 - clamp((t - 3.4) / 0.4)));
        },
      };
    },
  },

  // five at once (smaller crates, wider arcs) + the results strip
  koi_x5: {
    dur: 14.6,
    build({ scene, camera, W, H }) {
      buildLobby(scene);
      const av = buildAvatar({ name: "Liam", ink: "#b2f02c", shirt: "#e9e9ee", pants: "#d9d9e0", skin: "#c99a74" }); av.root.position.set(0, 0, 8); scene.add(av.root);
      const results = [sk("Golden Carp"), sk("Dragon Gate"), sk("Tide"), sk("Bamboo"), sk("Lotus", { dupe: 2500 })];
      const fx = new FxList();
      const s = new KoiSession(scene, fx, { origin: V(0, 0, 8), startAt: 0.9, results, compact: true, scale: 0.58, layoutScale: 1.3 });
      return {
        update(t) {
          idle(av, t); armRaise(av, t, 0.6, 1.4); fx.update(t);
          const k = easeInOut(clamp((t - 0.6) / 1.4));
          camera.fov = 60; camera.updateProjectionMatrix();
          camera.position.set(1.2, lerp(7.3, 11.5, k), lerp(20.5, 20, k)).add(s.shake(t));
          camera.lookAt(0, lerp(3, 2.4, k), lerp(-4, -3, k));
          s.update(t, camera);
        },
        ui(g, t) {
          UI.edgeBurst(g, W, H, RARITY.Legendary.color, (t - s.O) / 1.1);
          UI.slam(g, W, H, "Legendary", (t - s.O) / 1.8, t);
          UI.resultsStrip(g, W, H, results, { k: clamp((t - s.O - 1.4) / 0.6), t });
          UI.caption(g, W, H, "Koi Crate · OPEN ×5", "smaller crates and wider arcs; all latches pop, all lids swing together", clamp(t / 0.3) * (1 - clamp((t - 3.6) / 0.4)));
        },
      };
    },
  },
};
