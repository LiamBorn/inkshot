// INKSHOT Admin Dashboard: the user's Figma "AdminPanel" (Splatoon UI > Gameplay HUD, group 822:2425), animated.
// Plan: reference/admin_dashboard/PLAN.md. Every plate, toggle, slider and dropdown is drawn at the Figma's own size and
// place; the tab rail, Close pill, toasts and the 10 new rows are the plan's additions (C1-C9).
// Every click goes through one hit test (hit()), so the recorded demos and a viewer's own clicks run the same code.
import * as K from "./kit.js";

const W = 1920, H = 1080;
const asset = (p) => (window.ADMIN_ASSETS && window.ADMIN_ASSETS[p]) || "art/" + p;

// ------------------------------------------------------------------------------------------------ Figma geometry
const COLX = [519, 983], ROW0 = 87, STEP = 77, PW = 428, PH = 68;
const plateLeft = (c) => COLX[c], plateTop = (r) => ROW0 + r * STEP;
const RAIL_X = 405;                                  // (C1) tab rail, 14 px left of the grid, rows 1-5
const CLOSE = { x: 405, y: 626, w: 100, h: 68 };      // (C2) Close plate at the foot of the tab rail (row 8): clear of the kill feed
const TOAST_Y = 724;                                 // (C3) result toasts under the grid
const LAT = 0.24;                                    // a server round trip in the preview
const SCENES = {
  lobby: { bg: "bg_lobby.jpg", scrim: 0.36, blur: 5 },
  match: { bg: "bg_match.jpg", scrim: 0.2, blur: 0 }, // the round keeps playing behind the panel: no blur
};

// ------------------------------------------------------------------------------------------------ icons
const ICON = {
  powers: `<svg viewBox="0 0 24 24"><path d="M13.5 1.8 4.6 13.4h5.8l-1.3 8.8 9.3-12.3h-6z" fill="currentColor"/></svg>`,
  players: `<svg viewBox="0 0 24 24"><circle cx="8.6" cy="8" r="3.6" fill="currentColor"/><circle cx="16.6" cy="9" r="3" fill="currentColor"/><path d="M1.8 20.5c.4-4.2 3.3-6.6 6.8-6.6s6.4 2.4 6.8 6.6z" fill="currentColor"/><path d="M15.5 20.5c-.2-2.6-1.1-4.6-2.6-5.8 1-.7 2.2-1 3.6-1 3 0 5.2 2.2 5.6 6.8z" fill="currentColor"/></svg>`,
  match: `<svg viewBox="0 0 24 24"><path d="M5 2.5h2v19H5z" fill="currentColor"/><path d="M7.4 3.4c3.6-1.6 6.4 1.6 11.6-.2v9.6c-5.2 1.8-8-1.4-11.6.2z" fill="currentColor"/></svg>`,
  data: `<svg viewBox="0 0 24 24"><ellipse cx="12" cy="5.5" rx="8" ry="3" fill="currentColor"/><path d="M4 8.2c1.6 1.6 4.6 2.3 8 2.3s6.4-.7 8-2.3v3.6c-1.6 1.6-4.6 2.4-8 2.4s-6.4-.8-8-2.4zm0 6.4c1.6 1.6 4.6 2.3 8 2.3s6.4-.7 8-2.3v3.6c-1.6 1.6-4.6 2.4-8 2.4s-6.4-.8-8-2.4z" fill="currentColor"/></svg>`,
  mod: `<svg viewBox="0 0 24 24"><path d="M12 1.6 3.4 5v6.2c0 5.4 3.6 9.5 8.6 11.2 5-1.7 8.6-5.8 8.6-11.2V5z" fill="currentColor"/></svg>`,
  tick: `<svg viewBox="0 0 20 20"><path d="M3.5 10.5l4.2 4.2 8.8-9.4" stroke="currentColor" stroke-width="3.4" fill="none" stroke-linecap="round" stroke-linejoin="round"/></svg>`,
  cross: `<svg viewBox="0 0 20 20"><path d="M5 5l10 10M15 5 5 15" stroke="currentColor" stroke-width="3.4" fill="none" stroke-linecap="round"/></svg>`,
  arrow: `<svg viewBox="0 0 15 15"><path d="M1 2.5h13L7.5 13.5z" fill="#000"/></svg>`,
};
// The lobby's Admin button: a gold badge in the style of the lobby gear (dark outline, droplets).
const ADMIN_BADGE = `<svg viewBox="0 0 104 104"><defs><linearGradient id="ag" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe46b"/><stop offset=".55" stop-color="#ffb81c"/><stop offset="1" stop-color="#f08a00"/></linearGradient></defs>
<circle cx="15" cy="20" r="6" fill="#ffb81c" stroke="#2a2232" stroke-width="3"/><circle cx="90" cy="84" r="5" fill="#ffb81c" stroke="#2a2232" stroke-width="3"/><circle cx="88" cy="18" r="4" fill="#ffb81c" stroke="#2a2232" stroke-width="2.6"/>
<path d="M52 9 20 21v24c0 22 13.5 38 32 45 18.5-7 32-23 32-45V21z" fill="url(#ag)" stroke="#2a2232" stroke-width="5" stroke-linejoin="round"/>
<path d="M52 18 28 27v18c0 16 9.7 28 24 34z" fill="#fff" opacity=".28"/>
<path d="M52 30l5.6 11.4 12.6 1.8-9.1 8.9 2.1 12.5L52 58.7l-11.2 5.9 2.1-12.5-9.1-8.9 12.6-1.8z" fill="#fff" stroke="#2a2232" stroke-width="3.4" stroke-linejoin="round"/></svg>`;

// ------------------------------------------------------------------------------------------------ data
const WEAPONS = [ // CrosshairConfig's classes; ids from ItemCatalog (implemented guns only)
  { id: "", label: "My Loadout" },
  { head: "Assault Rifles" }, { id: "InkAK", label: "Ink AK", pic: "guns/InkAK.png" }, { id: "InkBurstRifle", label: "Ink Burst Rifle", pic: "guns/InkBurstRifle.png" },
  { head: "Shotguns" }, { id: "InkShotgun", label: "Ink Shotgun", pic: "guns/InkShotgun.png" },
  { head: "Snipers" }, { id: "InkSniper", label: "Ink Sniper", pic: "guns/InkSniper.png" },
  { head: "Pistols" }, { id: "InkPistol", label: "Ink Pistol", pic: "guns/InkPistol.png" },
  { head: "Explosives" }, { id: "InkRPG", label: "Ink RPG", pic: "guns/InkRPG.png" },
];
const opts = (...xs) => xs.map((x) => (typeof x === "string" ? { id: x, label: x } : x));
const PEOPLE = ["JustCaleb622", "Matt0860", "kelpkid", "TestAdmin (admin)"];
const TARGETS = opts({ head: "Groups" }, "Everyone", "Others", "Bots", "Team Orange", "Team Blue", { head: "Players" }, ...PEOPLE);

const tg = (c, r, key, title, sub, o = {}) => ({ c, r, kind: "toggle", key, title, sub, v: false, ...o });
const sl = (c, r, key, title, sub, min, max, step, o = {}) => ({ c, r, kind: "slider", key, title, sub, min, max, step, v: 1, ...o });
const dd = (c, r, key, title, sub, list, v, o = {}) => ({ c, r, kind: "dropdown", key, title, sub, list, v, ...o });
const bt = (c, r, key, title, sub, buttons, o = {}) => ({ c, r, kind: "buttons", key, title, sub, buttons, ...o });
const sp = (c, r, key, title, sub, v, o = {}) => ({ c, r, kind: "stepper", key, title, sub, v, d: 1, min: 0, max: 99, ...o });
const cf = (c, r, key, title, sub, label, o = {}) => ({ c, r, kind: "confirm", key, title, sub, label, ...o });
const tx = (c, r, key, title, sub, ph, o = {}) => ({ c, r, kind: "text", key, title, sub, ph, ...o });
const clock = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;

