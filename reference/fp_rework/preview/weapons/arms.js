// arms.js — first-person hands for the preview (fp-weapon-anims). Today's game shows NO arms in first person.
// The look follows ref2 (RIVALS): the avatar's own bare forearms + dark gloves; the kid avatar's arms are blocky
// rounded boxes (skin), so the FP arms are too, with the INKWAVE touch of a team-ink cuff at the wrist.
//
// buildArms(THREE, opts) -> Group with userData.arms = { R, L, solve(...) }:
//   each side = upper arm + forearm (2-bone IK from an off-screen shoulder) + a gloved hand in a grip pose.
// Hand space: origin = palm contact (where the gun's handle centre goes), -Z = forward along the gun, +Y = up the
// handle, +X = right. HAND_GRIPS gives each grip kind's hand transform in GUN space; the forearm ends at the wrist.
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";

export const ARM = {
  skin: "#d39a6a",            // the kid skin, a touch warmer than body.js #e0ac7e so it holds up under ACES in first person
  glove: "#2a2d3a",           // body.js "dark"
  upper: 1.3, fore: 1.45,     // FP arm lengths (studs; the 3P kid arm is 1.77 total — FP arms are posed for the view)
  thick: 0.72,                // RIVALS look: a thick blocky Roblox forearm (≈ 14 % of the screen width at the bottom edge)
  handScale: 1.45, gloves: false, // bare skin hands by default (RIVALS Distortion); gloves: true = dark gloves + the team-ink cuff
  shoulderR: [0.78, -1.05, 0.15], shoulderL: [-0.78, -1.05, 0.15], // camera space, off-screen below/behind
  poleR: [0.9, -1.0, 0.25], poleL: [-0.9, -1.0, 0.25],             // elbows hang down and out
};

const rbox = (THREE, w, h, d, r = 0.035) => new RoundedBoxGeometry(w, h, d, 2, Math.min(r, w / 2.2, h / 2.2, d / 2.2));

// a gripping glove (right hand); mirrored for the left
function buildHand(THREE, gloveMat, cuffMat, { trigger = true } = {}) {
  const h = new THREE.Group(); h.name = "hand";
  const add = (geo, mat, x, y, z, rx = 0, ry = 0, rz = 0) => { const m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.rotation.set(rx, ry, rz); m.castShadow = true; h.add(m); return m; };
  // back of the hand / palm on the handle's right side
  add(rbox(THREE, 0.17, 0.4, 0.34, 0.05), gloveMat, 0.17, -0.01, 0.03);
  // four fingers wrapping round the front of the handle (bars from the right side to the left side)
  const ys = trigger ? [0.035, -0.055, -0.145] : [0.125, 0.035, -0.055, -0.145];
  for (const y of ys) {
    add(rbox(THREE, 0.36, 0.085, 0.11, 0.03), gloveMat, 0.04, y, -0.17);
    add(rbox(THREE, 0.09, 0.085, 0.16, 0.03), gloveMat, -0.13, y, -0.09); // fingertips curl back on the left side
  }
  if (trigger) { // index finger forward along the trigger guard
    add(rbox(THREE, 0.085, 0.085, 0.26, 0.03), gloveMat, 0.07, 0.14, -0.24);
  }
  // thumb over the top-left of the handle
  add(rbox(THREE, 0.09, 0.09, 0.26, 0.03), gloveMat, -0.12, 0.17, -0.06, -0.25, 0.1, 0);
  // knuckle ridge
  add(rbox(THREE, 0.06, 0.34, 0.08, 0.025), gloveMat, 0.2, -0.02, -0.15);
  // cuff (team ink) at the wrist
  const cuff = add(rbox(THREE, 0.34, 0.34, 0.07, 0.03), cuffMat, 0.13, -0.19, 0.27, -0.35, 0, 0); cuff.name = "cuff";
  // wrist point (where the forearm ends), hand space
  h.userData.wrist = new THREE.Vector3(0.13, -0.24, 0.33);
  return h;
}

