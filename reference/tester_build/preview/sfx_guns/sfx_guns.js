// sfx_guns.js: "Weapon sounds" sound-board mock-up for the tester build plan (category SFX, audio ON).
// Items: S1 per gun (Ink AK, Burst Rifle, Pistol, Shotgun, Sniper, RPG) · S18 reloads per class + a teammate's reload ·
//        S17 zoom / top-up / dry fire · S2 hit, headshot, splat + the rising combo · S9 grenade throw / bounce / fuse / blast.
// One card per sound group on a dark stage. Each card names TODAY's library sample (grey) and plays the PLANNED mock-up,
// with the waveform of the real soundtrack drawn as it plays (wave_data.js, made by make_wave.py from the mixed cues;
// top half = left channel, bottom half = right channel, so a panned sound shows on one side).
// Pure function of t. Extra sounds live in tools/sfx_sfx_guns.py (names start with sfx_guns_); TOPUP / FUSE match it.
import * as M from "../mk.js";
import { WAVE } from "./wave_data.js";
const C = M.C, W = M.W, H = M.H, K = M.K;
const { clamp, lerp, u01 } = M;
const oc = M.ease.outCubic;
const GREY = "#9aa0b4", LIME = C.lime, SFXC = C.cat.SFX, GOLD = C.gold, RED = C.red;
const GW = "#eef0f7", GD = "#b6bbcf", GK = "#262a44";
const TOPUP = [0.05, 0.25, 0.45, 0.65, 0.85];                 // tools/sfx_sfx_guns.py TOPUP_STEPS
const FUSE = [0.0, 0.26, 0.48, 0.66, 0.81, 0.93, 1.03, 1.11, 1.18]; // tools/sfx_sfx_guns.py FUSE

M.boot({ art: { tp1: "../art/bg_tp1.jpg" }, onReady: prepStage });

// ---------- stage: bg_tp1 blurred + darkened once, then drawn with a slow drift ----------
let STAGE = null;
function prepStage() {
  const im = M.img("tp1"); if (!im) return;
  const cv = document.createElement("canvas"); cv.width = W; cv.height = H; const c = cv.getContext("2d");
  c.filter = "blur(20px)"; c.drawImage(im, -80, -45, W + 160, H + 90); c.filter = "none";
  c.fillStyle = "rgba(6,8,20,0.80)"; c.fillRect(0, 0, W, H);
  STAGE = cv;
}
function stage(g, t) {
  if (STAGE) { const z = 1.05 + 0.01 * Math.sin(t * 0.15), w = W * z, h = H * z; g.drawImage(STAGE, (W - w) / 2 + Math.sin(t * 0.11) * 12, (H - h) / 2 + Math.cos(t * 0.09) * 6, w, h); }
  M.vignette(g, 0.55);
}

// ---------- waveform data (from the mixed soundtrack) ----------
const AL = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
const dec = (s) => Float32Array.from(s || "", (ch) => Math.max(0, AL.indexOf(ch)) / 63);
const WL = dec(WAVE.L), WR = dec(WAVE.R), RATE = WAVE.rate || 60;

// ---------- timeline ----------
const SEGS = []; let T0 = 2.5;
function seg(key, dur, o = {}) { const s = { key, a: +T0.toFixed(2), b: +(T0 + dur).toFixed(2), dur, ev: [], bands: [], ...o }; SEGS.push(s); T0 += dur; return s; }
const MASTER = 1.4;   // every cue renders at 0.85 peak, centred = -3 dB per side: lift the whole mix (peaks stay < 0.95)
const ev = (s, dt, name, gain = 1, o = {}) => s.ev.push({ t: +(s.a + dt).toFixed(3), name, gain: +(gain * MASTER).toFixed(3), pan: 0, ...o });

const OV = seg("ov", 2.9, { group: 0, id: "S1", title: "Each gun sounds like itself", cap: ["Each gun sounds like itself", "Today 6 guns share 4 library samples"] });

const AK = seg("gun", 3.6, { group: 0, gun: "ak", id: "S1", title: "Ink AK", mode: "Auto · 10 shots a second", hint: ["LMB", "hold"],
  today: "'Pop Airy 8' · the same sample as the Burst Rifle", plan: "Punchy pop + wet ink tail, a fast auto rhythm",
  cap: ["Ink AK", "Its own auto shot: a punchy pop with a wet ink tail"] });
ev(AK, 0.25, "sfx_guns_equip", 0.5, { mark: "equip", tag: "AK equip" });
for (const s0 of [0.75, 1.95]) for (let k = 0; k < 6; k++) ev(AK, s0 + k * 0.1, "shot_ak", 0.75, { kick: [0], ...(k ? {} : { mark: "6 shots", tag: "AK shot · auto" }) });
AK.hold = [[0.72, 1.32], [1.92, 2.52]];

const BR = seg("gun", 3.6, { group: 0, gun: "burst", id: "S1", title: "Burst Rifle", mode: "3 rounds per click", hint: ["LMB", "click"],
  today: "'Pop Airy 8' · the same sample as the AK", plan: "Its own tight, bright 3-round crack",
  cap: ["Burst Rifle", "A tight 3-round crack, no longer the AK's pop"] });
ev(BR, 0.25, "sfx_guns_equip", 0.5, { mark: "equip", tag: "Burst equip" });
for (const d of [0.75, 1.45, 2.15]) ev(BR, d, "sfx_guns_burst", 0.8, { kick: [0, 0.07, 0.14], mark: "burst", tag: "Burst · 3 rounds" });
BR.hold = [[0.72, 0.86], [1.42, 1.56], [2.12, 2.26]];

const PI = seg("gun", 3.4, { group: 0, gun: "pistol", id: "S1", title: "Pistol", mode: "One shot per click", hint: ["LMB", "tap"],
  today: "'Suction Pop 6' · the same sample as the Shotgun", plan: "A lighter, higher pop on every click",
  cap: ["Pistol", "A lighter, higher pop on every click"] });
ev(PI, 0.25, "sfx_guns_equip", 0.5, { mark: "equip", tag: "Pistol equip" });
const PTAPS = [0.75, 1.15, 1.6, 1.95, 2.45];
for (const d of PTAPS) ev(PI, d, "shot_pistol", 0.8, { kick: [0], mark: "tap", tag: "Pistol shot" });
PI.hold = PTAPS.map((d) => [d - 0.03, d + 0.09]);

const SG = seg("gun", 3.8, { group: 0, gun: "shotgun", id: "S1", title: "Shotgun", mode: "Pump action · pellets", hint: ["LMB", "click"],
  today: "'Suction Pop 6' · the Pistol's sample, lower pitch", plan: "A wide, splashy blast, then a chunky pump",
  cap: ["Shotgun", "A wide splashy blast, then the pump"] });
ev(SG, 0.25, "sfx_guns_equip_heavy", 0.5, { mark: "equip", tag: "Shotgun equip" });
for (const d of [0.7, 1.7, 2.7]) {
  ev(SG, d, "shot_shotgun", 0.85, { kick: [0], big: 1.4, mark: "blast", tag: "Shotgun blast" });
  ev(SG, d + 0.36, "sfx_guns_pump", 0.7, { pump: 1, mark: "pump", row: 1, tag: "Shotgun pump" });
}
SG.hold = [0.7, 1.7, 2.7].map((d) => [d - 0.03, d + 0.1]);

