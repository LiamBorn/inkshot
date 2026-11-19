// body.js — a blocky Roblox-style INKWAVE kid (white suit, team ink tank on the back) with procedural poses:
// run / sprint stride, two-handed gun hold, slide skid, jump tuck, mantle reach, grapple arm, ink-blob (squid) form.
// Feet at the origin, facing −Z. Used for the local player in third person, the 1st↔3rd switch and for bots / other
// players ("what others see"). pose() is a pure function of the pose fields, so bots stay deterministic.
import * as THREE from "three";
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";

const RB = (w, h, d, r = 0.12) => new RoundedBoxGeometry(w, h, d, 3, r);
const _m1 = new THREE.Matrix4(), _m2 = new THREE.Matrix4(), _p0 = new THREE.Vector3(), _q0 = new THREE.Quaternion(), _s0 = new THREE.Vector3(), _d = new THREE.Vector3(), _qa = new THREE.Quaternion(), _down = new THREE.Vector3(0, -1, 0), _e = new THREE.Euler();
const D2R = Math.PI / 180;
let faceTex = null;
function face() {
  if (faceTex) return faceTex;
  const c = document.createElement("canvas"); c.width = c.height = 128; const g = c.getContext("2d");
  g.fillStyle = "#e9b98f"; g.fillRect(0, 0, 128, 128);
  g.fillStyle = "#1b1b24"; g.beginPath(); g.ellipse(44, 54, 8, 13, 0, 0, Math.PI * 2); g.fill(); g.beginPath(); g.ellipse(84, 54, 8, 13, 0, 0, Math.PI * 2); g.fill();
  g.fillStyle = "#fff"; g.beginPath(); g.arc(46, 49, 3, 0, Math.PI * 2); g.fill(); g.beginPath(); g.arc(86, 49, 3, 0, Math.PI * 2); g.fill();
  g.strokeStyle = "#1b1b24"; g.lineWidth = 5; g.lineCap = "round"; g.beginPath(); g.arc(64, 74, 18, 0.2 * Math.PI, 0.8 * Math.PI); g.stroke();
  faceTex = new THREE.CanvasTexture(c); faceTex.colorSpace = THREE.SRGBColorSpace; return faceTex;
}

