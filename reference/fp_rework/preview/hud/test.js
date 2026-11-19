// 2-D test page for preview/hud/index.js (fp-crosshairs): runs before the three.js engine is ready, over a real in-game
// still. Scenes: hud_sheet (every gun x every state, first person, zoomed tiles), hud_demo (one moving screen).
import * as M from "../mk.js";
import * as H from "./index.js";

M.boot({ art: { arena: "../art/bg_arena1.jpg", arena2: "../art/bg_arena2.jpg", alive: "../art/bg_alive.jpg" } });

// a first-person-ish backdrop: the top of a third-person still (the player's own body cropped out), with a fake camera
function fpBg(g, key, t, { x = 0, y = 0, roll = 0, zoom = 1, dark = 0 } = {}) {
  const im = M.img(key); if (!im) return;
  g.save(); g.translate(960, 540); g.rotate(roll * H.DEG); g.scale(zoom, zoom); g.translate(-960 + x, -540 + y);
  g.drawImage(im, 420, 0, 1080, 608, -60, -40, 2040, 1160);
  g.restore();
  if (dark) { g.fillStyle = `rgba(0,0,0,${dark})`; g.fillRect(0, 0, 1920, 1080); }
}

// ---------------------------------------------------------------- hud_sheet: guns x states
const COLS = ["InkAK", "InkBurstRifle", "InkPistol", "InkShotgun", "InkSniper", "InkRPG"];
const ROWS = [
  { key: "still", label: "Standing" },
  { key: "fire", label: "Firing (full bloom)" },
  { key: "air", label: "Airborne + firing" },
  { key: "ads", label: "RMB zoom (ADS)" },
];
const TILE = { x0: 150, y0: 130, w: 286, h: 220, k: 1.15 };
const T_SHOT = 1.9;
function sheetTrack(gun, row) {
  return (t) => {
    const s = { gun, view: "First", ink: "#ff9f1c" };
    if (row === "fire" || row === "air") {
      if (gun === "InkPistol") s.fire = t > 0.6 && Math.floor((t - 0.6) / 0.16) % 2 === 0;
      else if (gun === "InkSniper") s.fire = t > 1.45;
      else if (gun === "InkRPG") s.fire = t > 1.75 && t < 1.8;
      else s.fire = t > 0.6;
    }
    if (row === "air") s.air = t > 0.5;
    if (row === "ads") { s.ads = t > 0.6; if (gun === "InkSniper") s.fire = t > 1.6; }
    return s;
  };
}
const SHEET_TRACKS = {};
for (const gun of COLS) for (const r of ROWS) SHEET_TRACKS[gun + r.key] = sheetTrack(gun, r.key);
M.scene("hud_sheet", 2, (t, g) => {
  fpBg(g, "arena", t, { dark: 0.55 });
  M.text(g, "First-person crosshairs, every gun x every state (true-cone bloom, X1)", 960, 58, { size: 40 });
  COLS.forEach((gun, c) => {
    M.text(g, H.GUNS[gun].name, TILE.x0 + c * (TILE.w + 12) + TILE.w / 2, TILE.y0 - 26, { size: 26 });
    ROWS.forEach((row, r) => {
      const x = TILE.x0 + c * (TILE.w + 12), y = TILE.y0 + r * (TILE.h + 12);
      g.save(); M.rrect(g, x, y, TILE.w, TILE.h, 16); g.clip();
      g.drawImage(M.img("arena"), 700 + c * 40, 120 + r * 30, TILE.w * 0.9, TILE.h * 0.9, x, y, TILE.w, TILE.h);
      g.translate(x, y);
      const S = H.hudAt(SHEET_TRACKS[gun + row.key], Math.min(t, T_SHOT), { key: gun + row.key });
      H.drawHud(g, S, t, { w: TILE.w, h: TILE.h, k: TILE.k });
      g.restore();
      g.save(); g.globalAlpha = 0.9;
      const px = H.conePx(S.coneHoriz, S.fov);
      M.text(g, gun === "InkSniper" ? (row.key === "ads" ? "scope" : `charge ${(S.charge * 100) | 0}%`) : `${S.coneHoriz.toFixed(2)}° → ${px.toFixed(0)} px`, x + TILE.w - 10, y + TILE.h - 16, { size: 18, align: "right", font: M.BODY, weight: 800, color: "rgba(255,255,255,0.9)", stroke: 4 });
      g.restore();
    });
  });
  ROWS.forEach((row, r) => M.text(g, row.label, TILE.x0 - 12, TILE.y0 + r * (TILE.h + 12) + TILE.h / 2, { size: 20, align: "right", font: M.BODY, weight: 800, maxW: 136 }));
  M.mockBadge(g, "UI");
});

