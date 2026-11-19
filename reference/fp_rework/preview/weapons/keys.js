// keys.js — a compact key row for the weapon videos (top left, under the mock badge), so a silent viewer sees the
// input behind each animation without the engine's bottom-right key strip covering the gun.
import { O } from "../engine/engine.js";
const M = O.M;
// held: extra overrides { W: true, ... }; gunKey: the gun id (lights its slot key)
export function keyRow(g, inp = {}, { held = {}, gunKey = null, x = 40, y = 104 } = {}) {
  const mv = inp.move || [0, 0];
  const slot = { InkAK: "1", InkBurstRifle: "1", InkShotgun: "1", InkSniper: "1", InkRPG: "3", InkPistol: "2" }[gunKey] || "1"; // RPG = slot 3 (WeaponConfig Slot Utility)
  const keys = [
    ["1", slot === "1", 44], ["2", slot === "2", 44], ["3", slot === "3", 44], ["W", held.W || mv[1] > 0.2, 44],
    ["SPACE", !!inp.jump, 96], ["C", !!inp.slide, 44], ["LMB", !!inp.fire, 60], ["RMB", !!inp.ads, 60], ["R", !!inp.reload, 44], ["G", !!(inp.grenade || inp.throwAim), 44], ["F", !!inp.melee, 44],
  ];
  g.save(); g.globalAlpha = 0.95; let xx = x;
  for (const [k, down, w] of keys) {
    const h = 40, d = down ? 0 : 5;
    M.rrect(g, xx, y + 5, w, h, 10); g.fillStyle = "rgba(0,0,0,0.42)"; g.fill();
    M.rrect(g, xx, y + (5 - d), w, h, 10); g.fillStyle = down ? "#b6f23a" : "rgba(255,255,255,0.82)"; g.fill();
    M.text(g, k.startsWith("SHIFT") ? "SPRINT" : k, xx + w / 2, y + (5 - d) + h / 2 + 1, { size: k.length > 3 ? 15 : 19, color: "#16182a" });
    xx += w + 8;
  }
  g.restore();
}
