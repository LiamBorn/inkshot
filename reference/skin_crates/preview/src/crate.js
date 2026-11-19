// Crate models built from boxes, like the Part-built placeholder planned for Roblox (PLAN.md §5.2).
// Contract (same as the Roblox model): Body, Lid (pivot at its centre), Seam (glow strip), Flaps? none.
import * as THREE from "three";
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";
import { rng } from "./skins.js";

const texCache = new Map();
function canvasTex(key, w, h, draw) {
  if (texCache.has(key)) return texCache.get(key);
  const c = document.createElement("canvas"); c.width = w; c.height = h;
  draw(c.getContext("2d"), w, h);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4;
  texCache.set(key, t); return t;
}

function plankTex(base, dark, key, tagColors) {
  return canvasTex(key, 512, 512, (g, w, h) => {
    g.fillStyle = base; g.fillRect(0, 0, w, h);
    const r = rng(12);
    for (let i = 0; i < 4; i++) { // planks
      g.fillStyle = i % 2 ? shade(base, -10) : shade(base, 6); g.fillRect(0, i * h / 4, w, h / 4 - 6);
      g.fillStyle = dark; g.fillRect(0, (i + 1) * h / 4 - 6, w, 6);
      for (let k = 0; k < 14; k++) { g.strokeStyle = "rgba(60,30,10,0.18)"; g.lineWidth = 2; const y = i * h / 4 + r() * (h / 4 - 10); g.beginPath(); g.moveTo(r() * w, y); g.lineTo(r() * w, y + r() * 4 - 2); g.stroke(); }
    }
    if (tagColors) { // spray tags + drips
      g.lineCap = "round";
      tagColors.forEach((c, i) => {
        g.strokeStyle = c; g.lineWidth = 22 - i * 4; g.beginPath();
        let x = 70 + i * 40, y = 190 + i * 70; g.moveTo(x, y);
        for (let k = 0; k < 5; k++) g.quadraticCurveTo(x + 50, y - 90 + r() * 40, x += 70 + r() * 20, y + r() * 30 - 15);
        g.stroke();
        g.fillStyle = c;
        for (let k = 0; k < 4; k++) { const dx = 80 + r() * 340, len = 20 + r() * 90; g.beginPath(); g.roundRect(dx, y, 9, len, 5); g.fill(); g.beginPath(); g.arc(dx + 4.5, y + len, 7, 0, 7); g.fill(); }
      });
      g.fillStyle = "#ffffff"; g.font = "64px RbxMarker, sans-serif"; g.save(); g.translate(150, 430); g.rotate(-0.12); g.fillText("INK!", 0, 0); g.restore();
    }
  });
}
function shade(hex, pct) {
  const n = parseInt(hex.slice(1), 16); let r = n >> 16, g = (n >> 8) & 255, b = n & 255;
  const f = (v) => Math.max(0, Math.min(255, Math.round(v + (pct / 100) * 255)));
  return `rgb(${f(r)},${f(g)},${f(b)})`;
}
function galaxyTex() {
  return canvasTex("galaxy", 512, 512, (g, w, h) => {
    g.fillStyle = "#14103a"; g.fillRect(0, 0, w, h);
    const r = rng(77);
    for (let i = 0; i < 10; i++) {
      const x = r() * w, y = r() * h, rr = 80 + r() * 160, gr = g.createRadialGradient(x, y, 0, x, y, rr);
      const c = ["138,92,255", "255,61,180", "46,160,255"][i % 3];
      gr.addColorStop(0, `rgba(${c},0.55)`); gr.addColorStop(1, `rgba(${c},0)`); g.fillStyle = gr; g.fillRect(0, 0, w, h);
    }
    for (let i = 0; i < 220; i++) { g.fillStyle = `rgba(255,255,255,${0.3 + r() * 0.7})`; g.fillRect(r() * w, r() * h, r() < 0.1 ? 3 : 1.5, r() < 0.1 ? 3 : 1.5); }
  });
}
function screenTex(text, color) {
  return canvasTex("screen" + text, 256, 128, (g, w, h) => {
    g.fillStyle = "#06060c"; g.fillRect(0, 0, w, h);
    g.fillStyle = color; g.font = "bold 46px RbxBuilderMono, monospace"; g.textAlign = "center"; g.textBaseline = "middle";
    g.shadowColor = color; g.shadowBlur = 12; g.fillText(text, w / 2, h / 2 + 2);
    g.globalAlpha = 0.25; g.fillStyle = "#000"; for (let y = 0; y < h; y += 4) g.fillRect(0, y, w, 2);
  });
}
function emblemTex(kind, color) {
  return canvasTex("emblem" + kind + color, 256, 256, (g, w, h) => {
    g.clearRect(0, 0, w, h); g.translate(w / 2, h / 2);
    if (kind === "star") {
      g.fillStyle = color; g.beginPath();
      for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + i * Math.PI / 5, rr = i % 2 ? 46 : 110; g.lineTo(Math.cos(a) * rr, Math.sin(a) * rr); }
      g.closePath(); g.fill(); g.strokeStyle = "#7a5410"; g.lineWidth = 8; g.stroke();
    } else { // ink drop "?" badge
      g.fillStyle = color; g.beginPath(); g.arc(0, 18, 86, 0, 7); g.fill();
      g.beginPath(); g.moveTo(-60, -40); g.quadraticCurveTo(0, -150, 60, -40); g.fill();
      g.fillStyle = "#101018"; g.font = "bold 120px RbxFredoka, sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText("?", 0, 26);
    }
  });
}