const SN = seg("gun", 4.2, { group: 0, gun: "sniper", id: "S1", title: "Sniper", mode: "Charge, then release", hint: ["LMB", "hold, release"],
  today: "'Water Hose Gun' · it sounds like a garden hose", plan: "A rising charge hum, then a sharp crack with an ink tail",
  cap: ["Sniper", "A charge hum while aiming, then a sharp crack"] });
ev(SN, 0.15, "sfx_guns_equip_heavy", 0.45, { mark: "equip", row: 1, tag: "Sniper equip" });
for (const d of [0.5, 2.35]) {
  ev(SN, d, "charge_sniper", 0.4, { charge: 1.0, mark: "charge", tag: "Sniper charge" });
  ev(SN, d + 1.0, "shot_sniper", 0.9, { kick: [0], big: 1.7, mark: "crack", tag: "Sniper crack" });
}
SN.hold = [[0.5, 1.5], [2.35, 3.35]];

const RP = seg("gun", 4.0, { group: 0, gun: "rpg", id: "S1", title: "RPG", mode: "One rocket, then reload", hint: ["LMB", "click"],
  today: "'Whoosh Rising' on launch · silent in flight", plan: "A launch thump, a flight hiss, a big ink boom",
  cap: ["RPG", "A launch thump, a flight hiss, a big ink boom"] });
ev(RP, 0.15, "sfx_guns_equip_heavy", 0.45, { mark: "equip", row: 1, tag: "RPG equip" });
ev(RP, 0.6, "rpg_launch", 0.85, { kick: [0], big: 1.5, mark: "launch", tag: "Rocket launch" });
ev(RP, 0.95, "sfx_guns_rocket_hiss", 0.55, { mark: "flight hiss", row: 1, tag: "Rocket flight hiss" });
ev(RP, 2.1, "rpg_boom", 0.9, { mark: "boom", tag: "Rocket boom" });
RP.fire = 0.6; RP.boom = 2.1; RP.hold = [[0.57, 0.7]];

const RL = seg("reload", 6.6, { group: 1, id: "S18", title: "Reloads per gun class", mode: "A start + end sound each", hint: ["R", "reload"],
  today: "One 'Pump' + 'DryClick' for every gun · teammates silent", plan: "Own start + end per class · a teammate's from their side",
  bands: [[0, 1.25, "RIFLE"], [1.25, 2.25, "PISTOL"], [2.25, 3.45, "SHOTGUN"], [3.45, 4.55, "SNIPER"], [4.55, 6.6, "TEAMMATE · LEFT"]],
  cap: ["Reloads per gun class", "Own start + end per class; a teammate is heard from their side"] });
ev(RL, 0.35, "sfx_guns_rl_rifle_start", 0.8, { mark: "out", tag: "Rifle · mag out" });
ev(RL, 0.95, "sfx_guns_rl_rifle_end", 0.8, { mark: "in", row: 1, tag: "Rifle · mag in" });
ev(RL, 1.45, "sfx_guns_rl_pistol_start", 0.75, { mark: "out", tag: "Pistol · mag out" });
ev(RL, 1.9, "sfx_guns_rl_pistol_end", 0.75, { mark: "in", row: 1, tag: "Pistol · mag in" });
ev(RL, 2.45, "sfx_guns_rl_shell", 0.75, { mark: "shell", tag: "Shotgun · shell in" });
ev(RL, 2.75, "sfx_guns_rl_shell", 0.75, { mark: "shell", row: 1, tag: "Shotgun · shell in" });
ev(RL, 3.1, "sfx_guns_pump", 0.7, { mark: "pump", tag: "Shotgun · pump" });
ev(RL, 3.65, "sfx_guns_rl_bolt_open", 0.8, { mark: "back", row: 1, tag: "Sniper · bolt back" });
ev(RL, 4.15, "sfx_guns_rl_bolt_close", 0.8, { mark: "home", tag: "Sniper · bolt home" });
ev(RL, 4.95, "sfx_guns_rl_far_start", 0.62, { pan: -0.8, mark: "start", row: 1, tag: "Teammate reload · left" });
ev(RL, 5.6, "sfx_guns_rl_far_end", 0.62, { pan: -0.8, mark: "end", tag: "Teammate reload · left" });

const ZT = seg("s17", 4.9, { group: 2, id: "S17", title: "Zoom, top-up, dry fire", mode: "Small sounds that explain the gun",
  today: "No zoom in / out sound · no top-up sound", plan: "Zoom swish in + out · a top-up trickle + full bloop · a dry click",
  bands: [[0, 1.55, "ZOOM"], [1.55, 3.3, "TOP-UP"], [3.3, 4.9, "DRY FIRE"]],
  cap: ["Zoom, top-up, dry fire", "Hear the zoom, the gun refilling, and an empty click"] });
ev(ZT, 0.35, "ads_in", 0.8, { mark: "in", tag: "Zoom in" });
ev(ZT, 1.15, "sfx_guns_ads_out", 0.8, { mark: "out", tag: "Zoom out" });
ev(ZT, 1.75, "sfx_guns_topup", 0.75, { mark: "trickle", tag: "Top-up trickle" });
ev(ZT, 2.8, "tank_full", 0.7, { mark: "full", tag: "Gun full" });
ev(ZT, 3.55, "dry_fire", 0.8, { mark: "click", tag: "Dry fire" });
ev(ZT, 3.95, "dry_fire", 0.8, { mark: "click", row: 1, tag: "Dry fire" });

const HT = seg("s2", 4.6, { group: 3, id: "S2", title: "Hit, headshot, splat", mode: "Then a quick chain",
  today: "Ping-pong tick · headshot = same at 1.55x · kill = balloon pop", plan: "Crisp tick · gold ding · splat pop · quick hits climb",
  cap: ["Hit, headshot, splat + combo", "Each quick hit plays the tick 1.5 semitones higher"] });
const HIT1 = 0.4, HEAD1 = 0.95, KILL1 = 1.55, COMBO = [0, 1, 2, 3, 4].map((k) => 2.3 + k * 0.17), KILL2 = 3.0;
ev(HT, HIT1 - 0.06, "shot_ak", 0.22); ev(HT, HIT1, "hitmarker", 0.8, { hit: "hit", mark: "hit", tag: "Hit tick" });
ev(HT, HEAD1 - 0.06, "shot_ak", 0.22); ev(HT, HEAD1, "headshot", 0.8, { hit: "head", mark: "headshot", tag: "Headshot ding" });
ev(HT, KILL1 - 0.06, "shot_ak", 0.22); ev(HT, KILL1, "kill_confirm", 0.85, { hit: "kill", mark: "splat", tag: "Splat confirmed" });
COMBO.forEach((d, k) => { ev(HT, d - 0.06, "shot_ak", 0.2); ev(HT, d, "sfx_guns_tick" + k, 0.8, { hit: "combo", combo: k, ...(k ? {} : { mark: "combo", tag: "Hit tick · climbing" }) }); });
ev(HT, KILL2, "kill_confirm", 0.85, { hit: "kill", mark: "splat", tag: "Splat confirmed" });

const GR = seg("s9", 4.6, { group: 4, id: "S9", title: "Grenade you can hear", mode: "Throw, bounce, fuse, blast", hint: ["G", "throw"],
  today: "BombBeep is never played · no bounce · silent in flight", plan: "Swish · rubbery bounce · a soft fuse that speeds up · blast",
  cap: ["Grenade you can hear", "Throw, bounce, a soft fuse tick that speeds up, blast"] });
