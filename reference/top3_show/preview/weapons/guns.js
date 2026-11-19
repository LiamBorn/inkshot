// guns.js — the seven INKWAVE guns for the first-person preview (fp-weapon-anims, 2026-10-20).
//
// The meshes are the REAL Ivory Arsenal WeaponModels (exported from Studio's EditableMesh on 2026-10-13 by the
// weapons_redesign session, packed with their palette colours baked per vertex: assets/meshes.js). That beats the
// traced silhouettes in art/gun_sketches_magenta.jpg — every gun is exactly the in-game model, two-tone Ivory / Dark.
//
// Gun space (the contract): origin = Grip (the palm), -Z = barrel, +Y = up, child "muzzle" at the barrel tip.
// The library meshes sit yawed 16° inside their models (ShotVfxConfig.MuzzleShot.GunYaw), so the game's Grip.Muzzle is
// 0.26-0.48 studs beside the real tip. Here the mesh is turned back by -16° and centred on x = 0, so the barrel runs
// exactly along -Z through x = 0 and "muzzle" IS the visible tip (measured: frontmost vertices' centre).
//
// Additions the real models don't have (preview / proposal, marked ★ in notes/fp-weapon-anims.md):
//   - an INK TANK window on the gun's top canister (glass + team ink, fill 0..1 for the reload refill),
//   - a thin ink ring at the muzzle that lights on each shot,
//   - shotgun: the lower tube is split off as a PUMP that slides; RPG: a team-ink WARHEAD in the bell;
//   - sniper: a CHARGE sleeve + orb on the barrel; grenade: the ink BAND (the game's GrenadeBand).
import { MESHES } from "./assets/meshes.js";

export const GUN_IDS = ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkRPG", "InkPistol", "InkGrenade"];
export const HELD_GUNS = GUN_IDS.slice(0, 6);
export const YAW_FIX = -16; // degrees: library mesh yaw undone

// Hand points are palm centres in gun space (straightened). "L" = support hand. Tank = the canister that gets the
// ink window: c = centre, r = radius, len = window length along z. Sight = the point the eye lines up with in ADS.
// Measured from side views of the real meshes (slab extents, 2026-10-20; scratch tools in the session).
export const SPEC = {
  InkAK: {
    name: "Ink AK", cls: "Shooter", slot: "Primary", hands: 2, length: 2.75,
    L: { p: [0, 0.16, -1.69], kind: "vertical" },            // the vertical foregrip under the barrel
    tank: { c: [0, 0.72, -0.43], r: 0.166, len: 0.33 },        // top canister, dark middle between the bands
    sight: [0, 0.93, -1.12],
  },
  InkBurstRifle: {
    name: "Ink Burst Rifle", cls: "Shooter · Burst", slot: "Primary", hands: 2, length: 2.53,
    L: { p: [0, 0.33, -1.33], kind: "under" },                 // under the handguard ahead of the drum
    tank: { c: [0, 0.84, -0.54], r: 0.196, len: 0.27 },
    drum: { c: [0, -0.05, -0.63], r: 0.29, len: 0.42 },
    sight: [0, 1.08, -0.6],
  },
  InkShotgun: {
    name: "Ink Shotgun", cls: "Shooter · Pellets", slot: "Primary", hands: 2, length: 2.55,
    L: { p: [0, 0.13, -1.12], kind: "pump" },                  // on the pump tube
    pump: { z0: -1.5, z1: -0.5, y0: -0.16, y1: 0.43, travel: 0.24 },
    tank: { c: [0, 0.957, -0.385], r: 0.18, len: 0.42 },
    sight: [0, 1.22, -0.4],
  },
  InkSniper: {
    name: "Ink Sniper", cls: "Charger", slot: "Primary", hands: 2, length: 3.49,
    L: { p: [0, 0.26, -1.05], kind: "under" },
    tank: { c: [0, 0.175, -0.785], r: 0.14, len: 0.28 },       // lower canister (the scope sits on top)
    scope: { c: [0, 0.765, -0.55], r: 0.15, eyeZ: 0.05 },
    barrel: { z0: -1.32, z1: -2.24, y: 0.465, r: 0.07 },
    sight: [0, 0.765, 0.05],
  },
  InkRPG: {
    name: "Ink RPG", cls: "Blaster · Rocket", slot: "Primary", hands: 2, length: 3.3,
    L: { p: [0, -0.12, -1.59], kind: "vertical" },             // the front vertical grip
    tank: { c: [-0.255, 0.5, -0.92], r: 0.1, len: 0.5, side: true }, // a side ink window on the tube's left
    bell: { c: [0, 0.566, -2.17], r: 0.4 },
    sight: [0, 1.12, -0.95],
  },
  InkPistol: {
    name: "Ink Pistol", cls: "Shooter · SemiAuto", slot: "Secondary", hands: 1, length: 1.92,
    L: null,
    tank: { c: [0, 1.024, -0.23], r: 0.186, len: 0.34 },
    sight: [0, 1.25, -0.25],
  },
  InkGrenade: {
    name: "Ink Grenade", cls: "Bomb", slot: "Utility", hands: 1, length: 1.7,
    L: null,
    band: { y: 0.02, r: 0.47, h: 0.16 },
  },
};