const STYLE = {
  // The "demo / random" placeholder crate: ink-splashed wooden crate.
  Demo: () => ({ body: { map: plankTex("#c48a52", "#7b4b23", "plank_demo", ["#ff4fa3", "#3df0ff"]), roughness: 0.85 }, frame: { color: "#6e4120", roughness: 0.8 }, lid: { map: plankTex("#b97f47", "#7b4b23", "plank_lid", null), roughness: 0.85 }, emblem: emblemTex("drop", "#c6ff3d"), seam: "#ffffff" }),
  StreetPaint: () => ({ body: { map: plankTex("#c9935b", "#7b4b23", "plank_street", ["#c6ff3d", "#ff4fa3", "#3df0ff"]), roughness: 0.85 }, frame: { color: "#2b2b33", roughness: 0.6, metalness: 0.2 }, lid: { map: plankTex("#bb8650", "#7b4b23", "plank_lid2", null), roughness: 0.85 }, emblem: emblemTex("drop", "#c6ff3d"), seam: "#c6ff3d" }),
  NeonArcade: () => ({ body: { color: "#17171f", roughness: 0.35, metalness: 0.3 }, frame: { color: "#0c0c12", roughness: 0.3, metalness: 0.5 }, lid: { color: "#1d1d27", roughness: 0.35, metalness: 0.3 }, neon: ["#2ef2ff", "#ff38d1"], screen: screenTex("PRESS START", "#2ef2ff"), seam: "#2ef2ff" }),
  CosmicVault: () => ({ body: { map: galaxyTex(), roughness: 0.4, metalness: 0.15, emissiveMap: galaxyTex(), emissive: "#5a4bb0", emissiveIntensity: 0.35 }, frame: { color: "#f2c14e", roughness: 0.25, metalness: 0.9 }, lid: { map: galaxyTex(), roughness: 0.4, metalness: 0.15 }, emblem: emblemTex("star", "#ffd166"), seam: "#ffd166" }),
};

