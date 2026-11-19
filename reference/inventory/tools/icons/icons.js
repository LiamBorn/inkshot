// Renders transparent 3/4-view icons of every crate (placeholder crates + the user's Koi crate) for the inventory preview.
import * as THREE from "three";
import { buildCrate } from "/skin_crates/preview/src/crate.js";
import { loadKoi, buildKoi } from "/skin_crates/preview/src/koi.js";
const N = 640;
const renderer = new THREE.WebGLRenderer({ canvas: document.getElementById("gl"), antialias: true, alpha: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(1); renderer.setSize(N, N, false);
renderer.toneMapping = THREE.NeutralToneMapping; renderer.outputColorSpace = THREE.SRGBColorSpace;
function shot(root, fit, yaw, open = 0) {
  const sc = new THREE.Scene();
  sc.add(new THREE.HemisphereLight("#ffffff", "#7a86a0", 1.7));
  const d = new THREE.DirectionalLight("#ffffff", 2.4); d.position.set(-5, 9, 7); sc.add(d);
  const r = new THREE.DirectionalLight("#bcd4ff", 1.0); r.position.set(6, 3, -4); sc.add(r);
  root.rotation.y = yaw; sc.add(root);
  const box = new THREE.Box3().setFromObject(root); const c = box.getCenter(new THREE.Vector3()); const s = box.getSize(new THREE.Vector3());
  const cam = new THREE.PerspectiveCamera(24, 1, 0.1, 400);
  const dist = fit * Math.max(s.x, s.y, s.z);
  cam.position.set(c.x, c.y + dist * 0.42, c.z + dist); cam.lookAt(c.x, c.y - s.y * 0.02, c.z);
  renderer.setClearColor(0x000000, 0); renderer.clear(); renderer.render(sc, cam);
  return renderer.domElement.toDataURL("image/png");
}
(async () => {
  await loadKoi();
  const out = {};
  for (const k of ["StreetPaint", "NeonArcade", "CosmicVault"]) {
    const c = buildCrate(k, 3.4); c.seamMat.opacity = 0; out[k] = shot(c.root, 2.55, -0.62);
    const o = buildCrate(k, 3.4); o.seamMat.opacity = 1; o.lid.position.y += 0.9; o.lid.rotation.z = 0.35; o.lid.position.x -= 0.5; out[k + "_open"] = shot(o.root, 2.7, -0.62);
  }
  const k = buildKoi(1); out.KoiCrate = shot(k.root, 2.25, -0.5);
  window.icons = out; window.isReady = true;
})().catch((e) => { window.loadError = String(e && e.stack || e); });
