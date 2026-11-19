// top3.js — the Top 3 show mock-up: the demos behind the plan videos (tools/record.mjs steps window.__mk.run(t) frame by
// frame). The 3-D world is Tidewater (stage3d.js); the plates are the Figma Top3 frame (plates.js); captions name the plan
// items (PLAN.md ids). Every demo is a pure function of t.
import * as S from "./stage3d.js";
import { Plate, TIERS } from "./plates.js";
import { showState } from "./poses.js";
import * as CAP from "./captions.js";
import { Wipe, Keepers, NextCard, Pins, FormGizmo } from "./extras.js";
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const lerp3 = (a, b, u) => [lerp(a[0], b[0], u), lerp(a[1], b[1], u), lerp(a[2], b[2], u)];
const outCubic = (u) => 1 - Math.pow(1 - clamp(u, 0, 1), 3);
const inOutCubic = (u) => { u = clamp(u, 0, 1); return u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2; };
const smooth = (u) => { u = clamp(u, 0, 1); return u * u * (3 - 2 * u); };

// ------------------------------------------------------------------ Tidewater announce spots (PLAN §9; mirrored on Bravo)
// pos = 1st's feet on the floor, yaw = the way the three face (toward the camera; 0 = +Z, toward Bravo)
export const SPOTS = {
  wall: { id: "AlphaStage", name: "Alpha stage (INKWAVE wall)", pos: [0, 7.75, -133], yaw: 0 },
  kraken: { id: "AlphaKraken", name: "Kraken containers", pos: [-52, 0, -104], yaw: 90 },
  kiosk: { id: "AlphaKiosk", name: "Tide Snacks kiosk", pos: [40, 0, -112], yaw: -90 },
  palms: { id: "AlphaPalm", name: "Palm planter", pos: [22, 0, -50], yaw: -60 },
  tower: { id: "Tower", name: "Centre tower", pos: [0, 9.75, -9], yaw: 180 },
};
const mirror = (s, id, name) => ({ id, name, pos: [-s.pos[0], s.pos[1], -s.pos[2]], yaw: s.yaw + 180 });
SPOTS.bwall = mirror(SPOTS.wall, "BravoStage", "Bravo stage"); SPOTS.bkraken = mirror(SPOTS.kraken, "BravoKraken", "Kraken (Bravo)");
SPOTS.bkiosk = mirror(SPOTS.kiosk, "BravoKiosk", "Snack kiosk (Bravo)"); SPOTS.bpalms = mirror(SPOTS.palms, "BravoPalm", "Palm (Bravo)");

const ui = document.getElementById("ui");
let plates = [], puppets = [], landings = [], verLabel = null, wipe = null, keepers = null, next = null, pins = null, gizmo = null, notes = [];

function clearUi() { ui.innerHTML = ""; plates = []; verLabel = null; wipe = null; keepers = null; next = null; pins = null; notes = []; }
function makePlates(rows) {
  plates = rows.map((r) => { const p = new Plate(ui, r.rank); p.setData(r); return p; });
}
function makeVersion() {
  verLabel = document.createElement("div"); verLabel.className = "f"; ui.appendChild(verLabel);
  Object.assign(verLabel.style, { position: "absolute", left: "0px", width: "1920px", top: "1016px", textAlign: "center", fontSize: "18.6px", color: "rgba(0,0,0,0.38)" });
  verLabel.textContent = "v12544 (BETA) • United States • 31ms";
}
function makePuppets(list) { for (const p of puppets) { S.scene.remove(p.body.root); } puppets = list.map((o) => new S.Puppet(o)); }
function note(text, x, y, color = "#ffcf3a", w) {
  const n = document.createElement("div"); n.className = "tag f"; n.style.setProperty("--c", color); n.innerHTML = text; ui.appendChild(n);
  Object.assign(n.style, { left: x + "px", top: y + "px", opacity: 0 }); if (w) n.style.width = w + "px"; notes.push(n); return n;
}
function showNote(n, t, a, b) { const k = clamp((t - a) / 0.2, 0, 1) * (1 - clamp((t - b) / 0.25, 0, 1)); n.style.opacity = k.toFixed(3); n.style.transform = `translateY(${lerp(10, 0, outCubic((t - a) / 0.3)).toFixed(1)}px)`; }