// ---------- mesh decode (same packing as weapons_redesign/tools/pack_meshes.py) ----------
const geoCache = new Map();
function decode(THREE, gun, part) {
  const key = gun + "/" + part;
  if (geoCache.has(key)) return geoCache.get(key);
  const p = MESHES[gun][part];
  const bin = Uint8Array.from(atob(p.b), (c) => c.charCodeAt(0)).buffer;
  const v = p.v, n = p.i;
  const pos = new Float32Array(bin.slice(0, v * 12));
  const nrm = Float32Array.from(new Int8Array(bin, v * 12, v * 3), (x) => x / 127);
  const col8 = new Uint8Array(bin, v * 15, v * 3);
  const col = new Float32Array(v * 3);
  const c = new THREE.Color();
  for (let i = 0; i < v; i++) {
    c.setRGB(col8[i * 3] / 255, col8[i * 3 + 1] / 255, col8[i * 3 + 2] / 255, THREE.SRGBColorSpace);
    col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
  }
  const idx = new Uint16Array(bin.slice(v * 18, v * 18 + n * 2));
  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.BufferAttribute(pos, 3));
  g.setAttribute("normal", new THREE.BufferAttribute(nrm, 3));
  g.setAttribute("color", new THREE.BufferAttribute(col, 3));
  g.setIndex(new THREE.BufferAttribute(idx, 1));
  geoCache.set(key, g);
  return g;
}

// Straighten (undo the 16° yaw) and centre on x = 0. Returns { parts: [{name, geo}], tip, box, cx }.
const straightCache = new Map();
function straightened(THREE, gun) {
  if (straightCache.has(gun)) return straightCache.get(gun);
  const yaw = gun === "InkGrenade" ? 0 : THREE.MathUtils.degToRad(YAW_FIX);
  const m = new THREE.Matrix4().makeRotationY(yaw);
  const parts = Object.keys(MESHES[gun]).map((name) => ({ name, geo: decode(THREE, gun, name).clone().applyMatrix4(m) }));
  const box = new THREE.Box3();
  for (const p of parts) { p.geo.computeBoundingBox(); box.union(p.geo.boundingBox); }
  const cx = gun === "InkGrenade" ? 0 : (box.min.x + box.max.x) / 2;
  for (const p of parts) { p.geo.translate(-cx, 0, 0); p.geo.computeBoundingBox(); p.geo.computeBoundingSphere(); }
  box.min.x -= cx; box.max.x -= cx;
  // tip = centre of the frontmost vertices (within 0.03 studs of the front)
  let sx = 0, sy = 0, sz = 0, k = 0;
  for (const p of parts) {
    const a = p.geo.attributes.position.array;
    for (let i = 0; i < a.length; i += 3) if (a[i + 2] < box.min.z + 0.03) { sx += a[i]; sy += a[i + 1]; sz += a[i + 2]; k++; }
  }
  const tip = gun === "InkGrenade" ? new THREE.Vector3(0, 0, 0) : new THREE.Vector3(sx / k, sy / k, sz / k);
  const out = { parts, tip, box, cx };
  straightCache.set(gun, out);
  return out;
}

