// fx.js — gooey team-ink shot effects for the first-person preview (fp-weapon-anims, 2026-10-20).
// createFx(THREE, ctx) -> { update(s, t, {pose, cam, vis}) }. Pure in t: objects are built once; every frame their
// transforms come from state.shots / s.vm (grenades, melees) and t. World impacts (decals) are painted at EVENT time
// from vmStep through HOOKS, so the engine's ink layer resets with the sim.
//
// Look (ink, not water): glossy team-coloured blobs with a white specular, globs strung behind each round, droplets
// that fall and leave tiny splats, a squash blob + a crown of drops on impact, a soft tinted mist puff at the muzzle
// (ref1's puff, but ink-coloured), sniper = a hot beam with goo raining off it, RPG = a rocket with a goo trail and
// an ink blast, grenade = the real model on its bounce path with the fuse ring, melee = an ink smear across the view.
import { SPEC } from "./guns.js";
import { META, ANIM, GRENADE, MELEE, THROW, HOOKS } from "./viewmodel.js";

const D2R = Math.PI / 180;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const win = (x, a, b) => clamp((x - a) / (b - a), 0, 1);
const sm = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };
function rng(seed) { let s = (Math.floor(seed) * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; }; }

// per-gun look
export const FXL = {
  InkAK:         { blob: 0.17, glob: 0.3,  tail: 7,   tailN: 12, drops: 2, splat: 2.2, mist: 0.75, crown: 7 },
  InkBurstRifle: { blob: 0.18, glob: 0.32, tail: 6,   tailN: 11, drops: 1, splat: 2.3, mist: 0.8, crown: 7 },
  InkShotgun:    { blob: 0.28, glob: 0.18, tail: 2.2, tailN: 4,  drops: 0, splat: 1.4, mist: 1.25, crown: 3 },
  InkSniper:     { blob: 0.2,  glob: 0.3,  tail: 0,   tailN: 0,  drops: 12, splat: 3.2, mist: 1.0, crown: 10 },
  InkRPG:        { blob: 0.36, glob: 0.36, tail: 0,   tailN: 0,  drops: 0, splat: 15, mist: 1.6, crown: 0 },
  InkPistol:     { blob: 0.15, glob: 0.27, tail: 5,   tailN: 9,  drops: 1, splat: 2.0, mist: 0.65, crown: 6 },
};

// camera space -> world, for the engine camera (rotation (pitch, -yaw, -roll), order YXZ)
function camToWorld(v, yaw, pitch) {
  const p = pitch * D2R, th = -yaw * D2R;
  const y1 = v[1] * Math.cos(p) - v[2] * Math.sin(p), z1 = v[1] * Math.sin(p) + v[2] * Math.cos(p);
  return [v[0] * Math.cos(th) + z1 * Math.sin(th), y1, -v[0] * Math.sin(th) + z1 * Math.cos(th)];
}
// gun-space point -> camera space for a pose {pos, rot} (Euler YXZ deg: v' = Ry Rx Rz v + pos)
export function poseApply(pose, v) {
  const [px, py, pz] = pose.rot.map((d) => d * D2R);
  let x = v[0], y = v[1], z = v[2];
  let x1 = x * Math.cos(pz) - y * Math.sin(pz), y1 = x * Math.sin(pz) + y * Math.cos(pz); x = x1; y = y1;
  y1 = y * Math.cos(px) - z * Math.sin(px); let z1 = y * Math.sin(px) + z * Math.cos(px); y = y1; z = z1;
  x1 = x * Math.cos(py) + z * Math.sin(py); z1 = -x * Math.sin(py) + z * Math.cos(py); x = x1; z = z1;
  return [x + pose.pos[0], y + pose.pos[1], z + pose.pos[2]];
}
// the visible muzzle in camera space at hip / ADS (where each world round starts)
function muzzleCam(gun, ads) {
  const A = ANIM[gun] || ANIM.InkAK, sp = SPEC[gun]; const tip = sp ? tipOf(gun) : [0, 0.4, -2];
  const hip = poseApply(A.hip, tip);
  const sg = sp && sp.sight ? sp.sight : [0, 0.9, -1]; const at = A.adsAt;
  const adsP = [at[0] - sg[0] + tip[0], at[1] - sg[1] + tip[1], at[2] - sg[2] + tip[2]];
  return [lerp(hip[0], adsP[0], ads), lerp(hip[1], adsP[1], ads), lerp(hip[2], adsP[2], ads)];
}
const TIPS = { InkAK: [0, 0.439, -2.061], InkBurstRifle: [0, 0.395, -1.813], InkShotgun: [0, 0.501, -1.903], InkSniper: [0, 0.46, -2.629], InkRPG: [0, 0.566, -2.311], InkPistol: [0, 0.564, -1.572] };
export const tipOf = (gun) => TIPS[gun] || [0, 0.4, -2];