const PAGES = [
  { id: "powers", label: "Powers", icon: ICON.powers, rows: [
    tg(0, 0, "infink", "Infinite Ink", "No need for recharging", { fig: true, body: true }),
    sl(0, 1, "speed", "Movement Speed", "Lets see how fast you can go", 0.5, 3, 0.25, { fig: true }),
    tg(0, 2, "god", "Invincibility", "Whats the point in dying", { fig: true, body: true }),
    tg(0, 3, "fly", "Fly", "Space up, Ctrl down", { body: true }),
    sl(0, 4, "jump", "Super Jump", "Bounce over everything", 1, 4, 0.25),
    sl(0, 5, "firerate", "Rapid Fire", "More ink, more often", 1, 3, 0.25),
    tg(0, 6, "oneshot", "One-Shot Splats", "Every hit is a splat", { body: true }),
    tg(0, 7, "fastrespawn", "Instant Respawn", "Skip the wait after a splat", { body: true }),
    tg(1, 0, "explosive", "Explosives?", "Time to explode a few people", { fig: true, body: true }),
    tg(1, 1, "autoaim", "Auto Aim", "Whats the point in aiming at people", { fig: true, body: true }),
    dd(1, 2, "weapon", "Equip Weapon", "Pick a weapon, any weapon ;)", WEAPONS, "", { fig: true }),
    tg(1, 3, "infspecial", "Infinite Special", "Special ready, every time", { body: true }),
    tg(1, 4, "bigink", "Big Ink", "Twice the splat, twice the turf", { body: true }),
    dd(1, 5, "nametags", "Name Tags", "See names through walls", opts("Off", "Just me", "Everyone"), "Off"),
    dd(1, 6, "spectate", "Spectate", "Watch anyone, from anywhere", opts("Off", ...PEOPLE.slice(0, 3)), "Off"),
    bt(1, 7, "quick", "Quick Actions", "Patch yourself up", ["Heal", "Refill", "Respawn"]),
  ] },
  { id: "players", label: "Players", icon: ICON.players, target: true, rows: [
    dd(0, 0, "target", "Target", "Who these rows act on", TARGETS, "Everyone", { isTarget: true }),
    bt(0, 1, "tele", "Teleport", "Move them around", ["Bring", "Go To"]),
    tg(0, 2, "freeze", "Freeze", "Stop right there"),
    tg(0, 3, "god", "Invincibility", "Nobody can splat them"),
    tg(0, 4, "fly", "Fly", "Give them wings"),
    sl(0, 5, "speed", "Movement Speed", "Speed them up or slow them down", 0.5, 3, 0.25),
    tg(0, 6, "infink", "Infinite Ink", "No need for recharging"),
    tg(0, 7, "explosive", "Explosives?", "Their shots explode too"),
    bt(1, 0, "splat", "Splat or Respawn", "Nobody gets the kill", ["Splat", "Respawn"]),
    bt(1, 1, "patch", "Patch Up", "Health, ink and special", ["Heal", "Refill", "Charge"]),
    dd(1, 2, "team", "Team", "Swap sides", opts("Orange", "Blue"), "Orange"),
    dd(1, 3, "pweapon", "Weapon", "Until their next spawn", WEAPONS, ""),
    dd(1, 4, "tpto", "Teleport To", "Send them to someone", opts(...PEOPLE), "Pick player"),
    bt(1, 5, "watch", "Spectate", "Watch their screen", ["Watch"]),
    sp(1, 6, "pcoins", "Give Coins", "Straight into their wallet", 100, { d: 100, max: 1000000 }),
    dd(1, 7, "ptitle", "Title", "Give and equip a title", opts("None", "Developer", "Ink Legend", "Splat King"), "None"),
  ] },
  { id: "match", label: "Match", icon: ICON.match, rows: [
    sp(0, 0, "time", "Round Timer", "Set the clock", 120, { d: 30, min: 10, max: 600, fmt: clock }),
    tg(0, 1, "pausetimer", "Pause Timer", "Stop the clock"),
    bt(0, 2, "skip", "Skip Phase", "Intro, results or map vote", ["Skip"]),
    cf(0, 3, "endround", "End Round", "Results now, no rewards", "End"),
    cf(0, 4, "startround", "New Round", "Start over right now", "Start"),
    dd(0, 5, "map", "Next Map", "Picked for the next round", opts("Random", "Tidewater", "Test Arena", "TestingMap"), "Random"),
    dd(0, 6, "mode", "Next Mode", "Picked for the next round", opts("Random", "Turf War", "Team Deathmatch", "Capture the Flag"), "Random"),
    sp(0, 7, "bots", "Bot Fill", "Bots fill each team up to", 4, { d: 1, min: 0, max: 10 }),
    tg(1, 0, "freezebots", "Freeze Bots", "Bots stand still"),
    cf(1, 1, "clearink", "Clear Ink", "Wipe the whole map", "Clear"),
    dd(1, 2, "fillink", "Paint Map", "One team's ink everywhere", opts("Orange", "Blue"), "Pick team"),
    tg(1, 3, "rotation", "Rotation", "Rounds keep coming", { v: true }),
    tx(1, 4, "announce", "Announce", "To everyone", "Type a message"),
    { c: 1, r: 5, kind: "empty" }, { c: 1, r: 6, kind: "empty" }, { c: 1, r: 7, kind: "empty" },
  ] },
  { id: "data", label: "Data", icon: ICON.data, target: true, rows: [
    dd(0, 0, "dtarget", "Player", "Whose data these rows change", opts(...PEOPLE), "JustCaleb622", { isTarget: true }),
    sp(0, 1, "coins", "Give Coins", "Straight into their wallet", 100, { d: 100, max: 1000000 }),
    sp(0, 2, "xp", "Give XP", "Level-ups count", 500, { d: 250, max: 1000000 }),
    sp(0, 3, "level", "Set Level", "Between 1 and 100", 10, { d: 1, min: 1, max: 100 }),
    dd(0, 4, "give", "Give Item", "A weapon or a skin", opts("Pick item", "Ink Sniper", "Koi AK"), "Pick item"),
    dd(0, 5, "title", "Title", "Give and equip a title", opts("None", "Developer", "Ink Legend"), "None"),
    dd(0, 6, "item", "Give Boost", "2x XP, 2x Coins, rerolls", opts("2x XP", "2x Coins", "Quest Reroll"), "2x XP"),
    bt(0, 7, "stats", "Stats", "Coins, level, K/D", ["View"]),
    dd(1, 0, "crate", "Give Crate", "Lands on the lobby plate", opts("Koi Crate", "Normal Crate"), "Koi Crate"),
    bt(1, 1, "opencrate", "Open Crates", "Everyone in the lobby watches", ["Open"]),
    dd(1, 2, "craterig", "Rig Next Crate", "Your own rolls, this server", opts("Off", "Rare", "Epic", "Legendary"), "Off"),
    bt(1, 3, "quests", "Quests", "This week's quests", ["View"]),
    dd(1, 4, "quest", "Finish a Quest", "Or reroll one", opts("Quest 1", "Quest 2", "Quest 3"), "Quest 1"),
    bt(1, 5, "questweek", "New Quests", "Draw this week again", ["Redraw"]),
    cf(1, 6, "resetdata", "Reset Data", "Keeps Robux purchases", "Reset"),
    { c: 1, r: 7, kind: "empty" },
  ] },
  { id: "mod", label: "Moderation", icon: ICON.mod, target: true, rows: [
    dd(0, 0, "mtarget", "Player", "Who these rows act on", opts(...PEOPLE), "TestAdmin (admin)", { isTarget: true }),
    tx(0, 1, "reason", "Reason", "Shown to them", "Spawn camping"),
    cf(0, 2, "kick", "Kick", "Disconnect them now", "Kick"),
    dd(0, 3, "banlen", "Ban Length", "How long the ban lasts", opts("1 hour", "1 day", "7 days", "30 days", "Forever"), "1 day"),
    cf(0, 4, "ban", "Ban", "Every server, never an admin", "Ban"),
    tx(0, 5, "unban", "Unban", "Name or UserId", "Username"),
    { c: 0, r: 6, kind: "empty" }, { c: 0, r: 7, kind: "empty" },
    bt(1, 0, "logs", "Admin Log", "The last 200 actions here", ["Open"]),
    bt(1, 1, "admins", "Admins", "Who has access", ["List"]),
    bt(1, 2, "bar", "Command Bar", "Type any command", ["Open \\"]),
    cf(1, 3, "shutdown", "Shutdown", "Warns everyone, then closes", "Shut Down"),
    { c: 1, r: 4, kind: "empty" }, { c: 1, r: 5, kind: "empty" }, { c: 1, r: 6, kind: "empty" }, { c: 1, r: 7, kind: "empty" },
  ] },
];
const PAGE = Object.fromEntries(PAGES.map((p) => [p.id, p]));
const rowOf = (pageId, key) => PAGE[pageId].rows.find((r) => r.key === key);

// ------------------------------------------------------------------------------------------------ state
const S = {
  t: 0, playing: true, speed: 1, scene: "lobby", recording: false, captions: false, demoName: null,
  open: false, openAt: -99, closeAt: -99, page: "powers", prevPage: null, pageAt: -99,
  dd: null, drag: null, toasts: [], keyAt: -99, keyText: "", endAt: null, endText: null,
  btnPressAt: -99, btnHover: new K.Ease(0, 0.1, 0.14), countAt: -99, lastCount: 0,
  mouse: null,
};
let timers = [];
const after = (dt, fn) => timers.push({ at: S.t + dt, fn });
function runTimers(t) {
  const due = timers.filter((x) => x.at <= t);
  timers = timers.filter((x) => x.at > t);
  for (const x of due) x.fn();
}

// ------------------------------------------------------------------------------------------------ DOM
const stage = document.getElementById("stage");
const wrap = document.getElementById("stageWrap");
function el(tag, cls, parent, html) {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (html !== undefined) e.innerHTML = html;
  (parent || stage).appendChild(e);
  return e;
}
const measure = document.createElement("canvas").getContext("2d");
function fitPx(text, maxW, base, min = 11) {
  measure.font = `${base}px "Fredoka One", "FredokaLocal", sans-serif`;
  const w = measure.measureText(text).width;
  return Math.max(min, Math.min(base, (base * maxW) / Math.max(w, 1)));
}
const bg = el("div", "bg");
const scrim = el("div", "scrim");