const G_THROW = 0.35, G_B1 = 0.95, G_B2 = 1.35, G_REST = 1.55, G_FUSE = 1.6, G_BLAST = 2.85;
ev(GR, G_THROW, "grenade_throw", 0.7, { mark: "throw", tag: "Throw swish" });
ev(GR, G_B1, "grenade_bounce", 0.8, { mark: "bounce", tag: "Bounce" });
ev(GR, G_B2, "grenade_bounce", 0.55, { mark: "bounce", row: 1, tag: "Bounce" });
ev(GR, G_FUSE, "sfx_guns_fuse", 0.75, { mark: "fuse", tag: "Fuse · speeds up" });
ev(GR, G_BLAST, "sfx_guns_gren_blast", 0.9, { mark: "blast", tag: "Ink blast" });

const RC = seg("recap", 2.2, { group: 5 });
const DUR = +T0.toFixed(2);

// ---------- sound ----------
const CUES = [{ t: 0.12, name: "ui_panel_open", gain: 0.4 * MASTER, pan: 0 }];
for (const s of SEGS) for (const e of s.ev) CUES.push({ t: e.t, name: e.name, gain: e.gain, pan: e.pan });
CUES.push({ t: +(RC.a + 0.05).toFixed(3), name: "ui_notify", gain: 0.45 * MASTER, pan: 0 });
CUES.sort((p, q) => p.t - q.t);

// now-playing tag runs: consecutive tags with the same name less than 1 s apart share one pill
const RUNS = [];
for (const s of SEGS) for (const e of s.ev) if (e.tag) {
  const r = RUNS[RUNS.length - 1];
  if (r && r.name === e.tag && e.t - r.hits[r.hits.length - 1] < 1.0) r.hits.push(e.t); else RUNS.push({ name: e.tag, hits: [e.t] });
}

const CAPS = SEGS.filter((s) => s.cap).map((s) => ({ a: s.a + 0.15, b: s.b - 0.25, cat: "SFX", id: s.id, title: s.cap[0], line: s.cap[1] }));
export const CHAPTERS = SEGS.filter((s) => s.cap).map((s) => ({ t: s.a, id: s.id, title: s.cap[0] }));
window.__chapters = CHAPTERS;

// ---------- small helpers ----------
function chip(g, s, x, y, { fill = GREY, color = C.ink, size = 24, alpha = 1, h = 42, align = "center", r = 12 } = {}) {
  g.save(); g.font = `${size}px ${M.FONT}`; const w = g.measureText(s).width + 30; g.restore();
  const x0 = align === "center" ? x - w / 2 : align === "left" ? x : x - w;
  g.save(); g.globalAlpha *= alpha; M.rrect(g, x0, y - h / 2, w, h, r); g.fillStyle = fill; g.fill(); g.restore();
  M.text(g, s, x0 + w / 2, y + 1, { size, color, alpha });
  return w;
}
function fillR(g, x, y, w, h, r, col) { M.rrect(g, x, y, w, h, r); g.fillStyle = col; g.fill(); }
function fillP(g, pts, col) { g.beginPath(); pts.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.closePath(); g.fillStyle = col; g.fill(); }
const segAt = (t) => SEGS.find((s) => t >= s.a && t < s.b) || (t >= DUR - 0.01 ? SEGS[SEGS.length - 1] : null);
const segAlpha = (s, t) => u01(t, s.a, s.a + 0.22) * (s === RC ? 1 : 1 - u01(t, s.b - 0.18, s.b));