// Grip kinds -> hand transform relative to the hand point in GUN space (rotation deg [x,y,z], order "YXZ").
//   R "pistol": right hand on a raked pistol grip. L "vertical": left hand on a vertical foregrip (mirrored).
//   L "under" / "pump": left palm up under a horizontal handguard / pump, fingers over the right side.
export const HAND_GRIPS = {
  pistol: { rot: [-16, 0, 0], off: [0, 0, 0], mirror: false },
  vertical: { rot: [-4, 0, 0], off: [0, 0, 0], mirror: true },
  under: { rot: [-92, 0, -14], off: [0, -0.03, 0], mirror: true },
  pump: { rot: [-92, 0, -18], off: [0, -0.03, 0], mirror: true },
  grenade: { rot: [-10, 0, 0], off: [0.02, -0.02, 0.08], mirror: false },
  open: { rot: [-70, 20, 0], off: [0, 0, 0], mirror: true }, // the free left hand reaching forward (grenade aim)
};

export function buildArms(THREE, opts = {}) {
  const o = { ...ARM, ...opts };
  const skin = new THREE.MeshStandardMaterial({ color: new THREE.Color(o.skin), roughness: 0.92, metalness: 0, envMapIntensity: 0.35 }); // flat-shaded like RIVALS
  const glove = new THREE.MeshStandardMaterial({ color: new THREE.Color(o.gloves ? o.glove : o.skin), roughness: o.gloves ? 0.55 : 0.92, metalness: 0, envMapIntensity: o.gloves ? 1 : 0.35 });
  const suit = new THREE.MeshStandardMaterial({ color: new THREE.Color("#eef0f4"), roughness: 0.6, metalness: 0 });
  const cuff = new THREE.MeshStandardMaterial({ color: new THREE.Color(o.ink || "#ff9f1c"), roughness: 0.25, metalness: 0, emissive: new THREE.Color(o.ink || "#ff9f1c"), emissiveIntensity: 0.15 });
  const root = new THREE.Group(); root.name = "arms";
  const side = (name, mirror) => {
    const g = new THREE.Group(); g.name = name;
    // segment geometry runs along +Y from 0 to 1 (scaled to length every frame)
    const segGeo = rbox(THREE, o.thick, 1, o.thick, 0.13); segGeo.translate(0, 0.5, 0);
    const upGeo = rbox(THREE, o.thick * 1.12, 1, o.thick * 1.12, 0.14); upGeo.translate(0, 0.5, 0);
    const upper = new THREE.Mesh(upGeo, suit); upper.castShadow = true; g.add(upper);   // the white suit sleeve (the kid's upper arm)
    const fore = new THREE.Mesh(segGeo, skin); fore.castShadow = true; g.add(fore);
    const handHolder = new THREE.Group(); g.add(handHolder);
    const hand = buildHand(THREE, glove, cuff, { trigger: !mirror }); hand.scale.setScalar(o.handScale); handHolder.add(hand);
    const handFree = buildHand(THREE, glove, cuff, { trigger: false }); handFree.scale.setScalar(o.handScale); handFree.visible = false; handHolder.add(handFree);
    for (const hh of [hand, handFree]) { const c = hh.getObjectByName("cuff"); if (c) c.visible = !!o.gloves; }
    if (mirror) handHolder.scale.x = -1;
    root.add(g);
    return { g, upper, fore, handHolder, hand, wrist: hand.userData.wrist.clone().multiplyScalar(o.handScale), mirror };
  };
  const R = side("R", false), L = side("L", true);
  const tmp = { m: new THREE.Matrix4(), v: new THREE.Vector3(), w: new THREE.Vector3(), q: new THREE.Quaternion(), e: new THREE.Euler() };

  // place one segment from a to b with its local X along `side`
  function seg(mesh, a, b, pole) {
    const dir = tmp.v.copy(b).sub(a); const len = dir.length(); dir.normalize();
    const x = new THREE.Vector3().copy(pole).cross(dir).normalize(); if (x.lengthSq() < 1e-6) x.set(1, 0, 0);
    const z = new THREE.Vector3().crossVectors(x, dir).normalize();
    tmp.m.makeBasis(x, dir, z); mesh.quaternion.setFromRotationMatrix(tmp.m); mesh.position.copy(a); mesh.scale.set(1, len, 1);
  }
  // two-bone IK: shoulder S -> wrist W, elbow toward pole P. Stretches past full reach rather than detaching.
  function ik(sideRig, S, W, P, a, b) {
    const d0 = S.distanceTo(W); let A = a, B = b;
    if (d0 > (a + b) * 0.995) { const k = d0 / ((a + b) * 0.995); A *= k; B *= k; }
    const d = Math.max(1e-4, d0);
    const u = new THREE.Vector3().copy(W).sub(S).divideScalar(d);
    const pv = new THREE.Vector3().copy(P).sub(S); pv.sub(u.clone().multiplyScalar(pv.dot(u))).normalize();
    const cosA = Math.min(1, Math.max(-1, (A * A + d * d - B * B) / (2 * A * d))); const sinA = Math.sqrt(1 - cosA * cosA);
    const E = new THREE.Vector3().copy(S).add(u.clone().multiplyScalar(A * cosA)).add(pv.clone().multiplyScalar(A * sinA));
    seg(sideRig.upper, S, E, pv); seg(sideRig.fore, E, W, pv);
  }
  // solve(side, handMatrix (root space), visible): handMatrix places the hand's palm frame (hand space)
  function solveSide(rig, handMatrix, visible, shoulder, pole, free = false, below = null) {
    rig.g.visible = visible; if (!visible) return;
    rig.hand.visible = !free; rig.handHolder.children[1].visible = free;
    rig.handHolder.matrixAutoUpdate = false; rig.handHolder.matrix.copy(handMatrix);
    if (rig.mirror) rig.handHolder.matrix.multiply(new THREE.Matrix4().makeScale(-1, 1, 1));
    rig.handHolder.matrixWorldNeedsUpdate = true;
    const W = rig.wrist.clone().applyMatrix4(rig.handHolder.matrix);
    const S = below ? new THREE.Vector3(W.x + below[0], W.y + below[1], W.z + below[2]) : new THREE.Vector3(...shoulder);
    const P = below ? new THREE.Vector3(S.x + below[0] * 4 + (rig.mirror ? -1 : 1), S.y + 0.6, S.z + 1.2) : new THREE.Vector3(...pole);
    ik(rig, S, W, P, o.upper, o.fore);
  }
  root.userData.arms = {
    R, L, opts: o, cuffMat: cuff, skinMat: skin, gloveMat: glove,
    solve({ R: rm, L: lm, showL = true, showR = true, freeL = false, shoulderR = o.shoulderR, shoulderL = o.shoulderL, poleR = o.poleR, poleL = o.poleL, shoulderMode = null }) {
      const bR = shoulderMode === "below" ? [0.3, -2.55, 0.55] : null, bL = shoulderMode === "below" ? [-0.12, -2.6, 0.45] : null;
      solveSide(R, rm, showR && !!rm, shoulderR, poleR, false, bR);
      solveSide(L, lm, showL && !!lm, shoulderL, poleL, freeL, bL);
    },
    setInk(c) { cuff.color.set(c); cuff.emissive.set(c); },
  };
  return root;
}

// the hand matrix in GUN space for a grip kind at a gun-space point
export function gripMatrix(THREE, kind, p) {
  const G = HAND_GRIPS[kind] || HAND_GRIPS.pistol; const D = Math.PI / 180;
  const m = new THREE.Matrix4().compose(
    new THREE.Vector3(p[0] + G.off[0], p[1] + G.off[1], p[2] + G.off[2]),
    new THREE.Quaternion().setFromEuler(new THREE.Euler(G.rot[0] * D, G.rot[1] * D, G.rot[2] * D, "YXZ")),
    new THREE.Vector3(1, 1, 1));
  return m;
}