// Split a geometry into (outside, inside) by a box test on whole triangles (for the shotgun pump).
function splitByBox(THREE, geo, test) {
  const pos = geo.attributes.position.array, idx = geo.index.array;
  const keepA = [], keepB = [];
  for (let i = 0; i < idx.length; i += 3) {
    const a = idx[i], b = idx[i + 1], c = idx[i + 2];
    const inside = test(pos, a) && test(pos, b) && test(pos, c);
    (inside ? keepB : keepA).push(a, b, c);
  }
  const mk = (list) => { const g = geo.clone(); g.setIndex(list); g.computeBoundingSphere(); return g; };
  return [mk(keepA), mk(keepB)];
}

// ---------- materials ----------
export function inkColor(THREE, ink) { return ink instanceof THREE.Color ? ink.clone() : new THREE.Color(ink || "#ff9f1c"); }
function gunMaterial(THREE) {
  return new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.48, metalness: 0.0, envMapIntensity: 0.9 });
}
export function inkMaterial(THREE, ink, { glow = 0.18, rough = 0.16 } = {}) {
  const c = inkColor(THREE, ink);
  const m = new THREE.MeshStandardMaterial({ color: c, roughness: rough, metalness: 0.0, emissive: c.clone(), emissiveIntensity: glow, envMapIntensity: 0.8 });
  m.userData.baseGlow = glow;
  return m;
}
function glassMaterial(THREE) {
  return new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.03, metalness: 0.0, transparent: true, opacity: 0.12, envMapIntensity: 1.3, depthWrite: false });
}

// cylinder along z, centred at c
function zCyl(THREE, r, len, mat, seg = 28, open = false) {
  const g = new THREE.CylinderGeometry(r, r, len, seg, 1, open); g.rotateX(Math.PI / 2);
  return new THREE.Mesh(g, mat);
}

