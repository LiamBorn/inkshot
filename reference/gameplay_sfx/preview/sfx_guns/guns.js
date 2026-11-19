// guns.js: white sketch gun silhouettes for the sfx_guns gun card. ak / burst / pistol / shotgun / sniper / rpg are
// copied from reference/tester_build/preview/sfx_guns/sfx_guns.js; roller / slosher / splatling are added in the same style.
// Options: kick, rot, mag (0..1 out), pump (0..1 back), shells [u...], bolt (0..1 open), fired, roll (phase),
// spin (phase), tilt (slosher heave), ink (0..1 slosher fill).
import * as M from "../mk.js";
const C = M.C, K = M.K;
const { clamp, lerp, u01 } = M;
const oc = M.ease.outCubic;
const GW = "#eef0f7", GD = "#b6bbcf", GK = "#262a44", SFXC = C.ally, GOLD = C.gold;
function fillR(g, x, y, w, h, r, col) { M.rrect(g, x, y, w, h, r); g.fillStyle = col; g.fill(); }
function fillP(g, pts, col) { g.beginPath(); pts.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.closePath(); g.fillStyle = col; g.fill(); }
export const GUNS = {
  ak: { muzzle: [206, -31], draw(g, o) {
    fillP(g, [[-205, -34], [-120, -42], [-120, -10], [-205, 12]], GW);
    fillR(g, -126, -46, 160, 36, 8, GW);
    fillR(g, 30, -40, 100, 22, 7, GW); fillR(g, 30, -50, 92, 8, 4, GD);
    fillR(g, 120, -36, 86, 10, 4, GW); fillR(g, 186, -54, 8, 20, 2, GW);
    const m = o.mag || 0;
    g.save(); g.translate(m * 10, m * 70); g.globalAlpha *= 1 - m * 0.5;
    g.beginPath(); g.moveTo(-40, -12); g.lineTo(-6, -12); g.quadraticCurveTo(6, 34, 30, 74); g.lineTo(0, 84); g.quadraticCurveTo(-20, 40, -40, -12); g.closePath(); g.fillStyle = GW; g.fill();
    g.restore();
    fillP(g, [[-98, -12], [-70, -12], [-80, 44], [-108, 44]], GW);
    g.beginPath(); g.arc(-56, -10, 15, 0, Math.PI); g.lineWidth = 5; g.strokeStyle = GW; g.stroke();
    fillR(g, -112, -38, 72, 6, 3, GD); for (let i = 0; i < 3; i++) fillR(g, 44 + i * 26, -36, 14, 10, 3, GD);
  } },
  burst: { muzzle: [206, -30], draw(g, o) {
    fillR(g, -205, -44, 46, 62, 12, GW);
    fillR(g, -170, -46, 260, 44, 12, GW);
    fillR(g, 80, -38, 100, 14, 5, GW); fillR(g, 176, -40, 30, 20, 5, GW);
    fillR(g, -50, -54, 12, 10, 2, GD); fillR(g, 20, -54, 12, 10, 2, GD);
    fillR(g, -62, -80, 112, 28, 10, GW); M.dot(g, 40, -66, 9, GK); M.dot(g, 40, -66, 5, "#7fb0ff");
    const m = o.mag || 0;
    g.save(); g.translate(0, m * 70); g.globalAlpha *= 1 - m * 0.5; fillR(g, -132, -4, 38, 76, 7, GW); g.restore();
    fillP(g, [[-8, -4], [22, -4], [10, 54], [-20, 54]], GW);
    fillR(g, -160, -36, 196, 6, 3, GD);
    for (let i = 0; i < 3; i++) M.dot(g, -36 + i * 22, -18, 6, SFXC);
  } },
  pistol: { muzzle: [128, -34], draw(g, o) {
    const m = o.mag || 0;
    g.save(); g.translate(0, m * 64); g.globalAlpha *= 1 - m * 0.4; fillP(g, [[-92, -4], [-46, -4], [-60, 92], [-106, 92]], GD); g.restore();
    fillR(g, -110, -54, 232, 42, 10, GW); fillR(g, 112, -44, 16, 20, 4, GW);
    for (let i = 0; i < 5; i++) fillR(g, -98 + i * 12, -48, 6, 28, 3, GD);
    fillR(g, -100, -14, 170, 24, 8, GW);
    fillP(g, [[-100, -6], [-40, -6], [-54, 80], [-114, 80]], GW);
    fillR(g, -116, 78, 64, 12, 5, GW);
    g.beginPath(); g.arc(-12, 10, 20, 0, Math.PI); g.lineWidth = 6; g.strokeStyle = GW; g.stroke();
  } },
  shotgun: { muzzle: [206, -36], draw(g, o) {
    fillP(g, [[-205, -22], [-112, -40], [-112, -8], [-205, 24]], GW);
    fillR(g, -116, -46, 108, 38, 9, GW);
    fillR(g, -12, -42, 218, 13, 5, GW); fillR(g, -12, -25, 170, 11, 5, GD);
    const p = (o.pump || 0) * -36;
    fillR(g, 34 + p, -32, 84, 26, 9, GW); for (let i = 0; i < 4; i++) fillR(g, 44 + p + i * 18, -28, 8, 18, 3, GD);
    fillP(g, [[-92, -10], [-64, -10], [-74, 40], [-102, 40]], GW);
    g.beginPath(); g.arc(-44, -8, 15, 0, Math.PI); g.lineWidth = 5; g.strokeStyle = GW; g.stroke();
    for (const u of o.shells || []) if (u > 0 && u < 1) { // shells sliding in under the receiver
      const y = lerp(90, -6, oc(u)); g.save(); g.globalAlpha *= 1 - Math.pow(u, 4); fillR(g, -74, y, 16, 34, 6, SFXC); fillR(g, -74, y + 26, 16, 8, 3, GOLD); g.restore();
    }
  } },
  sniper: { muzzle: [232, -33], draw(g, o) {
    fillP(g, [[-215, -30], [-124, -42], [-124, -6], [-150, 2], [-215, 22]], GW);
    fillR(g, -192, -48, 60, 12, 6, GD);
    fillR(g, -128, -46, 118, 32, 8, GW);
    fillR(g, -14, -38, 228, 10, 4, GW); fillR(g, 206, -42, 26, 18, 4, GW); fillR(g, -14, -44, 82, 20, 6, GW);
    fillR(g, -96, -62, 10, 18, 2, GD); fillR(g, -6, -62, 10, 18, 2, GD);
    fillR(g, -120, -90, 150, 28, 12, GW); fillR(g, 20, -96, 34, 40, 10, GW); fillR(g, -132, -94, 26, 36, 10, GW);
    M.dot(g, 50, -76, 9, GK); M.dot(g, 50, -76, 5, "#7fb0ff");
    const b = o.bolt || 0;
    g.save(); g.translate(-44 - b * 26, -30); g.rotate(-b * 1.2); fillR(g, -4, 0, 8, 30, 4, GD); M.dot(g, 0, 32, 9, GW); g.restore();
    fillR(g, -86, -16, 30, 26, 4, GW);
    fillP(g, [[-106, -14], [-80, -14], [-90, 40], [-116, 40]], GW);
    g.save(); g.strokeStyle = GD; g.lineWidth = 6; g.lineCap = "round"; g.beginPath(); g.moveTo(150, -30); g.lineTo(132, 28); g.moveTo(150, -30); g.lineTo(170, 28); g.stroke(); g.restore();
  } },
  rpg: { muzzle: [214, -25], draw(g, o) {
    fillP(g, [[-218, -54], [-186, -44], [-186, -6], [-218, 4]], GW);
    fillR(g, -190, -44, 320, 38, 16, GW);
    fillR(g, -150, -42, 36, 34, 6, GD); fillR(g, 40, -42, 30, 34, 6, GD);
    fillR(g, -32, -68, 32, 26, 4, GW); fillR(g, -26, -63, 20, 8, 2, GK);
    fillP(g, [[-80, -8], [-56, -8], [-64, 42], [-90, 42]], GW);
    fillP(g, [[10, -8], [34, -8], [28, 34], [4, 34]], GW);
    if (!o.fired) { fillP(g, [[126, -46], [162, -46], [216, -25], [162, -4], [126, -4]], SFXC); fillR(g, 120, -44, 12, 38, 4, M.shade(SFXC, -0.25)); }
  } },
};
export const GSCALE = { ak: 0.95, burst: 0.95, pistol: 1.35, shotgun: 0.95, sniper: 0.85, rpg: 0.8 };