// ---------------------------------------------------------------- hud_demo: one screen, every feature
// Timeline: AK strafe+fire (0-4.5) · jump + land (4.5-6) · slide (6-7.5) · hit/head/kill (to 9) · RMB zoom (9-10.5)
// · switch to the sniper (10.5) · charge hip (11.5) · RMB scope in, charge, fire, out (12.5-16.5) · shotgun (16.5-19)
// · grenade throw arc (19-21) · melee (21.5) · third person (22-24)
const DEMO = (t) => {
  const s = { view: "First", ink: "#ff9f1c" };
  s.gun = t < 10.5 ? "InkAK" : t < 16.6 ? "InkSniper" : t < 19 ? "InkShotgun" : t < 22 ? "InkGrenade" : "InkAK";
  s.lateral = t < 4.5 ? Math.sin(t * 1.6) : t > 6 && t < 7.5 ? 0.8 : 0;
  s.fire = (t > 0.8 && t < 2.6) || (t > 3.2 && t < 4.2) || (t > 5.0 && t < 5.6) || (t > 6.3 && t < 7.2) || (t > 9.6 && t < 10.2) ||
    (t > 11.4 && t < 12.2) || (t > 13.6 && t < 14.5) || (t > 15.0 && t < 15.7) || (t > 17.0 && t < 17.05) || (t > 17.8 && t < 17.85) ||
    (t > 22.6 && t < 23.6);
  s.air = t > 4.5 && t < 5.7;
  s.slide = t > 6.0 && t < 7.4;
  s.hit = (t > 7.7 && t < 7.75) ? "hit" : (t > 8.05 && t < 8.1) ? "head" : (t > 8.4 && t < 8.45) ? "kill" : (t > 14.5 && t < 14.55) ? "head" : (t > 17.1 && t < 17.15) ? "kill" : null;
  s.ads = (t > 9.0 && t < 10.4) || (t > 12.6 && t < 16.2);
  s.throwAim = t > 19.3 && t < 20.8;
  s.melee = t > 21.3 && t < 21.4;
  s.hostile = t > 7.5 && t < 8.6;
  if (t >= 22) s.view = "Third";
  return s;
};
const CAPS = [
  { a: 0.3, b: 4.4, id: "X1", cat: "UI", title: "True-cone bloom", line: "First person: the arms sit on the gun's real spread cone (live rest size = minimum)" },
  { a: 4.5, b: 5.9, id: "X1", cat: "UI", title: "Airborne", line: "The Air cone (11° full on the Ink AK) opens the cross; it closes as you land" },
  { a: 6.0, b: 7.5, id: "X2", cat: "UI", title: "Slide tilt", line: "The live squid tilt (20° toward your movement) also plays on a slide, as in the RIVALS clip" },
  { a: 7.6, b: 8.9, id: "X8", cat: "UI", title: "Hit · headshot · splat", line: "Live white / gold / red; the splat adds a red ink burst" },
  { a: 9.0, b: 10.4, id: "X6", cat: "UI", title: "RMB zoom", line: "The crosshair stays and tightens to the zoomed cone; a light vignette" },
  { a: 10.5, b: 12.4, id: "S1", cat: "UI", title: "Ink Sniper, hip", line: "Live ( · ) brackets close as the charge ring fills; gold at full" },
  { a: 12.5, b: 16.4, id: "X5", cat: "UI", title: "Full-screen scope", line: "RMB: lens irises in after the raise; ink fills the posts with the charge" },
  { a: 16.6, b: 19, id: "X1", cat: "UI", title: "Ink Shotgun", line: "The ring = the pellet cone at your FOV (7° + aim error)" },
  { a: 19.1, b: 21, id: "X9", cat: "UI", title: "Grenade arc", line: "Hold G: the live bead arc starts at your hand; the landing ring pulses" },
  { a: 21.2, b: 21.9, id: "X10", cat: "UI", title: "Melee", line: "F: a quick swipe across the crosshair" },
  { a: 22.0, b: 24, id: "X12", cat: "UI", title: "Third person", line: "Same rig and look; third person keeps the live bloom sizes" },
];
M.scene("hud_demo", 24, (t, g, o) => {
  const s = DEMO(t);
  const S = H.hudAt(DEMO, t, { key: "demo" });
  // fake camera: strafe sway, jump lift, slide drop + roll, zoom
  const zoom = 1 + (H.FOV.first / S.fov - 1) * 0.9;
  const lift = s.air ? -40 * Math.sin(Math.PI * M.u01(t, 4.5, 5.7)) : 0;
  const slide = s.slide ? 1 : 0;
  fpBg(g, t >= 22 ? "alive" : "arena", t, { x: -s.lateral * 30 + Math.sin(t * 0.7) * 12, y: lift - slide * 60, roll: slide * -4, zoom: t >= 22 ? 1 : zoom });
  H.drawHud(g, S, t);
  if (o.captions) M.captions(g, t, CAPS);
  M.mockBadge(g, "UI");
  M.text(g, `${H.GUNS[S.gun].name} · ${S.view} person · FOV ${S.fov.toFixed(0)}°`, 1890, 46, { size: 24, align: "right", font: M.BODY, weight: 800, stroke: 4 });
});
