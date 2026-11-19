// The revealed gun (a thick cut-out built from the HUD gun silhouette, painted with the skin)
// and the floating reveal card (stands in for the Roblox BillboardGui).
import * as THREE from "three";
import { paintGun, isAnimated } from "./skins.js";
import { RARITY, GUNS } from "./data.js";

export const IMAGES = {};
export async function loadImages(names) {
  await Promise.all(names.map((n) => new Promise((res, rej) => {
    const im = new Image(); im.onload = () => { IMAGES[n] = im; res(); }; im.onerror = rej; im.src = `assets/${n}.png`;
  })));
}

// Returns { group, update(t) } – group is centred, ~`len` studs long.
export function buildGun(skin, len = 4.2) {
  const img = IMAGES[skin.gun];
  const W = 640, H = Math.round(W * img.height / img.width) + 16;
  const cv = document.createElement("canvas"); cv.width = W; cv.height = H;
  const ctx = cv.getContext("2d");
  paintGun(ctx, W, H, skin.look, img, 0);
  const tex = new THREE.CanvasTexture(cv); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 4;
  // darker copy for the inner layers (gives the cut-out its thickness)
  const cv2 = document.createElement("canvas"); cv2.width = W; cv2.height = H;
  const c2 = cv2.getContext("2d");
  const darken = () => { c2.clearRect(0, 0, W, H); c2.drawImage(cv, 0, 0); c2.globalCompositeOperation = "source-atop"; c2.fillStyle = "rgba(10,10,20,0.55)"; c2.fillRect(0, 0, W, H); c2.globalCompositeOperation = "source-over"; };
  darken();
  const tex2 = new THREE.CanvasTexture(cv2); tex2.colorSpace = THREE.SRGBColorSpace;
  const h = len * H / W, geo = new THREE.PlaneGeometry(len, h);
  const group = new THREE.Group();
  const layers = 9, depth = 0.34;
  const shiny = /gold|holo|neon|horizon|nova/.test(skin.look);
  for (let i = 0; i < layers; i++) {
    const outer = i === 0 || i === layers - 1;
    const m = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ map: outer ? tex : tex2, transparent: false, alphaTest: 0.5, side: THREE.DoubleSide, roughness: shiny ? 0.25 : 0.55, metalness: shiny ? 0.5 : 0.05, emissive: "#ffffff", emissiveMap: outer ? tex : tex2, emissiveIntensity: outer ? 0.32 : 0.08 }));
    m.position.z = -depth / 2 + depth * i / (layers - 1); m.castShadow = true;
    group.add(m);
  }
  const anim = isAnimated(skin.look);
  return { group, height: h, update(t) {
    if (!anim) return;
    paintGun(ctx, W, H, skin.look, img, t); tex.needsUpdate = true; darken(); tex2.needsUpdate = true;
  } };
}

// Reveal card: rarity banner + "Ink AK | Skin" (BillboardGui stand-in, sized in studs).
export function buildCard(skin, opts = {}) {
  const rar = RARITY[skin.rarity];
  const W = 760, H = 250, cv = document.createElement("canvas"); cv.width = W; cv.height = H;
  const g = cv.getContext("2d");
  const draw = (t) => {
    g.clearRect(0, 0, W, H);
    // banner
    const bw = 470, bx = (W - bw) / 2;
    g.save();
    g.fillStyle = "rgba(10,10,24,0.82)"; g.beginPath(); g.roundRect(30, 74, W - 60, 150, 34); g.fill();
    g.lineWidth = 8; g.strokeStyle = rar.color; g.stroke();
    let fill = rar.color;
    if (skin.rarity === "Mythic") { const gr = g.createLinearGradient(bx + ((t * 260) % bw) - bw, 0, bx + ((t * 260) % bw) + bw, 0); ["#ffc93d", "#ff6ad5", "#6af0ff", "#ffc93d", "#ff6ad5"].forEach((c, i) => gr.addColorStop(i / 4, c)); fill = gr; }
    g.fillStyle = fill; g.beginPath(); g.roundRect(bx, 18, bw, 86, 43); g.fill();
    g.lineWidth = 6; g.strokeStyle = "#101018"; g.stroke();
    g.fillStyle = "#101018"; g.font = "58px RbxFredoka"; g.textAlign = "center"; g.textBaseline = "middle";
    g.fillText(rar.label, W / 2, 63);
    // stars (1..6)
    const n = rar.order; g.fillStyle = rar.color;
    for (let i = 0; i < n; i++) star(g, W / 2 + (i - (n - 1) / 2) * 34, 210, 12);
    g.fillStyle = "#ffffff"; g.font = "52px RbxFredoka";
    g.fillText(`${GUNS[skin.gun]} | ${skin.name}`, W / 2, 146, W - 90);
    g.restore();
  };
  draw(0);
  const tex = new THREE.CanvasTexture(cv); tex.colorSpace = THREE.SRGBColorSpace;
  const sp = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false, depthTest: false, toneMapped: false }));
  const w = opts.width || 6.2; sp.scale.set(w, w * H / W, 1); sp.renderOrder = 999;
  sp.userData.base = w;
  return { sprite: sp, aspect: H / W, update(t) { if (skin.rarity === "Mythic") { draw(t); tex.needsUpdate = true; } } };
}
function star(g, x, y, r) {
  g.beginPath();
  for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + i * Math.PI / 5, rr = i % 2 ? r * 0.45 : r; g.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr); }
  g.closePath(); g.fill();
}