// ---------- gun icons (white sketch style, local units ~ -215..232 x, -96..92 y) ----------
const GUNS = {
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
const GSCALE = { ak: 0.95, burst: 0.95, pistol: 1.35, shotgun: 0.95, sniper: 0.85, rpg: 0.8 };
const GTILE = { ak: 0.45, burst: 0.45, pistol: 0.55, shotgun: 0.45, sniper: 0.42, rpg: 0.43 };
// draws a gun centred at (x, y); returns the muzzle point on screen
function drawGun(g, kind, x, y, s, o = {}) {
  const G = GUNS[kind], k = o.kick || 0, r = (o.rot || 0) - k * 0.07, dx = -k * 18 * s;
  g.save(); g.globalAlpha *= 0.35; g.beginPath(); g.ellipse(x, y + 110 * s, 170 * s, 14 * s, 0, 0, Math.PI * 2); g.fillStyle = "#000"; g.fill(); g.restore();
  g.save(); g.translate(x + dx, y); g.rotate(r); g.scale(s, s); G.draw(g, o); g.restore();
  const [mx, my] = G.muzzle;
  return [x + dx + (mx * Math.cos(r) - my * Math.sin(r)) * s, y + (mx * Math.sin(r) + my * Math.cos(r)) * s];
}

// ---------- card pieces ----------
const CARD = { x: 200, y: 150, w: 1520, h: 720 };
const LP = { x: 240, y: 274, w: 460, h: 572, cx: 470 };
const WB = { x: 740, y: 405, w: 940, h: 355 }, WX0 = 792, WW = 852, WCY = 575, WHH = 126;

function header(g, s, al) {
  g.save(); g.globalAlpha *= al;
  const cw = chip(g, s.id, 240, 206, { fill: SFXC, size: 30, h: 52, align: "left" });
  const tx = 240 + cw + 22;
  M.text(g, s.title, tx, 208, { size: 52, align: "left" });
  if (s.mode) { g.font = `52px ${M.FONT}`; const w = g.measureText(s.title).width; M.text(g, s.mode, tx + w + 28, 212, { size: 28, align: "left", color: GREY, font: M.BODY, weight: 700 }); }
  g.restore();
}
function todayPlan(g, s, t, al) {
  g.save(); g.globalAlpha *= al;
  const w1 = chip(g, "TODAY", 740, 302, { fill: GREY, size: 24, h: 42, align: "left" });
  M.text(g, s.today, 740 + w1 + 18, 303, { size: 26, align: "left", color: GREY, font: M.BODY, weight: 700, maxW: 940 - w1 - 18 });
  const pa = 0.35 + 0.65 * u01(t, s.a + 0.3, s.a + 0.55);
  const w2 = chip(g, "PLANNED", 740, 360, { fill: LIME, size: 24, h: 42, align: "left", alpha: pa });
  M.text(g, s.plan, 740 + w2 + 18, 361, { size: 26, align: "left", color: "#fff", font: M.BODY, weight: 700, maxW: 940 - w2 - 18, alpha: pa });
  g.restore();
}
function waveBox(g, s, t, al) {
  const X = (tt) => WX0 + ((tt - s.a) / s.dur) * WW;
  g.save(); g.globalAlpha *= al;
  M.panel(g, WB.x, WB.y, WB.w, WB.h, { r: 18, fill: "rgba(6,8,22,0.62)", line: "rgba(255,255,255,0.10)" });
  s.bands.forEach(([b0, b1, name], i) => {
    const x0 = X(s.a + b0), x1 = X(s.a + b1), live = t >= s.a + b0 && t < s.a + b1;
    if (i % 2) { g.fillStyle = "rgba(255,255,255,0.04)"; g.fillRect(x0, WB.y + 8, x1 - x0, WB.h - 16); }
    M.text(g, name, (x0 + x1) / 2, WB.y + 26, { size: 22, color: live ? "#fff" : GREY, alpha: live ? 1 : 0.75, maxW: x1 - x0 - 8 });
  });
  g.fillStyle = "rgba(255,255,255,0.12)"; g.fillRect(WX0, WCY - 1, WW, 2);
  M.text(g, "L", WB.x + 26, WCY - WHH + 16, { size: 22, color: GREY });
  M.text(g, "R", WB.x + 26, WCY + WHH - 16, { size: 22, color: GREY });
  for (let k = 0; k <= Math.floor(s.dur * 2 + 1e-6); k++) {
    const x = X(s.a + k * 0.5); g.fillStyle = "rgba(255,255,255,0.22)"; g.fillRect(x - 1, WCY + WHH + 8, 2, k % 2 ? 6 : 12);
    if (!(k % 2) && k) M.text(g, `${k / 2} s`, x, WCY + WHH + 36, { size: 22, color: GREY, alpha: 0.85 });
  }
  // the waveform, revealed up to the playhead (top = left channel, bottom = right channel)
  const i0 = Math.ceil(s.a * RATE), i1 = Math.min(Math.floor(Math.min(t, s.b) * RATE), WL.length - 1);
  const step = WW / (s.dur * RATE), bw = Math.max(2, step * 0.72);
  for (let i = i0; i <= i1; i++) {
    const l = WL[i] * WHH, r = WR[i] * WHH; if (l < 1 && r < 1) continue;
    const x = X(i / RATE), fresh = t - i / RATE < 0.07;
    g.fillStyle = fresh ? "#f2ffd6" : LIME; M.rrect(g, x - bw / 2, WCY - l, bw, l, Math.min(bw / 2, 2)); g.fill();
    g.fillStyle = fresh ? "#e2f5c0" : "#93c92c"; M.rrect(g, x - bw / 2, WCY, bw, r, Math.min(bw / 2, 2)); g.fill();
  }
  if (t >= s.a && t <= s.b) { const x = X(t); g.fillStyle = "rgba(255,255,255,0.85)"; g.fillRect(x - 1.5, WB.y + 44, 3, WCY + WHH - WB.y - 40); M.dot(g, x, WB.y + 44, 6, "#fff"); }
  // marks: a triangle on the box edge + a name chip (the newest one is lit while it plays)
  const marks = s.ev.filter((e) => e.mark !== undefined && t >= e.t);
  marks.forEach((e, i) => {
    const x = X(e.t), u = oc(u01(t, e.t, e.t + 0.18)), y = 795 + (e.row ? 38 : 0);
    const live = i === marks.length - 1 && t - e.t < 0.5;
    g.save(); g.globalAlpha *= u; g.fillStyle = live ? LIME : "rgba(255,255,255,0.7)";
    g.beginPath(); g.moveTo(x, WB.y + WB.h - 4); g.lineTo(x - 8, WB.y + WB.h + 9); g.lineTo(x + 8, WB.y + WB.h + 9); g.closePath(); g.fill(); g.restore();
    chip(g, e.mark, x, y + (1 - u) * 8, { fill: live ? LIME : "rgba(255,255,255,0.13)", color: live ? C.ink : "#fff", size: 22, h: 34, r: 10, alpha: u });
  });
  g.restore();
}
function keyHint(g, key, label, pressed, x = 380, y = 784) {
  M.keycap(g, key, x, y, { size: 72, pressed });
  M.text(g, label, x + 52, y + 4, { size: 28, align: "left", color: "#dfe2ee", font: M.BODY, weight: 700 });
}
function leftBox(g) { M.panel(g, LP.x, LP.y, LP.w, LP.h, { r: 20, fill: "rgba(255,255,255,0.035)", line: "rgba(255,255,255,0.08)" }); }
function clipLeft(g) { M.rrect(g, LP.x, LP.y, LP.w, LP.h, 20); g.clip(); }
const held = (s, lt) => ((s.hold || []).some(([a, b]) => lt >= a && lt <= b) ? 1 : 0);
const kickOf = (d) => (d < 0 || d > 0.5 ? 0 : d < 0.015 ? d / 0.015 : Math.exp(-(d - 0.015) / 0.07));

// ---------- left panels ----------
function gunPanel(g, s, t) {
  const lt = t - s.a, slide = (1 - oc(u01(t, s.a, s.a + 0.35))) * 60;
  const shots = []; for (const e of s.ev) if (e.kick) for (const d of e.kick) shots.push({ t: e.t + d, big: e.big || 1 });
  let kick = 0, last = null;
  for (const sh of shots) { if (t >= sh.t) last = sh; kick = Math.max(kick, kickOf(t - sh.t) * Math.min(1.5, sh.big)); }
  g.save(); clipLeft(g);
  const o = { kick: kick * 0.8, rot: -0.04 };
  let gx = (s.gun === "sniper" ? 425 : 448) + slide, gy = 500;
  if (s.gun === "rpg") { gx = 420 + slide; gy = 600; o.rot = RPG_ROT; o.fired = lt >= RP.fire; }
  const pumpE = s.ev.filter((e) => e.pump && t >= e.t).pop();
  if (pumpE) o.pump = Math.sin(Math.PI * u01(t, pumpE.t, pumpE.t + 0.26));
  const [mx, my] = drawGun(g, s.gun, gx, gy, GSCALE[s.gun], o);
  // sniper: charge glow at the muzzle + a charge bar
  if (s.gun === "sniper") {
    const ce = s.ev.filter((e) => e.charge && t >= e.t).pop();
    const cu = ce ? u01(t, ce.t, ce.t + ce.charge) * (t < ce.t + ce.charge ? 1 : 0) : 0;
    if (cu > 0) { M.glow(g, mx + 6, my, 22 + 50 * cu, SFXC, 0.25 + 0.5 * cu); M.ring(g, mx + 6, my, 10 + 26 * cu, { lw: 4, color: SFXC, alpha: 0.4 + 0.5 * cu, to: Math.PI * 2 * cu }); }
    const bu = ce && t < ce.t + ce.charge + 0.25 ? u01(t, ce.t, ce.t + ce.charge) : 0;
    fillR(g, 330, 640, 280, 16, 8, "rgba(255,255,255,0.12)"); if (bu > 0) fillR(g, 330, 640, 280 * bu, 16, 8, bu >= 1 ? "#fff" : SFXC);
    M.text(g, "CHARGE", LP.cx, 618, { size: 22, color: GREY });
  }
  // RPG: the rocket flies off and lands
  if (s.gun === "rpg") rocket(g, t, s);
  // muzzle flash + a few ink drops
  if (last && t - last.t < 0.09) { const u = (t - last.t) / 0.09; M.glow(g, mx + 10, my, 60 * last.big * (1 - u * 0.5), SFXC, 0.75 * (1 - u)); M.dot(g, mx + 6, my, 11 * last.big * (1 - u), "#fff", 1 - u); }
  for (const sh of shots) M.burst(g, t, sh.t, mx + 6, my, { n: 4, speed: 520, life: 0.26, size: 6 * Math.min(1.4, sh.big), color: SFXC, seed: Math.round(sh.t * 100), gravity: 900, spread: 0.7, dir: -0.08 });
  g.restore();
  keyHint(g, s.hint[0], s.hint[1], held(s, lt));
}
const RPG_ROT = -0.75;   // aimed up at a far target, so the rocket flies off along the barrel
function rocket(g, t, s) {
  const f = s.a + RP.fire, b = s.a + RP.boom; if (t < f) return;
  const m0 = (() => { const r = RPG_ROT, [mx, my] = GUNS.rpg.muzzle, sc = GSCALE.rpg; return [420 + (mx * Math.cos(r) - my * Math.sin(r)) * sc, 600 + (mx * Math.sin(r) + my * Math.cos(r)) * sc]; })();
  const T1 = [598, 388], pos = (p) => [lerp(m0[0], T1[0], p), lerp(m0[1], T1[1], p) - Math.sin(Math.PI * p) * 30];
  const u = u01(t, f, b), p = Math.pow(u, 1.35);
  if (t < b) {
    for (let k = 14; k >= 1; k--) { const pk = p - k * 0.03; if (pk <= 0) continue; const [x, y] = pos(pk); M.dot(g, x, y, lerp(11, 4, pk) * (1 + k * 0.12), "#d9dde9", 0.32 * (1 - k / 15)); }
    const [x, y] = pos(p), [x2, y2] = pos(Math.min(1, p + 0.01)), a = Math.atan2(y2 - y, x2 - x), sc = lerp(0.8, 0.28, p);
    g.save(); g.translate(x, y); g.rotate(a); g.scale(sc, sc);
    M.glow(g, -44, 0, 34, SFXC, 0.8); fillR(g, -40, -12, 52, 24, 8, GW); fillP(g, [[10, -14], [30, -14], [56, 0], [30, 14], [10, 14]], SFXC);
    fillP(g, [[-40, -12], [-52, -24], [-30, -12]], GD); fillP(g, [[-40, 12], [-52, 24], [-30, 12]], GD);
    g.restore();
  } else {
    const d = t - b, fade = 1 - u01(t, b + 1.1, b + 1.6);
    M.glow(g, T1[0], T1[1], 150, SFXC, 0.7 * Math.max(0, 1 - d / 0.35));
    M.ring(g, T1[0], T1[1], 30 + 95 * oc(clamp(d / 0.45, 0, 1)), { lw: 7, color: "#fff", alpha: 0.7 * (1 - clamp(d / 0.45, 0, 1)) });
    M.inkSplat(g, T1[0], T1[1], 56, SFXC, { seed: 7, grow: K.land(d, K.Presets.Splat, 1).s, alpha: fade, drops: 6 });
    M.burst(g, t, b, T1[0], T1[1], { n: 12, speed: 420, life: 0.5, size: 8, color: SFXC, seed: 31, gravity: 1000 });
  }
}
function reloadPanel(g, s, t) {
  const lt = t - s.a;
  const CL = [
    { gun: "ak", name: "RIFLE", a: 0, b: 1.25, st: 0.35, en: 0.95 },
    { gun: "pistol", name: "PISTOL", a: 1.25, b: 2.25, st: 1.45, en: 1.9 },
    { gun: "shotgun", name: "SHOTGUN", a: 2.25, b: 3.45, st: 2.45, en: 3.36, shells: [2.45, 2.75], pump: 3.1 },
    { gun: "sniper", name: "SNIPER", a: 3.45, b: 4.55, st: 3.65, en: 4.15 },
  ];
  g.save(); clipLeft(g);
  if (lt < 4.55) {
    const c = CL.find((q) => lt >= q.a && lt < q.b) || CL[0];
    const ca = (c.a ? u01(lt, c.a, c.a + 0.15) : 1) * (1 - u01(lt, c.b - 0.12, c.b));
    g.globalAlpha *= ca;
    M.text(g, c.name, LP.cx, 318, { size: 30 });
    const o = { rot: -0.04 };
    if (c.gun === "ak" || c.gun === "pistol") o.mag = clamp(u01(lt, c.st, c.st + 0.15) - u01(lt, c.en - 0.12, c.en), 0, 1);
    if (c.shells) { o.shells = c.shells.map((x) => u01(lt, x - 0.18, x + 0.02)); o.pump = Math.sin(Math.PI * u01(lt, c.pump, c.pump + 0.26)); }
    if (c.gun === "sniper") o.bolt = clamp(u01(lt, c.st, c.st + 0.15) - u01(lt, c.en - 0.02, c.en + 0.1), 0, 1);
    drawGun(g, c.gun, LP.cx, c.gun === "pistol" ? 470 : 490, GSCALE[c.gun] * 0.9, o);
    const p = u01(lt, c.st, c.en), done = lt >= c.en;
    fillR(g, 330, 650, 280, 16, 8, "rgba(255,255,255,0.12)"); if (p > 0) fillR(g, 330, 650, 280 * p, 16, 8, done ? "#fff" : LIME);
    M.text(g, done ? "READY" : lt >= c.st ? "RELOADING" : "", LP.cx, 690, { size: 22, color: done ? "#fff" : LIME });
    g.restore();
    keyHint(g, "R", "reload", lt >= c.st && lt < c.st + 0.14 ? 1 : 0);
    return;
  }
  // a teammate reloads on your left: top-down radar + where you hear it
  g.globalAlpha *= u01(lt, 4.55, 4.8);
  const cx = LP.cx, cy = 530;
  M.text(g, "TEAMMATE RELOADS", cx, 318, { size: 30 });
  for (const r of [80, 160]) M.ring(g, cx, cy, r, { lw: 2, color: "rgba(255,255,255,0.16)" });
  g.save(); g.globalAlpha *= 0.12; g.beginPath(); g.moveTo(cx, cy); g.arc(cx, cy, 150, -Math.PI / 2 - 0.5, -Math.PI / 2 + 0.5); g.closePath(); g.fillStyle = "#fff"; g.fill(); g.restore();
  M.dot(g, cx, cy, 17, "#fff"); M.dot(g, cx, cy, 13, SFXC); M.text(g, "YOU", cx, cy + 40, { size: 22 });
  const tx = 335, ty = 505;
  for (const h of [4.95, 5.6]) for (let k = 0; k < 3; k++) { const d = lt - h - k * 0.09; if (d > 0 && d < 0.6) M.ring(g, tx, ty, 18 + d * 230, { lw: 4, color: SFXC, alpha: 0.6 * (1 - d / 0.6), from: Math.PI * 0.15, to: Math.PI * 0.85 }); }
  M.dot(g, tx, ty, 16, "#fff"); M.dot(g, tx, ty, 12, SFXC);
  const rp = u01(lt, 4.95, 5.6); if (rp > 0 && lt < 5.9) M.ring(g, tx, ty, 26, { lw: 5, color: LIME, to: Math.PI * 2 * rp, alpha: 1 - u01(lt, 5.7, 5.9) });
  M.text(g, "Teammate", tx, ty - 44, { size: 22 });
  // pan meter
  const py = 742; g.fillStyle = "rgba(255,255,255,0.2)"; g.fillRect(330, py - 2, 280, 4); g.fillRect(cx - 1, py - 10, 2, 20);
  M.text(g, "L", 306, py + 1, { size: 24, color: "#fff" }); M.text(g, "R", 634, py + 1, { size: 24, color: GREY });
  M.dot(g, cx - 0.8 * 140, py, 11, LIME);
  M.text(g, "heard on your left", cx, py + 50, { size: 26, color: "#dfe2ee", font: M.BODY, weight: 700 });
  g.restore();
}
function s17Panel(g, s, t) {
  const lt = t - s.a, sub = lt < 1.55 ? 0 : lt < 3.3 ? 1 : 2, R0 = [[0, 1.55], [1.55, 3.3], [3.3, 9]][sub];
  const fa = (sub ? u01(lt, R0[0], R0[0] + 0.15) : 1) * (sub < 2 ? 1 - u01(lt, R0[1] - 0.12, R0[1]) : 1);
  g.save(); clipLeft(g); g.globalAlpha *= fa;
  M.text(g, ["ZOOM", "TOP-UP", "DRY FIRE"][sub], LP.cx, 318, { size: 30 });
  if (sub === 0) {
    const z = oc(u01(lt, 0.35, 0.55)) * (1 - oc(u01(lt, 1.15, 1.35))), r = lerp(105, 185, z), cy = 520;
    g.save(); g.beginPath(); g.arc(LP.cx, cy, r, 0, Math.PI * 2); g.fillStyle = "rgba(255,255,255,0.05)"; g.fill(); g.restore();
    M.ring(g, LP.cx, cy, r, { lw: 10, color: "#fff", alpha: 0.9 });
    g.save(); g.strokeStyle = "rgba(255,255,255,0.75)"; g.lineWidth = 3;
    g.beginPath(); g.moveTo(LP.cx - r + 14, cy); g.lineTo(LP.cx - 14, cy); g.moveTo(LP.cx + 14, cy); g.lineTo(LP.cx + r - 14, cy);
    g.moveTo(LP.cx, cy - r + 14); g.lineTo(LP.cx, cy - 14); g.moveTo(LP.cx, cy + 14); g.lineTo(LP.cx, cy + r - 14); g.stroke(); g.restore();
    M.dot(g, LP.cx, cy, 4, RED);
    g.restore();
    keyHint(g, "RMB", "hold to zoom", lt >= 0.35 && lt < 1.15 ? 1 : 0, 360);
    return;
  }
  // a small AK and its magazine as a row of 10 rounds
  const dry = sub === 2;
  const clicks = [3.55, 3.95], ck = Math.max(...clicks.map((c) => kickOf(lt - c))) * 0.35;
  const [mx, my] = drawGun(g, "ak", LP.cx, 450, 0.72, { rot: -0.04, kick: dry ? ck : 0 });
  let lv = 5; if (!dry) TOPUP.forEach((d) => { lv += oc(u01(lt, 1.75 + d, 1.75 + d + 0.1)); }); else lv = 0;
  const full = !dry && lt >= 2.8, fp = full ? K.punch(lt - 2.8, 1.18, 1) : 1;
  g.save(); g.translate(LP.cx, 590); g.scale(fp, fp);
  for (let i = 0; i < 10; i++) {
    const x = -186 + i * 38, f = clamp(lv - i, 0, 1);
    M.rrect(g, x, -28, 30, 56, 8); g.lineWidth = 3; g.strokeStyle = dry ? M.hexA(RED, 0.5 + 0.5 * ck / 0.35) : full ? LIME : "rgba(255,255,255,0.35)"; g.stroke();
    if (f > 0) { g.save(); g.globalAlpha *= f; fillR(g, x + 4, -24, 22, 48, 5, SFXC); g.restore(); }
  }
  g.restore();
  if (!dry) {
    M.text(g, full ? "FULL" : "a round at a time", LP.cx, 660, { size: full ? 34 : 26, color: full ? LIME : "#dfe2ee", font: full ? M.FONT : M.BODY, weight: full ? "" : 700 });
    M.text(g, "after you stop firing", LP.cx, 698, { size: 26, color: "#dfe2ee", font: M.BODY, weight: 700, alpha: full ? 0 : 1 });
    g.restore();
    return;
  }
  M.text(g, "EMPTY", LP.cx, 660, { size: 34, color: RED });
  for (const c of clicks) { const d = lt - c; if (d >= 0 && d < 0.6) M.text(g, "click", mx + 10, my - 30 - d * 70, { size: 26, color: "#fff", alpha: 1 - d / 0.6 }); }
  g.restore();
  keyHint(g, "LMB", "fire", clicks.some((c) => lt >= c - 0.02 && lt < c + 0.1) ? 1 : 0, 380);
}
function s2Panel(g, s, t) {
  const lt = t - s.a; g.save(); clipLeft(g);
  // enemy target: splatted at KILL1, back for the chain, splatted again at KILL2
  const ex = LP.cx, ey = 498;
  const alive = (lt < KILL1 + 0.2) || (lt >= 2.0 && lt < KILL2 + 0.2);
  const killT = lt < 2.0 ? KILL1 : KILL2, kd = lt - killT;
  const ea = kd >= 0 ? 1 - clamp(kd / 0.18, 0, 1) : lt >= 2.0 && lt < 2.25 ? u01(lt, 2.0, 2.2) : 1;
  const hits = s.ev.filter((e) => e.hit && t >= e.t), last = hits[hits.length - 1];
  const jig = last ? Math.sin((t - last.t) * 70) * 6 * Math.max(0, 1 - (t - last.t) / 0.15) : 0;
  if (alive && ea > 0) { const sc = kd >= 0 ? 1 + 0.2 * clamp(kd / 0.18, 0, 1) : 1; M.squidkid(g, ex + jig, ey, sc, C.enemy, { alpha: ea }); }
  for (const kt of [KILL1, KILL2]) { const d = lt - kt; if (d >= 0 && d < 0.9) M.inkSplat(g, ex, ey - 50, 70, SFXC, { seed: 12 + kt * 10, grow: K.land(d, K.Presets.Splat, 1).s, alpha: 1 - u01(d, 0.5, 0.9), drops: 6 }); }
  // crosshair: on the body, up to the head for the headshot
  const up = oc(u01(lt, 0.62, 0.82)) * (1 - oc(u01(lt, 1.15, 1.35)));
  const cx = ex, cy = lerp(ey - 25, ey - 105, up);
  const col = last ? { hit: "#fff", head: GOLD, kill: RED, combo: "#fff" }[last.hit] : "#fff";
  const hv = last ? Math.max(0, 1 - (t - last.t) / 0.35) : 0;
  g.save(); g.translate(cx, cy); g.scale(1.7, 1.7); M.crosshair(g, 0, 0, { spread: 14, size: 10, hit: hv, hitColor: col }); g.restore();
  if (last && last.hit === "head" && t - last.t < 0.4) M.burst(g, t, last.t, cx, cy, { n: 10, speed: 420, life: 0.35, size: 8, color: GOLD, seed: 5, kind: "spark", gravity: 0 });
  // word under the target
  if (last && t - last.t < 0.55 && last.hit !== "combo") {
    const w = { hit: ["hit", "#fff"], head: ["headshot", GOLD], kill: ["splat!", RED] }[last.hit];
    const p = K.punch(t - last.t, 1.25, 1);
    g.save(); g.translate(LP.cx, 590); g.scale(p, p); M.text(g, w[0], 0, 0, { size: 32, color: w[1], alpha: 1 - u01(t - last.t, 0.4, 0.55) }); g.restore();
  }
  // combo pitch ladder
  M.text(g, "COMBO PITCH", LP.cx, 642, { size: 22, color: GREY });
  ["+0", "+1.5", "+3", "+4.5", "+6"].forEach((lab, i) => {
    const x = 296 + i * 78, h = 26 + i * 20, on = lt >= COMBO[i], now = on && lt - COMBO[i] < 0.12;
    const p = on ? K.punch(lt - COMBO[i], 1.15, 1) : 1;
    g.save(); g.translate(x + 30, 766); g.scale(1, p); fillR(g, -30, -h, 60, h, 8, now ? "#fff" : on ? LIME : "rgba(255,255,255,0.12)"); g.restore();
    M.text(g, lab, x + 30, 791, { size: 22, color: on ? "#fff" : GREY });
  });
  M.text(g, "semitones", LP.cx, 824, { size: 22, color: GREY });
  g.restore();
}
function s9Panel(g, s, t) {
  const lt = t - s.a; g.save(); clipLeft(g);
  const GY = 640; g.fillStyle = "rgba(255,255,255,0.16)"; g.fillRect(268, GY + 24, 404, 3);
  const bez = (p0, c, p1, u) => (1 - u) * (1 - u) * p0 + 2 * u * (1 - u) * c + u * u * p1;
  let x = 300, y = 560, sx = 1, sy = 1;
  if (lt >= G_THROW && lt < G_B1) { const u = u01(lt, G_THROW, G_B1); x = lerp(300, 470, u); y = bez(560, 160, GY, u); }
  else if (lt >= G_B1 && lt < G_B2) { const u = u01(lt, G_B1, G_B2); x = lerp(470, 560, u); y = bez(GY, 520, GY, u); }
  else if (lt >= G_B2) { x = lerp(560, 600, oc(u01(lt, G_B2, G_REST))); y = GY; }
  for (const b of [G_B1, G_B2]) { const d = lt - b; if (d >= 0 && d < 0.1) { const q = Math.sin(Math.PI * d / 0.1); sx = 1 + 0.25 * q; sy = 1 - 0.25 * q; }
    if (d >= 0 && d < 0.35) { g.save(); g.globalAlpha *= 0.5 * (1 - d / 0.35); g.beginPath(); g.ellipse(b === G_B1 ? 470 : 560, GY + 24, 20 + d * 120, 5 + d * 14, 0, 0, Math.PI * 2); g.strokeStyle = "#fff"; g.lineWidth = 3; g.stroke(); g.restore(); } }
  if (lt < G_BLAST) {
    // fuse: a swell + ring on every tick, ticks closer and closer
    let sw = 0; FUSE.forEach((f, k) => { const d = lt - G_FUSE - f; if (d >= 0) { sw = Math.max(sw, Math.exp(-d / 0.05)); if (d < 0.3) M.ring(g, x, y, 24 + d * 140, { lw: 4, color: SFXC, alpha: 0.65 * (1 - d / 0.3) }); } });
    const heat = u01(lt, G_FUSE, G_BLAST);
    if (heat > 0) M.glow(g, x, y, 40 + 30 * heat, SFXC, 0.25 + 0.4 * heat);
    const spin = Math.min(lt, G_REST) * 12, sc = 1 + 0.16 * sw;
    g.save(); g.translate(x, y + 22 * (1 - sy)); g.scale(sx * sc, sy * sc); g.rotate(spin);
    M.dot(g, 0, 0, 24, SFXC); M.dot(g, 0, 6, 18, M.shade(SFXC, -0.12)); fillR(g, -9, -34, 18, 14, 4, GW); M.dot(g, -8, -9, 6, "#fff", 0.6);
    g.restore();
  } else {
    const d = lt - G_BLAST, fade = 1 - u01(lt, 3.9, 4.4);
    M.glow(g, x, y, 160, SFXC, 0.7 * Math.max(0, 1 - d / 0.3));
    M.ring(g, x, y, 30 + 120 * oc(clamp(d / 0.4, 0, 1)), { lw: 7, color: "#fff", alpha: 0.7 * (1 - clamp(d / 0.4, 0, 1)) });
    M.inkSplat(g, x - 20, GY + 6, 105, SFXC, { seed: 19, grow: K.land(d, K.Presets.Splat, 1).s, alpha: fade, drops: 7, squash: 0.45 });
    M.burst(g, t, s.a + G_BLAST, x, y, { n: 14, speed: 460, life: 0.4, size: 8, color: SFXC, seed: 44, gravity: 700, spread: 2.2 });
  }
  g.restore();
  keyHint(g, "G", "throw", lt >= G_THROW - 0.08 && lt < G_THROW + 0.08 ? 1 : 0, 380, 800);
}

// ---------- the overview and the recap ----------
const TILES = [
  ["ak", "Ink AK", "'Pop Airy 8'"], ["burst", "Burst Rifle", "'Pop Airy 8'"], ["pistol", "Pistol", "'Suction Pop 6'"],
  ["shotgun", "Shotgun", "'Suction Pop 6'"], ["sniper", "Sniper", "'Water Hose Gun'"], ["rpg", "RPG", "'Whoosh Rising'"],
];
function overview(g, s, t, al) {
  const lt = t - s.a;
  g.save(); g.globalAlpha *= al;
  header(g, s, 1);
  const w1 = chip(g, "TODAY", 240, 300, { fill: GREY, size: 24, h: 42, align: "left" });
  M.text(g, "6 guns share 4 library samples", 240 + w1 + 18, 301, { size: 28, align: "left", color: GREY, font: M.BODY, weight: 700 });
  const TW = 223, TG = 20, ty = 340, th = 270;
  TILES.forEach(([gun, name, smp], i) => {
    const x = 240 + i * (TW + TG), u = oc(u01(lt, 0.1 + i * 0.07, 0.4 + i * 0.07)), lit = u01(lt, 1.55 + i * 0.09, 1.75 + i * 0.09);
    g.save(); g.globalAlpha *= u; g.translate(0, (1 - u) * 24);
    M.panel(g, x, ty, TW, th, { r: 18, fill: "rgba(255,255,255,0.05)", line: lit > 0 ? M.hexA(LIME, 0.25 + 0.75 * lit) : "rgba(255,255,255,0.10)", lw: lit > 0 ? 3 : 2 });
    drawGun(g, gun, x + TW / 2, ty + 100, GTILE[gun], { rot: -0.04, fired: false });
    M.text(g, name, x + TW / 2, ty + 192, { size: 28 });
    M.text(g, smp, x + TW / 2, ty + 234, { size: 24, color: GREY, font: M.BODY, weight: 700, maxW: TW - 20 });
    g.restore();
  });
  // brackets under the guns that share a sample
  [[0, 1, "same sample"], [2, 3, "same sample, lower pitch"]].forEach(([a, b, lab], j) => {
    const u = oc(u01(lt, 0.75 + j * 0.15, 1.05 + j * 0.15)); if (u <= 0) return;
    const xa = 240 + a * (TW + TG) + TW / 2, xb = 240 + b * (TW + TG) + TW / 2, y = 640;
    g.save(); g.globalAlpha *= u; g.strokeStyle = GREY; g.lineWidth = 4; g.lineCap = "round";
    g.beginPath(); g.moveTo(xa, y - 16); g.lineTo(xa, y); g.lineTo(lerp(xa, xb, u), y); if (u >= 1) g.lineTo(xb, y - 16); g.stroke(); g.restore();
    M.text(g, lab, (xa + xb) / 2, y + 34, { size: 24, color: GREY, font: M.BODY, weight: 700, alpha: u });
  });
  const pa = u01(lt, 1.45, 1.75);
  const w2 = chip(g, "PLANNED", 240, 770, { fill: LIME, size: 24, h: 42, align: "left", alpha: pa });
  M.text(g, "Each gun gets its own shot and equip sound", 240 + w2 + 18, 771, { size: 28, align: "left", color: "#fff", font: M.BODY, weight: 700, alpha: pa });
  g.restore();
}
const RECAP = [
  ["S1", "Each gun sounds like itself", "AK · Burst Rifle · Pistol · Shotgun · Sniper · RPG"],
  ["S18", "Reloads per gun class", "own start + end, teammates heard from their side"],
  ["S17", "Zoom, top-up, dry fire", "zoom swish, top-up trickle, empty click"],
  ["S2", "Hit, headshot, splat + combo", "the tick climbs 1.5 semitones a hit"],
  ["S9", "Grenade you can hear", "throw, bounce, soft fuse, blast"],
];
function recap(g, s, t, al) {
  const lt = t - s.a;
  g.save(); g.globalAlpha *= al;
  header(g, { id: "SFX", title: "Weapon sounds", mode: "5 plan items in this video" }, 1);
  RECAP.forEach(([id, title, sub], i) => {
    const u = oc(u01(lt, 0.05 + i * 0.08, 0.35 + i * 0.08)), y = 320 + i * 82;
    g.save(); g.globalAlpha *= u; g.translate((1 - u) * 30, 0);
    chip(g, id, 300, y, { fill: SFXC, size: 26, h: 46, align: "center" });
    M.text(g, title, 380, y + 1, { size: 36, align: "left" });
    g.font = `36px ${M.FONT}`; const w = g.measureText(title).width;
    M.text(g, sub, 380 + w + 24, y + 4, { size: 26, align: "left", color: GREY, font: M.BODY, weight: 700 });
    g.restore();
  });
  const pa = u01(lt, 0.5, 0.8);
  const w2 = chip(g, "D23", 240, 790, { fill: LIME, size: 24, h: 42, align: "left", alpha: pa });
  M.text(g, "Direction: a punchy body + a wet ink tail · these are synth placeholders, not final audio", 240 + w2 + 18, 791, { size: 26, align: "left", color: "#fff", font: M.BODY, weight: 700, alpha: pa, maxW: 1440 - w2 - 18 });
  g.restore();
}

// ---------- top: group tabs + now-playing pill ----------
const TABS = [["S1", "Guns"], ["S18", "Reloads"], ["S17", "Zoom + top-up"], ["S2", "Hits"], ["S9", "Grenade"]];
function tabs(g, t) {
  const cur = segAt(t); if (!cur || t < 2.4) return; const al = u01(t, 2.5, 2.9);
  g.save(); g.globalAlpha *= al; g.font = `22px ${M.FONT}`;
  const ws = TABS.map(([id, n]) => g.measureText(`${id}  ${n}`).width + 28), tot = ws.reduce((a, b) => a + b, 0) + 10 * (TABS.length - 1);
  let x = 900 - tot / 2;
  TABS.forEach(([id, n], i) => {
    const on = cur.group === i, done = cur.group > i;
    M.rrect(g, x, 24, ws[i], 40, 12); g.fillStyle = on ? SFXC : done ? M.hexA(LIME, 0.16) : "rgba(255,255,255,0.07)"; g.fill();
    M.text(g, `${id}  ${n}`, x + ws[i] / 2, 45, { size: 22, color: on ? C.ink : done ? LIME : GREY });
    x += ws[i] + 10;
  });
  g.restore();
}
function nowPlaying(g, t) {
  let i = -1; for (let k = 0; k < RUNS.length; k++) if (RUNS[k].hits[0] <= t) i = k; if (i < 0) return;
  const r = RUNS[i], next = RUNS[i + 1], end = r.hits[r.hits.length - 1];
  const hit = r.hits.filter((h) => h <= t).pop(), dt = t - hit;
  let a = clamp((t - r.hits[0]) / 0.08, 0, 1) * (1 - u01(t, end + 0.9, end + 1.2));
  if (next) a *= 1 - u01(t, next.hits[0] - 0.06, next.hits[0]);
  if (a <= 0) return;
  const x = W - 520, y = 70, col = SFXC;
  g.save(); g.globalAlpha = a; M.panel(g, x, y, 460, 64, { r: 32, fill: "rgba(12,14,30,0.85)", line: M.hexA(col, 0.7), lw: 3 });
  g.fillStyle = col; g.beginPath(); g.moveTo(x + 26, y + 24); g.lineTo(x + 38, y + 24); g.lineTo(x + 52, y + 12); g.lineTo(x + 52, y + 52); g.lineTo(x + 38, y + 40); g.lineTo(x + 26, y + 40); g.closePath(); g.fill();
  for (let k = 0; k < 14; k++) { const e = Math.exp(-dt * 3.5) * (0.35 + 0.65 * Math.abs(Math.sin(dt * 22 + k * 1.7))); const hh = 8 + 40 * e; M.rrect(g, x + 70 + k * 9, y + 32 - hh / 2, 5, hh, 2.5); g.fill(); }
  M.text(g, r.name, x + 205, y + 33, { size: 26, align: "left", maxW: 240 });
  g.restore();
}
function titleExtra(g, t) {
  const dur = 2.2; if (t > dur + 0.5) return;
  const inU = oc(u01(t, 0, 0.45)), a = 1 - u01(t, dur, dur + 0.45); if (a <= 0) return;
  const y = H / 2 - 40 + (1 - inU) * 40;
  M.text(g, "Synthesized placeholders that show the intent, not final audio", W / 2 - 418, y + 102, { size: 26, align: "left", color: SFXC, font: M.BODY, weight: 800, alpha: a });
  g.save(); g.globalAlpha = a; const sx = W / 2 - 416, sy = y + 160;
  g.fillStyle = "#fff"; g.beginPath(); g.moveTo(sx, sy - 8); g.lineTo(sx + 10, sy - 8); g.lineTo(sx + 22, sy - 18); g.lineTo(sx + 22, sy + 18); g.lineTo(sx + 10, sy + 8); g.lineTo(sx, sy + 8); g.closePath(); g.fill();
  for (const r of [12, 22]) M.ring(g, sx + 22, sy, r, { lw: 3, color: "#fff", from: Math.PI * 0.25, to: Math.PI * 0.75 });
  M.text(g, "Sound on: this video is all about the sound", sx + 56, sy + 1, { size: 26, align: "left", font: M.BODY, weight: 700 });
  g.restore();
}

// ---------- scene ----------
M.scene("sfx_guns", DUR, (t, g, o) => {
  stage(g, t);
  if (t >= 2.45) {
    const L = K.land(t - 2.5, K.Presets.Panel, 1);
    g.save(); g.translate(960, 510); g.scale(L.s, L.s); g.translate(-960, -510); g.globalAlpha = L.a;
    M.panel(g, CARD.x, CARD.y, CARD.w, CARD.h, { r: 28, fill: "rgba(14,16,34,0.9)", line: "rgba(255,255,255,0.12)", lw: 2 });
    g.fillStyle = "rgba(255,255,255,0.10)"; g.fillRect(240, 252, 1440, 2);
    for (const s of SEGS) {
      if (t < s.a - 0.01 || t > s.b + 0.01) continue;
      const al = segAlpha(s, t); if (al <= 0) continue;
      if (s.key === "ov") { overview(g, s, t, al); continue; }
      if (s.key === "recap") { recap(g, s, t, al); continue; }
      header(g, s, al); todayPlan(g, s, t, al); waveBox(g, s, t, al);
      g.save(); g.globalAlpha *= al; leftBox(g);
      if (s.key === "gun") gunPanel(g, s, t);
      else if (s.key === "reload") reloadPanel(g, s, t);
      else if (s.key === "s17") s17Panel(g, s, t);
      else if (s.key === "s2") s2Panel(g, s, t);
      else if (s.key === "s9") s9Panel(g, s, t);
      g.restore();
    }
    g.restore();
  }
  tabs(g, t);
  nowPlaying(g, t);
  M.mockBadge(g, "SFX");
  M.captions(g, t, CAPS, o.captions);
  M.titleCard(g, t, { cat: "SFX", title: "Weapon sounds", sub: "Every gun sounds like itself — placeholder synth mock-ups" });
  titleExtra(g, t);
}, { cues: CUES });
