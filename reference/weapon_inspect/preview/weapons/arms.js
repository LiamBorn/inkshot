// arms.js — the first-person arms of the LIVE rig (ReplicatedStorage.FPSViewModels, read 2026-11-10): two plain
// 0.6 x 0.6 x 4.0 stud blocks, grey (163, 162, 165), each jointed at its FRONT end (RightArmJoint on the gun Body,
// LeftArmJoint on the Magazine). No elbow, no hand, no fingers.
//
// Today the inspect turns the whole rig as one rigid piece. The plan adds an ARM SOLVER: the front end of each arm
// stays on its hand point on the gun, and the arm then points back at a fixed off-screen shoulder, so the arms swing
// like arms while the gun turns. At weight 0 the arms are exactly where the live rig has them.
//   look "grey"  = today's blocks, untouched
//   look "glove" = the plan's optional D12: the avatar's skin tone, a dark glove block and a team-ink cuff
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";

export const ARM = {
  size: [0.6, 0.6, 4.0],
  grey: "#a3a2a5", skin: "#d8a47a", glove: "#30343f",
  // live rest attachment, in the rig's gun-Body frame (the arm's front-end centre): right arm beside the grip,
  // left arm beside the handguard. The game's own gun sits at Body * Grip, Grip = (0, -0.35, 0.85) rifle rig,
  // (0, -0.35, 0.6) pistol rig, so in GUN space (origin = the gun's Grip) these are:
  rest: {
    Rifle: { R: [0.5, 0.15, 0.05], L: [-0.5, 0.15, -1.65] },
    Pistol: { R: [0.5, 0.11, -0.2], L: [-0.5, 0.11, -0.2] },
  },
  // off-screen shoulders in camera space (studs): the arms point back at these while the solver is on
  shoulderR: [1.35, -2.75, 2.1], shoulderL: [-1.05, -2.7, 1.7],
};

export function buildArms(THREE, opts = {}) {
  const look = opts.look || "glove";
  const root = new THREE.Group(); root.name = "arms";
  const armMat = new THREE.MeshStandardMaterial({ color: new THREE.Color(look === "grey" ? ARM.grey : ARM.skin), roughness: look === "grey" ? 0.72 : 0.85, metalness: 0, envMapIntensity: 0.25 });
  const gloveMat = new THREE.MeshStandardMaterial({ color: new THREE.Color(ARM.glove), roughness: 0.6, metalness: 0, envMapIntensity: 0.35 });
  const cuffMat = new THREE.MeshStandardMaterial({ color: new THREE.Color(opts.ink || "#19d3c5"), roughness: 0.3, metalness: 0, emissive: new THREE.Color(opts.ink || "#19d3c5"), emissiveIntensity: 0.18 });
  const side = (name) => {
    const g = new THREE.Group(); g.name = name;
    // the block runs along +Z from its front end (z = 0) to the shoulder (z = 4), like the rig's C1 = (0, 0, -2)
    const geo = new THREE.BoxGeometry(ARM.size[0], ARM.size[1], ARM.size[2]); geo.translate(0, 0, ARM.size[2] / 2);
    const arm = new THREE.Mesh(geo, armMat); arm.castShadow = true; g.add(arm);
    const extras = new THREE.Group(); g.add(extras);
    if (look === "glove") {
      const gg = new RoundedBoxGeometry(0.69, 0.69, 0.72, 3, 0.13); gg.translate(0, 0, 0.3);
      extras.add(new THREE.Mesh(gg, gloveMat));
      const cg = new RoundedBoxGeometry(0.72, 0.72, 0.14, 2, 0.05); cg.translate(0, 0, 0.74);
      extras.add(new THREE.Mesh(cg, cuffMat));
    }
    root.add(g); return g;
  };
  const R = side("R"), L = side("L");
  const m = new THREE.Matrix4(), up = new THREE.Vector3(), x = new THREE.Vector3(), y = new THREE.Vector3(), z = new THREE.Vector3();
  // place one arm: front end at P, its length pointing along dir (unit, toward the shoulder), "top" as near upHint as it can
  function place(g, P, dir, upHint) {
    z.copy(dir).normalize(); up.copy(upHint);
    x.crossVectors(up, z); if (x.lengthSq() < 1e-6) x.set(1, 0, 0); x.normalize(); y.crossVectors(z, x).normalize();
    m.makeBasis(x, y, z); g.quaternion.setFromRotationMatrix(m); g.position.copy(P);
  }
  root.userData.arms = { R, L, place, look, cuffMat, armMat };
  return root;
}