// HUD entry points
const adminBtn = el("div", "adminbtn", stage, ADMIN_BADGE + `<div class="glow"></div>`);
const adminKey = el("div", "adminkey", stage, "]");
const badge = el("div", "badge", stage, "0");
const adminRow = el("div", "adminrow", stage, `<div class="chip">0 ON</div><div class="t">Admin</div><div class="cap">]</div>`);
const LOBBY_BTN = { x: 1297, y: 118 };               // (C7) left of the lobby gear (1427, 118), "]" under it like the gear's "K"
const MATCH_ROW = { right: 1886, y: 405 };           // (C7) above "Lobby L" (y 466), same 61 px step as Lobby/Settings/Inspect

const panel = el("div", "panel");
const pagesLayer = el("div", "abs", panel);
const railLayer = el("div", "abs", panel);
const listLayer = el("div", "abs", panel);
const toastLayer = el("div", "abs", stage);
const keyToast = el("div", "keytoast", stage, `Key <span class="kc">]</span>`);
const cursor = el("div", "cursor", stage, `<svg viewBox="0 0 24 24" width="40" height="40"><path d="M4 2 L4 20 L9 15 L12.5 22 L15.5 20.6 L12 13.8 L19 13.8 Z" fill="#fff" stroke="#111" stroke-width="1.6" stroke-linejoin="round"/></svg>`);
const captionE = el("div", "caption", stage);
const endCard = el("div", "endcard", stage, `<div class="box"><div class="ec-title"></div><div class="ec-sub"></div><button type="button" id="ecReplay">Replay</button></div>`);

// tab rail + close pill
// plates under the white highlight, icons and labels above it
const tabBgs = PAGES.map((p, i) => { const b = el("div", "tab", railLayer); b.style.left = RAIL_X + "px"; b.style.top = plateTop(i) + "px"; return b; });
const tabHl = el("div", "tabhl", railLayer);
const tabs = PAGES.map((p, i) => {
  const e = el("div", "tab face", railLayer, `${p.icon}<span>${p.label}</span>`);
  e.style.left = RAIL_X + "px"; e.style.top = plateTop(i) + "px";
  if (p.label.length > 8) e.querySelector("span").style.fontSize = "13px";
  return { page: p.id, e, bg: tabBgs[i], y: plateTop(i) };
});
const hlY = new K.Ease(plateTop(0), 0.12, 0.12);
const closeE = el("div", "closep", railLayer, `<span class="kc">]</span><span>Close</span>`);
closeE.style.left = CLOSE.x + "px"; closeE.style.top = CLOSE.y + "px";
const closeHover = new K.Ease(0, 0.1, 0.12);

// rows
function ctrlLeft(row) {
  return { toggle: 316, slider: 410, dropdown: 265, stepper: 251, confirm: 291, text: 176 }[row.kind]
    ?? (row.kind === "buttons" ? btnX(row, 0) : 410);
}
function btnW(row) { return row.buttons.length >= 3 ? 62 : row.buttons[0].length > 6 ? 82 : 70; }
function btnX(row, i) { const w = btnW(row), n = row.buttons.length; return 401 - n * w - (n - 1) * 8 + i * (w + 8); }
function buildRow(page, row) {
  const p = el("div", "plate", page.layer);
  p.style.left = plateLeft(row.c) + "px"; p.style.top = plateTop(row.r) + "px";
  row.el = p; row.page = page.id; row.v0 = row.v;
  row.tint = el("div", "tint", p);
  row.accent = el("div", "accent", row.tint);
  row.shine = el("div", "shine", row.tint);
  row.hover = new K.Ease(0, 0.1, 0.14);
  row.okAt = row.errAt = row.pendAt = row.shineAt = row.flipAt = row.stepAt = row.pickAt = row.armedAt = -99;
  if (row.kind === "empty") return;
  const maxW = ctrlLeft(row) - 18 - 10;
  row.titleE = el("div", "title", p, row.title);
  row.titleE.style.fontSize = fitPx(row.title, maxW, 27).toFixed(1) + "px";
  row.subE = el("div", "sub", p, row.sub);
  row.subE.style.fontSize = fitPx(row.sub, maxW, 17, 12).toFixed(1) + "px";
  row.pendE = el("div", "pend", p);
  if (row.isTarget) p.classList.add("target");
  if (row.kind === "toggle") {
    row.pill = el("div", "tog", p);
    row.red = el("div", "sq r", row.pill); row.green = el("div", "sq g", row.pill);
    row.ring = el("div", "ring", row.pill);
    row.onE = new K.Ease(row.v ? 1 : 0, 0.14, 0.14);
  } else if (row.kind === "slider") {
    el("div", "track", p);
    row.fillE = el("div", "fill", p); row.knob = el("div", "knob", p); row.valE = el("div", "val", p);
    row.fracE = new K.Ease(frac(row), 0.07, 0.07); row.dragE = new K.Ease(0, 0.08, 0.12);
  } else if (row.kind === "dropdown") {
    row.box = el("div", "wbox dd", p, `<div class="lab"></div><div class="arw">${ICON.arrow}</div>`);
    row.lab = row.box.querySelector(".lab"); row.arw = row.box.querySelector(".arw");
    row.openE = new K.Ease(0, 0.1, 0.1); row.shownV = row.v; setDdLabel(row, row.v);
  } else if (row.kind === "buttons") {
    row.btns = row.buttons.map((b, i) => {
      const e = el("div", "wbox btn", p, b);
      e.style.left = btnX(row, i) + "px"; e.style.width = btnW(row) + "px";
      e.style.fontSize = fitPx(b, btnW(row) - 8, 15, 11).toFixed(1) + "px";
      return e;
    });
    row.btnAt = row.buttons.map(() => -99);
  } else if (row.kind === "stepper") {
    row.box = el("div", "wbox stepper", p, `<div class="m">−</div><div class="n"></div><div class="p">+</div>`);
    row.nE = row.box.querySelector(".n"); row.mE = row.box.querySelector(".m"); row.pE = row.box.querySelector(".p");
    row.sideAt = { m: -99, p: -99 };
  } else if (row.kind === "confirm") {
    row.box = el("div", "wbox confirm", p, `<span class="cl">${row.label}</span><div class="drain"></div>`);
    row.cl = row.box.querySelector(".cl"); row.drain = row.box.querySelector(".drain");
  } else if (row.kind === "text") {
    row.box = el("div", "wbox input", p, row.ph);
    row.send = el("div", "wbox btn", p, "Send");
    row.send.style.left = "337px"; row.send.style.width = "64px"; row.sendAt = -99;
  }
}
const frac = (row) => (row.v - row.min) / (row.max - row.min);
function setDdLabel(row, v) {
  const item = row.list.find((x) => x.id === v) || { label: v };
  row.lab.textContent = item.label;
  row.lab.style.fontSize = fitPx(item.label, 104, 15, 11).toFixed(1) + "px";
}
for (const page of PAGES) {
  page.layer = el("div", "abs", pagesLayer);
  for (const row of page.rows) buildRow(page, row);
}

// ------------------------------------------------------------------------------------------------ server replies (simulated)
// The text each row's toast says. Lobby: body powers are kept and start at the next deploy (PLAN §4).
function reply(row, extra) {
  const lobby = S.scene === "lobby";
  const later = lobby && row.body ? " · starts when you deploy" : "";
  const on = row.v ? "on" : "off";
  const target = currentTarget(row.page);
  switch (row.page + "." + row.key) {
    case "powers.speed": case "powers.jump": case "powers.firerate":
      return `${row.title}: ${row.v.toFixed(2)}x${lobby && row.key === "speed" ? " · lobby plate too" : lobby ? " · starts when you deploy" : ""}`;
    case "powers.weapon": return row.v ? `${labelOf(row)} equipped${lobby ? " · you'll spawn with it" : ""}` : "Back to your loadout";
    case "powers.nametags": return `Name tags: ${row.v}`;
    case "powers.spectate": return row.v === "Off" ? "Stopped spectating" : `Watching ${row.v}`;
    case "powers.quick": return { Heal: "Healed: full health and ink", Refill: "Refilled: ink and magazines", Respawn: lobby ? "Deploying you into the round" : "Respawned at your spawn" }[extra];
    case "players.freeze": return `${row.v ? "Froze" : "Unfroze"} ${target === "Bots" ? "6 bots" : target}`;
    case "match.time": return `Round timer set to ${clock(row.v)}`;
    case "match.endround": return "Round ended · results now, no rewards paid";
    case "mod.kick": return "TestAdmin is an admin · admins can't be kicked";
    default:
      if (row.kind === "toggle") return `${row.title} ${on}${target ? " · " + target : ""}${later}`;
      if (row.kind === "buttons") return `${extra}: done`;
      if (row.kind === "dropdown") return `${row.title}: ${labelOf(row)}`;
      return `${row.title}: done`;
  }
}
const labelOf = (row) => (row.list.find((x) => x.id === row.v) || { label: row.v }).label;
function currentTarget(pageId) {
  const p = PAGE[pageId];
  if (!p || !p.target) return "";
  const t = p.rows.find((r) => r.isTarget);
  return t ? labelOf(t) : "";
}
function send(row, extra, ok = true) {
  row.pendAt = S.t;
  const text = reply(row, extra);
  after(LAT, () => {
    row.pendAt = -99;
    if (ok) row.okAt = S.t; else row.errAt = S.t;
    toast(text, ok);
    if (row.page === "powers") countPowers();
  });
}
function toast(text, ok) {
  const e = el("div", "toast " + (ok ? "ok" : "err"), toastLayer, `<div class="ic">${ok ? ICON.tick : ICON.cross}</div><span></span>`);
  e.querySelector("span").textContent = text;
  S.toasts.unshift({ e, at: S.t, y: new K.Ease(TOAST_Y + 18, 0.12, 0.12) });
}
function powersOn() {
  return PAGE.powers.rows.filter((r) => (r.kind === "toggle" && r.v) || (r.kind === "slider" && r.v !== 1) || (r.key === "weapon" && r.v)).length;
}
function countPowers() { const n = powersOn(); if (n !== S.lastCount) { S.lastCount = n; S.countAt = S.t; } }

