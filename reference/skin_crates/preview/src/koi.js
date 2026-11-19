// The user's KoiCrate model (reference/skin_crates/koi/KoiCrate.rbxm), rebuilt from its real meshes + texture
// (pulled from Studio with EditableMesh; texture = asset thumbnail 700 px). Units = studs, Roblox axes (front = -Z).
//
// Model frame (pivot = bottom centre of the body):
//   Body  8.26 x 2.31 x 3.54, centre (0, 1.154, 0.059)
//   Lid   8.18 x 1.00 x 3.43, centre (0, 2.434, 0.004); its PivotOffset puts the HINGE at the lid's bottom-back edge
//         = model (0, 1.934, 1.768): the lid swings up and back around the X axis there
//   Latch 0.80 x 1.36 x 0.26, centre (0, 1.606, -1.701) on the front face; PivotOffset = its bottom-back edge
//         = model (0, 0.928, -1.572): it flips forward / down around the X axis there
import * as THREE from "three";

const SCALE = 0.08263865858316422; // the model's ScaleFactor (mesh units -> studs)
export const KOI = {
  Body: { center: [0, 1.154, 0.0585], size: [8.26, 2.308, 3.543] },
  Lid: { center: [0, 2.4336, 0.004], hinge: [0, 1.9336, 1.768], size: [8.179, 1.0, 3.434] },
  Latch: { center: [0, 1.6056, -1.7007], hinge: [0, 0.9276, -1.5717], size: [0.795, 1.356, 0.258] },
};

let cache = null;
export async function loadKoi() {
  if (cache) return cache;
  const tex = await new THREE.TextureLoader().loadAsync("assets/koi/koi_tex.png");
  tex.colorSpace = THREE.SRGBColorSpace; tex.flipY = false; tex.anisotropy = 8;
  const geos = {};
  for (const n of ["Body", "Lid", "Latch"]) {
    const d = await (await fetch(`assets/koi/${n}.json`)).json();
    const g = new THREE.BufferGeometry();
    g.setAttribute("position", new THREE.Float32BufferAttribute(d.pos.map((v) => v * SCALE), 3));
    g.setAttribute("normal", new THREE.Float32BufferAttribute(d.normal, 3));
    g.setAttribute("uv", new THREE.Float32BufferAttribute(d.uv, 2));
    g.computeBoundingBox();
    geos[n] = g;
  }
  cache = { tex, geos };
  return cache;
}

// Builds one Koi crate. Returns { root, body, lidPivot, latchPivot, glowMat, light, interior, size, height, mats }.
// lidPivot.rotation.x > 0 opens the lid (top swings back); latchPivot.rotation.x < 0 flips the latch forward/down.
export function buildKoi(scale = 1) {
  const { tex, geos } = cache;
  const mat = () => new THREE.MeshStandardMaterial({ map: tex, roughness: 0.55, metalness: 0.25, emissive: "#ff2a2a", emissiveMap: redMask(tex), emissiveIntensity: 0.0 });
  const root = new THREE.Group(); root.name = "KoiCrate";
  const inner = new THREE.Group(); inner.scale.setScalar(scale); root.add(inner);
  const mats = [];
  const mk = (name) => { const m = mat(); mats.push(m); const mesh = new THREE.Mesh(geos[name], m); mesh.castShadow = true; mesh.receiveShadow = true; return mesh; };
  const body = mk("Body"); body.position.set(...KOI.Body.center); inner.add(body);
  // lid: pivot group at the hinge, mesh offset back to its centre
  const lidPivot = new THREE.Group(); lidPivot.position.set(...KOI.Lid.hinge); inner.add(lidPivot);
  const lid = mk("Lid"); lid.position.set(KOI.Lid.center[0] - KOI.Lid.hinge[0], KOI.Lid.center[1] - KOI.Lid.hinge[1], KOI.Lid.center[2] - KOI.Lid.hinge[2]); lidPivot.add(lid);
  const latchPivot = new THREE.Group(); latchPivot.position.set(...KOI.Latch.hinge); inner.add(latchPivot);
  const latch = mk("Latch"); latch.position.set(KOI.Latch.center[0] - KOI.Latch.hinge[0], KOI.Latch.center[1] - KOI.Latch.hinge[1], KOI.Latch.center[2] - KOI.Latch.hinge[2]); latchPivot.add(latch);
  // interior glow (seen through the gap as the lid cracks, then as the open chest's light) — a plane just under the lid line
  const glowMat = new THREE.MeshBasicMaterial({ color: "#ffffff", transparent: true, opacity: 0, toneMapped: false, side: THREE.DoubleSide });
  const interior = new THREE.Mesh(new THREE.PlaneGeometry(7.6, 2.9), glowMat); interior.rotation.x = -Math.PI / 2; interior.position.set(0, 2.18, 0.05); inner.add(interior);
  const seam = new THREE.Mesh(new THREE.BoxGeometry(8.05, 0.12, 3.36), glowMat); seam.position.set(0, 2.0, 0.03); inner.add(seam);
  const light = new THREE.PointLight("#ffffff", 0, 14, 1.6); light.position.set(0, 3.2, 0); inner.add(light);
  return { root, inner, body, lid, latch, lidPivot, latchPivot, glowMat, light, mats, scale, size: 8.26 * scale, depth: 3.54 * scale, height: 2.93 * scale };
}

// Emissive mask: only the texture's saturated reds glow (the panel lights), so the crate's own red lamps can pulse.
let maskTex = null;
function redMask(tex) {
  if (maskTex) return maskTex;
  const img = tex.image, c = document.createElement("canvas"); c.width = img.width; c.height = img.height;
  const g = c.getContext("2d"); g.drawImage(img, 0, 0);
  const d = g.getImageData(0, 0, c.width, c.height);
  for (let i = 0; i < d.data.length; i += 4) {
    const r = d.data[i], gg = d.data[i + 1], b = d.data[i + 2];
    const red = r > 150 && gg < 90 && b < 90 ? 255 : 0;
    d.data[i] = red; d.data[i + 1] = red; d.data[i + 2] = red;
  }
  g.putImageData(d, 0, 0);
  maskTex = new THREE.CanvasTexture(c); maskTex.flipY = false; maskTex.colorSpace = THREE.SRGBColorSpace;
  return maskTex;
}
