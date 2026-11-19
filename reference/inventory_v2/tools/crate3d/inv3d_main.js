// Deterministic renderer: window.renderAt(sceneName, t) draws one frame (3D + overlay).
import * as THREE from "three";
import { EffectComposer } from "three/addons/postprocessing/EffectComposer.js";
import { RenderPass } from "three/addons/postprocessing/RenderPass.js";
import { UnrealBloomPass } from "three/addons/postprocessing/UnrealBloomPass.js";
import { OutputPass } from "three/addons/postprocessing/OutputPass.js";
import { loadImages } from "/skin_crates/preview/src/gun.js";
import { buildCrate } from "/skin_crates/preview/src/crate.js";
import { THUMBS } from "/skin_crates/preview/src/ui.js";
import { SCENES } from "/inventory_v2/tools/crate3d/inv3d_scenes.js";
import { loadKoi } from "/skin_crates/preview/src/koi.js";



const W = 1920, H = 1080;
const canvas = document.getElementById("gl");
const overlay = document.getElementById("ui");
const g2 = overlay.getContext("2d");
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(1); renderer.setSize(W, H, false);
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.toneMapping = THREE.NeutralToneMapping; renderer.toneMappingExposure = 1.0;
renderer.outputColorSpace = THREE.SRGBColorSpace;

let current = null; // { name, scene, camera, composer, inst }

function makeThumbs() {
  const rt = new THREE.WebGLRenderTarget(256, 256, { samples: 4 }); rt.texture.colorSpace = THREE.SRGBColorSpace;
  for (const kind of ["Demo", "StreetPaint", "NeonArcade", "CosmicVault"]) {
    const sc = new THREE.Scene();
    sc.add(new THREE.HemisphereLight("#ffffff", "#8090a0", 1.6));
    const d = new THREE.DirectionalLight("#ffffff", 2.2); d.position.set(-4, 8, 6); sc.add(d);
    const c = buildCrate(kind, 3.4); c.root.rotation.y = -0.6; c.seamMat.opacity = 0; sc.add(c.root);
    const cam = new THREE.PerspectiveCamera(30, 1, 0.1, 100); cam.position.set(0, 6.4, 11.5); cam.lookAt(0, 1.6, 0);
    renderer.setRenderTarget(rt); renderer.setClearColor(0x000000, 0); renderer.clear(); renderer.render(sc, cam);
    const px = new Uint8Array(256 * 256 * 4); renderer.readRenderTargetPixels(rt, 0, 0, 256, 256, px);
    const cv = document.createElement("canvas"); cv.width = cv.height = 256; const cg = cv.getContext("2d");
    const id = cg.createImageData(256, 256);
    for (let y = 0; y < 256; y++) id.data.set(px.subarray((255 - y) * 1024, (256 - y) * 1024), y * 1024);
    cg.putImageData(id, 0, 0); THUMBS[kind] = cv;
  }
  renderer.setRenderTarget(null); renderer.setClearColor(0x000000, 1);
}

function build(name) {
  const def = SCENES[name]; if (!def) throw new Error("no scene " + name);
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(70, W / H, 0.2, 800);
  const composer = new EffectComposer(renderer);
  composer.setPixelRatio(1); composer.setSize(W, H);
  composer.addPass(new RenderPass(scene, camera));
  const bloom = new UnrealBloomPass(new THREE.Vector2(W / 2, H / 2), 0.42, 0.4, 0.9);
  composer.addPass(bloom);
  composer.addPass(new OutputPass());
  const inst = def.build({ scene, camera, W, H });
  current = { name, scene, camera, composer, inst, bloom };
}

window.sceneInfo = () => Object.fromEntries(Object.entries(SCENES).map(([k, v]) => [k, v.dur]));
window.renderAt = (name, t) => {
  if (!current || current.name !== name) build(name);
  const { inst, composer, camera } = current;
  inst.update(t);
  composer.render();
  g2.clearRect(0, 0, W, H);
  if (inst.ui) inst.ui(g2, t, camera);
  return true;
};

(async () => {
  await document.fonts.ready;
  await Promise.all(["RbxFredoka", "RbxBuilderB", "RbxBuilderXB", "RbxBuilderR", "RbxLuckiest", "RbxMarker", "RbxBuilderMono"].map((f) => document.fonts.load(`40px ${f}`)));
  await loadImages(["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkRPG"]);
  await loadKoi();
  makeThumbs();
  window.isReady = true;
  const q = new URLSearchParams(location.search);
  if (q.get("scene")) window.renderAt(q.get("scene"), +(q.get("t") || 0));
})().catch((e) => { window.loadError = String(e && e.stack || e); console.error(e); });