// the demo players (stand-ins; the game reads MatchResults.Showcase: Kills = this match's splats, WeaponId = the gun with the
// most splats this match, Skin; + the new Lifetime field). Tiers are the real ItemCatalog RARITY ones.
export const ROWS = [
  { rank: 1, place: "1st", metal: "gold", name: "LIAMBORN", splats: 137, lifetime: 36203, weapon: "Ink Sniper", tier: "Epic", gun: "InkSniper", ink: "#a2f00c", look: 0 },
  { rank: 2, place: "2nd", metal: "silver", name: "NightCode", splats: 118, lifetime: 12940, weapon: "Ink Shotgun", tier: "Rare", gun: "InkShotgun", ink: "#fd3ae4", look: 1 },
  { rank: 3, place: "3rd", metal: "bronze", name: "Milkyway", splats: 96, lifetime: 8411, weapon: "Ink AK", tier: "Common", gun: "InkAK", ink: "#a2f00c", look: 2 },
];
// the rank clips: 1st Cheer then Victory (KidPoser has both), 2nd the gun Inspect flourish, 3rd Wave (the B-wheel emote)
const RANK_CLIP = { 1: "champion", 2: "twirl", 3: "wave" };
const FIGMA_AT = { 1: [790 + 183.6, 791 + 40], 2: [1277 + 183.6, 669 + 40], 3: [303 + 183.6, 669 + 40] };
// 1- and 2-player layouts (PLAN D15): 1 = centred; 2 = split round the centre, the 1st in front
const LAYOUT = { 3: [FIGMA_AT[1], FIGMA_AT[2], FIGMA_AT[3]], 2: [[730, 831], [1190, 709]], 1: [[960, 831]] };
// a full-screen still (today's screens) and a cover card (RETURNING TO LOBBY on match servers)
function still(src) {
  const i = document.createElement("img"); i.src = src; ui.appendChild(i);
  Object.assign(i.style, { position: "absolute", left: "0px", top: "0px", width: "1920px", height: "1080px", opacity: 0 }); return i;
}
function returnCover() {
  const d = document.createElement("div"); d.className = "f"; ui.appendChild(d);
  Object.assign(d.style, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px", background: "#a2f00c", opacity: 0 });
  const t = document.createElement("div"); t.textContent = "RETURNING TO LOBBY"; d.appendChild(t);
  Object.assign(t.style, { position: "absolute", left: 0, width: "1920px", top: "490px", textAlign: "center", fontSize: "80px", color: "#fff", WebkitTextStroke: "10px #0a0a12", paintOrder: "stroke fill" });
  return d;
}

// ------------------------------------------------------------------ the show (shared by several demos)
// o: { spot, rows, t0, push0, push1, land: {rank: τ}, keep: τ (XP + LOBBY), exit: τ, wipe: {cover, open} (τ), nextAt: τ,
//      cam(τ, c) → camera override, back/up/orbit/fov0/pitch0 (the fly-in start), count, tierFx, layout }
function showSetup(o) {
  S.clearFx(); landings = []; clearUi(); S.setViewport(o.viewport || null);
  makePuppets(o.rows.map((r) => ({ ink: r.ink, gun: r.gun, look: r.look })));
  makePlates(o.rows); makeVersion();
  if (o.keep !== undefined) keepers = new Keepers(ui);
  if (o.wipe) wipe = new Wipe(ui, o.wipeColor || "#a2f00c");
  if (o.nextAt !== undefined) next = new NextCard(ui);
  const pts = points(o);
  pts.forEach((p, i) => landings.push(new S.LandingFx(p, o.rows[i].ink, o.land[o.rows[i].rank], { big: o.rows[i].rank === 1, seed: 11 + i * 7 })));
  o._pts = pts;
}
function points(o) { const n = o.rows.length; return S.standPointsAt(o.spot, (o.layout || LAYOUT)[n]); }
function showFrame(t, o) {
  const tau = t - (o.t0 || 0); const spot = o.spot; const pts = o._pts;
  const camK = inOutCubic((tau - o.push0) / (o.push1 - o.push0));
  const drift = Math.max(0, tau - o.push1);
  let c = S.spotCamera(spot, { back: lerp(o.back ?? 14, 0, camK), up: lerp(o.up ?? 5, 0, camK), orbit: lerp(o.orbit ?? -12, 0, camK) + 2.2 * Math.sin(drift * 0.35),
    fov: lerp(o.fov0 ?? 56, S.CAMERA.fov, camK), pitchAdd: lerp(o.pitch0 ?? 6, 0, camK) });
  const firstLand = o.land[1] ?? 99;
  const sh = tau - firstLand; if (sh > 0 && sh < 0.35 && !o.noShake) { const k = (1 - sh / 0.35) * 0.35; c.pos = [c.pos[0] + Math.sin(sh * 90) * k, c.pos[1] + Math.cos(sh * 70) * k, c.pos[2]]; }
  if (o.cam) c = o.cam(tau, c, o) || c;
  S.setCamera(c);
  const camG = c.pos;
  puppets.forEach((p, i) => {
    const rank = o.rows[i].rank; const at = pts[i];
    const ss = showState(tau, { landT: o.land[rank], clip: o.clips?.[rank] || RANK_CLIP[rank], phase: rank * 1.7 });
    const endCam = S.spotCamera(spot).pos;
    const yaw = Math.atan2(endCam[0] - at[0], endCam[2] - at[2]) * 180 / Math.PI + 180;
    const fallY = ss.fall !== undefined ? 34 * (1 - ss.fall * ss.fall) : 0;
    p.set({ ...ss, pos: [at[0], at[1] + fallY, at[2]], yaw });
  });
  landings.forEach((L) => L.set(tau));
  S.inkUpdate(tau);
  S.render();
  const [, , , vh] = S.viewport(); const uiScale = o.uiScale ?? vh / 1080;
  plates.forEach((pl, i) => {
    const rank = o.rows[i].rank; const scr = S.project(pts[i]);
    pl.update({ at: [scr[0], scr[1]], t: tau - (o.land[rank] + 0.05), exitT: o.exit !== undefined ? tau - o.exit : undefined, count: o.count, tierFx: o.tierFx, scale: uiScale });
    if (o.platesOff) pl.e.style.opacity = 0;
  });
  if (verLabel) verLabel.style.opacity = o.version === false ? 0 : 1;
  if (keepers) keepers.set(tau, o.keep, o.exit);
  if (wipe) wipe.set(tau, o.wipe);
  if (next) next.set(tau, o.nextAt);
}
function showDemo(name, dur, o, extra = {}) {
  demo(name, dur, { setup() { showSetup(o); extra.setup && extra.setup(o); }, frame(t) { showFrame(t, o); extra.frame && extra.frame(t, o); }, captions: extra.captions, title: extra.title, badge: extra.badge });
}

// ------------------------------------------------------------------ demos
const DEMOS = {};
function demo(name, dur, def) { DEMOS[name] = { name, dur, ...def }; }
// The live slot (code_map A2): wipe 3 covers at T 12.70, the part is revealed at T 14.10 (τ = 0 here), LOBBY + the XP strip
// at τ 1.2 (ButtonsAt, as today), the vote takes over at T 20.35 (τ 6.25) on lobby servers; match servers cover with
// RETURNING TO LOBBY at T 18.75 (τ 4.65).
const SLOT = { push0: 0, push1: 1.6, land: { 3: 0.6, 2: 1.3, 1: 2.0 }, keep: 1.2, exit: 6.0, nextAt: 6.25 };

// 1. THE SHOW: the new last part of the match end, from the bars to the vote
const SHOW = { ...SLOT, spot: SPOTS.wall, rows: ROWS, t0: 4.4, wipe: { cover: -1.4, open: 0.0 } };
showDemo("show", 11.6, SHOW, {
  title: { cat: "SHOW", title: "Top 3 — the new last part of the match end", sub: "Replaces today's top-5 line-up. The MVP shot and the team bars still play first, unchanged.", dur: 2.2 },
  setup(o) { o._bars = still("art/today_bars.jpg"); ui.insertBefore(o._bars, ui.firstChild); },
  frame(t, o) { o._bars.style.opacity = t < 4.4 - 1.05 ? 1 : 0; },
  captions: [
    { a: 2.4, b: 3.3, id: "S1", cat: "TODAY", w: 680, title: "…the team bars end (unchanged)", line: "wipe 3 covers at T 12.7 s, as today" },
    { a: 4.4, b: 5.6, id: "S2 · C1", cat: "SHOW", w: 680, title: "It opens on a random spot of the map", line: "T 14.1 s · the camera pushes in over 1.6 s" },
    { a: 5.6, b: 6.7, id: "A1 · F1", cat: "PLAYERS", w: 680, title: "3rd → 2nd → 1st drop in, 0.7 s apart", line: "each plate splats on as its player lands; LOBBY + XP come at +1.2 s as today" },
    { a: 6.7, b: 7.8, id: "F5 · F6 · R1", cat: "DATA", w: 680, title: "Splatters count up · Lifetime +137", line: "“Using” in the gun's rarity: Ink Sniper = Epic (purple, sparkles)" },
    { a: 7.8, b: 9.9, id: "A4–A6 · F9", cat: "PLAYERS", w: 680, title: "Celebrations, then the idle", line: "1st Cheer → Victory · 2nd gun twirl · 3rd Wave · plates breathe, glints, a 1st glow" },
    { a: 9.9, b: 11.5, id: "S3", cat: "SHOW", w: 680, title: "At T 20.35 s the vote takes over", line: "lobby servers (unchanged); match servers cover at 18.75 s (§10)" },
  ],
});

// 2. THE PLATE, step by step (the Figma background, the 1st plate at 2x, then all three at 1x)
function plateDemo(name, dur, o) {
  demo(name, dur, {
    setup() { S.setViewport(null); figmaBg(true); clearUi(); makePlates(o.rows); makeVersion(); o.setup && o.setup.call(this); },
    frame(t) { o.frame.call(this, t); },
    leave() { figmaBg(false); }, captions: o.captions, title: o.title, badge: o.badge,
  });
}
function figmaBg(on) {
  let bg = document.getElementById("figbg");
  if (!bg) { bg = document.createElement("img"); bg.id = "figbg"; bg.src = "art/figma_bg.png"; Object.assign(bg.style, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px" }); document.getElementById("stage").insertBefore(bg, document.getElementById("ui")); }
  bg.style.display = on ? "block" : "none"; document.getElementById("gl").style.display = on ? "none" : "block";
}
const FIGMA_ROWS = [1, 2, 3].map((r) => ({ rank: r, place: ["1st", "2nd", "3rd"][r - 1], metal: ["gold", "silver", "bronze"][r - 1], name: "LIAMBORN", splats: 137, lifetime: 36203, weapon: "InkBlaster", tier: "Common" }));
demo("figma", 4, { setup() { figmaBg(true); clearUi(); makePlates(FIGMA_ROWS); makeVersion(); }, frame(t) { plates.forEach((p, i) => p.update({ at: FIGMA_AT[i + 1], t: t + 0.0001 })); }, leave() { figmaBg(false); } });

const ZOOM = 2.05, ZC = [960, 470];
plateDemo("plate", 15.5, {
  rows: [{ ...FIGMA_ROWS[0], weapon: "Ink Sniper", tier: "Epic" }, FIGMA_ROWS[1], FIGMA_ROWS[2]],
  title: { cat: "PLATE", title: "The plate, step by step", sub: "Figma Top3 \u203a 1st Place at 2\u00d7 on the frame's own background, then all three at 1\u00d7.", dur: 2.2 },
  frame(t) {
    const a = t - 2.6;
    if (t < 10.2) {
      plates[0].update({ at: [ZC[0], ZC[1] - 40 * (ZOOM - 1)], t: a, scale: ZOOM, exitT: t > 9.2 ? t - 9.2 : undefined });
      plates[1].update({ at: FIGMA_AT[2], t: -1 }); plates[2].update({ at: FIGMA_AT[3], t: -1 });
      verLabel.style.opacity = 0;
    } else {
      const b = t - 10.4; verLabel.style.opacity = 1;
      plates[2].update({ at: FIGMA_AT[3], t: b }); plates[1].update({ at: FIGMA_AT[2], t: b - 0.7 }); plates[0].update({ at: FIGMA_AT[1], t: b - 1.4 });
    }
  },
  captions: [
    { a: 2.6, b: 3.5, id: "F1", cat: "PLATE", title: "The goo plate splats on", line: "InkSplat \u201cSplat\u201d at the ink look's \u00bc speed: 0.2\u00d7 \u2192 1.12\u00d7 \u2192 1, a small turn" },
    { a: 3.5, b: 4.3, id: "F2", cat: "PLATE", title: "Its five droplets fly out", line: "from under the plate to the spots the frame draws them (no drips)" },
    { a: 4.3, b: 5.1, id: "F3 \u00b7 F4", cat: "PLATE", title: "1st stamps in with a metal shine; the name slides in", line: "gold 1st \u00b7 silver 2nd \u00b7 bronze 3rd, as drawn" },
    { a: 5.1, b: 6.1, id: "F5 \u00b7 F6", cat: "DATA", title: "The lines drop in and count up", line: "137 Splatters (0 \u2192 137) \u00b7 Lifetime 36,066 \u2192 36,203 with a +137 pop" },
    { a: 6.1, b: 7.2, id: "F7", cat: "RARITY", title: "Using: the gun in its rarity colour", line: "it stamps in; Rare and up get a shine, Epic and up sparkles + a shimmer every 3 s" },
    { a: 7.2, b: 9.1, id: "F9 \u00b7 F10", cat: "PLATE", title: "Idle: jelly breathing and a gloss glint", line: "\u00b11.1 % squash at 0.8 /s, the droplets bob, a glint every 4 s; the 1st has a soft gold glow" },
    { a: 9.15, b: 10.2, id: "F11", cat: "PLATE", title: "Out: the plates dry away", line: "a little shrink and fade (InkSplat dry) just before the vote" },
    { a: 10.4, b: 13.4, id: "F12", cat: "PLATE", title: "All three, in landing order: 3rd \u2192 2nd \u2192 1st", line: "0.7 s apart, each 0.05 s after its player lands (the Figma frame at 1\u00d7)" },
  ],
});

// 3. RARITY: the Using line per tier (ItemRarity's five tiers + a skin)
const TIER_LIST = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Legendary"];
const TIER_GUNS = ["Ink Pistol", "Ink Burst Rifle", "Ink Shotgun", "Ink Sniper", "Ink RPG", "Koi Ink AK"];
const TIER_TAGS = ["COMMON \u00b7 Pistol, AK", "UNCOMMON \u00b7 Burst Rifle", "RARE \u00b7 Shotgun", "EPIC \u00b7 Sniper", "LEGENDARY \u00b7 RPG", "SKIN Koi \u00b7 LEGENDARY (gun: Common)"];
const TIER_AT = TIER_LIST.map((_, i) => [367 + (i % 3) * 593, 190 + Math.floor(i / 3) * 400]);
plateDemo("rarity", 13.5, {
  rows: TIER_LIST.map((tier, i) => ({ rank: 1 + (i % 3), place: ["1st", "2nd", "3rd"][i % 3], metal: ["gold", "silver", "bronze"][i % 3], name: "LIAMBORN", splats: 137, lifetime: 36203, weapon: TIER_GUNS[i], tier })),
  title: { cat: "RARITY", title: "\u201cUsing\u201d shows the gun's rarity", sub: "The tier and its colours come from ItemRarity (ItemCatalog RARITY, the HUD's tiers). A skin uses the skin's tier.", dur: 2.2 },
  setup() { TIER_LIST.forEach((tier, i) => { const n = note(TIER_TAGS[i], TIER_AT[i][0] - 160, TIER_AT[i][1] + 196, (TIERS[tier].color)); n.style.width = "292px"; n.style.textAlign = "center"; n.style.fontSize = "19px"; }); },
  frame(t) {
    plates.forEach((p, i) => p.update({ at: TIER_AT[i], t: t - 2.5 - i * 0.55 - (i === 5 ? 4.6 : 0) }));
    notes.forEach((n, i) => showNote(n, t, 3.3 + i * 0.55 + (i === 5 ? 4.6 : 0), 99));
    verLabel.style.opacity = 0;
  },
  captions: [
    { a: 2.5, b: 4.4, id: "R1", cat: "RARITY", title: "Common and Uncommon: the colour only", line: "Common keeps the frame's white \u2192 grey; Uncommon green", bottom: true },
    { a: 4.4, b: 5.7, id: "R2", cat: "RARITY", title: "Rare: blue + one shine as it lands", line: "a soft glow in the tier's colour", bottom: true },
    { a: 5.7, b: 9.7, id: "R3", cat: "RARITY", title: "Epic and Legendary: shine + sparkles + glow", line: "the shimmer comes back every 3 s while the plates are up (the WeaponSlots cards' rule)", bottom: true },
    { a: 9.7, b: 13.4, id: "R4", cat: "RARITY", title: "A skin shows its own name and tier", line: "Koi on the Ink AK is Legendary, so \u201cKoi Ink AK\u201d is gold though the AK is Common (D9)", bottom: true },
  ],
});

// 4. A RANDOM PLACE ON THE MAP (top-down pins, the pick, the fly-down, a tour of the spots)
const TOUR = ["kraken", "kiosk", "tower", "bwall", "bkraken"];
const PIN_ORDER = ["wall", "kraken", "kiosk", "palms", "tower", "bwall", "bkraken", "bkiosk", "bpalms"];
const PICK = "palms", LAST = "kraken";
const TOP = { pos: [0, 330, 0], yaw: -90, pitch: -90, fov: 40 };
demo("spots", 21.5, {
  title: { cat: "MAP", title: "A random place on the map", sub: "Each map lists its announce spots; the server picks one at random every match and skips the last one.", dur: 2.2 },
  setup() {
    S.clearFx(); landings = []; clearUi(); S.setViewport(null);
    makePuppets(ROWS.map((r) => ({ ink: r.ink, gun: r.gun, look: r.look }))); makePlates(ROWS); makeVersion();
    pins = new Pins(ui); this._pins = PIN_ORDER.map((k) => pins.add(SPOTS[k].name, k === LAST ? "#8f97ad" : "#ffcf3a"));
    this._fg = new FormGizmo(ui); this._spotKey = null;
    this._notes = { last: note("last match's spot \u2014 skipped", 0, 0, "#8f97ad") };
  },
  frame(t) {
    const topEnd = 8.2, fly = 1.6;
    S.scene.fog.near = t < topEnd + fly * 0.6 ? 2000 : 260;
    if (t < topEnd + fly) {
      const spot = SPOTS[PICK];
      const end = S.spotCamera(spot, { back: 14, up: 5, orbit: -12, fov: 56, pitchAdd: 6 });
      const k = smooth((t - topEnd) / fly);
      const c = t < topEnd ? TOP : { pos: lerp3(TOP.pos, end.pos, k), yaw: lerp(TOP.yaw, end.yaw, k), pitch: lerp(TOP.pitch, end.pitch, k * k), fov: lerp(TOP.fov, end.fov, k) };
      S.setCamera(c);
      puppets.forEach((p) => p.set({ hidden: true }));
      S.inkUpdate(0); S.render();
      { const sp = S.standPoints(spot); const pp = [sp.first, sp.second, sp.third].map((q) => S.project(q)); const cc = S.project(S.spotCamera(spot).pos);
        this._fg.set(pp, cc, clamp((t - (topEnd - 1.3)) / 0.3, 0, 1) * (1 - clamp((t - topEnd - fly * 0.7) / 0.3, 0, 1))); }
      const R0 = 4.0, R1 = 6.9; const order = PIN_ORDER.filter((q) => q !== LAST);
      let lit = -1; if (t > R0) { const u = clamp((t - R0) / (R1 - R0), 0, 1); const steps = Math.floor(22 * (1 - Math.pow(1 - u, 2.2))); lit = (steps + order.indexOf(PICK) - (22 % order.length) + order.length * 10) % order.length; if (u >= 1) lit = order.indexOf(PICK); }
      PIN_ORDER.forEach((q, i) => {
        const it = this._pins[i]; const sp = SPOTS[q]; const scr = S.project([sp.pos[0], sp.pos[1], sp.pos[2]]);
        const a = clamp((t - 2.5 - i * 0.12) / 0.2, 0, 1) * (t < topEnd ? 1 : 1 - k * 3);
        it.p.style.left = scr[0] + "px"; it.p.style.top = scr[1] + "px"; it.p.style.opacity = Math.max(0, a);
        const on = lit >= 0 && order[lit] === q;
        it.ring.style.opacity = on ? 1 : 0; it.dot.style.transform = `scale(${on ? 1.25 : 1})`;
        if (q === LAST) { this._notes.last.style.left = scr[0] + 30 + "px"; this._notes.last.style.top = scr[1] + 18 + "px"; }
      });
      showNote(this._notes.last, t, 3.4, topEnd);
      plates.forEach((p) => p.update({ at: [0, 0], t: -1 }));
      verLabel.style.opacity = 0;
      return;
    }
    pins.root.style.display = "none"; verLabel.style.opacity = 1;
    const t1 = topEnd + fly; const seg = t - t1;
    let spotKey = PICK, tau = seg, showGiz = true;
    if (seg > 4.6) { const j = Math.min(TOUR.length - 1, Math.floor((seg - 4.6) / 1.45)); spotKey = TOUR[j]; tau = 6 + ((seg - 4.6) % 1.45); showGiz = false; }
    const tour = seg > 4.6;
    const o = { ...SLOT, spot: SPOTS[spotKey], rows: ROWS, back: tour ? 0 : 14, up: tour ? 0 : 5, orbit: tour ? 0 : -12, fov0: tour ? 50 : 56, pitch0: tour ? 0 : 6, noShake: tour, keep: undefined, exit: undefined, nextAt: undefined };
    if (this._spotKey !== spotKey) { S.clearFx(); landings = []; o._pts = points(o); o._pts.forEach((p, i) => landings.push(new S.LandingFx(p, ROWS[i].ink, o.land[ROWS[i].rank], { big: i === 0, seed: 11 + i * 7 }))); this._spotKey = spotKey; this._pts = o._pts; }
    o._pts = this._pts;
    showFrame(tau, o);
    this._fg.set([0, 1, 2].map((i) => S.project(o._pts[i])), [960, 1180], 0);
  },
  captions: [
    { a: 2.4, b: 4.0, id: "M1", cat: "MAP", title: "Spots are parts in the map's Showcase folder", line: "Tidewater gets 9: stage, Kraken, kiosk and palm on each side + the centre tower" },
    { a: 4.0, b: 6.95, id: "M2", cat: "MAP", title: "The server picks one at random", line: "sent in the Showcase so every player sees the same; the last match's spot is skipped" },
    { a: 6.95, b: 8.9, id: "M3", cat: "MAP", title: "One part = the 1st's feet and facing", line: "2nd / 3rd and the camera follow from the Figma layout (rings = stand points; blue = camera + sight lines)" },
    { a: 8.9, b: 14.4, id: "M4", cat: "MAP", title: "The three drop in at the pick: the palm planter", line: "the same show on any spot; the plates follow the players on screen" },
    { a: 14.4, b: 21.4, id: "M5", cat: "MAP", title: "More Tidewater spots", line: "Kraken containers \u00b7 Tide Snacks kiosk \u00b7 centre tower \u00b7 Bravo stage \u00b7 Bravo Kraken" },
  ],
});

// 5. THE PLAYERS: landings and the rank clips up close, then the line-up
function closeCam(pt, spot, dist = 10, h = 3.4, side = 0, fov = 40) {
  const end = S.spotCamera(spot).pos; const dx = end[0] - pt[0], dz = end[2] - pt[2]; const L = Math.hypot(dx, dz);
  const ux = dx / L, uz = dz / L; const px = -uz, pz = ux;
  return S.lookCam([pt[0] + ux * dist + px * side, pt[1] + h + 1.4, pt[2] + uz * dist + pz * side], [pt[0], pt[1] + 3.1, pt[2]], fov);
}
const PL = { spot: SPOTS.kraken, rows: ROWS, t0: 2.4, push0: 0, push1: 0.01, land: { 3: 0.7, 2: 4.0, 1: 7.4 }, back: 0, up: 0, orbit: 0, fov0: 50, pitch0: 0, noShake: true };
PL.cam = (tau, c, o) => {
  const pts = o._pts;
  if (tau < 3.6) return closeCam(pts[2], o.spot, 11, 3.4, -2.5);
  if (tau < 7.0) return closeCam(pts[1], o.spot, 11, 3.4, 2.5);
  if (tau < 10.6) return closeCam(pts[0], o.spot, 14.5, 4.2, 0);
  const k = smooth((tau - 10.6) / 1.4); const a = closeCam(pts[0], o.spot, 14.5, 4.2, 0); const b = S.spotCamera(o.spot);
  return { pos: lerp3(a.pos, b.pos, k), yaw: lerp(a.yaw, b.yaw, k), pitch: lerp(a.pitch, b.pitch, k), fov: lerp(a.fov, b.fov, k) };
};
showDemo("players", 16.5, PL, {
  title: { cat: "PLAYERS", title: "The top 3 players' animations", sub: "Display puppets: each player's own avatar, team ink and the gun on their plate, posed by KidPoser (no uploaded animations).", dur: 2.2 },
  captions: [
    { a: 2.5, b: 3.6, id: "A1 \u00b7 A2", cat: "PLAYERS", title: "The drop-in: a Super Jump landing", line: "the ink-column marker 0.55 s before, a 0.42 s fall with a streak, a squash on impact" },
    { a: 3.6, b: 6.0, id: "A6", cat: "PLAYERS", title: "3rd: Wave", line: "the B-wheel Wave emote (2.4 s): the free hand waves at the camera, the gun stays low" },
    { a: 6.4, b: 9.4, id: "A5", cat: "PLAYERS", title: "2nd: a gun twirl", line: "the V-inspect flourish: up, two spins round the grip, onto the shoulder, a nod" },
    { a: 9.8, b: 13.0, id: "A4", cat: "PLAYERS", title: "1st: Cheer, then Victory", line: "a crouch, a jump with both arms up, fist pumps with the gun high; then today's Victory loop" },
    { a: 13.0, b: 16.4, id: "A7", cat: "PLAYERS", title: "Then they hold and breathe", line: "each on its own phase so the three never move in step; heads drift toward the camera" },
  ],
});

// 6. EDGE CASES
const BOTS = [ROWS[0], { ...ROWS[1], name: "Bot Coral", lifetime: null, weapon: "Ink Burst Rifle", tier: "Uncommon", gun: "InkBurstRifle", look: 3 }, { ...ROWS[2], name: "Milkyway_Long_Name20", lifetime: 512, look: 4 }];
demo("cases", 27, {
  title: { cat: "CASES", title: "Edge cases", sub: "Fewer than three players, bots and long names, match servers, other screen shapes.", dur: 2.2 },
  setup() { this._seg = -1; this._rc = null; },
  frame(t) {
    const segs = [[2.2, 6.4, "duel"], [6.4, 10.2, "solo"], [10.2, 14.6, "bots"], [14.6, 20.4, "match"], [20.4, 23.8, "tablet"], [23.8, 27, "phone"]];
    let i = segs.findIndex((q) => t >= q[0] && t < q[1]); if (i < 0) i = 0;
    const [a, , kind] = segs[i];
    if (this._seg !== i) {
      this._seg = i;
      const rows = kind === "duel" ? ROWS.slice(0, 2) : kind === "solo" ? ROWS.slice(0, 1) : kind === "bots" ? BOTS : ROWS;
      const vp = kind === "tablet" ? [240, 0, 1440, 1080] : kind === "phone" ? [0, 97, 1920, 886] : null;
      this._o = { ...SLOT, spot: kind === "bots" ? SPOTS.kiosk : kind === "solo" ? SPOTS.palms : kind === "match" ? SPOTS.bwall : SPOTS.kraken, rows, viewport: vp,
        back: 10, up: 4, orbit: -8, fov0: 54, pitch0: 4, noShake: true, keep: kind === "match" ? 1.2 : undefined, exit: undefined, nextAt: undefined };
      showSetup(this._o);
      this._rc = kind === "match" ? returnCover() : null;
    }
    showFrame(t - a, this._o);
    if (this._rc) this._rc.style.opacity = clamp((t - a - 4.65) / 0.25, 0, 1);
  },
  captions: [
    { a: 2.3, b: 6.3, id: "E1", cat: "CASES", w: 680, title: "Two players (e.g. a 1v1 duel): 1st and 2nd", line: "split round the centre, the 1st in front (D15) \u2014 no empty 3rd slot" },
    { a: 6.5, b: 10.1, id: "E2", cat: "CASES", w: 680, title: "One player: alone in the centre", line: "everyone else left; the show still plays" },
    { a: 10.3, b: 14.5, id: "E3", cat: "CASES", w: 680, title: "Bots and long names", line: "a bot has no lifetime: that line folds away (D12); a long name shrinks to fit the bar" },
    { a: 14.7, b: 20.3, id: "E4", cat: "CASES", w: 680, title: "Match servers: 4.65 s before the cover", line: "RETURNING TO LOBBY covers at T 18.75; the three have all landed by +2.0 s and their plates read by +3.4 s" },
    { a: 20.5, b: 23.7, id: "E5", cat: "CASES", w: 680, title: "Tablet (4:3)", line: "the same vertical view: the side players move in; the plates follow them and scale with the height" },
    { a: 23.9, b: 26.9, id: "E6", cat: "CASES", w: 680, title: "Phone (19.5:9)", line: "more room at the sides; the plates keep a minimum size on small phones (E10)" },
  ],
});

// 7. TODAY vs NEW (today's capture, then the two side by side at half size)
demo("compare", 10, {
  title: null, badge: "TODAY vs NEW",
  setup() {
    this._o = { ...SLOT, spot: SPOTS.wall, rows: ROWS, t0: 0, keep: 0, exit: undefined, nextAt: undefined, viewport: [960, 270, 960, 540], uiScale: 0.5 };
    showSetup(this._o);
    let img = document.getElementById("todayimg"); if (!img) { img = document.createElement("img"); img.id = "todayimg"; img.src = "art/today_top5.jpg"; document.getElementById("stage").insertBefore(img, document.getElementById("cap")); }
    Object.assign(img.style, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px", display: "block", transformOrigin: "0 0", clipPath: "none" }); this._img = img;
    this._n1 = note("TODAY \u00b7 the top-5 line-up (Top5PlayersScreen)", 40, 830, "#8f97ad"); this._n2 = note("NEW \u00b7 Top 3 on a random map spot", 1000, 830, "#35d6ff");
    // the new half's XP strip / LOBBY at half size
    if (keepers) { Object.assign(keepers.xp.style, { transformOrigin: "0 0" }); }
  },
  frame(t) {
    const k = smooth((t - 2.4) / 0.8);
    this._img.style.transform = `translate(0px, ${(270 * k).toFixed(1)}px) scale(${lerp(1, 0.5, k).toFixed(4)})`;
    showFrame(7.5 + Math.max(0, t - 2.4), this._o);
    if (keepers) { keepers.xp.style.left = "960px"; keepers.xp.style.top = (270 + 31) + "px"; keepers.xp.style.width = "1920px"; keepers.xp.style.transform = "scale(0.5)";
      keepers.lobby.style.transformOrigin = "0 0"; keepers.lobby.style.left = (960 + 789) + "px"; keepers.lobby.style.top = (270 + 484.5) + "px"; keepers.lobby.style.transform = "scale(0.5)"; }
    if (verLabel) { verLabel.style.left = "960px"; verLabel.style.top = (270 + 508) + "px"; verLabel.style.width = "1920px"; verLabel.style.transformOrigin = "0 0"; verLabel.style.transform = "scale(0.5)"; }
    const show = t < 2.9 ? 0 : clamp((t - 2.9) / 0.3, 0, 1); document.getElementById("gl").style.opacity = show; ui.style.opacity = show;
    showNote(this._n1, t, 3.0, 99); showNote(this._n2, t, 3.3, 99);
  },
  leave() { this._img.style.display = "none"; document.getElementById("gl").style.opacity = 1; ui.style.opacity = 1; },
  captions: [
    { a: 0.3, b: 2.4, id: "TODAY", cat: "TODAY", title: "Today: the top-5 line-up", line: "T 14.1 s: five score cards with award titles, YOU, the XP strip and LOBBY" },
    { a: 3.6, b: 9.9, id: "K1\u2013K5", cat: "TODAY", w: 1300, title: "Kept: the XP strip and LOBBY \u00b7 Gone: 4th / 5th, award titles, score cards, YOU", line: "the MVP shot and the team bars before it are unchanged; the new part uses today's 7.65 s slot" },
  ],
});

// dev spot stills
for (const k of Object.keys(SPOTS)) showDemo("spot_" + k, 6, { ...SLOT, spot: SPOTS[k], rows: ROWS, push0: 0.35, push1: 2.4, land: { 3: 0.95, 2: 1.65, 1: 2.35 }, keep: undefined, exit: undefined, nextAt: undefined });

// ------------------------------------------------------------------ the recorder hooks
let active = null, captionsOn = false;
window.__mk = {
  durations: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, v.dur])),
  demo(name, caps) {
    if (active && active.leave) active.leave();
    active = DEMOS[name]; captionsOn = !!caps; if (!active) throw new Error("unknown demo " + name);
    S.setViewport(null); figmaBg(false); const ti = document.getElementById("todayimg"); if (ti) ti.style.display = "none";
    active.setup(); CAP.reset(active.captions || [], active.title, active.badge); return true;
  },
  run(t) { if (!active) return false; active.frame(t); if (captionsOn) CAP.draw(t); return true; },
  list() { return Object.keys(DEMOS); },
};
await document.fonts.load('25px "FredokaLocal"');
await S.init();
window.isReady = true;