export function buildBody({ ink = 0xff9f1c, suit = 0xeef0f4, dark = 0x2a2d3a, skin = 0xe0ac7e, hair = 0x3a2a22, gun = null } = {}) {
  const mats = {
    suit: new THREE.MeshStandardMaterial({ color: suit, roughness: 0.55 }),
    dark: new THREE.MeshStandardMaterial({ color: dark, roughness: 0.6 }),
    skin: new THREE.MeshStandardMaterial({ color: skin, roughness: 0.7 }),
    hair: new THREE.MeshStandardMaterial({ color: hair, roughness: 0.8 }),
    ink: new THREE.MeshStandardMaterial({ color: ink, roughness: 0.15, emissive: ink, emissiveIntensity: 0.25 }),
    face: new THREE.MeshStandardMaterial({ map: face(), roughness: 0.7 }),
  };
  const all = Object.values(mats);
  const root = new THREE.Group(); root.name = "body";
  const kid = new THREE.Group(); root.add(kid);
  const mesh = (geo, mat, parent, x = 0, y = 0, z = 0) => { const m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.castShadow = true; m.receiveShadow = true; parent.add(m); return m; };

  const hips = new THREE.Group(); hips.position.y = 2.0; kid.add(hips);
  const torso = new THREE.Group(); hips.add(torso);
  mesh(RB(2.0, 2.0, 1.0, 0.18), mats.suit, torso, 0, 1.0, 0);
  mesh(RB(2.04, 0.32, 1.04, 0.1), mats.dark, torso, 0, 0.18, 0);                 // belt
  mesh(RB(0.28, 1.9, 1.06, 0.08), mats.dark, torso, -0.55, 1.05, 0);             // straps
  mesh(RB(0.28, 1.9, 1.06, 0.08), mats.dark, torso, 0.55, 1.05, 0);
  // ink tank (back = +Z)
  const tank = new THREE.Group(); tank.position.set(0, 1.1, 0.95); torso.add(tank);
  mesh(RB(1.5, 1.85, 0.75, 0.3), mats.suit, tank, 0, 0, 0);
  mesh(RB(1.1, 1.35, 0.5, 0.22), mats.ink, tank, 0, -0.05, 0.22);
  mesh(RB(1.62, 0.22, 0.85, 0.08), mats.dark, tank, 0, 0.85, 0);
  mesh(RB(1.62, 0.22, 0.85, 0.08), mats.dark, tank, 0, -0.85, 0);
  const neck = new THREE.Group(); neck.position.y = 2.0; torso.add(neck);
  const head = new THREE.Group(); head.position.y = 0.66; neck.add(head);
  mesh(RB(1.25, 1.25, 1.25, 0.28), mats.skin, head, 0, 0, 0);
  const fc = mesh(new THREE.PlaneGeometry(1.05, 1.05), mats.face, head, 0, -0.02, -0.63); fc.rotation.y = Math.PI; fc.castShadow = false;
  mesh(RB(1.36, 0.5, 1.36, 0.2), mats.hair, head, 0, 0.56, 0.04);
  mesh(RB(1.36, 0.9, 0.4, 0.15), mats.hair, head, 0, 0.2, 0.52);
  // arms (pivot at the shoulder)
  const armR = new THREE.Group(); armR.position.set(1.48, 1.78, 0); torso.add(armR);
  const armL = new THREE.Group(); armL.position.set(-1.48, 1.78, 0); torso.add(armL);
  for (const a of [armR, armL]) { mesh(RB(0.92, 1.25, 0.92, 0.16), mats.suit, a, 0, -0.55, 0); mesh(RB(0.86, 0.95, 0.86, 0.16), mats.skin, a, 0, -1.55, 0); }
  const handR = new THREE.Group(); handR.position.set(0, -1.95, 0); armR.add(handR);
  // legs (pivot at the hip)
  const legR = new THREE.Group(); legR.position.set(0.5, 0, 0); hips.add(legR);
  const legL = new THREE.Group(); legL.position.set(-0.5, 0, 0); hips.add(legL);
  for (const l of [legR, legL]) { mesh(RB(0.95, 1.4, 0.95, 0.14), mats.suit, l, 0, -0.68, 0); mesh(RB(1.0, 0.62, 1.12, 0.16), mats.dark, l, 0, -1.68, -0.06); }
  // the held gun: hangs from the right hand, barrel along the arm's −Y (pointing forward when the arm is raised)
  const gunMount = new THREE.Group(); gunMount.rotation.x = -Math.PI / 2; gunMount.position.set(0, -0.05, 0); handR.add(gunMount);
  if (gun) gunMount.add(gun);
  // weapon_inspect: during an inspect the gun leaves the hand mount and is posed freely in the torso frame
  const inspectHolder = new THREE.Group(); inspectHolder.name = "inspectHolder"; torso.add(inspectHolder);
  // ink-blob form (the squid stand-in: a glossy teardrop of team ink)
  const blob = new THREE.Group(); root.add(blob); blob.visible = false;
  const bm = new THREE.Mesh(new THREE.SphereGeometry(1, 24, 16), new THREE.MeshStandardMaterial({ color: ink, roughness: 0.08, emissive: ink, emissiveIntensity: 0.2 }));
  bm.scale.set(1.3, 0.75, 1.9); bm.position.y = 0.75; bm.castShadow = true; blob.add(bm); all.push(bm.material);
  for (const sx of [-0.45, 0.45]) { const e = new THREE.Mesh(new THREE.SphereGeometry(0.2, 12, 8), mats.dark); e.position.set(sx, 1.15, -1.25); blob.add(e); }

  const parts = { root, kid, hips, torso, head, neck, armR, armL, legR, legL, handR, gunMount, tank, blob, inspectHolder };
  let opacity = 1;
  function setOpacity(a) {
    if (Math.abs(a - opacity) < 1e-4) return; opacity = a;
    for (const m of all) { m.transparent = a < 0.999; m.opacity = a; m.depthWrite = a > 0.5; m.needsUpdate = true; }
    root.visible = a > 0.01;
  }
  function setGun(g) { gunMount.clear(); inspectHolder.clear(); if (g) gunMount.add(g); }
  return { ...parts, mats, setOpacity, setGun, pose: (p) => pose(parts, p) };
}