// ------------------------------------------------------------------------------------------------ actions
function openPanel(how) {
  if (S.open) return;
  S.open = true; S.openAt = S.t; S.closeAt = -99; S.dd = null;
  if (how === "button") S.btnPressAt = S.t;
}
function closePanel() {
  if (!S.open) return;
  S.open = false; S.closeAt = S.t;
  if (S.dd) closeDd();
  S.drag = null;
}
function pressKey(name) {
  S.keyAt = S.t; S.keyText = name;
  if (name === "]") (S.open ? closePanel() : openPanel("key"));
  else if (name === "Esc") closePanel();
}
function setPage(id) {
  if (id === S.page) return;
  if (S.dd) closeDd();
  S.prevPage = S.page; S.page = id; S.pageAt = S.t;
}
function setToggle(row, on) {
  if (row.v === on) { row.flipAt = S.t; row.nudge = true; return; }
  row.v = on; row.flipAt = S.t; row.nudge = false;
  send(row);
}
function openDd(row) {
  if (S.dd && S.dd.el) S.dd.el.remove();
  S.dd = { row, at: S.t, hover: -1, closeAt: null };
  row.openAt = S.t;
}
function closeDd() { if (S.dd && S.dd.closeAt === null) S.dd.closeAt = S.t; }
function pickDd(i) {
  const d = S.dd, item = d.row.list[i];
  if (!item || item.head) return;
  d.flash = i; d.flashAt = S.t;
  const row = d.row;
  after(0.12, () => {
    closeDd();
    row.pickAt = S.t; row.nextV = item.id;
    after(0.11, () => { setDdLabel(row, item.id); });
    row.v = item.id;
    if (row.isTarget) { row.okAt = S.t + 0.05; refreshTargets(row.page); }
    else send(row);
  });
}
function refreshTargets(pageId) { // a new target: the page's toggles show that target's state (sample: all off)
  for (const r of PAGE[pageId].rows) if (r.kind === "toggle" && !r.isTarget) { r.v = false; }
}
function pressButton(row, i) {
  row.btnAt[i] = S.t;
  if (row.btns[i].classList.contains("dim")) { row.errAt = S.t; toast(`${row.buttons[i]} needs a round · deploy first`, false); return; }
  send(row, row.buttons[i]);
}
function stepValue(row, side) {
  row.sideAt[side] = S.t; row.stepAt = S.t;
  row.v = K.clamp(row.v + (side === "p" ? row.d : -row.d), row.min, row.max);
  row.sendToken = (row.sendToken || 0) + 1;
  const token = row.sendToken;
  after(0.45, () => { if (row.sendToken === token) send(row); }); // one request after the clicks stop (rate limit 5/s)
}
function pressConfirm(row) {
  row.pressAt = S.t;
  if (row.armedAt < 0 || S.t - row.armedAt > 3) { row.armedAt = S.t; return; }
  row.armedAt = -99;
  send(row, null, !(row.page === "mod" && currentTarget("mod").includes("(admin)")));
}
function startDrag(row, x) { S.drag = { row, from: row.v }; row.dragE.target = 1; dragTo(x); }
function dragTo(x) {
  const row = S.drag.row;
  const f = K.clamp((x - plateLeft(row.c) - 18) / 326, 0, 1);
  const v = Math.round((row.min + f * (row.max - row.min)) / row.step) * row.step;
  if (Math.abs(v - row.v) > 1e-6) { row.v = v; row.stepAt = S.t; }
}
function endDrag() {
  if (!S.drag) return;
  const row = S.drag.row; row.dragE.target = 0;
  if (Math.abs(row.v - S.drag.from) > 1e-6) send(row);
  S.drag = null;
}

// ------------------------------------------------------------------------------------------------ hit testing (demos + viewer clicks)
const inRect = (x, y, l, t, w, h) => x >= l && x <= l + w && y >= t && y <= t + h;
const LIST_W = 250;
function listGeom(d) {
  const row = d.row, bx = plateLeft(row.c) + 265, by = plateTop(row.r) + 14 + 40 + 6;
  let y = 6; const items = row.list.map((it) => { const h = it.head ? 24 : 34; const g = { y, h }; y += h; return g; });
  const left = Math.min(bx + 136 - LIST_W, W - LIST_W - 20);
  return { left, top: by, items, height: y + 6 };
}
function hit(x, y, kind = "click") {
  if (S.dd && S.dd.closeAt === null) {
    const g = listGeom(S.dd);
    if (inRect(x, y, g.left, g.top, LIST_W, g.height)) {
      const i = g.items.findIndex((it) => y - g.top >= it.y && y - g.top < it.y + it.h);
      if (i >= 0 && kind === "click") pickDd(i);
      return true;
    }
    if (kind === "click") { closeDd(); return true; }
  }
  if (S.open) {
    if (inRect(x, y, CLOSE.x, CLOSE.y, CLOSE.w, CLOSE.h)) { closePanel(); return true; }
    for (const tb of tabs) if (inRect(x, y, RAIL_X, tb.y, 100, 68)) { setPage(tb.page); return true; }
    for (const row of PAGE[S.page].rows) {
      const L = plateLeft(row.c), T = plateTop(row.r);
      if (!inRect(x, y, L, T, PW, PH)) continue;
      const lx = x - L, ly = y - T;
      if (row.kind === "toggle" && inRect(lx, ly, 316, 14, 85, 40)) setToggle(row, lx >= 316 + 42.5);
      else if (row.kind === "slider" && inRect(lx, ly, 10, 42, 345, 26)) startDrag(row, x);
      else if (row.kind === "dropdown" && inRect(lx, ly, 265, 14, 136, 40)) openDd(row);
      else if (row.kind === "buttons") row.buttons.forEach((_, i) => { if (inRect(lx, ly, btnX(row, i), 14, btnW(row), 40)) pressButton(row, i); });
      else if (row.kind === "stepper" && inRect(lx, ly, 251, 14, 150, 40)) { if (lx < 287) stepValue(row, "m"); else if (lx > 365) stepValue(row, "p"); }
      else if (row.kind === "confirm" && inRect(lx, ly, 291, 14, 110, 40)) pressConfirm(row);
      else if (row.kind === "text" && inRect(lx, ly, 337, 14, 64, 40)) { row.sendAt = S.t; send(row); }
      return true;
    }
    return false;
  }
  if (S.scene === "lobby" && Math.hypot(x - LOBBY_BTN.x, y - LOBBY_BTN.y) < 52) { openPanel("button"); return true; }
  if (S.scene === "match" && inRect(x, y, MATCH_ROW.right - 190, MATCH_ROW.y - 26, 190, 52)) { openPanel("button"); return true; }
  return false;
}
function hoverAt(x, y) {
  for (const p of PAGES) for (const r of p.rows) r.hover.target = 0;
  S.btnHover.target = 0; closeHover.target = 0;
  if (S.dd && S.dd.closeAt === null) {
    const g = listGeom(S.dd);
    S.dd.hover = inRect(x, y, g.left, g.top, LIST_W, g.height) ? g.items.findIndex((it) => y - g.top >= it.y && y - g.top < it.y + it.h) : -1;
    if (S.dd.hover >= 0 && S.dd.row.list[S.dd.hover].head) S.dd.hover = -1;
    return;
  }
  if (S.open) {
    if (inRect(x, y, CLOSE.x, CLOSE.y, CLOSE.w, CLOSE.h)) closeHover.target = 1;
    for (const row of PAGE[S.page].rows) {
      if (row.kind !== "empty" && inRect(x, y, plateLeft(row.c), plateTop(row.r), PW, PH)) {
        if (row.hover.target === 0 && row.hover.v < 0.05) row.shineAt = S.t;
        row.hover.target = 1;
      }
    }
  } else if (S.scene === "lobby" ? Math.hypot(x - LOBBY_BTN.x, y - LOBBY_BTN.y) < 52 : inRect(x, y, MATCH_ROW.right - 190, MATCH_ROW.y - 26, 190, 52)) S.btnHover.target = 1;
}

