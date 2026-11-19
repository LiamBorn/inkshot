// index.js — the weapons module the preview engine loads (fp-weapon-anims, 2026-10-20). Hooks per engine/API.md:
//   buildGun, buildArms (+ userData.update), gunPose, vmStep, vmReset, META, createFx, paintsImpacts.
import * as THREE from "three";
import { buildGun as buildGunRaw, SPEC, GUN_IDS, HELD_GUNS } from "./guns.js";
import { buildArms as buildArmsRaw, gripMatrix, HAND_GRIPS } from "./arms.js";
import { gunPose, vmStep, vmReset, META, ANIM, GRENADE, MELEE, THROW } from "./viewmodel.js";
import { createFx } from "./fx.js";

export { SPEC, GUN_IDS, HELD_GUNS, gunPose, vmStep, vmReset, META, ANIM, GRENADE, MELEE, THROW, createFx };
export const fireFx = createFx;
export const paintsImpacts = true;
export const buildGun = buildGunRaw;

const D2R = Math.PI / 180;
// buildArms with the per-frame update the engine calls: update(armsPose, state, t, gunGroup)
export function buildArms(THREE_, opts = {}) {
  const T = THREE_ || THREE;
  const root = buildArmsRaw(T, opts); const A = root.userData.arms;
  // a small grenade for the left hand's quick throw
  const nade = buildGunRaw(T, "InkGrenade", { ink: opts.ink }); nade.scale.setScalar(0.3); nade.visible = false;
  const nm = nade.getObjectByName("muzzle"); if (nm) nm.name = "nadeMuzzle";
  root.add(nade);
  const mOn = new T.Matrix4(), mOff = new T.Matrix4(), mTank = new T.Matrix4(), pA = new T.Vector3(), pB = new T.Vector3(), qA = new T.Quaternion(), qB = new T.Quaternion(), sc = new T.Vector3();
  const blend = (ma, mb, w, out) => { if (w <= 0) return out.copy(ma); if (w >= 1) return out.copy(mb); ma.decompose(pA, qA, sc); mb.decompose(pB, qB, sc); pA.lerp(pB, w); qA.slerp(qB, w); return out.compose(pA, qA, new T.Vector3(1, 1, 1)); };
  const camPose = (pos, rot) => new T.Matrix4().compose(new T.Vector3(...pos), new T.Quaternion().setFromEuler(new T.Euler(rot[0] * D2R, rot[1] * D2R, rot[2] * D2R, "YXZ")), new T.Vector3(1, 1, 1));
  root.userData.update = (ap, s, t, gunGroup) => {
    if (!ap || !gunGroup) { root.visible = false; return; }
    root.visible = true; gunGroup.updateMatrix(); const G = gunGroup.matrix; const gunApi = gunGroup.userData.gun;
    // right hand on the pistol grip (rake per gun)
    const rk = ap.R ? ap.R.rake ?? 20 : 20;
    const Rm = G.clone().multiply(new T.Matrix4().compose(new T.Vector3(...(ap.R ? ap.R.p : [0, 0, 0])), new T.Quaternion().setFromEuler(new T.Euler(-rk * D2R, 0, 0, "YXZ")), new T.Vector3(1, 1, 1)));
    // left hand: on the support grip (pump rides with the slide), toward the tank cap (reload), or off the gun (throw)
    let Lm = null, showL = false, freeL = false;
    if (ap.L) {
      const p = [...ap.L.p]; if (ap.L.kind === "pump" && gunApi) { const pg = gunGroup.getObjectByName("pump"); if (pg) p[2] += pg.position.z; }
      mOn.copy(G).multiply(gripMatrix(T, ap.L.kind, p)); Lm = mOn.clone(); showL = true;
      if (ap.Ltank && ap.Ltank.w > 0) { const tp = ap.Ltank.p; mTank.copy(G).multiply(new T.Matrix4().compose(new T.Vector3(tp[0] + 0.02, tp[1] + 0.06 - 0.12 * (ap.Ltank.push || 0), tp[2] - 0.15 * (ap.Ltank.push || 0)), new T.Quaternion().setFromEuler(new T.Euler(-100 * D2R, (ap.Ltank.twist || 0) * D2R, 15 * D2R, "YXZ")), new T.Vector3(1, 1, 1))); blend(Lm, mTank, ap.Ltank.w, Lm); }
    }
    if (ap.Loff && ap.Loff.w > 0) {
      mOff.copy(camPose(ap.Loff.pos, ap.Loff.rot));
      if (Lm) blend(Lm, mOff, ap.Loff.w, Lm); else Lm = mOff.clone();
      showL = ap.L ? true : !!ap.Lshow;
    }
    // the grenade sits in the left palm until release
    nade.visible = !!(ap.Loff && ap.Loff.grenade && showL);
    if (nade.visible) { const m = Lm.clone().multiply(new T.Matrix4().makeTranslation(-0.05, 0.12, -0.2)); m.decompose(nade.position, nade.quaternion, sc); nade.scale.setScalar(0.3); }
    A.solve({ R: Rm, L: showL ? Lm : null, showL, freeL, shoulderR: ap.shoulderR, shoulderL: ap.shoulderL, shoulderMode: ap.Loff && ap.Loff.w > 0.5 ? null : ap.shoulderMode });
  };
  return root;
}