// Builds one crate. Returns { root, body, lid, seamMat, glowMats, kind }.
export function buildCrate(kind = "Demo", size = 3.4) {
  const st = STYLE[kind]();
  const root = new THREE.Group(); root.name = "Crate_" + kind;
  const s = size, hgt = size * 0.82;
  const body = new THREE.Group(); root.add(body);
  const mat = (o) => new THREE.MeshStandardMaterial(o);
  const bodyMat = mat(st.body);
  const box = new THREE.Mesh(new RoundedBoxGeometry(s, hgt, s, 3, 0.12), bodyMat);
  box.position.y = hgt / 2; box.castShadow = true; box.receiveShadow = true; body.add(box);
  // frame: 4 vertical posts + bottom band
  const fMat = mat(st.frame), t = 0.34;
  for (const [x, z] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) {
    const post = new THREE.Mesh(new RoundedBoxGeometry(t, hgt + 0.04, t, 2, 0.06), fMat);
    post.position.set(x * (s / 2 - t / 2 + 0.03), hgt / 2, z * (s / 2 - t / 2 + 0.03)); post.castShadow = true; body.add(post);
  }
  const band = new THREE.Mesh(new RoundedBoxGeometry(s + 0.08, 0.3, s + 0.08, 2, 0.06), fMat);
  band.position.y = 0.15; band.castShadow = true; body.add(band);
  const glowMats = [];
  // seam glow strip just under the lid
  const seamMat = new THREE.MeshBasicMaterial({ color: st.seam, transparent: true, opacity: 0.0, toneMapped: false });
  const seam = new THREE.Mesh(new THREE.BoxGeometry(s + 0.34, 0.2, s + 0.34), seamMat);
  seam.position.y = hgt + 0.02; body.add(seam);
  // decor
  if (st.emblem) {
    for (const side of [1, -1]) {
      const em = new THREE.Mesh(new THREE.PlaneGeometry(s * 0.42, s * 0.42), new THREE.MeshStandardMaterial({ map: st.emblem, transparent: true, roughness: 0.5, metalness: kind === "CosmicVault" ? 0.8 : 0 }));
      em.position.set(0, hgt * 0.5, side * (s / 2 + 0.02)); if (side < 0) em.rotation.y = Math.PI; body.add(em);
    }
  }
  if (st.neon) {
    st.neon.forEach((c, i) => {
      const m = new THREE.MeshBasicMaterial({ color: c, toneMapped: false }); glowMats.push(m);
      for (const [x, z] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) {
        if ((x * z > 0) !== (i === 0)) continue;
        const tube = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.06, hgt - 0.3, 8), m);
        tube.position.set(x * (s / 2 + 0.04), hgt / 2, z * (s / 2 + 0.04)); body.add(tube);
      }
      const ring = new THREE.Mesh(new THREE.BoxGeometry(s + 0.12, 0.07, 0.07), m); ring.position.set(0, i ? hgt * 0.32 : hgt * 0.7, s / 2 + 0.05); body.add(ring);
      const ring2 = ring.clone(); ring2.position.z = -ring.position.z; body.add(ring2);
    });
    const scr = new THREE.Mesh(new THREE.PlaneGeometry(s * 0.6, s * 0.3), new THREE.MeshBasicMaterial({ map: st.screen, toneMapped: false }));
    scr.position.set(0, hgt * 0.5, s / 2 + 0.03); body.add(scr);
  }
  if (kind === "CosmicVault") {
    const trimMat = fMat;
    for (const y of [hgt * 0.32, hgt * 0.7]) {
      const tr = new THREE.Mesh(new THREE.BoxGeometry(s + 0.1, 0.12, s + 0.1), trimMat); tr.position.y = y; tr.castShadow = true; body.add(tr);
    }
  }
  // lid (its own pivot at the lid centre, so it can fly off and tumble)
  const lid = new THREE.Group(); lid.position.y = hgt + 0.2; root.add(lid);
  const lidMesh = new THREE.Mesh(new RoundedBoxGeometry(s + 0.2, 0.4, s + 0.2, 3, 0.1), mat(st.lid));
  lidMesh.castShadow = true; lid.add(lidMesh);
  const lidRim = new THREE.Mesh(new RoundedBoxGeometry(s + 0.26, 0.16, s + 0.26, 2, 0.05), fMat); lidRim.position.y = -0.14; lid.add(lidRim);
  if (st.neon) { const lt = new THREE.Mesh(new THREE.BoxGeometry(s * 0.7, 0.06, 0.06), glowMats[1]); lt.position.set(0, 0.21, 0); lid.add(lt); const lt2 = lt.clone(); lt2.rotation.y = Math.PI / 2; lid.add(lt2); }
  if (kind === "CosmicVault") { const knob = new THREE.Mesh(new THREE.OctahedronGeometry(0.4), mat({ color: "#ffd166", metalness: 1, roughness: 0.2, emissive: "#ffb21f", emissiveIntensity: 0.4 })); knob.position.y = 0.5; knob.name = "Knob"; lid.add(knob); }
  if (st.emblem && kind !== "CosmicVault") { const top = new THREE.Mesh(new THREE.PlaneGeometry(s * 0.5, s * 0.5), new THREE.MeshStandardMaterial({ map: st.emblem, transparent: true, roughness: 0.6 })); top.rotation.x = -Math.PI / 2; top.position.y = 0.205; lid.add(top); }
  return { root, body, lid, seamMat, glowMats, kind, height: hgt, size: s };
}