// points the demo cursor aims at
const P = {
  toggle: (pg, key, on) => { const r = rowOf(pg, key); return [plateLeft(r.c) + 316 + (on ? 64 : 23), plateTop(r.r) + 34]; },
  knob: (pg, key, v) => { const r = rowOf(pg, key); return [plateLeft(r.c) + 18 + 326 * ((v ?? r.v) - r.min) / (r.max - r.min), plateTop(r.r) + 57]; },
  box: (pg, key) => { const r = rowOf(pg, key); return [plateLeft(r.c) + 265 + 68, plateTop(r.r) + 34]; },
  item: (pg, key, id) => { const r = rowOf(pg, key); const d = { row: r }; const g = listGeom(d); const i = r.list.findIndex((x) => x.id === id); return [g.left + 120, g.top + g.items[i].y + 17]; },
  button: (pg, key, i) => { const r = rowOf(pg, key); return [plateLeft(r.c) + btnX(r, i) + btnW(r) / 2, plateTop(r.r) + 34]; },
  step: (pg, key, side) => { const r = rowOf(pg, key); return [plateLeft(r.c) + (side === "p" ? 383 : 269), plateTop(r.r) + 34]; },
  confirm: (pg, key) => { const r = rowOf(pg, key); return [plateLeft(r.c) + 346, plateTop(r.r) + 34]; },
  plate: (pg, key) => { const r = rowOf(pg, key); return [plateLeft(r.c) + 150, plateTop(r.r) + 34]; },
  tab: (id) => { const i = PAGES.findIndex((p) => p.id === id); return [RAIL_X + 50, plateTop(i) + 34]; },
  lobbyBtn: () => [LOBBY_BTN.x + 6, LOBBY_BTN.y + 8],
  matchRow: () => [MATCH_ROW.right - 120, MATCH_ROW.y + 4],
  close: () => [CLOSE.x + 56, CLOSE.y + 22],
};

// ------------------------------------------------------------------------------------------------ demos
// Each step: { at, to: [x,y] | fn, dur } moves the cursor; click: true clicks where it is; key: "]" presses a key;
// drag: { to: value, dur } drags the slider under the cursor; cap: caption (motion demo only).
const DEMOS = {
  lobby: { scene: "lobby", dur: 12.4, steps: [
    { at: 0.5, to: P.lobbyBtn, dur: 0.75 },
    { at: 1.5, click: true },
    { at: 2.5, to: () => P.toggle("powers", "infink", true), dur: 0.55 },
    { at: 3.15, click: true },
    { at: 3.7, to: () => P.knob("powers", "speed"), dur: 0.5 },
    { at: 4.3, drag: { page: "powers", key: "speed", to: 2, dur: 0.9 } },
    { at: 5.6, to: () => P.box("powers", "weapon"), dur: 0.55 },
    { at: 6.25, click: true },
    { at: 6.8, to: () => P.item("powers", "weapon", "InkSniper"), dur: 0.7 },
    { at: 7.7, click: true },
    { at: 8.35, to: () => P.toggle("powers", "god", true), dur: 0.6 },
    { at: 9.05, click: true },
    { at: 9.9, key: "]" },
    { at: 10.5, to: () => [LOBBY_BTN.x - 140, LOBBY_BTN.y + 120], dur: 0.6 },
  ], end: ["Three powers armed in the lobby", "Speed works on the lobby plate right away. Infinite Ink, Invincibility and the Ink Sniper start the moment you deploy. The badge counts what is on."] },
  match: { scene: "match", dur: 12.2, steps: [
    { at: 0.6, key: "]" },
    { at: 1.4, to: () => P.toggle("powers", "explosive", true), dur: 0.6 },
    { at: 2.1, click: true },
    { at: 2.6, to: () => P.toggle("powers", "autoaim", true), dur: 0.45 },
    { at: 3.15, click: true },
    { at: 3.65, to: () => P.toggle("powers", "oneshot", true), dur: 0.7 },
    { at: 4.45, click: true },
    { at: 4.95, to: () => P.button("powers", "quick", 0), dur: 0.6 },
    { at: 5.65, click: true },
    { at: 6.15, to: () => P.box("powers", "nametags"), dur: 0.55 },
    { at: 6.8, click: true },
    { at: 7.3, to: () => P.item("powers", "nametags", "Just me"), dur: 0.5 },
    { at: 7.95, click: true },
    { at: 8.45, to: () => P.knob("powers", "firerate"), dur: 0.65 },
    { at: 9.2, drag: { page: "powers", key: "firerate", to: 2, dur: 0.8 } },
    { at: 10.5, key: "]" },
  ], end: ["Four powers on, mid-round", "The panel never blurs the round. Results come back from the server as toasts, and the HUD's Admin row says how many powers are on."] },
  tabs: { scene: "match", dur: 15.2, steps: [
    { at: 0.5, key: "]" },
    { at: 1.3, to: () => P.tab("players"), dur: 0.6 },
    { at: 2.0, click: true },
    { at: 2.6, to: () => P.box("players", "target"), dur: 0.5 },
    { at: 3.2, click: true },
    { at: 3.7, to: () => P.item("players", "target", "Bots"), dur: 0.55 },
    { at: 4.35, click: true },
    { at: 4.95, to: () => P.toggle("players", "freeze", true), dur: 0.6 },
    { at: 5.65, click: true },
    { at: 6.2, to: () => P.tab("match"), dur: 0.65 },
    { at: 6.95, click: true },
    { at: 7.5, to: () => P.step("match", "time", "p"), dur: 0.6 },
    { at: 8.2, click: true },
    { at: 8.5, click: true },
    { at: 9.1, to: () => P.confirm("match", "endround"), dur: 0.55 },
    { at: 9.75, click: true },
    { at: 10.35, click: true },
    { at: 11.0, to: () => P.tab("mod"), dur: 0.55 },
    { at: 11.65, click: true },
    { at: 12.2, to: () => P.confirm("mod", "kick"), dur: 0.6 },
    { at: 12.9, click: true },
    { at: 13.3, click: true },
    { at: 14.4, key: "]" },
  ], end: ["Players, Match, Moderation", "A target picker sets who a page acts on. Risky buttons ask \"Sure?\" for 3 s. The server refuses anything an admin can't do and the toast says why."] },
  motion: { scene: "lobby", dur: 10.6, steps: [
    { at: 0.3, to: P.lobbyBtn, dur: 0.5, cap: "Hover: the Admin badge lifts. Click or ] opens the panel" },
    { at: 0.9, click: true, cap: "Open: rail stamps in, plates land column by column, 35 ms apart (0.55 s in all)" },
    { at: 2.0, to: () => P.plate("powers", "fly"), dur: 0.45, cap: "Hover: the plate lifts 2 px, a white edge, one shine sweep" },
    { at: 2.7, to: () => P.toggle("powers", "fly", true), dur: 0.35 },
    { at: 3.1, click: true, cap: "Toggle: the switch squashes, green pops with a ring, the green edge grows; the server's OK flashes the plate" },
    { at: 4.0, to: () => P.knob("powers", "jump"), dur: 0.45, cap: "Slider: the knob grows while held, snaps to 0.25 steps, the value punches on each step" },
    { at: 4.5, drag: { page: "powers", key: "jump", to: 2.5, dur: 0.9 } },
    { at: 5.8, to: () => P.box("powers", "spectate"), dur: 0.45, cap: "Dropdown: the arrow turns, the list unfolds in 0.22 s and its rows ripple in" },
    { at: 6.35, click: true },
    { at: 6.8, to: () => P.item("powers", "spectate", "Matt0860"), dur: 0.4 },
    { at: 7.3, click: true, cap: "Pick: the row flashes, the list folds, the label flips to the new value" },
    { at: 8.1, to: () => P.button("powers", "quick", 0), dur: 0.4, cap: "Refused: a red shake and a toast that says why (here: no body in the lobby)" },
    { at: 8.55, click: true },
    { at: 9.4, key: "]", cap: "Close: plates dry away in reverse order in 0.2 s; the badge counts what's on" },
  ], end: null },
};
let demo = null;
function runDemo(t) {
  if (!demo) return;
  for (const s of demo.steps) {
    if (s.done || t < s.at) continue;
    s.done = true;
    if (s.to) { const to = typeof s.to === "function" ? s.to() : s.to; cur.from = [cur.x, cur.y]; cur.to = to; cur.at = s.at; cur.dur = s.dur || 0.5; }
    if (s.click) { cur.clickAt = t; hit(cur.x, cur.y, "click"); }
    if (s.key) pressKey(s.key);
    if (s.drag) {
      const row = rowOf(s.drag.page, s.drag.key);
      cur.clickAt = t; startDrag(row, cur.x);
      cur.dragging = { row, at: t, from: cur.x, to: plateLeft(row.c) + 18 + 326 * (s.drag.to - row.min) / (row.max - row.min), dur: s.drag.dur };
    }
    if (s.cap) S.cap = s.cap;
  }
}
const cur = { x: 1180, y: 760, from: null, to: null, at: 0, dur: 0.5, clickAt: -99, dragging: null };
function stepCursor(t) {
  if (cur.to) {
    const u = K.clamp((t - cur.at) / cur.dur, 0, 1), k = K.inOutSine(u);
    cur.x = K.lerp(cur.from[0], cur.to[0], k); cur.y = K.lerp(cur.from[1], cur.to[1], k);
    if (u >= 1) cur.to = null;
  }
  if (cur.dragging) {
    const g = cur.dragging, u = K.clamp((t - g.at) / g.dur, 0, 1);
    cur.x = K.lerp(g.from, g.to, K.inOutSine(u));
    dragTo(cur.x);
    if (u >= 1) { cur.dragging = null; after(0.12, endDrag); }
  }
  if (demo) hoverAt(cur.x, cur.y);
  const c = K.press(t - cur.clickAt, 1);
  cursor.style.display = demo ? "block" : "none";
  cursor.style.transform = `translate(${cur.x - 6}px, ${cur.y - 4}px) scale(${c})`;
}