let CTX = null;            // set by createFx; HOOKS paint impacts through it
const FXSHOT = new Map();  // shot.i -> precomputed geometry of that shot (start, per-pellet end/time/drops) — reset with the sim

export function createFx(THREE, ctx) {
  CTX = ctx;
  const inkHex = ctx.ink.allyHex || "#ff9f1c", inkNum = ctx.ink.ally ?? 0xff9f1c;
  const ink = new THREE.Color(inkHex);
  const inkMat = new THREE.MeshStandardMaterial({ color: ink, roughness: 0.1, metalness: 0, emissive: ink.clone(), emissiveIntensity: 0.28 });
  const inkMatVm = inkMat.clone();
  const sphere = new THREE.SphereGeometry(1, 16, 12);
  const mkInst = (n, mat, parent) => { const m = new THREE.InstancedMesh(sphere, mat, n); m.count = 0; m.frustumCulled = false; m.castShadow = false; parent.add(m); return m; };
  const wG = mkInst(2600, inkMat, ctx.scene);
  let vG = mkInst(400, inkMatVm, ctx.viewRoot);
  // soft puffs (mist / smoke) as sprites
  const puffTex = (() => { const c = document.createElement("canvas"); c.width = c.height = 128; const g = c.getContext("2d"); const r = g.createRadialGradient(64, 64, 0, 64, 64, 64); r.addColorStop(0, "rgba(255,255,255,0.95)"); r.addColorStop(0.45, "rgba(255,255,255,0.55)"); r.addColorStop(1, "rgba(255,255,255,0)"); g.fillStyle = r; g.fillRect(0, 0, 128, 128); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t; })();
  const mistCol = ink.clone().lerp(new THREE.Color(1, 1, 1), 0.55);
  const mkSprites = (n, parent, color, opacity) => Array.from({ length: n }, () => { const m = new THREE.Sprite(new THREE.SpriteMaterial({ map: puffTex, color, transparent: true, opacity, depthWrite: false })); m.visible = false; parent.add(m); return m; });
  let vPuffs = mkSprites(16, ctx.viewRoot, mistCol, 0.6);
  const wPuffs = mkSprites(60, ctx.scene, new THREE.Color(0xf4f4f6), 0.7);
  // beams (sniper)
  const beamOuterM = new THREE.MeshBasicMaterial({ color: ink.clone().lerp(new THREE.Color(1, 1, 1), 0.15), transparent: true, opacity: 1, depthWrite: false });
  const beamCoreM = new THREE.MeshBasicMaterial({ color: new THREE.Color(1, 0.97, 0.9), transparent: true, opacity: 1, depthWrite: false });
  const cyl = new THREE.CylinderGeometry(1, 1, 1, 14, 1, true); cyl.translate(0, 0.5, 0);
  const beams = Array.from({ length: 4 }, () => { const o = new THREE.Mesh(cyl, beamOuterM.clone()), c = new THREE.Mesh(cyl, beamCoreM.clone()); o.visible = c.visible = false; o.frustumCulled = c.frustumCulled = false; ctx.scene.add(o); ctx.scene.add(c); return { o, c }; });
  // rockets
  const ivory = new THREE.MeshStandardMaterial({ color: 0xf2eadf, roughness: 0.45 }), dark = new THREE.MeshStandardMaterial({ color: 0x45414d, roughness: 0.5 });
  const rockets = Array.from({ length: 3 }, () => {
    const g = new THREE.Group(); const body = new THREE.Mesh(new THREE.CylinderGeometry(0.2, 0.2, 0.9, 16), ivory); body.rotation.x = Math.PI / 2; g.add(body);
    const nose = new THREE.Mesh(new THREE.SphereGeometry(0.2, 16, 12, 0, Math.PI * 2, 0, Math.PI / 2), inkMat); nose.rotation.x = -Math.PI / 2; nose.scale.set(1, 1.8, 1); nose.position.z = -0.45; g.add(nose);
    for (let i = 0; i < 4; i++) { const f = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.22, 0.28), dark); const a = i * Math.PI / 2; f.position.set(Math.cos(a) * 0.24, Math.sin(a) * 0.24, 0.36); f.rotation.z = a; g.add(f); }
    g.visible = false; ctx.scene.add(g); return g; });
  // explosion cores + shock rings + fuse rings
  const coreMs = Array.from({ length: 4 }, () => { const m = new THREE.Mesh(sphere, new THREE.MeshStandardMaterial({ color: ink, roughness: 0.2, emissive: ink, emissiveIntensity: 0.6, transparent: true, opacity: 1, depthWrite: false })); m.visible = false; ctx.scene.add(m); return m; });
  const flashMs = Array.from({ length: 4 }, () => { const m = new THREE.Mesh(sphere, new THREE.MeshBasicMaterial({ color: 0xfffbe8, transparent: true, opacity: 1, depthWrite: false })); m.visible = false; ctx.scene.add(m); return m; });
  const ringGeo = new THREE.RingGeometry(0.86, 1, 48); ringGeo.rotateX(-Math.PI / 2);
  const ringMs = Array.from({ length: 6 }, () => { const m = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color: ink.clone().lerp(new THREE.Color(1, 1, 1), 0.3), transparent: true, opacity: 0.8, depthWrite: false, side: THREE.DoubleSide })); m.visible = false; ctx.scene.add(m); return m; });
  // world grenades (the real model) — built lazily through the engine's buildGun
  const nades = []; const nadeObj = (i) => { if (!nades[i]) { const g = ctx.engine && ctx.engine.buildGun ? ctx.engine.buildGun("InkGrenade", inkHex) : new THREE.Mesh(sphere, inkMat); g.scale.setScalar(1); g.visible = false; ctx.scene.add(g); nades[i] = g; } return nades[i]; };
  // viewmodel scene environment (glossy guns) — the vm pass has no env map of its own
  let envDone = false;

  // ---------------- event-time hooks (called from vmStep inside the sim loop)
  HOOKS.onShot = (s, sh) => {
    const gun = sh.gun, M = META[gun] || META.InkAK, L = FXL[gun] || FXL.InkAK; const R = rng(sh.i * 7717 + 3);
    const c = s.vm.shotCam[sh.i] || { yaw: s.yaw, pitch: s.pitch, eye: sh.eye };
    const mc0 = muzzleCam(gun, s.ads01 || 0), kk = c.k || 1; const mc = [mc0[0], mc0[1], mc0[2] * kk]; const off = camToWorld(mc, c.yaw, c.pitch);
    const start = [sh.eye[0] + off[0], sh.eye[1] + off[1], sh.eye[2] + off[2]];
    const speed = M.speed || 0; const rec = { gun, start, t: sh.t, i: sh.i, pellets: [], power: sh.power ?? 1 };
    sh.pellets.forEach((p, k) => {
      const end = p.point; const d = [end[0] - start[0], end[1] - start[1], end[2] - start[2]]; const dist = Math.hypot(...d);
      const T = gun === "InkSniper" ? 0 : dist / speed; const tHit = sh.t + T;
      const dir = d.map((x) => x / Math.max(1e-6, dist));
      const pr = { end, dir, dist, T, tHit, world: p.world, bot: p.bot, normal: p.normal, drops: [] };
      // droplets shed along the path, falling to the floor (tiny splats where they land)
      const nd = gun === "InkSniper" ? L.drops : (k === 0 ? L.drops : 0);
      for (let j = 0; j < nd; j++) {
        const along = gun === "InkSniper" ? (0.08 + 0.85 * R()) : (0.12 + 0.6 * R()); const dd = along * dist;
        const p0 = [start[0] + dir[0] * dd, start[1] + dir[1] * dd, start[2] + dir[2] * dd]; const t0 = sh.t + (gun === "InkSniper" ? 0.02 + 0.05 * R() : dd / speed);
        const v0 = [dir[0] * speed * 0.06 + (R() - 0.5) * 3, -1 - R() * 3, dir[2] * speed * 0.06 + (R() - 0.5) * 3];
        const g = 70; const fl = ctx.raycast(p0, [0, -1, 0], 60); const fy = fl ? fl.point[1] : p0[1] - 40;
        const h = p0[1] - fy; const tl = (v0[1] + Math.sqrt(v0[1] * v0[1] + 2 * g * h)) / g; // solve p0.y + v.y t - g t²/2 = fy
        const land = [p0[0] + v0[0] * tl, fy, p0[2] + v0[2] * tl];
        const dr = { p0, v0, t0, tl, g, r: (gun === "InkSniper" ? 0.09 : 0.07) + R() * 0.06 };
        pr.drops.push(dr);
        if (fl) ctx.addSplat(land, [0, 1, 0], inkNum, 0.45 + R() * 0.4, sh.i * 131 + j * 7 + k, t0 + tl);
      }
      // impact: the decal (world hits), sized per gun; sniper by charge; RPG = blast (+ satellites)
      if (p.world) {
        if (gun === "InkRPG") { ctx.addSplat(end, p.normal, inkNum, L.splat, sh.i * 37 + 1, tHit);
          for (let q = 0; q < 4; q++) { const a = R() * Math.PI * 2, rr = 5 + R() * 4; const sp = [end[0] + Math.cos(a) * rr, end[1] + 6, end[2] + Math.sin(a) * rr]; const h2 = ctx.raycast(sp, [0, -1, 0], 14); if (h2) ctx.addSplat(h2.point, h2.normal, inkNum, 4 + R() * 3, sh.i * 37 + 9 + q, tHit + 0.05 + R() * 0.1); } }
        else ctx.addSplat(end, p.normal, inkNum, (gun === "InkSniper" ? L.splat * (0.6 + 0.4 * rec.power) : L.splat) * (0.85 + 0.3 * R()), sh.i * 37 + k * 5 + 1, tHit);
      }
      rec.pellets.push(pr);
    });
    FXSHOT.set(sh.i, rec);
  };
  HOOKS.onGrenade = (s, nd) => {
    const R = rng(nd.seed);
    const h = ctx.raycast([nd.at[0], nd.at[1] + 2, nd.at[2]], [0, -1, 0], 10); const p = h ? h.point : nd.at, n = h ? h.normal : [0, 1, 0];
    ctx.addSplat(p, n, inkNum, GRENADE.splat * 1.5, nd.seed, nd.explodeT);
    for (let q = 0; q < 5; q++) { const a = (q / 5) * Math.PI * 2 + R(), rr = GRENADE.splat * (0.6 + 0.3 * R()); const sp = [p[0] + Math.cos(a) * rr, p[1] + 6, p[2] + Math.sin(a) * rr]; const h2 = ctx.raycast(sp, [0, -1, 0], 14); if (h2) ctx.addSplat(h2.point, h2.normal, inkNum, 5.6 + R() * 4, nd.seed + q + 1, nd.explodeT + 0.04 + 0.08 * R()); }
  };
  HOOKS.onMelee = (s, mel) => {
    if (mel.hit && !mel.hit.bot) ctx.addSplat(mel.hit.point, mel.hit.normal, inkNum, MELEE.splat * 2, Math.floor(mel.t0 * 1000) + 3, mel.t0 + MELEE.windUp + 0.02);
    if (mel.botHit) { const p = mel.botHit.point; const h = ctx.raycast([p[0], p[1] + 1, p[2]], [0, -1, 0], 12); if (h) ctx.addSplat(h.point, h.normal, inkNum, 3.2, Math.floor(mel.t0 * 1000) + 9, mel.t0 + MELEE.windUp + 0.12); }
  };

  // ---------------- per frame
  const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), v3 = new THREE.Vector3(), sc = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0);
  let nW = 0, nV = 0, nWP = 0, nVP = 0;
  const putW = (p, r, dir = null, stretch = 1) => { if (nW >= wG.instanceMatrix.count) return; if (dir && stretch !== 1) q.setFromUnitVectors(up, v3.set(dir[0], dir[1], dir[2]).normalize()); else q.identity(); sc.set(r, r * stretch, r); m4.compose(v3.set(p[0], p[1], p[2]), q, sc); wG.setMatrixAt(nW++, m4); };
  const putV = (p, r, dir = null, stretch = 1, squash = null) => { if (nV >= 400) return; if (dir && stretch !== 1) q.setFromUnitVectors(up, v3.set(dir[0], dir[1], dir[2]).normalize()); else q.identity(); if (squash) sc.set(...squash); else sc.set(r, r * stretch, r); m4.compose(v3.set(p[0], p[1], p[2]), q, sc); vG.setMatrixAt(nV++, m4); };
  const puffW = (p, r, a, col) => { if (nWP >= wPuffs.length) return; const sp = wPuffs[nWP++]; sp.visible = true; sp.position.set(...p); sp.scale.setScalar(r * 2); sp.material.opacity = a; if (col) sp.material.color.copy(col); };
  const puffV = (p, r, a) => { if (nVP >= vPuffs.length) return; const sp = vPuffs[nVP++]; sp.visible = true; sp.position.set(...p); sp.scale.setScalar(r * 2); sp.material.opacity = a; };
  const smokeCol = new THREE.Color(0xeeeef2);
  let blastN = 0, blastRings = 0;
  const hideAll = () => { for (const B of beams) B.o.visible = B.c.visible = false; for (const r of rockets) r.visible = false; for (const m of coreMs) m.visible = false; for (const m of flashMs) m.visible = false; for (const m of ringMs) m.visible = false; for (const g of nades) if (g) g.visible = false; };

  return {
    update(s, t, o = {}) {
      if (!envDone && window.__engine && window.__engine.R && ctx.viewRoot.parent) { try { import("three/addons/environments/RoomEnvironment.js").then(({ RoomEnvironment }) => { const pm = new THREE.PMREMGenerator(window.__engine.R); ctx.viewRoot.parent.environment = pm.fromScene(new RoomEnvironment(), 0.04).texture; }); } catch (e) { /* no env */ } envDone = true; }
      // the engine clears viewRoot on a gun swap: re-attach the viewmodel-space pools
      if (vG.parent !== ctx.viewRoot) ctx.viewRoot.add(vG); for (const sp of vPuffs) if (sp.parent !== ctx.viewRoot) ctx.viewRoot.add(sp);
      nW = nV = nWP = nVP = 0; blastN = 0; blastRings = 0; hideAll();
      const vis = o.vis !== false; const pose = o.pose;
      // ---- shots
      for (const sh of s.shots || []) {
        const rec = FXSHOT.get(sh.i); if (!rec) continue; const age = t - sh.t; if (age < 0 || age > 3) continue;
        const gun = rec.gun, L = FXL[gun] || FXL.InkAK, R = rng(sh.i * 991 + 5);
        // viewmodel muzzle goo (the current pose's muzzle; it rides the recoiling gun)
        if (vis && pose && sh.gun === s.gun && age < 0.5) {
          const mz = poseApply(pose, tipOf(gun)); const fw = poseApply(pose, [tipOf(gun)[0], tipOf(gun)[1], tipOf(gun)[2] - 1]); const fd = [fw[0] - mz[0], fw[1] - mz[1], fw[2] - mz[2]];
          if (age < 0.1) { // the blob swells out of the barrel and pops
            const u = age / 0.1; const r = L.blob * (u < 0.3 ? sm(u / 0.3) : 1 - sm((u - 0.3) / 0.7) * 0.85); const push = 0.06 + 0.5 * u;
            putV([mz[0] + fd[0] * push, mz[1] + fd[1] * push, mz[2] + fd[2] * push], r, fd, 1.25);
            putV([mz[0] + fd[0] * (push + r * 1.2) + 0.02, mz[1] + fd[1] * (push + r * 1.2) + 0.015, mz[2] + fd[2] * (push + r * 1.2)], r * 0.55);
          }
          if (age < 0.32) { const u = age / 0.32; puffV([mz[0] + fd[0] * (0.15 + 0.5 * u), mz[1] + fd[1] * (0.15 + 0.5 * u) + 0.05 * u, mz[2] + fd[2] * (0.15 + 0.5 * u)], L.mist * (0.3 + 0.7 * sm(u)), 0.75 * (1 - u) * (1 - u)); }
          // droplets dribbling off the muzzle (camera space, gentle gravity)
          const nd = gun === "InkShotgun" ? 5 : gun === "InkRPG" ? 0 : 3;
          for (let j = 0; j < nd; j++) { const life = 0.28 + R() * 0.18; const v = [(R() - 0.5) * 0.8 + fd[0] * (1.5 + R() * 2), 0.4 + R() * 0.6 + fd[1] * 2, fd[2] * (1.5 + R() * 2)]; if (age > life) continue; const u = age;
            putV([mz[0] + v[0] * u, mz[1] + v[1] * u - 4.5 * u * u, mz[2] + v[2] * u], (0.025 + R() * 0.025) * (1 - 0.6 * age / life)); }
          // RPG back-splash: goo and smoke thrown out of the back of the tube (gun space z ≈ +0.95)
          if (gun === "InkRPG" && age < 0.45) {
            const bk = poseApply(pose, [0, 0.55, 0.95]);
            for (let j = 0; j < 9; j++) { const v = [0.8 + R() * 2.2, (R() - 0.3) * 1.6, 1.2 + R() * 2.5]; const life = 0.3 + R() * 0.15; if (age > life) continue; putV([bk[0] + v[0] * age, bk[1] + v[1] * age - 3 * age * age, bk[2] + v[2] * age], (0.05 + R() * 0.06) * (1 - age / life * 0.5)); }
            puffV([bk[0] + 0.5 * age * 3, bk[1] + 0.1, bk[2] + 0.6 * age * 3], 0.4 + 1.6 * sm(age / 0.45), 0.45 * (1 - age / 0.45));
          }
        }
        // ---- world: each pellet's goo
        rec.pellets.forEach((pr, k) => {
          const S = rec.start;
          if (gun === "InkSniper") { // beam: hot core + ink sheath, thins and fades; goo rains off it
            if (age < 0.3 && k === 0) { const bi = sh.i % beams.length; const B = beams[bi]; const u = age / 0.3; const w = (0.12 + 0.14 * rec.power) * (1 - u * 0.7);
              for (const [m, r, a] of [[B.o, w, (1 - u) * 0.95], [B.c, w * 0.38, (1 - u)]]) { m.visible = true; m.position.set(...S); m.quaternion.setFromUnitVectors(up, v3.set(...pr.dir)); m.scale.set(r, pr.dist, r); m.material.opacity = a; } }
          } else if (gun === "InkRPG") {
            if (age < pr.T) { const ri = sh.i % rockets.length; const rk = rockets[ri]; const d = age * (META.InkRPG.speed); const p = [S[0] + pr.dir[0] * d, S[1] + pr.dir[1] * d, S[2] + pr.dir[2] * d];
              rk.visible = true; rk.position.set(...p); rk.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, -1), v3.set(...pr.dir)); rk.rotateZ(age * 9);
              // goo trail globs + smoke puffs dropped every 0.025 s
              for (let j = 0; j < 22; j++) { const ta = age - j * 0.025; if (ta < 0) break; const dj = ta * META.InkRPG.speed - 0.55; if (dj < 0) continue; const aj = j * 0.025; const rr = rng(sh.i * 100 + j);
                const pj = [S[0] + pr.dir[0] * dj + (rr() - 0.5) * 0.3 * aj * 4, S[1] + pr.dir[1] * dj - 6 * aj * aj + (rr() - 0.5) * 0.2, S[2] + pr.dir[2] * dj + (rr() - 0.5) * 0.3 * aj * 4];
                if (j < 10) putW(pj, 0.2 * (1 - j / 11), pr.dir, 1.6); if (j % 2 === 0) puffW(pj, 0.5 + aj * 3, 0.5 * (1 - j / 22), smokeCol); } }
          } else if (age < pr.T + 0.02) { // a round: a fat head glob + a tapered goo tail strung behind it (gooey, not a tracer)
            const d = Math.min(age * META[gun].speed, pr.dist); const n = L.tailN, len = L.tail * Math.min(1, 0.35 + age * 6);
            for (let j = 0; j <= n; j++) { const u = j / n; const dj = d - u * len; if (dj < 0.15) continue;
              const r = L.glob * (j === 0 ? 1 : 0.82 - 0.6 * u); const wob = Math.sin(age * 34 + sh.i * 1.7 + u * 5) * 0.06 * u;
              const p = [S[0] + pr.dir[0] * dj + wob * pr.dir[2], S[1] + pr.dir[1] * dj + wob - 0.004 * dj * u, S[2] + pr.dir[2] * dj - wob * pr.dir[0]];
              putW(p, r, pr.dir, j === 0 ? 1.35 : 1.8); }
            // the first 0.08 s: a thick goo neck stretching out of the muzzle after the head, then snapping off
            if (age < 0.08) { const u = age / 0.08; const nk = 7; for (let j = 0; j < nk; j++) { const v = j / (nk - 1); const dj = Math.min(d - len, 1.2 + 6 * u) * v; if (dj < 0) continue; const r = L.glob * (0.5 - 0.25 * v) * (1 - 0.7 * u);
              putW([S[0] + pr.dir[0] * dj, S[1] + pr.dir[1] * dj - 0.02 * v * u, S[2] + pr.dir[2] * dj], r, pr.dir, 2.4); } }
          }
          // shed droplets falling to the floor
          for (const dr of pr.drops) { const ta = t - dr.t0; if (ta < 0 || ta > dr.tl) continue; const p = [dr.p0[0] + dr.v0[0] * ta, dr.p0[1] + dr.v0[1] * ta - 0.5 * dr.g * ta * ta, dr.p0[2] + dr.v0[2] * ta]; putW(p, dr.r, [dr.v0[0], dr.v0[1] - dr.g * ta, dr.v0[2]], 1.35); }
          // impact: squash blob + a crown of drops (bots get the same goo, no decal)
          const ia = t - pr.tHit;
          if ((pr.world || pr.bot >= 0) && ia >= 0 && ia < 0.6) {
            const n = pr.world ? pr.normal : pr.dir.map((x) => -x); const P = pr.end; const rr = rng(sh.i * 57 + k);
            if (gun === "InkRPG") return; // the blast below
            if (ia < 0.14) { const u = ia / 0.14; const r = L.glob * (gun === "InkSniper" ? 3.2 : 1.8) * (0.6 + 0.6 * u); q.setFromUnitVectors(up, v3.set(...n)); sc.set(r * (1 + u), r * (0.6 - 0.45 * u), r * (1 + u)); m4.compose(v3.set(P[0] + n[0] * 0.05, P[1] + n[1] * 0.05, P[2] + n[2] * 0.05), q, sc); if (nW < 2600) wG.setMatrixAt(nW++, m4); }
            const nc = (k === 0 || gun !== "InkShotgun") ? L.crown : 1;
            for (let j = 0; j < nc; j++) { const a = rr() * Math.PI * 2, el = 0.35 + rr() * 0.9; const spd = (gun === "InkSniper" ? 14 : 9) * (0.6 + rr() * 0.7); const life = 0.32 + rr() * 0.22; if (ia > life) continue;
              const tng = Math.abs(n[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0]; const t1 = [n[1] * tng[2] - n[2] * tng[1], n[2] * tng[0] - n[0] * tng[2], n[0] * tng[1] - n[1] * tng[0]]; const l1 = Math.hypot(...t1); for (let z = 0; z < 3; z++) t1[z] /= l1;
              const t2 = [n[1] * t1[2] - n[2] * t1[1], n[2] * t1[0] - n[0] * t1[2], n[0] * t1[1] - n[1] * t1[0]];
              const dv = [0, 1, 2].map((z) => (Math.cos(a) * t1[z] + Math.sin(a) * t2[z]) * Math.cos(el) + n[z] * Math.sin(el));
              const p = [P[0] + dv[0] * spd * ia, P[1] + dv[1] * spd * ia - 35 * ia * ia, P[2] + dv[2] * spd * ia]; putW(p, (0.06 + rr() * 0.07) * (gun === "InkSniper" ? 1.5 : 1) * (1 - 0.5 * ia / life), [dv[0], dv[1] - 70 * ia / spd, dv[2]], 1.4); }
          }
        });
        // RPG blast at the rocket's end
        if (gun === "InkRPG") { const pr = rec.pellets[0]; const ia = t - pr.tHit; if (ia >= 0 && ia < 1.0) blast(pr.end, pr.world ? pr.normal : [0, 1, 0], ia, sh.i, 5.5, 26); }
      }
      // ---- grenades: the model on its bounce path, the fuse ring filling, then the blast
      let ni = 0, ri = 0;
      for (const nd of (s.vm && s.vm.grenades) || []) {
        const age = t - nd.t0; const fuseLeft = nd.explodeT - t;
        if (age >= 0 && t < nd.explodeT) { const g = nadeObj(ni++ % 3); const P = pathAt(nd.path, age); g.visible = true; g.position.set(P[0], P[1], P[2]); g.rotation.set(age * 7, age * 4, age * 2); g.scale.setScalar(0.3 + 0.7 * sm(age / 0.3)); // leaves the hand at hand size
          const gu = g.userData && g.userData.gun; if (gu && gu.setGlow) gu.setGlow(fuseLeft < GRENADE.fuse ? 1.5 + 1.5 * Math.sin(t * (20 + 30 * (1 - fuseLeft / GRENADE.fuse))) : 0.4);
          if (fuseLeft < GRENADE.fuse) { const rm = ringMs[ri++ % ringMs.length]; const u = 1 - fuseLeft / GRENADE.fuse; const h = ctx.raycast([P[0], P[1] + 1, P[2]], [0, -1, 0], 6); rm.visible = true; rm.position.set(P[0], (h ? h.point[1] : P[1] - 0.8) + 0.08, P[2]); rm.scale.setScalar(12 * (0.15 + 0.85 * u)); rm.material.opacity = 0.35 + 0.35 * u; } }
        const ia = t - nd.explodeT; if (ia >= 0 && ia < 1.1) blast(nd.at, [0, 1, 0], ia, nd.seed, 6.5, 32);
      }
      // ---- melee: an ink smear across the view following the swipe (viewmodel space), + globs at the hit
      for (const mel of (s.vm && s.vm.melees) || []) {
        const tau = t - mel.t0, M = MELEE; if (tau < M.windUp - 0.02 || tau > M.windUp + M.strike + M.hold + 0.3) continue;
        if (vis) { for (let j = 0; j < 18; j++) { const u = j / 17; const appear = M.windUp + M.strike * u; const a = tau - appear; if (a < 0) continue; const life = 0.22; if (a > life) continue;
          const ang = lerp(0.55, -0.75, u); const kf = (pose && pose.k) || 1; const p = [Math.sin(ang) * 1.05, -0.22 + Math.cos(ang * 1.4) * 0.12 - 0.15 * u, (-1.25 + 0.15 * Math.cos(ang)) * kf];
          putV([p[0], p[1] + 0.12 - 0.4 * a * a * 10, p[2]], (0.03 + 0.03 * Math.sin(u * Math.PI)) * (1 - a / life), [-1, -0.15, 0], 3.2); } }
        if (mel.hit) { const ia = tau - M.windUp; const rr = rng(Math.floor(mel.t0 * 1000)); const n = mel.hit.normal, P = mel.hit.point;
          const ng = M.globs * (mel.botHit ? 3 : 2); for (let j = 0; j < ng; j++) { const life = 0.45 + rr() * 0.2; const dv = [n[0] + (rr() - 0.5) * 1.4, n[1] + 0.2 + rr() * 0.9, n[2] + (rr() - 0.5) * 1.4]; const sp = 6 + rr() * 6; if (ia < 0 || ia > life) continue; putW([P[0] + dv[0] * sp * ia, P[1] + dv[1] * sp * ia - 30 * ia * ia, P[2] + dv[2] * sp * ia], (0.1 + rr() * 0.12) * (1 - 0.5 * ia / life), [dv[0], dv[1] - 60 * ia / sp, dv[2]], 1.4); }
          if (ia >= 0 && ia < 0.14) { const u = ia / 0.14; putW([P[0], P[1], P[2]], 0.5 * (0.5 + u) * (1 - 0.5 * u)); } }
      }
      // ---- grenade in the left hand is drawn by the arms; nothing here
      // flush
      wG.count = nW; wG.instanceMatrix.needsUpdate = true; vG.count = vis ? nV : 0; vG.instanceMatrix.needsUpdate = true;
      for (let i = nWP; i < wPuffs.length; i++) wPuffs[i].visible = false; for (let i = nVP; i < vPuffs.length; i++) vPuffs[i].visible = false;
    },
  };

  // an ink blast: core swell + white flash + globs flung out + a ground shock ring (RPG / grenade)
  function blast(P, n, ia, seed, coreR, nGlobs) {
    const R = rng(seed * 13 + 1);
    const ci = blastN++ % coreMs.length; const core = coreMs[ci], fl = flashMs[ci];
    if (ia < 0.5) { const u = ia / 0.5; core.visible = true; core.position.set(P[0] + n[0] * 1, P[1] + n[1] * 1, P[2] + n[2] * 1); core.scale.setScalar(coreR * (0.3 + 0.7 * Math.sqrt(u))); core.material.opacity = 0.9 * (1 - u) * (1 - u); }

    if (ia < 0.09) { fl.visible = true; fl.position.copy(core.position); fl.scale.setScalar(coreR * 0.7 * (0.5 + ia / 0.09)); fl.material.opacity = 1 - ia / 0.09; }
    const rm = ringMs[(ringMs.length - 1 - (blastRings++)) % ringMs.length]; if (ia < 0.55) { const u = ia / 0.55; rm.visible = true; rm.position.set(P[0], P[1] + 0.12, P[2]); rm.scale.setScalar(2 + coreR * 2 * Math.sqrt(u)); rm.material.opacity = 0.75 * (1 - u); }
    for (let j = 0; j < nGlobs; j++) { const a = R() * Math.PI * 2, el = 0.15 + R() * 1.1; const spd = 18 + R() * 30; const life = 0.6 + R() * 0.4; if (ia > life) continue;
      const dv = [Math.cos(a) * Math.cos(el), Math.sin(el), Math.sin(a) * Math.cos(el)]; const p = [P[0] + dv[0] * spd * ia, P[1] + 0.6 + dv[1] * spd * ia - 45 * ia * ia, P[2] + dv[2] * spd * ia];
      putW(p, (0.25 + R() * 0.35) * (1 - 0.6 * ia / life), [dv[0], dv[1] - 90 * ia / spd, dv[2]], 1.5); }
    if (ia < 0.7) for (let j = 0; j < 6; j++) { const a = (j / 6) * Math.PI * 2 + R(); const u = ia / 0.7; puffW([P[0] + Math.cos(a) * coreR * 0.8 * (0.4 + u), P[1] + 1 + coreR * 0.5 * u, P[2] + Math.sin(a) * coreR * 0.8 * (0.4 + u)], coreR * 0.5 * (0.6 + u), 0.45 * (1 - u), smokeCol); }
  }
}
function pathAt(path, age) {
  const dt = 1 / 120; const i = Math.min(path.length - 2, Math.max(0, Math.floor(age / dt))); const a = path[i], b = path[i + 1] || a; const u = clamp((age - a[0]) / dt, 0, 1);
  return [lerp(a[1], b[1], u), lerp(a[2], b[2], u), lerp(a[3], b[3], u)];
}
export { THROW };