// p: { phase (stride rad), run01, sprint01, slide01, air01, land01, mantle01, grapple01, grappleDir:[x,y,z] (body space),
//      aimPitch (deg), lean (deg, forward), roll (deg), squid01, fire01, wave }
export function pose(b, p) {
  const run = p.run01 || 0, spr = p.sprint01 || 0, sl = p.slide01 || 0, air = p.air01 || 0, man = p.mantle01 || 0, gr = p.grapple01 || 0;
  const ph = p.phase || 0; const sw = Math.sin(ph), cw = Math.cos(ph);
  const strideAmp = (32 + 18 * spr) * run * (1 - sl) * (1 - air * 0.7) * (1 - man);
  // legs (rotation.x > 0 swings the foot forward, toward −Z): stride, jump tuck, slide kick-out, mantle step
  b.legR.rotation.set((sw * strideAmp + air * 38 + sl * 78 + man * 55) * D2R, 0, 0);
  b.legL.rotation.set((-sw * strideAmp - air * 12 + sl * 64 - man * 10) * D2R, 0, sl * -6 * D2R);
  // hips: bounce + slide drop
  b.hips.position.y = 2.0 + Math.abs(cw) * 0.16 * run * (1 - sl) - sl * 1.15 - man * 0.2 + air * 0.15;
  b.hips.position.z = sl * 0.35;
  const lean = (p.lean ?? (6 * run + 10 * spr)) * (1 - sl) - sl * 24 + man * 25;   // > 0 = forward
  b.torso.rotation.set(-lean * D2R, sw * 6 * run * D2R * (1 - sl), (p.roll || 0) * D2R);
  b.head.rotation.set((lean * 0.7 + (p.aimPitch || 0) * 0.6) * D2R, 0, 0);
  // arms (rotation.x = how far the arm is raised forward: 0 hanging, 90 level, 150 up): two-handed hold toward the aim;
  // at a sprint the gun drops to a low carry; mantle = both hands up on the ledge; grapple = the left hand points the line
  const aim = (p.aimPitch || 0) + lean * 0.9;
  const hold = 1 - spr * 0.15; // remote bodies keep today's two-handed chest carry at a sprint (the user's 10-11 pick)
  const armUp = (90 + aim) * hold + (38 + sw * 8) * (1 - hold);
  b.armR.rotation.set((armUp * (1 - man) + 150 * man + gr * 20) * D2R, (8 + 4 * spr) * D2R, 0);
  b.armL.rotation.set(((armUp - 4) * (1 - man) + 150 * man + gr * 60) * D2R, (-38 + 20 * spr + gr * 30) * D2R, (gr * 10) * D2R);
  // weapon_inspect: the gun comes up in front of the chest and turns; each one-piece arm is AIMED at its hand point
  // (what AvatarRig.reachArm does for R6), the head tips down to look
  const I = p.inspect; const gun = b.gunMount.children[0] || b.inspectHolder.children[0];
  if (I && I.w > 0.001 && gun) {
    b.torso.updateWorldMatrix(true, true);
    if (gun.parent !== b.inspectHolder) b.inspectHolder.add(gun);
    const inv = _m1.copy(b.torso.matrixWorld).invert(); _m2.multiplyMatrices(inv, b.gunMount.matrixWorld); _m2.decompose(_p0, _q0, _s0);
    b.inspectHolder.position.copy(_p0).lerp(I.origin, I.w); b.inspectHolder.quaternion.copy(_q0).slerp(I.q, I.w);
    const aim = (arm, target, w) => { _d.copy(target).sub(arm.position).normalize(); _qa.setFromUnitVectors(_down, _d); arm.quaternion.slerp(_qa, w); };
    aim(b.armR, I.handR, I.w);
    const lw = I.w * (I.Lw ?? 1); aim(b.armL, I.handL, lw);
    if (lw < I.w) { _qa.setFromEuler(_e.set(46 * D2R, -10 * D2R, 0)); b.armL.quaternion.slerp(_qa, (I.w - lw) * 0.85); }   // the free left hand hangs forward
    b.head.rotation.x += (I.head || 0) * D2R; b.head.rotation.y += (I.yawHead || 0) * D2R;
    b.torso.rotation.x += 4 * I.w * D2R;
  } else if (gun && gun.parent !== b.gunMount) { b.gunMount.add(gun); }
  // kid / ink-blob form
  const sq = p.squid01 || 0;
  b.kid.visible = sq < 0.5; b.blob.visible = sq >= 0.5;
  b.kid.scale.setScalar(1 - 0.4 * Math.min(1, sq * 2));
  b.blob.scale.set(1 + 0.15 * Math.sin((p.wave || 0) * 9), 1 - 0.1 * Math.sin((p.wave || 0) * 9), 1);
}