// ------------------------------------------------------------------------------------------------ render
function openAmount(t) {
  if (S.open) return K.outCubic(K.clamp((t - S.openAt) / 0.25, 0, 1));
  return 1 - K.outCubic(K.clamp((t - S.closeAt) / 0.22, 0, 1));
}
function rowEntrance(row, t) {
  // open: plates land column by column (35 ms per row, the right column 60 ms later), sliding in from their outer side
  if (S.open || t - S.closeAt < 0.6) {
    if (!S.open) {
      const d = (7 - row.r) * 0.018 + (1 - row.c) * 0.02;
      const dr = K.dry(t - S.closeAt - d, 1.1);
      return { s: dr.s, a: dr.a, dx: 0, sy: 1 };
    }
    const d = 0.06 + row.r * 0.035 + row.c * 0.06;
    const l = K.land(t - S.openAt - d, K.Presets.Panel, 1.6, row.c ? -1 : 1, 0.7);
    const u = K.outCubic(K.clamp((t - S.openAt - d) / 0.3, 0, 1));
    return { s: l.s, a: l.a, dx: (row.c ? 46 : -46) * (1 - u), r: l.r * 0.5, sy: 1 };
  }
  return { s: 1, a: 0, dx: 0, sy: 1 };
}
function pageFlip(row, t) {
  // tab switch: the old page folds shut row by row, the new one unfolds 0.1 s later
  const age = t - S.pageAt;
  if (row.page === S.prevPage && age < 0.4) {
    const u = K.clamp((age - row.r * 0.018) / 0.12, 0, 1);
    return { sy: 1 - K.outCubic(u), a: 1 - u, vis: u < 1 };
  }
  if (row.page === S.page && age < 0.6) {
    const u = K.clamp((age - 0.1 - row.r * 0.025 - row.c * 0.03) / 0.22, 0, 1);
    return { sy: Math.max(0, K.outBack(u, 2.2)), a: K.clamp(u * 3, 0, 1), vis: true };
  }
  return { sy: 1, a: 1, vis: row.page === S.page };
}
function renderRow(row, t, dt) {
  const e = rowEntrance(row, t), f = pageFlip(row, t);
  const visible = f.vis && e.a > 0.001;
  row.el.style.display = visible ? "block" : "none";
  const h = row.hover.step(dt);
  if (!visible) return;
  let dx = e.dx, dy = -2 * h, s = e.s * (1 + 0.012 * h);
  const eu = (t - row.errAt) / 0.45;
  if (eu >= 0 && eu < 1) dx += 8 * Math.sin(eu * Math.PI * 6) * (1 - eu);
  row.el.style.opacity = (e.a * f.a).toFixed(3);
  row.el.style.transform = `translate(${dx.toFixed(2)}px, ${dy.toFixed(2)}px) rotate(${(e.r || 0).toFixed(2)}deg) scale(${s.toFixed(4)}, ${(s * f.sy).toFixed(4)})`;
  // edge: white on hover, green on the server's OK, red on a refusal
  const ok = (t - row.okAt) / 0.65, er = (t - row.errAt) / 0.7;
  let shadow = h > 0.01 ? `0 0 0 ${(2 * h).toFixed(2)}px rgba(255,255,255,${(0.28 * h).toFixed(3)})` : "";
  if (ok >= 0 && ok < 1) { const a = 0.95 * (1 - ok) * (1 - ok); shadow = `0 0 0 3px rgba(68,255,0,${a.toFixed(3)}), 0 0 22px rgba(68,255,0,${(a * 0.6).toFixed(3)})`; }
  if (er >= 0 && er < 1) { const a = 0.95 * (1 - er) * (1 - er); shadow = `0 0 0 3px rgba(255,0,14,${a.toFixed(3)}), 0 0 22px rgba(255,0,14,${(a * 0.6).toFixed(3)})`; }
  if (row.isTarget) shadow = (shadow ? shadow + ", " : "") + "inset 0 0 0 2px rgba(184,255,46,0.55)";
  row.el.style.boxShadow = shadow;
  const sh = (t - row.shineAt) / 0.5;
  row.shine.style.transform = sh >= 0 && sh < 1 ? `translateX(${(-160 + 640 * K.outCubic(sh)).toFixed(1)}px) skewX(-18deg)` : "translateX(-200px) skewX(-18deg)";
  if (row.kind === "empty") return;
  const pending = row.pendAt >= 0;
  row.pendE.style.opacity = pending ? "1" : "0";
  if (pending) row.pendE.style.transform = `rotate(${((t - row.pendAt) * 900) % 360}deg)`;
  const ctrlA = pending ? 0.72 : 1;
  // in the lobby the rows that need a body say so (PLAN §4)
  if (row.kind === "toggle") {
    row.onE.target = row.v ? 1 : 0;
    const k = row.onE.step(dt);
    const age = t - row.flipAt;
    row.pill.style.transform = `scale(${K.press(age, 1).toFixed(4)})`;
    row.pill.style.opacity = ctrlA;
    const popR = !row.v && !row.nudge ? K.punch(age, 1.2, 1) : 1, popG = row.v && !row.nudge ? K.punch(age, 1.2, 1) : 1;
    row.red.style.opacity = (0.25 + 0.75 * (1 - k)).toFixed(3);
    row.red.style.transform = `scale(${((0.8 + 0.2 * (1 - k)) * popR).toFixed(4)})`;
    row.green.style.opacity = (0.25 + 0.75 * k).toFixed(3);
    row.green.style.transform = `scale(${((0.8 + 0.2 * k) * popG).toFixed(4)})`;
    const b = row.nudge ? { a: 0, s: 1 } : K.burst(age, 1.1);
    row.ring.style.opacity = b.a.toFixed(3);
    row.ring.style.left = (row.v ? 49 : 8) - 3 + "px"; row.ring.style.top = 5 - 3 + "px";
    row.ring.style.borderColor = row.v ? "#44ff00" : "#ff000e";
    row.ring.style.transform = `scale(${(0.9 + 1.3 * (b.s - 0.35)).toFixed(3)})`;
    row.accent.style.transform = `scaleY(${k.toFixed(4)})`;
    row.tint.style.background = k > 0.001 ? `linear-gradient(90deg, rgba(68,255,0,${(0.17 * k).toFixed(3)}), rgba(68,255,0,0) 62%)` : "none";
  } else if (row.kind === "slider") {
    row.fracE.target = frac(row);
    const fr = row.fracE.step(dt), dg = row.dragE.step(dt);
    row.fillE.style.width = Math.max(7, 326 * fr).toFixed(1) + "px";
    row.knob.style.left = (18 + 326 * fr - 3.5).toFixed(1) + "px";
    row.knob.style.transform = `scale(${(1 + 0.6 * dg).toFixed(3)}, ${(1 + 0.35 * dg).toFixed(3)})`;
    row.fillE.style.boxShadow = `0 0 0 1.5px #fff, 0 0 ${(12 * dg).toFixed(1)}px rgba(218,250,25,${(0.7 * dg).toFixed(3)})`;
    row.valE.textContent = row.v.toFixed(2) + "x";
    row.valE.style.transform = `scale(${K.punch(t - row.stepAt, 1.28, 1).toFixed(4)})`;
    row.valE.style.color = row.v !== 1 ? "#dafa19" : "#fff";
    const k = row.v !== 1 ? 1 : 0;
    row.accent.style.transform = `scaleY(${k})`;
    row.tint.style.background = k ? "linear-gradient(90deg, rgba(68,255,0,0.17), rgba(68,255,0,0) 62%)" : "none";
  } else if (row.kind === "dropdown") {
    row.openE.target = S.dd && S.dd.row === row && S.dd.closeAt === null ? 1 : 0;
    const o = row.openE.step(dt);
    row.arw.style.transform = `rotate(${(180 * o).toFixed(1)}deg)`;
    row.box.style.transform = `scale(${K.press(t - (row.openAt ?? -99), 1).toFixed(4)})`;
    const u = (t - row.pickAt) / 0.22;
    row.lab.style.transform = u >= 0 && u < 1 ? `scaleY(${Math.abs(Math.cos(Math.PI * u)).toFixed(3)})` : "none";
    row.box.style.opacity = ctrlA;
    if (row.page === "powers") {
      const k = row.v && row.v !== "Off" ? 1 : 0;
      row.accent.style.transform = `scaleY(${k})`;
      row.tint.style.background = k ? "linear-gradient(90deg, rgba(68,255,0,0.17), rgba(68,255,0,0) 62%)" : "none";
    }
  } else if (row.kind === "buttons") {
    row.btns.forEach((b, i) => {
      b.style.transform = `scale(${K.press(t - row.btnAt[i], 1).toFixed(4)})`;
      const needsBody = S.scene === "lobby" && row.page === "powers" && i < 2;
      b.classList.toggle("dim", needsBody);
      const label = row.page === "powers" && i === 2 && S.scene === "lobby" ? "Deploy" : row.buttons[i];
      if (b.textContent !== label) { b.textContent = label; b.style.fontSize = fitPx(label, btnW(row) - 8, 15, 11).toFixed(1) + "px"; }
    });
  } else if (row.kind === "stepper") {
    row.nE.textContent = row.fmt ? row.fmt(row.v) : row.v.toLocaleString("en-US");
    row.nE.style.transform = `scale(${K.punch(t - row.stepAt, 1.22, 1).toFixed(4)})`;
    row.mE.style.transform = `scale(${K.press(t - row.sideAt.m, 1).toFixed(4)})`;
    row.pE.style.transform = `scale(${K.press(t - row.sideAt.p, 1).toFixed(4)})`;
    row.box.style.opacity = ctrlA;
  } else if (row.kind === "confirm") {
    const armed = row.armedAt >= 0 && t - row.armedAt < 3;
    row.box.classList.toggle("armed", armed);
    row.cl.textContent = armed ? "Sure?" : row.label;
    row.drain.style.width = armed ? (110 * (1 - (t - row.armedAt) / 3)).toFixed(1) + "px" : "0px";
    row.box.style.transform = `scale(${(K.press(t - (row.pressAt ?? -99), 1) * (armed ? 1 + 0.03 * Math.sin((t - row.armedAt) * 10) : 1)).toFixed(4)})`;
  } else if (row.kind === "text") {
    row.send.style.transform = `scale(${K.press(t - row.sendAt, 1).toFixed(4)})`;
  }
}
function renderList(t) {
  const d = S.dd;
  if (!d) { listLayer.innerHTML = ""; return; }
  if (!d.el) {
    const g = listGeom(d);
    d.el = el("div", "ddlist", listLayer);
    d.el.style.left = g.left + "px"; d.el.style.top = g.top + "px";
    d.items = d.row.list.map((it) => {
      if (it.head) return el("div", "hd", d.el, it.head);
      const e = el("div", "it" + (it.id === d.row.v ? " cur" : ""), d.el, `${it.pic ? `<img src="${asset(it.pic)}" alt="">` : ""}<span></span>`);
      e.querySelector("span").textContent = it.label;
      return e;
    });
  }
  let sy, a;
  if (d.closeAt !== null) {
    const v = K.clamp((t - d.closeAt) / 0.12, 0, 1);
    sy = 1 - 0.9 * K.outCubic(v); a = 1 - v;
    if (v >= 1) { d.el.remove(); S.dd = null; return; }
  } else {
    const u = K.clamp((t - d.at) / 0.22, 0, 1);
    sy = 0.25 + 0.75 * K.outBack(u, 1.6); a = K.clamp(u / 0.3, 0, 1);
  }
  d.el.style.opacity = a.toFixed(3);
  d.el.style.transform = `scaleY(${sy.toFixed(4)})`;
  d.items.forEach((e, i) => {
    const ui = K.clamp((t - d.at - 0.04 - 0.018 * i) / 0.16, 0, 1);
    e.style.opacity = ui.toFixed(3);
    e.style.transform = `translateY(${(-8 * (1 - K.outCubic(ui))).toFixed(2)}px)`;
    e.classList.toggle("hov", i === d.hover && d.flash === undefined);
    e.classList.toggle("flash", i === d.flash && t - d.flashAt < 0.16);
  });
}
function renderRail(t, dt) {
  const amt = openAmount(t);
  const show = S.open || t - S.closeAt < 0.5;
  railLayer.style.display = show ? "block" : "none";
  if (!show) return;
  const pi = PAGES.findIndex((p) => p.id === S.page);
  hlY.target = plateTop(pi);
  const y = hlY.step(dt);
  const moving = Math.abs(hlY.target - y);
  tabHl.style.left = RAIL_X + "px"; tabHl.style.top = y + "px";
  tabHl.style.transform = `scale(${(1 - Math.min(0.08, moving / 600)).toFixed(4)}, ${(1 + Math.min(0.12, moving / 400)).toFixed(4)})`;
  tabs.forEach((tb, i) => {
    tb.e.classList.toggle("on", Math.abs(y - tb.y) < 30);
    let s = 1, a = amt, dx = 0;
    if (S.open) { const l = K.land(t - S.openAt - i * 0.03, K.Presets.Stamp, 1.6, 1); s = l.s; a = l.a; dx = -30 * (1 - K.outCubic(K.clamp((t - S.openAt - i * 0.03) / 0.25, 0, 1))); }
    else { const dr = K.dry(t - S.closeAt - (4 - i) * 0.015, 1.1); s = dr.s; a = dr.a; }
    tb.e.style.opacity = tb.bg.style.opacity = a.toFixed(3);
    tb.e.style.transform = tb.bg.style.transform = `translateX(${dx.toFixed(2)}px) scale(${s.toFixed(4)})`;
    if (i === pi) { tabHl.style.opacity = a.toFixed(3); }
  });
  const ch = closeHover.step(dt);
  let cs = 1, ca = amt;
  if (S.open) { const l = K.land(t - S.openAt - 0.2, K.Presets.Dot, 1.6); cs = l.s; ca = l.a; }
  closeE.style.opacity = ca.toFixed(3);
  closeE.style.transform = `scale(${(cs * (1 + 0.05 * ch)).toFixed(4)})`;
  closeE.style.boxShadow = ch > 0.01 ? `0 0 0 2px rgba(255,255,255,${(0.3 * ch).toFixed(3)})` : "none";
}
function renderToasts(t, dt) {
  S.toasts = S.toasts.filter((x) => { if (t - x.at > 3.2) { x.e.remove(); return false; } return true; });
  S.toasts.slice(3).forEach((x) => { x.at = Math.min(x.at, t - 2.9); });
  S.toasts.forEach((x, i) => {
    x.y.target = TOAST_Y + i * 54;
    const y = x.y.step(dt), age = t - x.at;
    const a = age < 0.18 ? age / 0.18 : age > 2.9 ? Math.max(0, 1 - (age - 2.9) / 0.3) : 1;
    x.e.style.opacity = (a * (i > 2 ? 0 : 1)).toFixed(3);
    x.e.style.transform = `translate(-50%, ${y.toFixed(1)}px) scale(${(age < 0.18 ? 0.92 + 0.08 * K.outBack(age / 0.18) : 1).toFixed(4)})`;
  });
}
function renderHud(t, dt) {
  const lobby = S.scene === "lobby";
  const h = S.btnHover.step(dt);
  const n = powersOn();
  adminBtn.style.display = adminKey.style.display = badge.style.display = lobby ? "block" : "none";
  adminRow.style.display = lobby ? "none" : "flex";
  const press = K.press(t - S.btnPressAt, 1);
  const openK = S.open ? 1 : 0;
  if (lobby) {
    const bob = Math.sin(t * 2.2) * 1.5;
    adminBtn.style.left = LOBBY_BTN.x - 52 + "px"; adminBtn.style.top = LOBBY_BTN.y - 52 + "px";
    // the lobby HUD steps aside while a menu is open (as it does for the Shop and Loadouts): the badge shrinks away
    const away = openAmount(t);
    adminBtn.style.opacity = adminKey.style.opacity = (1 - away).toFixed(3);
    adminBtn.style.transform = `translateY(${(bob - 4 * h).toFixed(2)}px) scale(${((1 + 0.07 * h) * press * (1 - 0.3 * away)).toFixed(4)}) rotate(${(-6 * h).toFixed(2)}deg)`;
    adminBtn.querySelector(".glow").style.opacity = (0.9 * openK * (1 - away)).toFixed(3);
    adminKey.style.left = LOBBY_BTN.x - 30 + "px"; adminKey.style.top = LOBBY_BTN.y + 48 + "px";
    badge.textContent = String(n);
    badge.style.left = LOBBY_BTN.x + 22 + "px"; badge.style.top = LOBBY_BTN.y - 60 + "px";
    badge.style.opacity = n > 0 ? (1 - away).toFixed(3) : "0";
    badge.style.transform = `scale(${K.punch(t - S.countAt, 1.35, 1).toFixed(4)})`;
  } else {
    adminRow.style.left = MATCH_ROW.right - 300 + "px"; adminRow.style.width = "300px"; adminRow.style.justifyContent = "flex-end";
    adminRow.style.top = MATCH_ROW.y - 24 + "px";
    adminRow.style.transform = `translateX(${(-6 * h).toFixed(2)}px) scale(${((1 + 0.04 * h) * press).toFixed(4)})`;
    const chip = adminRow.querySelector(".chip");
    chip.textContent = `${n} ON`;
    chip.style.opacity = n > 0 ? "1" : "0";
    chip.style.transform = `scale(${K.punch(t - S.countAt, 1.3, 1).toFixed(4)})`;
    adminRow.querySelector(".cap").style.transform = `translateY(${(3 * K.clamp(1 - (t - S.keyAt) / 0.18, 0, 1)).toFixed(2)}px)`;
  }
}
function tick(dt) {
  S.t += dt;
  const t = S.t;
  runTimers(t);
  runDemo(t);
  stepCursor(t);
  const amt = openAmount(t);
  const sc = SCENES[S.scene];
  scrim.style.opacity = (sc.scrim * amt).toFixed(3);
  bg.style.filter = sc.blur ? `blur(${(sc.blur * amt).toFixed(2)}px)` : "none";
  panel.style.display = S.open || t - S.closeAt < 0.6 ? "block" : "none";
  for (const p of PAGES) for (const r of p.rows) renderRow(r, t, dt);
  renderRail(t, dt);
  renderList(t);
  renderToasts(t, dt);
  renderHud(t, dt);
  const ka = t - S.keyAt;
  keyToast.style.opacity = (ka < 0 ? 0 : ka < 0.12 ? ka / 0.12 : ka < 1.1 ? 1 : Math.max(0, 1 - (ka - 1.1) / 0.25)).toFixed(3);
  keyToast.style.transform = `scale(${(ka < 0.25 ? K.press(ka, 1) : 1).toFixed(4)})`;
  if (S.captions && S.cap) { captionE.classList.add("on"); if (captionE.textContent !== S.cap) captionE.textContent = S.cap; }
  else captionE.classList.remove("on");
  if (demo && S.endAt === null && t >= demo.dur - 0.05) S.endAt = t;
  if (S.endAt !== null && demo && demo.end && !S.recording) {
    endCard.classList.add("on");
    endCard.querySelector(".ec-title").textContent = demo.end[0];
    endCard.querySelector(".ec-sub").textContent = demo.end[1];
  }
}