// ---------- Gun Game extras (same sketch style) ----------
GUNS.roller = { muzzle: [150, 40], draw(g, o) {
  // handle: grip at the back, a long shaft down to the drum's axle
  fillR(g, -212, -78, 70, 26, 12, GW);
  fillP(g, [[-150, -76], [-140, -58], [70, 22], [60, 4]], GW);
  fillR(g, -120, -74, 40, 10, 5, GD);
  // drum (rolls: ink stripes slide down)
  g.save(); M.rrect(g, 40, -34, 190, 112, 34); g.clip(); g.fillStyle = GW; g.fillRect(40, -34, 190, 112);
  const ph = ((o.roll || 0) % 1 + 1) % 1;
  for (let k = -1; k < 5; k++) { const y = -34 + (k + ph) * 30; g.fillStyle = SFXC; g.fillRect(40, y, 190, 12); }
  g.restore();
  fillR(g, 28, -40, 12, 124, 6, GD); fillR(g, 230, -40, 12, 124, 6, GD);
  M.dot(g, 135, 22, 12, GK); M.dot(g, 135, 22, 6, GD);
} };
GUNS.slosher = { muzzle: [150, -70], draw(g, o) {
  // bucket body (tapered), handle arc, ink at the lip
  fillP(g, [[-120, -60], [140, -60], [110, 80], [-90, 80]], GW);
  fillR(g, -130, -72, 280, 22, 10, GD);
  fillP(g, [[-104, -50], [124, -50], [118, -20], [-98, -20]], SFXC);
  const ink = o.ink === undefined ? 1 : o.ink;
  if (ink > 0) { g.save(); g.globalAlpha *= ink; M.blobPath(g, 10, -64, 70, { seed: 4, lumps: 7, spike: 0.2, squash: 0.28 }); g.fillStyle = SFXC; g.fill(); g.restore(); }
  for (let i = 0; i < 3; i++) fillR(g, -96 + i * 6, -10 + i * 30, 196 - i * 12, 8, 4, GD);
  g.beginPath(); g.ellipse(10, -66, 140, 92, 0, Math.PI, Math.PI * 2); g.lineWidth = 10; g.strokeStyle = GW; g.stroke();
  fillR(g, -40, -170, 100, 22, 10, GW);
} };
GUNS.splatling = { muzzle: [228, -26], draw(g, o) {
  // drum tank at the back, body, spinning barrel cluster, grip
  g.beginPath(); g.arc(-150, -20, 62, 0, Math.PI * 2); g.fillStyle = GW; g.fill();
  g.beginPath(); g.arc(-150, -20, 40, 0, Math.PI * 2); g.fillStyle = SFXC; g.fill();
  g.beginPath(); g.arc(-150, -20, 16, 0, Math.PI * 2); g.fillStyle = GD; g.fill();
  fillR(g, -100, -58, 150, 70, 14, GW);
  fillR(g, -60, -76, 70, 20, 8, GD);
  g.save(); M.rrect(g, 46, -54, 182, 56, 14); g.clip(); g.fillStyle = GW; g.fillRect(46, -54, 182, 56);
  const ph = ((o.spin || 0) % 1 + 1) % 1;
  for (let k = -1; k < 4; k++) { const y = -54 + (k + ph) * 18.7; g.fillStyle = GD; g.fillRect(46, y, 182, 6); }
  g.restore();
  fillR(g, 222, -58, 14, 64, 6, GD);
  fillP(g, [[-40, 10], [-10, 10], [-22, 74], [-52, 74]], GW);
  g.beginPath(); g.arc(14, 12, 18, 0, Math.PI); g.lineWidth = 5; g.strokeStyle = GW; g.stroke();
} };
GSCALE.roller = 0.85; GSCALE.slosher = 0.8; GSCALE.splatling = 0.88;
const GTILE = { ak: 0.45, burst: 0.45, pistol: 0.55, shotgun: 0.45, sniper: 0.42, rpg: 0.43 };
// draws a gun centred at (x, y); returns the muzzle point on screen
export function drawGun(g, kind, x, y, s, o = {}) {
  const G = GUNS[kind], k = o.kick || 0, r = (o.rot || 0) - k * 0.07, dx = -k * 18 * s;
  g.save(); g.globalAlpha *= 0.35; g.beginPath(); g.ellipse(x, y + 110 * s, 170 * s, 14 * s, 0, 0, Math.PI * 2); g.fillStyle = "#000"; g.fill(); g.restore();
  g.save(); g.translate(x + dx, y); g.rotate(r); g.scale(s, s); G.draw(g, o); g.restore();
  const [mx, my] = G.muzzle;
  return [x + dx + (mx * Math.cos(r) - my * Math.sin(r)) * s, y + (mx * Math.sin(r) + my * Math.cos(r)) * s];
}

