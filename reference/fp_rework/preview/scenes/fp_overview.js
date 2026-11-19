// fp_overview — the smooth first-person camera in one take: 3rd → 1st switch, a wide clean view, idle / walk / run /
// run (24 studs/s, the only ground speed since the user's 2026-10-20 call), strafe lean + sway, a drop, aim (RMB), back to third.
// Route: Tidewater's open deck south of the tower (x ≈ 8, z −100), up the tower's north ramp, a jump off its south
// edge (9.8 studs) for a real landing, then aim at two bots. fp-engine-movement, 2026-10-20.
import * as E from "../engine/engine.js";
const S = E.spline, G = E.seg;

const TL = { // seconds
  title: 2.6, toFirst: 3.3, look: 5.0, walk: 8.4, today: 9.55, strafe: 10.6, run: 12.6, hop: 15.62, stop: 16.75, aim: 17.6, toThird: 23.6, end: 26,
};
const bot1 = E.path([[0, 2, 70, 0], [18.4, 2, 70, 0], [19.8, 6, 71, 0], [22.4, -1, 70, 0], [26, 2, 70, 0]]);
const bot2 = E.path([[0, 20, 76, 0], [19.6, 20, 76, 0], [21.2, 17, 75, 0], [26, 19, 76, 0]]);
const bot3 = E.path([[0, -12, 68, 0], [20.6, -12, 68, 0], [22.6, -7, 69, 0], [26, -10, 68, 0]]);
const EYE = [8, 3.45, 40]; // where the run stops (goto)
const aimAt = (b, t) => { const p = b(t).pos; const dx = p[0] - EYE[0], dz = p[2] - EYE[2], dy = p[1] + 2.9 - EYE[1]; return [Math.atan2(dx, -dz) * 180 / Math.PI + 360, Math.atan2(dy, Math.hypot(dx, dz)) * 180 / Math.PI]; };
const sm = (u) => { u = Math.max(0, Math.min(1, u)); return u * u * (3 - 2 * u); };
const mix = (a, b, u) => [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u];
E.scene("fp_overview", TL.end, {
  spawn: { pos: [8, 0, -118], yaw: 180 },
  track: (t) => {
    const view = t < TL.toFirst || t >= TL.toThird ? "Third" : "First";
    // look: a slow look around, turns that lean the camera while running, a glance down off the tower edge
    let look = [S(t, [[0, 180], [TL.look, 180], [6.0, 204], [7.2, 166], [8.2, 182], [TL.walk, 180], [TL.strafe, 178], [11.2, 190], [12.0, 172], [TL.run, 180],
      [13.4, 190], [14.0, 182], [14.8, 172], [15.6, 180], [TL.stop, 178], [TL.aim, 180]]),
      S(t, [[0, -4], [TL.look, -4], [6.0, 4], [7.2, -6], [8.2, -2], [TL.walk, -3], [TL.run, -2], [14.2, 2], [15.4, -2], [15.95, -9], [16.5, -3], [TL.aim, -2]])];
    // aim: onto bot 1, over to bot 2, back to bot 1 (smooth flicks, as a mouse would)
    if (t > TL.aim) {
      const a1 = aimAt(bot1, t), a2 = aimAt(bot2, t), a3 = aimAt(bot3, t);
      const k1 = sm((t - TL.aim) / 0.7), k2 = sm((t - 19.55) / 0.4), k3 = sm((t - 20.95) / 0.45), back = sm((t - 23.0) / 0.5);
      let a = mix(look, a1, k1); a = mix(a, a2, k2); a = mix(a, a3, k3); look = mix(a, [180, -4], back);
    }
    const move = G(t, [[TL.walk, [0, 0]], [TL.strafe, [0, 1]], [11.0, [-1, 0.15]], [11.85, [1, 0.15]], [TL.run, [-1, 0.2]], [TL.end, null]]);
    const goto = t < TL.run ? null : G(t, [[13.7, [8, -40]], [14.5, [8, -10]], [TL.aim, [8, 40]], [TL.end, [8, 40]]]);
    const fire = (t > 18.55 && t < 19.35) || (t > 20.05 && t < 20.75) || (t > 21.55 && t < 22.45);
    return { move, goto, gotoStop: 0.8, look, gun: "InkAK", view, camPreset: t >= TL.walk && t < TL.today ? "today" : null, jump: E.press(t, TL.hop), ads: t > 18.15 && t < 22.8, fire };
  },
  bots: [{ team: "enemy", gun: "InkAK", at: bot1 }, { team: "enemy", gun: "InkBurstRifle", at: bot2 }, { team: "enemy", gun: "InkPistol", at: bot3 }],
  respawn: 99,
  title: { cat: "CAMERA", title: "Smooth first person", sub: "Switch views, a clean view, run, lean, landing, aim", dur: TL.title },
  captions: [
    { a: 2.7, b: 4.9, id: "V1", cat: "VIEW", title: "P / Settings: first person", line: "0.34 s dolly into the head · the body fades · the gun rises in" },
    { a: 5.1, b: 8.3, id: "C1 · C2", cat: "CAMERA", title: "Clean view, 112° h = 80° v", line: "as RIVALS (80° v) · eye at 3.45 studs · no shake at rest, only the gun breathes" },
    { a: 8.45, b: 9.5, id: "TODAY", cat: "NOW", title: "Today: 120° h + head bob", line: "your 10-10 tune (FovExtra 38, a 0.08-stud bob, 3° / 5° lean) — watch the horizon bounce" },
    { a: 9.55, b: 10.55, id: "C2 · C3", cat: "CAMERA", title: "New: 112° h, a still camera", line: "changes your 10-10 tune · the gun carries the bob · old values stay as a switch" },
    { a: 10.65, b: 12.5, id: "C4", cat: "CAMERA", title: "Strafe lean 1.5°, no turn roll", line: "was 3° / 5° (your 10-10 tune) · refs ≤ 1–2° · the gun trails the turn" },
    { a: 12.7, b: 14.9, id: "RUN", cat: "MOVEMENT", title: "Run 24 studs/s — the only ground speed", line: "no sprint (your call) · the gun swings into the RIVALS run pose · speed = squid swim" },
    { a: 15.0, b: 16.6, id: "C5", cat: "CAMERA", title: "Landing: calm view", line: "a big drop: no camera dip (neither ref has one) · the gun dips and settles" },
    { a: 17.6, b: 23.4, id: "C7", cat: "CAMERA", title: "Aim (RMB) + recoil", line: "FOV narrows to the gun's zoom · the gun kicks and springs back; the view keeps today's recoil (none on the AK)" },
    { a: 23.6, b: 25.9, id: "V1", cat: "VIEW", title: "P / Settings: back to third person", line: "the same dolly in reverse: gun lowers first, then the camera pulls out" },
  ],
});