// ------------------------------------------------------------------------------------------------ scenes, demos, recording hooks
function resetAll(scene) {
  timers = []; S.scene = scene; S.t = 0; S.open = false; S.openAt = -99; S.closeAt = -99;
  S.page = "powers"; S.prevPage = null; S.pageAt = -99; S.dd = null; S.drag = null; S.endAt = null; S.cap = null;
  S.keyAt = -99; S.btnPressAt = -99; S.countAt = -99;
  listLayer.innerHTML = ""; toastLayer.innerHTML = ""; S.toasts = [];
  for (const p of PAGES) for (const r of p.rows) {
    if (r.kind !== "empty") r.v = r.v0;
    if (r.kind === "toggle") r.onE.v = r.onE.target = r.v ? 1 : 0;
    if (r.kind === "slider") r.fracE.v = r.fracE.target = frac(r);
    if (r.kind === "dropdown") setDdLabel(r, r.v);
    r.okAt = r.errAt = r.pendAt = r.flipAt = r.stepAt = r.pickAt = r.armedAt = -99;
    r.hover.v = r.hover.target = 0;
  }
  S.lastCount = 0; hlY.v = hlY.target = plateTop(0);
  bg.style.backgroundImage = `url(${asset(SCENES[scene].bg)})`;
  endCard.classList.remove("on");
  cur.x = scene === "lobby" ? 1150 : 1250; cur.y = scene === "lobby" ? 640 : 760; cur.to = null; cur.dragging = null; cur.clickAt = -99;
}
function startDemo(name, captions) {
  demo = { ...DEMOS[name], steps: DEMOS[name].steps.map((s) => ({ ...s })) };
  S.demoName = name; S.captions = !!captions;
  resetAll(demo.scene);
}
function tryMode(scene) { demo = null; S.demoName = null; S.captions = false; S.recording = false; resetAll(scene); }
window.__admin = {
  S,
  demo(name, captions = false) { S.recording = true; startDemo(name, captions); S.playing = false; return demo.scene; },
  run(to, step = 1 / 60) { S.playing = false; while (S.t < to - 1e-9) tick(Math.min(step, to - S.t)); return S.t; },
  durations: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, v.dur])),
  // a settled still: open on a page, optional setup (powers on etc.)
  still(scene, page, setup) {
    S.recording = true; demo = null; S.captions = false; resetAll(scene); S.playing = false;
    openPanel("key"); this.run(0.9);
    if (page) { setPage(page); this.run(1.8); }
    if (setup) setup(window.__admin_api);
    this.run(S.t + 1.2);
    for (const x of S.toasts) x.e.remove(); S.toasts = [];
    return S.t;
  },
};
window.__admin_api = { rowOf, setToggle: (pg, key, on) => setToggle(rowOf(pg, key), on), set: (pg, key, v) => { const r = rowOf(pg, key); r.v = v; if (r.lab) setDdLabel(r, v); } };