// ---------- buildGun ----------
// opts: { ink: "#ff9f1c" | THREE.Color, tank: true, extras: true }
export function buildGun(THREE, gunId, opts = {}) {
  const spec = SPEC[gunId]; if (!spec) throw new Error("unknown gun " + gunId);
  const S = straightened(THREE, gunId);
  const ink = inkColor(THREE, opts.ink);
  const root = new THREE.Group(); root.name = gunId;
  const body = new THREE.Group(); body.name = "body"; root.add(body);
  const mat = gunMaterial(THREE);
  const api = { gunId, spec, ink, tip: S.tip.clone(), box: S.box.clone(), inkMats: [], fill: 1, charge: 0, pump: 0, warhead: 1, flash: 0 };

  for (const p of S.parts) {
    if (gunId === "InkShotgun" && opts.extras !== false) {
      const P = spec.pump;
      const test = (a, i) => a[i * 3 + 2] > P.z0 && a[i * 3 + 2] < P.z1 && a[i * 3 + 1] > P.y0 && a[i * 3 + 1] < P.y1;
      const [rest, pump] = splitByBox(THREE, p.geo, test);
      const m1 = new THREE.Mesh(rest, mat); m1.name = p.name; m1.castShadow = true; body.add(m1);
      if (pump.index.count > 0) {
        let pg = root.getObjectByName("pump"); if (!pg) { pg = new THREE.Group(); pg.name = "pump"; body.add(pg); }
        const m2 = new THREE.Mesh(pump, mat); m2.name = p.name + "_pump"; m2.castShadow = true; pg.add(m2);
      }
    } else {
      const m = new THREE.Mesh(p.geo, mat); m.name = p.name; m.castShadow = true; body.add(m);
    }
  }

  // muzzle
  const muzzle = new THREE.Object3D(); muzzle.name = "muzzle"; muzzle.position.copy(S.tip); root.add(muzzle);

  if (opts.tank !== false && spec.tank) {
    const T = spec.tank;
    const g = new THREE.Group(); g.name = "tank"; g.position.set(T.c[0], T.c[1], T.c[2]);
    const glass = zCyl(THREE, T.r * 1.06, T.len, glassMaterial(THREE), 32, true); glass.renderOrder = 2; g.add(glass);
    const im = inkMaterial(THREE, ink, { glow: 0.22 }); api.inkMats.push(im);
    const inkCore = zCyl(THREE, T.r, T.len, im, 32); inkCore.name = "inkCore"; g.add(inkCore);
    // a gloss highlight strip along the top of the glass
    const hl = new THREE.Mesh(new THREE.CylinderGeometry(T.r * 1.075, T.r * 1.075, T.len * 0.9, 24, 1, true, -0.55, 0.5),
      new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.35, depthWrite: false }));
    hl.geometry.rotateX(Math.PI / 2); hl.renderOrder = 3; g.add(hl);
    if (T.side) g.rotation.y = 0; // side window on the RPG: same cylinder, sits proud of the tube's left face
    root.add(g); api.tank = g; api.inkCore = inkCore; api.tankLen = T.len;
  }
  if (opts.extras !== false) {
    // ink ring at the muzzle (lights on each shot)
    if (gunId !== "InkGrenade") {
      const rr = gunId === "InkRPG" ? 0.36 : gunId === "InkShotgun" ? 0.13 : gunId === "InkBurstRifle" ? 0.15 : gunId === "InkPistol" ? 0.1 : 0.09;
      const rm = inkMaterial(THREE, ink, { glow: 0.5 }); api.inkMats.push(rm);
      const ring = new THREE.Mesh(new THREE.TorusGeometry(rr, rr * 0.16, 10, 32), rm); ring.position.copy(S.tip).add(new THREE.Vector3(0, 0, 0.04));
      ring.name = "muzzleRing"; root.add(ring); api.ring = ring; api.ringMat = rm;
    }
    if (spec.drum) { // burst rifle: ink window round the drum too
      const D = spec.drum; const g = new THREE.Group(); g.position.set(...D.c);
      const im = inkMaterial(THREE, ink, { glow: 0.18 }); api.inkMats.push(im);
      g.add(zCyl(THREE, D.r * 1.005, D.len, im, 36));
      const glass = zCyl(THREE, D.r * 1.03, D.len, glassMaterial(THREE), 36, true); glass.renderOrder = 2; g.add(glass);
      root.add(g); api.drum = g;
    }
    if (spec.barrel) { // sniper: charge sleeve along the barrel + an orb at the tip
      const B = spec.barrel; const len = B.z0 - B.z1;
      const cm = inkMaterial(THREE, ink, { glow: 1.2, rough: 0.2 }); cm.transparent = true; cm.opacity = 0; api.chargeMat = cm;
      const sleeve = zCyl(THREE, B.r * 1.25, len, cm, 20); sleeve.position.set(0, B.y, (B.z0 + B.z1) / 2); sleeve.name = "chargeSleeve"; root.add(sleeve);
      const om = new THREE.MeshBasicMaterial({ color: ink.clone().lerp(new THREE.Color(1, 1, 1), 0.35), transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending });
      const orb = new THREE.Mesh(new THREE.SphereGeometry(0.16, 20, 14), om); orb.position.copy(S.tip).add(new THREE.Vector3(0, 0, -0.08)); orb.name = "chargeOrb";
      root.add(orb); api.orb = orb; api.orbMat = om; api.sleeve = sleeve;
    }
    if (spec.bell) { // RPG: the loaded rocket's ink warhead peeking out of the bell
      const Bl = spec.bell; const wm = inkMaterial(THREE, ink, { glow: 0.2 }); api.inkMats.push(wm);
      const wg = new THREE.Group(); wg.name = "warhead"; wg.position.set(Bl.c[0], Bl.c[1], Bl.c[2]);
      const cone = new THREE.Mesh(new THREE.SphereGeometry(0.2, 24, 16, 0, Math.PI * 2, 0, Math.PI / 2), wm); cone.rotation.x = -Math.PI / 2; cone.scale.set(1, 1.7, 1); wg.add(cone);
      const neck = zCyl(THREE, 0.2, 0.2, wm, 24); neck.position.z = 0.1; wg.add(neck);
      root.add(wg); api.warheadObj = wg;
    }
    if (spec.band) { // grenade ink band
      const Bd = spec.band; const bm = inkMaterial(THREE, ink, { glow: 0.25 }); api.inkMats.push(bm); api.bandMat = bm;
      const band = new THREE.Mesh(new THREE.CylinderGeometry(Bd.r, Bd.r, Bd.h, 36, 1, true), bm); band.position.y = Bd.y; band.name = "band"; root.add(band);
    }
  }

  // ---- live controls (the pose layer drives them every frame) ----
  api.setFill = (k) => { // tank ink 0..1 (fills along the window from the back)
    api.fill = k; if (!api.inkCore) return; const s = Math.max(0.02, Math.min(1, k));
    api.inkCore.scale.set(1, 1, s); api.inkCore.position.z = (api.tankLen * (1 - s)) / 2;
  };
  api.setFlash = (k) => { api.flash = k; if (api.ringMat) api.ringMat.emissiveIntensity = 0.5 + 3.5 * k; };
  api.setCharge = (k) => {
    api.charge = k; if (!api.chargeMat) return;
    api.chargeMat.opacity = Math.min(1, k * 1.4); api.chargeMat.emissiveIntensity = 0.6 + 2.2 * k;
    api.sleeve.scale.set(1 + 0.15 * k, 1 + 0.15 * k, Math.max(0.001, k)); api.sleeve.position.z = spec.barrel.z0 - ((spec.barrel.z0 - spec.barrel.z1) * k) / 2;
    api.orbMat.opacity = k * 0.85; const s = 0.25 + 0.95 * k; api.orb.scale.setScalar(s);
  };
  api.setPump = (k) => { const pg = root.getObjectByName("pump"); if (pg) pg.position.z = spec.pump.travel * k; };
  api.setWarhead = (k) => { // 0 = gone (fired), 1 = loaded; in between slides in from inside the tube
    api.warhead = k; if (!api.warheadObj) return; api.warheadObj.visible = k > 0.01; api.warheadObj.position.z = spec.bell.c[2] + (1 - k) * 0.9;
  };
  api.setGlow = (k) => { for (const m of api.inkMats) m.emissiveIntensity = m.userData.baseGlow * (1 + k); };
  api.setInk = (c) => { const col = inkColor(THREE, c); for (const m of [...api.inkMats, api.chargeMat].filter(Boolean)) { m.color.copy(col); m.emissive.copy(col); } if (api.orbMat) api.orbMat.color.copy(col.clone().lerp(new THREE.Color(1, 1, 1), 0.35)); };
  root.userData.gun = api;
  api.setFill(1); api.setCharge(0); api.setPump(0); api.setWarhead(1);
  return root;
}

// world-space helpers other modules use
export function handPoints(gunId) { const s = SPEC[gunId]; return { R: [0, 0, 0], L: s.L ? s.L.p : null, kindL: s.L ? s.L.kind : null }; }