// ------------------------------------------------------------------------------------------------ viewer controls
let last = performance.now();
function loop(now) {
  const dt = Math.min(0.05, (now - last) / 1000) * (S.playing ? S.speed : 0);
  last = now;
  tick(dt);
  requestAnimationFrame(loop);
}
function fit() { const k = wrap.clientWidth / W; stage.style.transform = `scale(${k})`; }
window.addEventListener("resize", fit);
function stagePoint(ev) { const r = wrap.getBoundingClientRect(); const k = r.width / W; return [(ev.clientX - r.left) / k, (ev.clientY - r.top) / k]; }
wrap.addEventListener("pointermove", (ev) => {
  if (demo) return;
  const [x, y] = stagePoint(ev); S.mouse = [x, y];
  if (S.drag) dragTo(x); else hoverAt(x, y);
});
wrap.addEventListener("pointerleave", () => { if (!demo) { S.mouse = null; hoverAt(-99, -99); } });
wrap.addEventListener("pointerdown", (ev) => {
  if (endCard.contains(ev.target)) return;
  wrap.focus({ preventScroll: true });
  if (demo) { tryMode(S.scene); }
  const [x, y] = stagePoint(ev);
  if (S.endAt !== null) return;
  hit(x, y, "click");
});
window.addEventListener("pointerup", () => { if (S.drag) endDrag(); });
document.addEventListener("keydown", (e) => {
  if (!wrap.matches(":hover") && document.activeElement !== wrap) return;
  if (e.key === "]") { if (demo) tryMode(S.scene); pressKey("]"); e.preventDefault(); }
  else if (e.key === "Escape") { pressKey("Esc"); e.preventDefault(); }
});
document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => { S.recording = false; startDemo(b.dataset.demo, b.dataset.captions === "1"); S.playing = true; wrap.focus({ preventScroll: true }); }));
document.querySelectorAll("[data-try]").forEach((b) => b.addEventListener("click", () => {
  document.querySelectorAll("[data-try]").forEach((x) => x.setAttribute("aria-pressed", String(x === b)));
  tryMode(b.dataset.try); S.playing = true; wrap.focus({ preventScroll: true });
}));
const ecr = document.getElementById("ecReplay");
if (ecr) ecr.addEventListener("click", (ev) => { ev.stopPropagation(); if (S.demoName) { startDemo(S.demoName, S.captions); S.playing = true; } });
const pauseB = document.getElementById("pause");
if (pauseB) pauseB.addEventListener("click", () => { S.playing = !S.playing; pauseB.textContent = S.playing ? "Pause" : "Play"; pauseB.setAttribute("aria-pressed", String(!S.playing)); });
const speedS = document.getElementById("speed");
if (speedS) speedS.addEventListener("change", (e) => { S.speed = +e.target.value; });

async function boot() {
  try { await document.fonts.load('27px "Fredoka One"'); } catch (_) { /* fallback */ }
  try { await document.fonts.load('27px "FredokaLocal"'); } catch (_) { /* fallback */ }
  // re-fit titles now that the face is loaded
  for (const p of PAGES) for (const r of p.rows) if (r.titleE) {
    const maxW = ctrlLeft(r) - 28;
    r.titleE.style.fontSize = fitPx(r.title, maxW, 27).toFixed(1) + "px";
    r.subE.style.fontSize = fitPx(r.sub, maxW, 17, 12).toFixed(1) + "px";
    if (r.btns) r.btns.forEach((e) => { e.style.fontSize = fitPx(e.textContent, btnW(r) - 8, 15, 11).toFixed(1) + "px"; });
  }
  fit();
  tryMode("lobby");
  openPanel("key"); window.__admin.run(1.2); S.keyAt = -99; // the page opens on the panel at rest
  S.recording = false; S.playing = true;
  const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  if (reduced && pauseB) { S.playing = false; pauseB.textContent = "Play"; }
  requestAnimationFrame((n) => { last = n; loop(n); });
  window.isReady = true;
}
boot();
