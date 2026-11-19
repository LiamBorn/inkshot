// InkShot Settings preview: the Figma frames InkShotSettings1-4 rebuilt at 1920x1080, animated and fully clickable.
// One deterministic clock: the scene is stepped at a fixed dt, so recordings (tools/record.mjs) are exact.
//   window.__st.demo(name, captions) then window.__st.run(t)   (t = seconds from the start of the demo)
// Every button works the same way for the demos and for a person: the demo cursor calls pointerDown/Up/Move,
// keyDown and wheel, exactly like the real mouse does (see PLAN.md §5 for the in-game wiring).
const W = 1920, H = 1080, DT = 1 / 120;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const inCubic = (u) => u * u * u;
const inOutSine = (u) => -(Math.cos(Math.PI * u) - 1) / 2;
const outBack = (u, s = 1.70158) => 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2);
const seg = (t, s, d) => clamp((t - s) / d, 0, 1);
const f2 = (x) => (Math.round(x * 100) / 100).toString();
// punch: quick press squash then pop (scale), 0 when idle
const punch = (age, squash = 0.92, peak = 1.06) => {
  if (age < 0 || age > 0.24) return 1;
  if (age < 0.06) return lerp(1, squash, outCubic(age / 0.06));
  if (age < 0.13) return lerp(squash, peak, outCubic((age - 0.06) / 0.07));
  return lerp(peak, 1, outCubic((age - 0.13) / 0.11));
};
const ASSET = (name) => (window.ST_ASSETS && window.ST_ASSETS[name]) || "art/" + name;

// ---------------------------------------------------------------- data (labels/ranges from the Figma frames)
const ICONS = {
  general: `<svg width="20.16" height="22.08" viewBox="0 0 20.16 22.08"><path fill-rule="evenodd" d="M16.8084 8.4108L19.5552 9.1584V12.9216L16.8084 13.6692L16.6992 13.938L18.1104 16.4076L15.4476 19.0704L12.978 17.6592L12.7092 17.7684L11.9616 20.5152H8.1984L7.4508 17.7684L7.182 17.6592L4.7124 19.0704L2.0496 16.4076L3.4608 13.938L3.3516 13.6692L0.6048 12.9216V9.1584L3.3516 8.4108L3.4608 8.142L2.0496 5.6724L4.7124 3.0096L7.182 4.4208L7.4508 4.3116L8.1984 1.5648H11.9616L12.7092 4.3116L12.978 4.4208L15.4476 3.0096L18.1104 5.6724L16.6992 8.142L16.8084 8.4108ZM13.104 11.04A3.024 3.024 0 1 0 7.056 11.04A3.024 3.024 0 1 0 13.104 11.04Z" fill="#fff"/></svg>`,
  crosshair: `<svg width="22.59" height="24.31" viewBox="0 0 22.5895 24.3148"><circle cx="11.2948" cy="11.52" r="7.2184" stroke="#fff" stroke-width="2.208" fill="none"/><circle cx="11.2948" cy="11.52" r="2.038" fill="#fff"/><path d="M11.2948 1.32923V6.42462M11.2948 16.6154V21.7108M1.104 11.52H6.19938M16.3902 11.52H21.4855" stroke="#fff" stroke-width="2.208" stroke-linecap="round"/></svg>`,
  controls: `<svg width="20.16" height="16.42" viewBox="0 0 20.16 16.4193"><path d="M17.2276 4.19782H2.93236C1.92018 4.19782 1.09964 5.01836 1.09964 6.03055V12.0785C1.09964 13.0907 1.92018 13.9113 2.93236 13.9113H17.2276C18.2398 13.9113 19.0604 13.0907 19.0604 12.0785V6.03055C19.0604 5.01836 18.2398 4.19782 17.2276 4.19782Z" stroke="#fff" stroke-width="2.016" fill="none"/><path d="M7.33091 4.01455V1.72364H10.08" stroke="#fff" stroke-width="1.83273" fill="none"/><path d="M4.12364 6.94691H5.95636V8.77964H4.12364ZM7.78909 6.94691H9.62182V8.77964H7.78909ZM11.4545 6.94691H13.2873V8.77964H11.4545ZM15.12 6.94691H16.4945V8.77964H15.12ZM5.95636 10.2458H14.2036V11.8953H5.95636Z" fill="#fff"/></svg>`,
  credits: `<svg width="19.2" height="23.58" viewBox="0 0 19.2 23.58"><circle cx="9.6" cy="6.24" r="5.28" fill="#fff"/><path d="M0.96 21.12C0.96 15.36 4.8 12.48 9.6 12.48C14.4 12.48 18.24 15.36 18.24 21.12V22.08H0.96Z" fill="#fff"/></svg>`,
};
const X_ICON = `<svg width="24" height="24" viewBox="0 0 24 24"><path d="M5 5L19 19M19 5L5 19" stroke="#2a0204" stroke-width="7" stroke-linecap="round"/><path d="M5 5L19 19M19 5L5 19" stroke="#fff" stroke-width="4" stroke-linecap="round"/></svg>`;
const MOUSE = (side) => `<svg class="mouse" width="19" height="27" viewBox="0 0 19 27"><rect x="1.2" y="1.2" width="16.6" height="24.6" rx="8.3" fill="#fff" stroke="#151515" stroke-width="1.6"/>
  <path d="${side === "L" ? "M9.5 1.6 A8 8 0 0 0 1.6 9.6 L1.6 11 L9.5 11Z" : side === "R" ? "M9.5 1.6 A8 8 0 0 1 17.4 9.6 L17.4 11 L9.5 11Z" : "M8 5 h3 v6 h-3z"}" fill="#e3202a"/>
  <path d="M1.6 11 H17.4 M9.5 1.6 V11" stroke="#151515" stroke-width="1.4"/></svg>`;

const TABS = [
  { id: "general", label: "GENERAL", x: 0, w: 280.32 },
  { id: "crosshair", label: "CROSSHAIR", x: 300.48, w: 305.28 },
  { id: "controls", label: "CONTROLS", x: 626.88, w: 293.76 },
  { id: "credits", label: "CREDITS", x: 942.72, w: 269.76 },
];
const Hd = (label) => ({ kind: "hdr", label });
const Sl = (id, label, min, max, step, def, title, info, fmt) => ({ kind: "slider", id, label, min, max, step, def, title, info, fmt });
const Tg = (id, label, def, title, info) => ({ kind: "toggle", id, label, def, title, info });
const Ch = (id, label, options, def, title, info) => ({ kind: "choice", id, label, options, def, title, info });
const Bd = (id, label, p, s, info) => ({ kind: "bind", id, label, def: [p, s], title: label.toUpperCase(), info });
let crN = 0;
const Cr = (name, role) => ({ kind: "credit", id: "cr" + ++crN, name, role });
const pct = (v) => f2(v);
const ROWS = {
  general: [
    Hd("GAMEPLAY"),
    Sl("camSens", "Camera Sensitivity", 0.2, 3, 0.05, 1, "CAMERA SENSITIVITY", "How fast the camera turns with the mouse.<br><br>On a controller or a phone this row shows that device's own speed."),
    Sl("aimSens", "Aiming Sensitivity", 0.2, 3, 0.05, 1, "AIMING SENSITIVITY", "Camera speed while you aim (right mouse button zoom), on top of the speed above.<br><br>Lower it for steadier long shots."),
    Tg("thirdPerson", "Third Person Camera", true, "THIRD PERSON CAMERA", "ON: the camera sits behind your character (the normal view).<br><br>OFF: first person, from your character's eyes. Squid form, swimming and Super Jumps always use third person."),
    Sl("fov", "Field of View (FOV)", 65, 100, 1, 82, "FIELD OF VIEW", "How wide the camera sees, in degrees across the screen.<br><br>Higher shows more of the map. Lower makes everything bigger."),
    Sl("aimFov", "Aiming FOV Scale", 0, 1, 0.05, 1, "AIMING FOV SCALE", "How far each gun zooms in while you aim.<br><br>1 = the gun's full zoom. 0 = no zoom at all."),
    Tg("toggleAim", "Toggle Aim", false, "TOGGLE AIM", "OFF: hold the right mouse button to aim.<br><br>ON: click once to start aiming, click again to stop."),
    Tg("invertY", "Invert Camera Y", false, "INVERT CAMERA Y", "ON: moving the mouse up looks down."),
    Tg("toggleSquid", "Toggle Squid", false, "TOGGLE SQUID", "OFF: hold Shift to stay a squid.<br><br>ON: press once to turn into a squid, press again to turn back."),
    Sl("shake", "Camera Shake", 0, 100, 5, 100, "CAMERA SHAKE", "How much the camera shakes from blasts and hits. 0 turns it off."),
    Hd("AUDIO"),
    Sl("volMaster", "Master", 0, 100, 5, 80, "MASTER", "Volume of everything."),
    Sl("volWeapons", "Weapons", 0, 100, 5, 100, "WEAPONS", "Shots, reloads, empty clicks and weapon switches."),
    Sl("volMove", "Movement", 0, 100, 5, 100, "MOVEMENT", "Footsteps, jumps, landings, swimming and squid sounds."),
    Sl("volSfx", "Effects", 0, 100, 5, 85, "EFFECTS", "Everything else in the match: splats, paint, grenades, Specials, hits."),
    Sl("volMusic", "Music", 0, 100, 5, 60, "MUSIC", "Volume of the lobby and match music."),
    Sl("volUi", "Interface", 0, 100, 5, 85, "INTERFACE", "Button clicks, menus and call-outs."),
    Hd("GRAPHICS"),
    Ch("quality", "Quality", ["AUTO", "LOW", "MED", "HIGH"], 0, "QUALITY", "How detailed the ink and effects are.<br><br>AUTO follows your device and Roblox's graphics level."),
    Tg("fps", "Show FPS", false, "SHOW FPS", "Shows frames per second and ping in the corner."),
    Tg("cbInk", "Colour-Blind Inks", false, "COLOUR-BLIND INKS", "Swaps the team inks for a pair that is easy to tell apart for every kind of colour blindness."),
  ],
  crosshair: [
    Hd("SIZE"),
    Sl("dot", "Dot Thickness", 0, 10, 1, 3, "DOT THICKNESS", "Size of the centre dot.<br><br>0 hides the dot."),
    Sl("barThick", "Bar Thickness", 0, 10, 1, 3, "BAR THICKNESS", "Thickness of the crosshair's four bars."),
    Sl("barLen", "Bar Length", 0, 30, 1, 8, "BAR LENGTH", "Adjusts the length of the crosshair's bars.<br><br>0 hides the bars."),
    Hd("COLOR"),
    Sl("red", "Red", 0, 255, 1, 255, "RED", "How much red is in the crosshair.<br><br>255 / 255 / 255 is white."),
    Sl("green", "Green", 0, 255, 1, 255, "GREEN", "How much green is in the crosshair.<br><br>255 / 255 / 255 is white."),
    Sl("blue", "Blue", 0, 255, 1, 255, "BLUE", "How much blue is in the crosshair.<br><br>255 / 255 / 255 is white."),
    Hd("STROKE"),
    Tg("stroke", "Enabled", true, "STROKE", "A dark outline around the crosshair, so it stays readable on bright ink."),
    Sl("strokeT", "Transparency", 0, 1, 0.05, 0.2, "STROKE TRANSPARENCY", "How see-through the outline is.<br><br>0 = solid. 1 = invisible."),
  ],
  controls: [], // filled by setControls (PLAN.md §5.3)
  credits: [
    Hd("PRODUCTION"), Cr("@NightKillerYT", "Co-Founder"), Cr("@LiamBorn", "Co-Founder"),
    Hd("PROGRAMMING"), Cr("@NightKillerYT", "Gameplay Programmer"), Cr("@LiamBorn", "Gameplay Programmer"),
    Hd("3D/2D ART"), Cr("@NightKillerYT", "3D Modeller"), Cr("@NightKillerYT", "Map Builder"), Cr("@LiamBorn", "UI Designer"),
  ],
};
const BIND_TIP = "<br><br>Click a box, then press a key or mouse button. Esc cancels. Backspace clears the second box.";
function setControls(list) { ROWS.controls = list.map((r) => (r.kind === "bind" ? { ...r, info: r.info + BIND_TIP } : r)); }
setControls([
  Hd("COMBAT"),
  Bd("shoot", "Shoot", "LMB", null, "Fire your weapon. Hold to keep firing."),
  Bd("aim", "Aim", "RMB", null, "Zoom in with your gun (aim down sights)."),
  Bd("reload", "Reload", "R", null, "Refill your ink now instead of waiting."),
  Bd("melee", "Melee", "F", null, "Quick melee swing."),
  Bd("grenade", "Grenade", "G", null, "Throw a grenade (costs half your ink)."),
  Bd("inspect", "Inspect", "V", null, "Look over the gun in your hands."),
  Hd("MOVEMENT"),
  Bd("squid", "Squid Form", "SHIFT", "RSHIFT", "Hold to turn into a squid and swim through your ink."),
  Bd("jump", "Jump", "SPACE", null, "Jump."),
  Bd("slide", "Crouch / Slide", "C", "LCTRL", "Slide while running."),
  Hd("EQUIPMENT"),
  Bd("slot1", "Primary", "1", null, "Switch to your primary weapon."),
  Bd("slot2", "Secondary", "2", null, "Switch to your secondary weapon."),
  Bd("slot3", "Utility", "3", null, "Switch to your utility."),
  Bd("special", "Special", "4", "Q", "Use your Special when its gauge is full."),
  Hd("INTERFACE"),
  Bd("emote", "Emote", "B", null, "Open the emote wheel."),
  Bd("map", "Map", "M", null, "Hold to see the map."),
  Bd("board", "Score-Board", "TAB", null, "Hold to see the score-board."),
  Bd("lobby", "Lobby", "L", null, "Go back to the lobby."),
  Bd("cursor", "Free Cursor", "ALT", null, "Hold to free the mouse and click the HUD."),
]);

// ---------------------------------------------------------------- layout (design px, Figma frames 2-4)
const L = {
  tabsX: 356, tabsY: 164, tabH: 50,
  close: { x: 1597, y: 164, w: 50, h: 50 },
  listX: 357, listY: 233, listH: 683, listW: 783, listWWide: 1217,
  rowW: 764, rowWWide: 1196,
  info: { x: 1148, y: 233, w: 424, h: 685 },
  resetAll: { y: 931, w: 213.12, h: 54.72 },
  track: { x: 512.6, w: 211.2 }, knobH: 25.9,
  pills: { off: 577.6, on: 666.6, y: 10.6 },
  binds: [603.8, 678.7], bindY: 12.5,
};
const rowH = (r) => (r.kind === "hdr" ? 62 : r.kind === "bind" ? 88 : 70);
const slotGapBefore = (r, i) => (r.kind === "hdr" && i > 0 ? 10 : 0);
const slotGapAfter = (r) => (r.kind === "hdr" ? 12 : 0);
const fullSlot = (r, i) => slotGapBefore(r, i) + rowH(r) + slotGapAfter(r);
const CHOICE_W = 62, CHOICE_GAP = 7;
const choiceX = (r, j) => 746.6 - (r.options.length - j) * CHOICE_W - (r.options.length - 1 - j) * CHOICE_GAP;
const knobW = (r) => (r.max >= 100 ? 46 : 42);
const fmt = (r, v) => (r.step >= 1 ? String(Math.round(v)) : f2(v));

// ---------------------------------------------------------------- DOM
const stage = document.getElementById("stage");
const el = (tag, cls, parent, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html !== undefined) e.innerHTML = html; if (parent) parent.appendChild(e); return e; };
const bgE = el("div", "bg", stage);
const dimE = el("div", "dim", stage);
const topbar = el("div", "topbar", stage, `<div class="rb"><i></i></div><div class="tpill">
  <svg style="left:17px;top:17px" width="24" height="17" viewBox="0 0 24 17"><path d="M2 2.5H22M2 8.5H22M2 14.5H22" stroke="#fff" stroke-width="2.6" stroke-linecap="round"/></svg>
  <svg style="left:66px;top:15px" width="26" height="23" viewBox="0 0 26 23"><path d="M3 3h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H11l-5 4v-4H3a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z" fill="none" stroke="#fff" stroke-width="2.2"/></svg>
  <svg style="left:116px;top:11px" width="23" height="28" viewBox="0 0 23 28"><rect x="7" y="2" width="9" height="15" rx="4.5" fill="none" stroke="#fff" stroke-width="2.2"/><path d="M3.5 13a8 8 0 0 0 16 0M11.5 21v4" stroke="#fff" stroke-width="2.2" fill="none"/><path d="M3 25L20 3" stroke="#e3202a" stroke-width="2.4"/></svg></div>`);
const hud = el("div", "hudhint", stage, ["Emote|B", "Settings|K", "Slide|C", "Inspect|V"].map((s) => { const [a, b] = s.split("|"); return `<div class="k tx">${a} <span class="cap">${b}</span></div>`; }).join(""));
const ui = el("div", "ui", stage);
const tabEls = TABS.map((tb, i) => {
  const e = el("div", "blk tab", ui, `<div class="face2"></div><div class="gloss"></div>${ICONS[tb.id]}<span class="tx">${tb.label}</span>`);
  Object.assign(e.style, { left: L.tabsX + tb.x + "px", top: L.tabsY + "px", width: tb.w + "px" });
  return e;
});
const tabInd = el("div", "tabind", ui);
const closeE = el("div", "redbtn close", ui, `<div class="gloss"></div><div class="glow"></div>${X_ICON}`);
Object.assign(closeE.style, { left: L.close.x + "px", top: L.close.y + "px", width: "50px", height: "50px" });
const listE = el("div", "list", ui);
const scroller = el("div", "scroller", listE);
const sbar = el("div", "sbar", ui);
const infoE = el("div", "info", ui, `<div class="back"></div>`);
Object.assign(infoE.style, { left: L.info.x + "px", top: L.info.y + "px", width: L.info.w + "px", height: L.info.h + "px" });
const prevE = el("div", "prev", infoE, `<img alt="" src="${ASSET("xh_scene.jpg")}"><div class="vig"></div><div class="xh"><i class="d"></i><i class="b1"></i><i class="b2"></i><i class="b3"></i><i class="b4"></i></div>`);
Object.assign(prevE.style, { left: "17.3px", top: "11.5px", width: "395.5px", height: "269.8px" });
const prevImg = prevE.querySelector("img");
const xhE = prevE.querySelector(".xh");
const xhParts = [...xhE.querySelectorAll("i")];
const ihdr = el("div", "ihdr", infoE, `<div class="gloss"></div><div class="lbl tx a"></div><div class="lbl tx b"></div>`);
const ihA = ihdr.querySelector(".a"), ihB = ihdr.querySelector(".b");
const descE = el("div", "desc tx", infoE);
const noteE = el("div", "note tx", infoE);
const resetE = el("div", "redbtn", infoE, `<div class="gloss"></div><div class="glow"></div><span class="tx red">RESET</span>`);
Object.assign(resetE.style, { left: "128.6px", top: "604.8px", width: "167px", height: "53.8px" });
const resetAllE = el("div", "redbtn", ui, `<div class="gloss"></div><div class="glow"></div><span class="tx red">RESET ALL</span>`);
const resetAllLbl = resetAllE.querySelector("span");
Object.assign(resetAllE.style, { top: L.resetAll.y + "px", width: L.resetAll.w + "px", height: L.resetAll.h + "px" });
const versionE = el("div", "version", ui, "v12544 (BETA) • United States • 32ms");
const toastE = el("div", "toast", ui, "<div></div>");
const rippleE = el("div", "ripple", stage);
const keychip = el("div", "keychip tx", stage, `<span class="keycap"></span><span class="what"></span>`);
const captionE = el("div", "caption", stage);
const cursorE = el("div", "cursor", stage, `<svg width="34" height="40" viewBox="0 0 34 40"><path d="M3 2 L3 31 L11 24 L16 37 L22 34 L17 22 L28 22 Z" fill="#fff" stroke="#0a0712" stroke-width="3" stroke-linejoin="round"/></svg>`);

// ---------------------------------------------------------------- state
let S;
const defaults = () => { const v = {}, b = {}; for (const k in ROWS) for (const r of ROWS[k]) { if (r.kind === "slider" || r.kind === "toggle" || r.kind === "choice") v[r.id] = r.def; if (r.kind === "bind") b[r.id] = [...r.def]; } return { v, b }; };
function freshState(opt = {}) {
  const d = defaults();
  return {
    t: 0, phase: opt.open ? "open" : "closed", openAt: -10, closeAt: -10,
    tab: opt.tab || 0, shownTab: opt.tab || 0, tabAt: -10, tabFrom: opt.tab || 0, rebuildAt: null, buildAt: -10, stagger: 0.035,
    v: d.v, b: d.b, tweens: {}, hov: {}, hoverId: null, hoverCtl: null, focusId: null,
    infoId: null, infoPrev: null, infoAt: -10, note: null, noteAt: -10,
    drag: null, sdrag: null, listen: null, armedAt: -10, waveAt: -10, toast: null, toastAt: -10,
    press: {}, flash: {}, bad: {}, pillAt: {}, pillFrom: {}, xhAt: -10,
    scroll: 0, scrollT: 0, bg: opt.bg || "lobby",
    mx: -100, my: -100, down: false,
    cur: { x: opt.cx ?? 1500, y: opt.cy ?? 760, fx: 0, fy: 0, tx: 0, ty: 0, at: -10, dur: 0 },
    ripple: { x: 0, y: 0, at: -10 }, chip: { key: "", what: "", at: -10 },
    events: [], ei: 0, demo: opt.demo || null, captions: false,
  };
}

// tweens: tw(key, to, dur) starts from the current value; tv(key, fallback) reads it at S.t
function tv(key, fb) { const w = S.tweens[key]; if (!w) return fb; const u = clamp((S.t - w.at) / w.dur, 0, 1); return lerp(w.from, w.to, (w.ease || outCubic)(u)); }
function tw(key, to, dur, ease, fb) { const from = tv(key, fb ?? to); S.tweens[key] = { from, to, at: S.t, dur: Math.max(dur, 1e-4), ease }; }
const val = (id) => tv("v:" + id, S.v[id]);

// ---------------------------------------------------------------- list DOM per tab
let rowEls = [], builtTab = -1;
function buildList(tabIdx) {
  scroller.innerHTML = "";
  rowEls = ROWS[TABS[tabIdx].id].map((r, i) => {
    const slot = el("div", "slot", scroller);
    const row = el("div", "row " + (r.kind === "hdr" ? "hdr" : r.kind), slot);
    row.style.top = slotGapBefore(r, i) + "px";
    row.style.height = rowH(r) + "px";
    let h = `<div class="face"></div>`;
    if (r.kind !== "hdr") h += `<div class="lip"></div>`;
    h += `<div class="gloss"></div><div class="hl"></div>`;
    if (r.kind !== "hdr") h += `<div class="acc"></div><div class="sel"></div><div class="flash"></div>`;
    if (r.kind === "hdr") h += `<div class="lbl tx" style="top:${rowH(r) / 2 - 12}px">${r.label}</div>`;
    else if (r.kind === "credit") h += `<div class="lbl tx nm" style="top:20px">${r.name}</div><div class="lbl tx rl" style="top:20px">${r.role}</div>`;
    else h += `<div class="lbl tx" style="top:${(rowH(r) - 6.7) / 2 - 13}px">${r.label}</div>`;
    if (r.kind === "slider") {
      const kw = knobW(r);
      h += `<div class="mm tx" style="right:${764 - L.track.x + 11}px;top:22px">${fmt(r, r.min)}</div><div class="mm tx" style="left:${L.track.x + L.track.w + 11}px;top:22px">${fmt(r, r.max)}</div>
        <div class="track" style="left:${L.track.x}px;top:25.9px;width:${L.track.w}px"><div class="fill"></div></div>
        <div class="knob" style="top:16.8px;width:${kw}px"></div>`;
    } else if (r.kind === "toggle") {
      for (const side of ["off", "on"])
        h += `<div class="pill p${side}" style="left:${L.pills[side]}px;top:${L.pills.y}px"><div class="c ${side}"></div><div class="c dimc"></div><div class="gl"></div><div class="sweep"></div><span class="tx">${side.toUpperCase()}</span></div>`;
    } else if (r.kind === "choice") {
      r.options.forEach((opt, j) => { h += `<div class="pill cp${j}" style="left:${choiceX(r, j)}px;top:${L.pills.y}px;width:${CHOICE_W}px"><div class="c on"></div><div class="c dimc"></div><div class="gl"></div><div class="sweep"></div><span class="tx">${opt}</span></div>`; });
    } else if (r.kind === "bind") {
      for (let s = 0; s < 2; s++) h += `<div class="bslot s${s}" style="left:${L.binds[s]}px;top:${L.bindY}px"><div class="cap"></div><div class="dots tx">•••</div><div class="ring"></div><div class="bad"></div><div class="tmr"></div></div>`;
    }
    row.innerHTML = h;
    const q = (s) => row.querySelector(s);
    const o = { r, i, slot, row, lbl: q(".lbl"), hl: q(".hl"), acc: q(".acc"), sel: q(".sel"), flash: q(".flash") };
    if (r.kind === "slider") { o.fill = q(".fill"); o.knob = q(".knob"); o.kw = knobW(r); }
    if (r.kind === "toggle") o.pills = { off: q(".poff"), on: q(".pon") };
    if (r.kind === "choice") o.cpills = r.options.map((_, j) => q(".cp" + j));
    if (r.kind === "bind") o.slots = [0, 1].map((s) => { const b = q(".s" + s); return { b, cap: b.querySelector(".cap"), dots: b.querySelector(".dots"), ring: b.querySelector(".ring"), bad: b.querySelector(".bad"), tmr: b.querySelector(".tmr"), shown: undefined }; });
    return o;
  });
  builtTab = tabIdx;
}
const capHtml = (k) => {
  if (!k) return "";
  if (k === "LMB") return MOUSE("L");
  if (k === "RMB") return MOUSE("R");
  if (k === "MMB") return MOUSE("M");
  return `<span class="keycap${k.length > 2 ? " small" : ""}">${k}</span>`;
};

// ---------------------------------------------------------------- row geometry (current animated heights + scroll)
function rowAppear(o) {
  // dropdown: each slot grows from 0 to its full height in turn (UIListLayout + Size tween in Roblox)
  const i = Math.min(o.i, 14);
  const s = S.buildAt + i * S.stagger;
  const u = seg(S.t, s, 0.2);
  let h = outCubic(u), a = seg(S.t, s, 0.14), y = -10 * (1 - outCubic(u));
  if (S.phase === "closing") {
    const vis = visibleCount();
    const cs = S.closeAt + Math.max(0, vis - 1 - o.i) * 0.014;
    const c = seg(S.t, cs, 0.13);
    h *= 1 - inCubic(c) * 0.999; a *= 1 - c;
  }
  return { h, a, y };
}
let _visCount = 10;
function visibleCount() { return _visCount; }
function layoutRows() {
  let y = 0;
  for (const o of rowEls) { const ap = rowAppear(o); o.ap = ap; o.y = y; o.hNow = fullSlot(o.r, o.i) * ap.h; y += o.hNow; }
  return y;
}
const contentFull = () => rowEls.reduce((s, o) => s + fullSlot(o.r, o.i), 0);
const listWNow = () => tv("listW", S.tab === 3 ? L.listWWide : L.listW);
const rowWNow = () => lerp(L.rowW, L.rowWWide, (listWNow() - L.listW) / (L.listWWide - L.listW));
function rowScreenY(o) { return L.listY + o.y + slotGapBefore(o.r, o.i) - S.scroll; }
function findRow(id) { return rowEls.find((o) => o.r.id === id); }
function knobCenter(o, v) { const r = o.r, fr = (v - r.min) / (r.max - r.min); return L.track.x + o.kw / 2 + fr * (L.track.w - o.kw); }
function valueFromX(o, lx) { const r = o.r; let fr = (lx - L.track.x - o.kw / 2) / (L.track.w - o.kw); fr = clamp(fr, 0, 1); const v = r.min + fr * (r.max - r.min); return clamp(Math.round(v / r.step) * r.step, r.min, r.max); }

// ---------------------------------------------------------------- hit testing (what the pointer is over)
const inR = (x, y, rx, ry, rw, rh) => x >= rx && x <= rx + rw && y >= ry && y <= ry + rh;
const infoVisible = () => S.tab !== 3;
const resetAllX = () => L.listX + L.rowW / 2 - L.resetAll.w / 2;
function hit(x, y) {
  if (S.phase !== "open" && S.phase !== "opening") return null;
  layoutRows();
  for (let i = 0; i < 4; i++) if (inR(x, y, L.tabsX + TABS[i].x, L.tabsY, TABS[i].w, L.tabH)) return { k: "tab", i };
  if (inR(x, y, L.close.x, L.close.y, L.close.w, L.close.h)) return { k: "close" };
  if (S.tab !== 3 && inR(x, y, resetAllX(), L.resetAll.y, L.resetAll.w, L.resetAll.h)) return { k: "resetall" };
  if (infoVisible() && inR(x, y, L.info.x + 128.6, L.info.y + 604.8, 167, 53.8)) return { k: "reset" };
  const lw = listWNow();
  const sb = sbarRect();
  if (sb && inR(x, y, sb.x - 6, L.listY, 20, L.listH)) return { k: "sbar" };
  if (!inR(x, y, L.listX, L.listY, lw, L.listH)) return null;
  for (const o of rowEls) {
    const ry = rowScreenY(o), rh = rowH(o.r);
    if (o.r.kind === "hdr" || !inR(x, y, L.listX, ry, rowWNow(), rh)) continue;
    const lx = x - L.listX, ly = y - ry;
    if (o.r.kind === "slider" && lx >= L.track.x - 8 && lx <= L.track.x + L.track.w + 8 && ly >= 8 && ly <= 52) return { k: "slider", o };
    if (o.r.kind === "toggle") for (const side of ["off", "on"]) if (inR(lx, ly, L.pills[side], L.pills.y, 80, 40)) return { k: "pill", o, on: side === "on" };
    if (o.r.kind === "choice") for (let j = 0; j < o.r.options.length; j++) if (inR(lx, ly, choiceX(o.r, j), L.pills.y, CHOICE_W, 40)) return { k: "choice", o, j };
    if (o.r.kind === "bind") for (let s = 0; s < 2; s++) if (inR(lx, ly, L.binds[s], L.bindY, 65.3, 50.9)) return { k: "bind", o, s };
    return { k: "row", o };
  }
  return null;
}
function sbarRect() {
  const full = contentFull(); if (full <= L.listH + 1) return null;
  const h = Math.max(60, (L.listH * L.listH) / full);
  const y = L.listY + (S.scroll / (full - L.listH)) * (L.listH - h);
  return { x: L.listX + listWNow() - 11.2, y, h, max: full - L.listH };
}

// ---------------------------------------------------------------- actions (each one = a button in the plan)
function openPanel() {
  if (S.phase === "open" || S.phase === "opening") return;
  S.phase = "opening"; S.openAt = S.t; S.buildAt = S.t + 0.14; S.stagger = 0.035; S.scroll = S.scrollT = 0;
  S.tab = S.shownTab; S.infoId = null; S.listen = null; S.armedAt = -10;
  if (builtTab !== S.tab) buildList(S.tab);
  S.tweens.listW = null; S.tweens.info = null;
  pickInfo(firstRowId(S.tab));
}
function closePanel() {
  if (S.phase !== "open" && S.phase !== "opening") return;
  S.phase = "closing"; S.closeAt = S.t; S.listen = null; S.drag = null; S.sdrag = null;
}
function switchTab(i) {
  S.press["tab" + i] = S.t;
  if (i === S.tab || S.rebuildAt !== null) return;
  S.tabFrom = S.tab; S.tab = i; S.tabAt = S.t; S.rebuildAt = S.t + 0.1; S.listen = null; S.armedAt = -10;
  tw("listW", i === 3 ? L.listWWide : L.listW, 0.3, outCubic, S.tabFrom === 3 ? L.listWWide : L.listW);
  tw("info", i === 3 ? 0 : 1, 0.26, outCubic, S.tabFrom === 3 ? 0 : 1);
}
function firstRowId(tabIdx) { const r = ROWS[TABS[tabIdx].id].find((x) => x.kind !== "hdr" && x.kind !== "credit"); return r ? r.id : null; }
function pickInfo(id) { if (!id || id === S.infoId) return; S.infoPrev = S.infoId; S.infoId = id; S.infoAt = S.t; }
function rowDef(id) { for (const k in ROWS) for (const r of ROWS[k]) if (r.id === id) return r; return null; }
function setValue(id, v, glide) {
  const r = rowDef(id); if (!r) return;
  if (glide) tw("v:" + id, v, glide, outCubic, S.v[id]); else S.tweens["v:" + id] = null;
  if (r.kind === "slider" && S.v[id] !== v && TABS[S.tab].id === "crosshair") S.xhAt = S.t;
  S.v[id] = v;
}
function setToggle(id, on) {
  S.press["pill:" + id + (on ? "on" : "off")] = S.t;
  S.focusId = id; pickInfo(id);
  if (S.v[id] === on) return;
  S.pillAt[id] = S.t; S.v[id] = on; if (TABS[S.tab].id === "crosshair") S.xhAt = S.t;
}
function setChoice(id, j) {
  S.press["choice:" + id + ":" + j] = S.t; S.focusId = id; pickInfo(id);
  if (S.v[id] === j) return;
  S.pillFrom[id] = S.v[id]; S.pillAt[id] = S.t; S.v[id] = j;
}
function resetRow(id) {
  S.press.reset = S.t;
  const r = rowDef(id); if (!r) return;
  S.flash[id] = S.t;
  if (r.kind === "slider") setValue(id, r.def, 0.3);
  else if (r.kind === "toggle") { if (S.v[id] !== r.def) { S.pillAt[id] = S.t; S.v[id] = r.def; } }
  else if (r.kind === "choice") { if (S.v[id] !== r.def) { S.pillFrom[id] = S.v[id]; S.pillAt[id] = S.t; S.v[id] = r.def; } }
  else if (r.kind === "bind") { S.b[id] = [...r.def]; S.press["cap:" + id + ":0"] = S.t; S.press["cap:" + id + ":1"] = S.t; }
  if (TABS[S.tab].id === "crosshair") S.xhAt = S.t;
  note("Back to default");
}
function resetAll() {
  S.press.resetall = S.t;
  if (S.t - S.armedAt > 2.5) { S.armedAt = S.t; return; } // first press arms ("SURE?")
  S.armedAt = -10; S.waveAt = S.t;
  ROWS[TABS[S.tab].id].forEach((r, i) => {
    if (r.kind === "hdr" || r.kind === "credit") return;
    const at = S.t + i * 0.03;
    S.flash[r.id] = at;
    if (r.kind === "slider") { S.tweens["v:" + r.id] = { from: val(r.id), to: r.def, at, dur: 0.3, ease: outCubic }; S.v[r.id] = r.def; }
    else if (r.kind === "toggle") { if (S.v[r.id] !== r.def) { S.pillAt[r.id] = at; S.v[r.id] = r.def; } }
    else if (r.kind === "choice") { if (S.v[r.id] !== r.def) { S.pillFrom[r.id] = S.v[r.id]; S.pillAt[r.id] = at; S.v[r.id] = r.def; } }
    else if (r.kind === "bind") { if (S.b[r.id].join() !== r.def.join()) { S.press["cap:" + r.id + ":0"] = at; S.press["cap:" + r.id + ":1"] = at; } S.b[r.id] = [...r.def]; }
  });
  if (TABS[S.tab].id === "crosshair") S.xhAt = S.t + 0.15;
  toast(TABS[S.tab].label + " back to defaults");
}
function toast(text) { S.toast = text; S.toastAt = S.t; }
function note(text) { S.note = text; S.noteAt = S.t; }
function startListen(id, s) { S.focusId = id; pickInfo(id); S.listen = { id, s, at: S.t }; }
const KEYNAME = { " ": "SPACE", Shift: "SHIFT", Tab: "TAB", Alt: "ALT", Control: "CTRL", Enter: "ENTER" };
function bindKey(key) {
  const { id, s } = S.listen; S.listen = null;
  if (key === "Escape") { note("Cancelled"); return; }
  if (key === "Backspace" || key === "Delete") { if (s === 1) { S.b[id][1] = null; S.press["cap:" + id + ":1"] = S.t; note("Second box cleared"); } else note("The first box can't be empty"); return; }
  const k = KEYNAME[key] || key.toUpperCase();
  // the key moves here: whoever had it loses it; an action left with no key gets its default back (if free)
  for (const other in S.b) {
    if (other === id) continue;
    const bb = S.b[other];
    for (let j = 0; j < 2; j++) if (bb[j] === k) {
      bb[j] = null; S.bad[other + ":" + j] = S.t;
      const od = rowDef(other);
      if (!bb[0] && !bb[1]) {
        const free = !Object.entries(S.b).some(([n, x]) => n !== other && x.includes(od.def[0]));
        if (free && od.def[0] !== k) { bb[0] = od.def[0]; S.press["cap:" + other + ":0"] = S.t + 0.35; note(`${k} moved from ${od.label} · ${od.label} is back on ${od.def[0]}`); }
        else note(`${k} moved from ${od.label} · ${od.label} has no key now`);
      } else note(`${k} moved from ${od.label}`);
      if (!bb[0] && bb[1]) { bb[0] = bb[1]; bb[1] = null; }
    }
  }
  S.b[id][s] = k; S.press["cap:" + id + ":" + s] = S.t;
}
function adjustFocus(dir) {
  const o = findRow(S.focusId); if (!o) return;
  const r = o.r;
  if (r.kind === "slider") setValue(r.id, clamp(Math.round((S.v[r.id] + dir * r.step) / r.step) * r.step, r.min, r.max), 0.1);
  if (r.kind === "toggle") setToggle(r.id, dir > 0);
  if (r.kind === "choice") setChoice(r.id, clamp(S.v[r.id] + dir, 0, r.options.length - 1));
}
function moveFocus(dir) {
  const items = rowEls.filter((o) => o.r.kind !== "hdr" && o.r.kind !== "credit");
  if (!items.length) return;
  let i = items.findIndex((o) => o.r.id === S.focusId);
  i = i < 0 ? 0 : clamp(i + dir, 0, items.length - 1);
  S.focusId = items[i].r.id; pickInfo(S.focusId);
  const o = items[i], top = o.y + slotGapBefore(o.r, o.i), bot = top + rowH(o.r);
  if (top < S.scrollT) S.scrollT = top - 20; if (bot > S.scrollT + L.listH) S.scrollT = bot - L.listH + 20;
  S.scrollT = clamp(S.scrollT, 0, Math.max(0, contentFull() - L.listH));
}

// ---------------------------------------------------------------- input (the demo cursor uses the same three calls)
function pointerMove(x, y) {
  S.mx = x; S.my = y;
  if (S.drag) { const o = findRow(S.drag); if (o) { const v = valueFromX(o, x - L.listX); if (v !== S.v[o.r.id]) setValue(o.r.id, v); } }
  if (S.sdrag) { const sb = sbarRect(); if (sb) { const d = ((y - S.sdrag.y0) / (L.listH - sb.h)) * sb.max; S.scrollT = S.scroll = clamp(S.sdrag.s0 + d, 0, sb.max); } }
  const h = S.drag ? { k: "slider", o: findRow(S.drag) } : hit(x, y);
  S.hoverCtl = h ? h.k + (h.i ?? "") + (h.o ? ":" + h.o.r.id : "") + (h.on !== undefined ? (h.on ? "on" : "off") : "") + (h.s !== undefined ? ":" + h.s : "") + (h.j !== undefined ? ":" + h.j : "") : null;
  S.hoverId = h && h.o ? h.o.r.id : null;
  if (S.hoverId && h.o.r.kind !== "credit") pickInfo(S.hoverId);
}
function pointerDown(x, y) {
  pointerMove(x, y); S.down = true;
  const h = hit(x, y);
  if (S.listen && !(h && h.k === "bind" && h.o.r.id === S.listen.id && h.s === S.listen.s)) {
    // a mouse button while listening binds the mouse button (only the left one is used by demos for clicks elsewhere)
    S.listen = null; note("Cancelled");
  }
  if (!h) return;
  if (h.k === "tab") switchTab(h.i);
  else if (h.k === "close") { S.press.close = S.t; closePanel(); }
  else if (h.k === "resetall") resetAll();
  else if (h.k === "reset") resetRow(S.infoId);
  else if (h.k === "sbar") { const sb = sbarRect(); if (sb) S.sdrag = { y0: y, s0: S.scroll }; }
  else if (h.k === "slider") {
    S.focusId = h.o.r.id; pickInfo(S.focusId);
    const v = valueFromX(h.o, x - L.listX);
    const onKnob = Math.abs(x - L.listX - knobCenter(h.o, S.v[h.o.r.id])) < h.o.kw / 2 + 2;
    if (!onKnob) setValue(h.o.r.id, v, 0.14);
    S.drag = h.o.r.id; S.press["knob:" + S.drag] = S.t;
  } else if (h.k === "pill") setToggle(h.o.r.id, h.on);
  else if (h.k === "choice") setChoice(h.o.r.id, h.j);
  else if (h.k === "bind") startListen(h.o.r.id, h.s);
  else if (h.k === "row" && h.o.r.kind !== "credit") { S.focusId = h.o.r.id; pickInfo(S.focusId); }
}
function pointerUp() {
  S.down = false;
  if (S.drag) { S.press["knobUp:" + S.drag] = S.t; S.drag = null; }
  S.sdrag = null;
}
function keyDown(key) {
  if (S.listen) { bindKey(key); return; }
  const k = key.length === 1 ? key.toUpperCase() : key;
  if (k === "K") { if (S.phase === "open" || S.phase === "opening") closePanel(); else openPanel(); return; }
  if (S.phase !== "open" && S.phase !== "opening") return;
  if (k === "Escape") { S.press.close = S.t; closePanel(); }
  else if (k === "Q" || k === "E") switchTab((S.tab + (k === "E" ? 1 : 3)) % 4);
  else if (k === "ArrowDown" || k === "ArrowUp") moveFocus(k === "ArrowDown" ? 1 : -1);
  else if (k === "ArrowLeft" || k === "ArrowRight") adjustFocus(k === "ArrowRight" ? 1 : -1);
  else if (k === "Enter") { const o = findRow(S.focusId); if (o && o.r.kind === "toggle") setToggle(o.r.id, !S.v[o.r.id]); if (o && o.r.kind === "choice") setChoice(o.r.id, (S.v[o.r.id] + 1) % o.r.options.length); if (o && o.r.kind === "bind") startListen(o.r.id, 0); }
}
function wheel(dy) {
  if (S.phase !== "open") return;
  S.scrollT = clamp(S.scrollT + dy, 0, Math.max(0, contentFull() - L.listH));
}

// ---------------------------------------------------------------- simulation step
function step(dt) {
  S.t += dt;
  // demo events
  while (S.ei < S.events.length && S.events[S.ei].t <= S.t + 1e-9) runEvent(S.events[S.ei++]);
  // demo cursor glide
  if (S.demo) {
    const c = S.cur;
    if (S.t - c.at <= c.dur + dt) { const u = inOutSine(clamp((S.t - c.at) / Math.max(c.dur, 1e-4), 0, 1)); c.x = lerp(c.fx, c.tx, u); c.y = lerp(c.fy, c.ty, u); pointerMove(c.x, c.y); }
  }
  if (S.phase === "opening" && S.t - S.openAt > 0.9) S.phase = "open";
  if (S.phase === "closing" && S.t - S.closeAt > 0.42) { S.phase = "closed"; S.shownTab = S.tab; }
  if (S.rebuildAt !== null && S.t >= S.rebuildAt) { S.rebuildAt = null; buildList(S.tab); S.buildAt = S.t; S.stagger = 0.025; S.scroll = S.scrollT = 0; S.infoId = null; pickInfo(firstRowId(S.tab)); S.focusId = null; }
  const k = 1 - Math.exp(-dt * 16);
  S.scroll += (S.scrollT - S.scroll) * k;
  const kh = 1 - Math.exp(-dt * 20);
  for (const o of rowEls) { const id = o.r.id || "h" + o.i; const target = S.hoverId && o.r.id === S.hoverId ? 1 : 0; S.hov[id] = (S.hov[id] || 0) + (target - (S.hov[id] || 0)) * kh; }
  for (const key of ["close", "resetall", "reset", "tab0", "tab1", "tab2", "tab3"]) { const target = S.hoverCtl === key ? 1 : 0; S.hov["c:" + key] = (S.hov["c:" + key] || 0) + (target - (S.hov["c:" + key] || 0)) * kh; }
  if (S.listen && S.t - S.listen.at > 5) { S.listen = null; note("Timed out"); }
}

// ---------------------------------------------------------------- render
function render() {
  const t = S.t;
  stage.style.setProperty("--k", stage.dataset.k || 1);
  const openK = S.phase === "closed" ? 0 : S.phase === "closing" ? 1 - outCubic(seg(t, S.closeAt + 0.1, 0.28)) : outCubic(seg(t, S.openAt, 0.25));
  // background: lobby = the Figma game view (already blurred); match = the arena, blurred while open (Roblox BlurEffect)
  const match = S.bg === "match";
  const bgUrl = ASSET(match ? "bg_arena1.jpg" : "bg_lobby.jpg");
  if (bgE.dataset.u !== bgUrl) { bgE.style.backgroundImage = `url("${bgUrl}")`; bgE.dataset.u = bgUrl; }
  bgE.style.filter = match ? `blur(${f2(7 * openK)}px)` : `blur(${f2(2 * openK)}px)`;
  dimE.style.opacity = f2((match ? 0.38 : 0.22) * openK);
  hud.style.display = match ? "" : "none";
  hud.style.opacity = f2(1 - 0.6 * openK);
  ui.style.display = S.phase === "closed" ? "none" : "";
  if (S.phase !== "closed") renderPanel(t);
  renderDemoLayer(t);
}
function renderPanel(t) {
  const closing = S.phase === "closing";
  const cAge = t - S.closeAt;
  // tabs drop in (stagger 0.05), lift away on close
  tabEls.forEach((e, i) => {
    let a = seg(t, S.openAt + 0.04 + 0.05 * i, 0.12), y = -26 * (1 - outBack(seg(t, S.openAt + 0.04 + 0.05 * i, 0.3), 1.4));
    if (closing) { const c = seg(cAge, 0.06 + 0.03 * (3 - i), 0.16); a *= 1 - c; y -= 22 * outCubic(c); }
    const hv = S.hov["c:tab" + i] || 0;
    const sc = punch(t - (S.press["tab" + i] ?? -9), 0.94, 1.03) * (1 + 0.02 * hv);
    e.style.opacity = f2(a); e.style.transform = `translateY(${f2(y)}px) scale(${sc.toFixed(4)})`;
    const selK = selectedTabK(i);
    e.querySelector(".face2").style.opacity = f2(Math.max(selK, hv * 0.45));
    e.querySelector("span").style.color = selK > 0.5 || hv > 0.5 ? "#fff" : "#d9d9d9";
  });
  // the white underline slides to the chosen tab
  const indFrom = TABS[S.tabFrom], indTo = TABS[S.tab], iu = outCubic(seg(t, S.tabAt, 0.24));
  const ix = lerp(indFrom.x + 14, indTo.x + 14, iu), iw = lerp(indFrom.w - 28, indTo.w - 28, iu);
  let ia = seg(t, S.openAt + 0.3, 0.2); if (closing) ia *= 1 - seg(cAge, 0, 0.12);
  Object.assign(tabInd.style, { left: f2(L.tabsX + ix) + "px", width: f2(iw) + "px", opacity: f2(ia) });
  // close X pops in with a quarter spin; hover turns it
  {
    const u = seg(t, S.openAt + 0.26, 0.32);
    let sc = lerp(0.3, 1, outBack(u, 2.2)), rot = -90 * (1 - outCubic(u)), a = seg(t, S.openAt + 0.26, 0.1);
    if (closing) { const c = seg(cAge, 0, 0.14); sc *= 1 - 0.5 * c; a *= 1 - c; }
    const hv = S.hov["c:close"] || 0;
    sc *= punch(t - (S.press.close ?? -9), 0.85, 1.08) * (1 + 0.08 * hv);
    rot += 90 * hv;
    closeE.style.opacity = f2(a); closeE.style.transform = `rotate(${f2(rot)}deg) scale(${sc.toFixed(4)})`;
    closeE.querySelector(".glow").style.opacity = f2(hv * 0.8);
  }
  // list: width (credits is wide), rows (dropdown), old tab fading out
  const lw = listWNow(), rw = rowWNow();
  Object.assign(listE.style, { left: L.listX + "px", top: L.listY + "px", width: f2(lw) + "px", height: L.listH + "px" });
  let listA = 1, listY = 0;
  if (S.rebuildAt !== null) { const u = seg(t, S.tabAt, 0.1); listA = 1 - u; listY = -12 * outCubic(u); }
  scroller.style.opacity = f2(listA);
  _visCount = 0; { let acc = 0; for (const o of rowEls) { if (acc - S.scroll < L.listH) _visCount++; acc += fullSlot(o.r, o.i); } }
  const fullH = layoutRows();
  scroller.style.transform = `translateY(${f2(listY - S.scroll)}px)`;
  for (const o of rowEls) renderRow(o, t, rw);
  // scrollbar
  const sb = sbarRect();
  if (sb && fullH > 10) {
    const hv = S.hoverCtl === "sbar" || S.sdrag ? 1 : 0;
    Object.assign(sbar.style, { display: "", left: f2(sb.x - hv * 1.5) + "px", top: f2(sb.y) + "px", height: f2(sb.h) + "px", width: f2(7.7 + hv * 3) + "px",
      opacity: f2(seg(t, S.buildAt + 0.3, 0.2) * listA * (closing ? 1 - seg(cAge, 0, 0.1) : 1)) });
  } else sbar.style.display = "none";
  // info panel: slides in from the right; hidden on CREDITS
  {
    let a = seg(t, S.openAt + 0.22, 0.2), x = 48 * (1 - outCubic(seg(t, S.openAt + 0.22, 0.34)));
    const show = tv("info", S.tab === 3 ? 0 : 1);
    a *= show; x += 60 * (1 - show);
    if (closing) { const c = seg(cAge, 0, 0.18); a *= 1 - c; x += 40 * outCubic(c); }
    infoE.style.opacity = f2(a); infoE.style.transform = `translateX(${f2(x)}px)`;
    infoE.style.display = a < 0.005 ? "none" : "";
    renderInfo(t);
  }
  // RESET ALL rises in; "SURE?" while armed
  {
    let a = seg(t, S.openAt + 0.42, 0.14), y = 26 * (1 - outBack(seg(t, S.openAt + 0.42, 0.3), 1.6));
    const show = tv("info", S.tab === 3 ? 0 : 1); a *= show; y += 20 * (1 - show);
    if (closing) { const c = seg(cAge, 0, 0.16); a *= 1 - c; y += 20 * outCubic(c); }
    const armed = t - S.armedAt < 2.5;
    const hv = S.hov["c:resetall"] || 0;
    const sc = punch(t - (S.press.resetall ?? -9)) * (1 + 0.03 * hv) * (armed ? 1 + 0.025 * Math.sin((t - S.armedAt) * 12) : 1);
    resetAllE.style.left = f2(resetAllX()) + "px";
    resetAllE.style.opacity = f2(a); resetAllE.style.transform = `translateY(${f2(y)}px) scale(${sc.toFixed(4)})`;
    resetAllE.querySelector(".glow").style.opacity = f2(Math.max(hv * 0.6, armed ? 0.55 + 0.35 * Math.sin((t - S.armedAt) * 12) : 0));
    const lbl = armed ? "SURE?" : "RESET ALL"; if (resetAllLbl.textContent !== lbl) resetAllLbl.textContent = lbl;
  }
  versionE.style.opacity = f2(seg(t, S.openAt + 0.5, 0.3) * (closing ? 1 - seg(cAge, 0, 0.15) : 1));
  // toast
  const ta = S.toast ? seg(t, S.toastAt, 0.15) * (1 - seg(t, S.toastAt + 1.8, 0.3)) : 0;
  toastE.style.opacity = f2(ta); toastE.style.transform = `translateY(${f2(12 * (1 - outCubic(seg(t, S.toastAt, 0.2))))}px)`;
  if (S.toast && toastE.firstChild.textContent !== S.toast) toastE.firstChild.textContent = S.toast;
}
function selectedTabK(i) {
  const u = seg(S.t, S.tabAt, 0.2);
  if (i === S.tab) return S.tab === S.tabFrom ? 1 : u;
  if (i === S.tabFrom) return 1 - u;
  return 0;
}
function renderRow(o, t, rw) {
  const r = o.r, ap = o.ap;
  o.slot.style.height = f2(o.hNow) + "px";
  o.row.style.width = f2(r.kind === "credit" || r.kind === "hdr" ? rw : L.rowW) + "px";
  o.row.style.opacity = f2(ap.a); o.row.style.transform = `translateY(${f2(ap.y)}px)`;
  if (r.kind === "hdr") return;
  const id = r.id || "h" + o.i;
  const hv = S.hov[id] || 0;
  o.hl.style.opacity = f2(hv);
  o.acc.style.transform = `scaleX(${f2(hv)})`;
  o.lbl.style.transform = `translateX(${f2(6 * hv)}px)`;
  if (r.kind === "credit") { o.row.querySelector(".rl").style.transform = `translateX(${f2(-6 * hv)}px)`; return; }
  const selOn = S.focusId === r.id ? 1 : 0;
  o.sel.style.opacity = f2(selOn * (0.55 + 0.25 * Math.sin(t * 5)));
  const fa = S.flash[r.id] !== undefined ? seg(t, S.flash[r.id], 0.03) * (1 - seg(t, S.flash[r.id] + 0.03, 0.45)) * 0.35 : 0;
  o.flash.style.opacity = f2(fa);
  if (r.kind === "slider") {
    const v = val(r.id), cx = knobCenter(o, v);
    o.fill.style.width = f2(cx - L.track.x) + "px";
    const held = S.drag === r.id ? 1 : 0;
    const sc = (1 + 0.1 * held) * (held ? 1 : punch(t - (S.press["knobUp:" + r.id] ?? -9), 1.0, 1.1));
    o.knob.style.left = f2(cx - o.kw / 2) + "px";
    o.knob.style.transform = `scale(${sc.toFixed(4)})`;
    const txt = fmt(r, held ? S.v[r.id] : v); if (o.knob.textContent !== txt) o.knob.textContent = txt;
  } else if (r.kind === "toggle") {
    for (const side of ["off", "on"]) {
      const p = o.pills[side], chosen = (side === "on") === !!S.v[r.id];
      const age = t - (S.pillAt[r.id] ?? -9);
      const k = age < 0.16 ? (chosen ? outCubic(age / 0.16) : 1 - outCubic(age / 0.16)) : chosen ? 1 : 0;
      p.querySelector(".dimc").style.opacity = f2(1 - k);
      p.querySelector("span").style.opacity = f2(0.55 + 0.45 * k);
      const hv2 = S.hoverCtl === "pill:" + r.id + side ? 1 : 0;
      const sc = punch(t - (S.press["pill:" + r.id + side] ?? -9), 0.9, 1.08) * (1 + 0.04 * hv2);
      p.style.transform = `scale(${sc.toFixed(4)})`;
      const sw = p.querySelector(".sweep");
      if (chosen && age >= 0 && age < 0.4) { sw.style.opacity = "1"; sw.style.left = f2(-30 + 140 * outCubic(age / 0.4)) + "px"; } else sw.style.opacity = "0";
    }
  } else if (r.kind === "choice") {
    const age = t - (S.pillAt[r.id] ?? -9), from = S.pillFrom[r.id];
    o.cpills.forEach((p, j) => {
      const chosen = S.v[r.id] === j, was = from === j;
      const k = age >= 0 && age < 0.16 ? (chosen ? outCubic(age / 0.16) : was ? 1 - outCubic(age / 0.16) : 0) : chosen ? 1 : 0;
      p.querySelector(".dimc").style.opacity = f2(1 - k);
      p.querySelector("span").style.opacity = f2(0.55 + 0.45 * k);
      const hv2 = S.hoverCtl === "choice:" + r.id + ":" + j ? 1 : 0;
      p.style.transform = `scale(${(punch(t - (S.press["choice:" + r.id + ":" + j] ?? -9), 0.9, 1.08) * (1 + 0.04 * hv2)).toFixed(4)})`;
      const sw = p.querySelector(".sweep");
      if (chosen && age >= 0 && age < 0.4) { sw.style.opacity = "1"; sw.style.left = f2(-30 + 120 * outCubic(age / 0.4)) + "px"; } else sw.style.opacity = "0";
    });
  } else if (r.kind === "bind") {
    for (let s = 0; s < 2; s++) {
      const sl = o.slots[s], key = S.b[r.id][s];
      if (sl.shown !== key) { sl.cap.innerHTML = capHtml(key); sl.shown = key; }
      const listening = S.listen && S.listen.id === r.id && S.listen.s === s;
      const la = listening ? t - S.listen.at : 0;
      sl.ring.style.opacity = f2(listening ? 0.45 + 0.55 * Math.abs(Math.cos(la * Math.PI * 2)) : S.hoverCtl === "bind:" + r.id + ":" + s ? 0.5 : 0);
      sl.dots.style.opacity = listening ? "1" : "0";
      if (listening) sl.dots.textContent = "•••".slice(0, 1 + (Math.floor(la * 3) % 3));
      sl.cap.style.opacity = listening ? "0" : "1";
      sl.tmr.style.opacity = listening ? "0.9" : "0"; sl.tmr.style.transform = `scaleX(${f2(1 - la / 5)})`;
      const pa = t - (S.press["cap:" + r.id + ":" + s] ?? -9);
      const sc = pa < 0 && pa > -1 ? 0 : pa >= 0 && pa < 0.26 ? (pa < 0.12 ? lerp(0.3, 1.18, outCubic(pa / 0.12)) : lerp(1.18, 1, outCubic((pa - 0.12) / 0.14))) : 1;
      sl.cap.style.transform = `scale(${sc.toFixed(4)})`;
      const ba = S.bad[r.id + ":" + s] !== undefined ? t - S.bad[r.id + ":" + s] : 9;
      sl.bad.style.opacity = f2(ba < 0.6 ? 0.9 * Math.abs(Math.sin((ba / 0.6) * Math.PI * 2)) : 0);
    }
  }
}
function renderInfo(t) {
  const tabId = TABS[S.tab].id, xh = tabId === "crosshair";
  // crosshair tab: live preview on top, header and text move down
  const pk = S.rebuildAt !== null ? (TABS[S.tabFrom].id === "crosshair" ? 1 : 0) : xh ? 1 : 0;
  prevE.style.display = pk ? "" : "none";
  const hy = pk ? 294 : 10.6, dy = pk ? 371 : 88.7;
  Object.assign(ihdr.style, { left: "13.4px", top: hy + "px", width: "396.5px", height: pk ? "62.4px" : "67.2px" });
  Object.assign(descE.style, { left: pk ? "24px" : "14px", top: dy + "px", width: "372px" });
  if (pk) {
    const bu = seg(t, S.buildAt, 0.45);
    prevImg.style.transform = `scale(${f2(lerp(1.08, 1, outCubic(bu)))})`;
    renderCrosshair(t);
  }
  const r = rowDef(S.infoId), rp = rowDef(S.infoPrev);
  const u = seg(t, S.infoAt, 0.16);
  const contentA = S.rebuildAt !== null ? 1 - seg(t, S.tabAt, 0.1) : 1;
  ihA.textContent = rp ? rp.title : ""; ihB.textContent = r ? r.title : "";
  ihA.style.top = ihB.style.top = (pk ? 19 : 22) + "px";
  ihA.style.opacity = f2((1 - u) * contentA); ihA.style.transform = `translateY(${f2(-14 * outCubic(u))}px)`;
  ihB.style.opacity = f2(u * contentA); ihB.style.transform = `translateY(${f2(14 * (1 - outCubic(u)))}px)`;
  const html = r ? r.info : ""; if (descE.dataset.id !== S.infoId) { descE.innerHTML = html; descE.dataset.id = S.infoId; }
  descE.style.opacity = f2(seg(t, S.infoAt + 0.04, 0.18) * contentA);
  descE.style.transform = `translateY(${f2(8 * (1 - outCubic(seg(t, S.infoAt + 0.04, 0.2))))}px)`;
  const na = S.note ? seg(t, S.noteAt, 0.12) * (1 - seg(t, S.noteAt + 2.2, 0.3)) : 0;
  Object.assign(noteE.style, { top: "560px", opacity: f2(na) }); if (S.note && noteE.textContent !== S.note) noteE.textContent = S.note;
  // RESET pops in after the panel
  const hv = S.hov["c:reset"] || 0;
  const sc = lerp(0.6, 1, outBack(seg(t, S.openAt + 0.5, 0.28), 2)) * punch(t - (S.press.reset ?? -9)) * (1 + 0.04 * hv);
  resetE.style.opacity = f2(seg(t, S.openAt + 0.5, 0.1));
  resetE.style.transform = `scale(${sc.toFixed(4)})`;
  resetE.querySelector(".glow").style.opacity = f2(hv * 0.6);
}
function renderCrosshair(t) {
  const v = (id) => val(id);
  const dot = Math.round(v("dot")), th = Math.max(0, v("barThick")), len = Math.max(0, v("barLen"));
  const col = `rgb(${Math.round(v("red"))},${Math.round(v("green"))},${Math.round(v("blue"))})`;
  const strokeA = S.v.stroke ? 1 - v("strokeT") : 0;
  const sh = strokeA > 0.01 ? `0 0 0 1px rgba(0,0,0,${f2(strokeA)})` : "none";
  const gap = 6;
  const set = (e, x, y, w, h, show) => Object.assign(e.style, { left: f2(x) + "px", top: f2(y) + "px", width: f2(w) + "px", height: f2(h) + "px", background: col, boxShadow: sh, display: show ? "" : "none" });
  const [d, b1, b2, b3, b4] = xhParts;
  set(d, -dot / 2, -dot / 2, dot, dot, dot > 0);
  const showB = len > 0 && th > 0;
  set(b1, -gap - len, -th / 2, len, th, showB); set(b2, gap, -th / 2, len, th, showB);
  set(b3, -th / 2, -gap - len, th, len, showB); set(b4, -th / 2, gap, th, len, showB);
  xhE.style.transform = `scale(${f2(punch(t - S.xhAt, 1, 1.25))})`;
}
function renderDemoLayer(t) {
  const demo = !!S.demo;
  cursorE.style.display = demo ? "" : "none";
  if (demo) {
    const pressed = S.down ? 0.86 : 1;
    cursorE.style.transform = `translate(${f2(S.cur.x - 6)}px, ${f2(S.cur.y - 4)}px) scale(${pressed})`;
  }
  const ra = t - S.ripple.at;
  rippleE.style.opacity = ra >= 0 && ra < 0.4 ? f2(0.9 * (1 - ra / 0.4)) : "0";
  rippleE.style.transform = `translate(${f2(S.ripple.x)}px, ${f2(S.ripple.y)}px) scale(${f2(0.4 + 1.2 * outCubic(clamp(ra / 0.4, 0, 1)))})`;
  const ca = t - S.chip.at;
  keychip.style.opacity = f2(ca >= 0 ? seg(ca, 0, 0.08) * (1 - seg(ca, 1.1, 0.25)) : 0);
  keychip.style.transform = `scale(${f2(punch(ca, 0.9, 1.08))})`;
  if (keychip.firstChild.textContent !== S.chip.key) keychip.firstChild.textContent = S.chip.key;
  keychip.lastChild.textContent = S.chip.what;
  if (S.captions && S.demo) {
    const c = (CAPTIONS[S.demo] || []).find((x) => t >= x[0] && t < x[1]);
    captionE.style.opacity = c ? f2(Math.min(seg(t, c[0], 0.2), 1 - seg(t, c[1] - 0.2, 0.2))) : "0";
    if (c && captionE.textContent !== c[2]) captionE.textContent = c[2];
  } else captionE.style.opacity = "0";
}

// ---------------------------------------------------------------- demos (scripted cursor + keys)
function targetPos(tg) {
  if (typeof tg === "object") return tg;
  layoutRows();
  const [kind, id, extra] = tg.split(":");
  if (kind === "tab") { const tb = TABS[+id]; return { x: L.tabsX + tb.x + tb.w / 2 + 30, y: L.tabsY + 27 }; }
  if (kind === "close") return { x: L.close.x + 25, y: L.close.y + 25 };
  if (kind === "resetall") return { x: resetAllX() + L.resetAll.w / 2, y: L.resetAll.y + 28 };
  if (kind === "reset") return { x: L.info.x + 128.6 + 83, y: L.info.y + 604.8 + 27 };
  if (kind === "list") return { x: L.listX + 380, y: L.listY + 400 };
  const o = findRow(id); if (!o) return { x: S.cur.x, y: S.cur.y };
  const ry = rowScreenY(o);
  if (kind === "row") return { x: L.listX + 260, y: ry + 34 };
  if (kind === "knob") return { x: L.listX + knobCenter(o, S.v[id]), y: ry + 30 };
  if (kind === "track") { const r = o.r; const v = r.min + +extra * (r.max - r.min); return { x: L.listX + knobCenter(o, v), y: ry + 30 }; }
  if (kind === "pill") return { x: L.listX + L.pills[extra] + 40, y: ry + L.pills.y + 21 };
  if (kind === "choice") return { x: L.listX + choiceX(o.r, +extra) + CHOICE_W / 2, y: ry + L.pills.y + 21 };
  if (kind === "bind") return { x: L.listX + L.binds[+extra] + 33, y: ry + L.bindY + 26 };
  return { x: S.cur.x, y: S.cur.y };
}
function runEvent(e) {
  if (e.move !== undefined) { const p = targetPos(e.move); Object.assign(S.cur, { fx: S.cur.x, fy: S.cur.y, tx: p.x + (e.dx || 0), ty: p.y + (e.dy || 0), at: S.t, dur: e.dur ?? 0.45 }); }
  if (e.down) { pointerDown(S.cur.x, S.cur.y); S.ripple = { x: S.cur.x, y: S.cur.y, at: S.t }; }
  if (e.up) pointerUp();
  if (e.click) { pointerDown(S.cur.x, S.cur.y); S.ripple = { x: S.cur.x, y: S.cur.y, at: S.t }; S.events.splice(S.ei, 0, { t: S.t + 0.09, up: true }); S.events.sort((a, b) => a.t - b.t); }
  if (e.key) { S.chip = { key: e.chip || e.key, what: e.what || "", at: S.t }; keyDown(e.key); }
  if (e.wheel) wheel(e.wheel);
  if (e.bg) S.bg = e.bg;
}
const D = (t, o) => ({ t, ...o });
const DEMOS = {
  general: { start: { bg: "lobby", open: false, cx: 1450, cy: 760 }, dur: 22.0, ev: [
    D(0.7, { key: "K", what: "Settings" }),
    D(2.3, { move: "row:camSens", dur: 0.5 }), D(2.95, { move: "knob:camSens", dur: 0.35 }), D(3.4, { down: true }), D(3.45, { move: "track:camSens:0.45", dur: 0.6 }), D(4.15, { up: true }),
    D(4.5, { move: "row:aimSens", dur: 0.35 }), D(4.95, { move: "track:aimSens:0.2", dur: 0.3 }), D(5.35, { click: true }),
    D(5.9, { move: "pill:thirdPerson:off", dur: 0.45 }), D(6.45, { click: true }), D(7.3, { move: "pill:thirdPerson:on", dur: 0.3 }), D(7.7, { click: true }),
    D(8.2, { move: "knob:fov", dur: 0.45 }), D(8.75, { down: true }), D(8.8, { move: "track:fov:0.62", dur: 0.6 }), D(9.5, { up: true }),
    D(9.9, { move: "pill:toggleAim:on", dur: 0.4 }), D(10.4, { click: true }),
    D(11.0, { move: "list", dur: 0.4 }), D(11.5, { wheel: 240 }), D(11.8, { wheel: 240 }),
    D(12.4, { move: "knob:volMusic", dur: 0.5 }), D(13.0, { down: true }), D(13.05, { move: "track:volMusic:0.25", dur: 0.55 }), D(13.7, { up: true }),
    D(14.0, { move: "list", dur: 0.3 }), D(14.35, { wheel: 400 }),
    D(14.9, { move: "choice:quality:3", dur: 0.5 }), D(15.5, { click: true }),
    D(16.1, { move: "reset", dur: 0.55 }), D(16.75, { click: true }),
    D(17.5, { move: "resetall", dur: 0.6 }), D(18.2, { click: true }), D(18.85, { click: true }),
    D(20.1, { move: "close", dur: 0.6 }), D(20.8, { click: true }),
  ] },
  crosshair: { start: { bg: "lobby", open: true, tab: 0, cx: 1200, cy: 300 }, dur: 17.5, ev: [
    D(0.4, { move: "tab:1", dur: 0.45 }), D(0.95, { click: true }),
    D(2.0, { move: "knob:dot", dur: 0.45 }), D(2.5, { down: true }), D(2.55, { move: "track:dot:0.6", dur: 0.45 }), D(3.1, { up: true }),
    D(3.4, { move: "knob:barThick", dur: 0.35 }), D(3.85, { down: true }), D(3.9, { move: "track:barThick:0.2", dur: 0.35 }), D(4.35, { up: true }),
    D(4.6, { move: "knob:barLen", dur: 0.35 }), D(5.05, { down: true }), D(5.1, { move: "track:barLen:0.62", dur: 0.5 }), D(5.7, { up: true }),
    D(6.0, { move: "knob:green", dur: 0.45 }), D(6.5, { down: true }), D(6.55, { move: "track:green:0.15", dur: 0.6 }), D(7.25, { up: true }),
    D(7.5, { move: "knob:blue", dur: 0.35 }), D(7.95, { down: true }), D(8.0, { move: "track:blue:0.85", dur: 0.4 }), D(8.5, { up: true }),
    D(8.8, { move: "list", dur: 0.35 }), D(9.2, { wheel: 200 }),
    D(9.7, { move: "pill:stroke:off", dur: 0.45 }), D(10.25, { click: true }), D(10.9, { move: "pill:stroke:on", dur: 0.3 }), D(11.3, { click: true }),
    D(11.7, { move: "knob:strokeT", dur: 0.4 }), D(12.15, { down: true }), D(12.2, { move: "track:strokeT:0", dur: 0.4 }), D(12.7, { up: true }),
    D(13.1, { move: "resetall", dur: 0.6 }), D(13.8, { click: true }), D(14.45, { click: true }),
    D(16.0, { move: { x: 1360, y: 640 }, dur: 0.6 }),
  ] },
  controls: { start: { bg: "lobby", open: true, tab: 0, cx: 1250, cy: 330 }, dur: 18.5, ev: [
    D(0.4, { move: "tab:2", dur: 0.45 }), D(0.95, { click: true }),
    D(2.0, { move: "row:shoot", dur: 0.45 }), D(2.6, { move: "bind:reload:0", dur: 0.45 }), D(3.15, { click: true }),
    D(4.0, { key: "t", chip: "T", what: "pressed" }),
    D(4.8, { move: "bind:melee:1", dur: 0.45 }), D(5.35, { click: true }), D(6.1, { key: "t", chip: "T", what: "pressed (Reload had it)" }),
    D(7.9, { move: "bind:inspect:1", dur: 0.4 }), D(8.4, { click: true }), D(9.1, { key: "Escape", chip: "Esc", what: "cancel" }),
    D(9.9, { move: "bind:melee:1", dur: 0.4 }), D(10.4, { click: true }), D(11.0, { key: "Backspace", chip: "Backspace", what: "clears the second box" }),
    D(11.8, { move: "list", dur: 0.35 }), D(12.2, { wheel: 260 }), D(12.6, { wheel: 260 }), D(13.0, { wheel: 260 }),
    D(13.8, { move: "resetall", dur: 0.6 }), D(14.5, { click: true }), D(15.1, { click: true }),
    D(16.6, { move: { x: 1360, y: 700 }, dur: 0.6 }),
  ] },
  match: { start: { bg: "match", open: false, cx: 1500, cy: 800 }, dur: 12.0, ev: [
    D(1.0, { key: "K", what: "Settings (in a match)" }),
    D(2.6, { move: "tab:3", dur: 0.6 }), D(3.3, { click: true }),
    D(4.6, { move: { x: 900, y: 600 }, dur: 0.5 }), D(5.3, { wheel: 120 }), D(5.8, { move: { x: 900, y: 760 }, dur: 0.5 }),
    D(6.8, { move: "tab:0", dur: 0.6 }), D(7.5, { click: true }),
    D(9.2, { key: "Escape", chip: "Esc", what: "close" }),
  ] },
};
const CAPTIONS = {
  general: [
    [0.1, 2.2, "K, the lobby gear or the HUD Settings key opens it: the list drops down"],
    [2.3, 4.4, "Hover a row: the info panel explains it · drag a slider"],
    [4.5, 5.8, "Click the track: the knob glides there"],
    [5.9, 8.1, "OFF / ON: the chosen side lights up, the other goes grey"],
    [8.2, 10.9, "Field of View · Toggle Aim ON = click to aim instead of holding"],
    [11.0, 13.9, "Scroll: AUDIO has Weapons and Movement as their own volumes"],
    [14.0, 16.0, "GRAPHICS keeps the settings the game already has"],
    [16.1, 17.4, "RESET puts the row in the info panel back to its default"],
    [17.5, 20.0, "RESET ALL asks \"SURE?\" first, then the tab glides back"],
    [20.1, 22.0, "The red X (or Esc / K) folds the list back up"],
  ],
  crosshair: [
    [0.2, 1.9, "CROSSHAIR: the underline slides over and the live preview appears"],
    [2.0, 5.9, "Size: the preview is the real match crosshair, updating as you drag"],
    [6.0, 8.7, "Colour: Red / Green / Blue 0-255"],
    [8.8, 12.9, "Stroke: outline ON / OFF and how see-through it is"],
    [13.0, 17.5, "RESET ALL → SURE? → back to today’s white crosshair"],
  ],
  controls: [
    [0.2, 1.9, "CONTROLS: two boxes per action, a main key and a spare"],
    [2.0, 4.7, "Click a box, then press a key: Reload is now on T"],
    [4.8, 7.8, "Give T to Melee: Reload loses it and goes back to its default, R"],
    [7.9, 9.8, "Esc cancels"],
    [9.9, 11.7, "Backspace clears the second box"],
    [11.8, 13.7, "Scroll: MOVEMENT, EQUIPMENT and INTERFACE"],
    [13.8, 18.5, "RESET ALL → SURE? → every key goes back to its default"],
  ],
  match: [
    [0.1, 2.5, "In a match: K opens the same panel (the match keeps going)"],
    [2.6, 6.7, "CREDITS: the info panel slides away and the list widens"],
    [6.8, 9.1, "Back to GENERAL: the info panel slides back in"],
    [9.2, 12.0, "Esc closes it and you're back in the fight"],
  ],
};
const DURATIONS = Object.fromEntries(Object.entries(DEMOS).map(([k, d]) => [k, d.dur]));

// ---------------------------------------------------------------- scene control
function resetScene(opt) {
  S = freshState(opt);
  builtTab = -1; buildList(S.tab);
  if (opt.open) { S.buildAt = -10; S.openAt = -10; pickInfo(firstRowId(S.tab)); }
  if (opt.demo) { S.events = DEMOS[opt.demo].ev.map((e) => ({ ...e })).sort((a, b) => a.t - b.t); S.cur.x = S.cur.tx = S.cur.fx = opt.cx ?? 1500; S.cur.y = S.cur.ty = S.cur.fy = opt.cy ?? 760; }
}
function advanceTo(T) {
  if (T < S.t - 1e-9) { const d = S.demo, c = S.captions; resetScene({ ...DEMOS[d].start, demo: d }); S.captions = c; }
  while (S.t < T - 1e-9) step(Math.min(DT, T - S.t));
  render();
}

// live mode: the person drives it
let live = { playing: true, speed: 1, last: performance.now() };
function frame(now) {
  let dt = Math.min(0.1, (now - live.last) / 1000) * live.speed; live.last = now;
  if (!window.__recording && live.playing) {
    if (S.demo) { advanceTo(Math.min(S.t + dt, DEMOS[S.demo].dur)); if (S.t >= DEMOS[S.demo].dur - 1e-6) { endDemo(); } }
    else { let left = dt; while (left > 1e-6) { const d = Math.min(DT, left); step(d); left -= d; } render(); }
  }
  requestAnimationFrame(frame);
}
function endDemo() { const keep = { bg: S.bg }; resetScene({ ...keep, open: true, tab: S.tab }); document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", "false")); }
function toDesign(ev) { const r = stage.getBoundingClientRect(); const k = r.width / W; return { x: (ev.clientX - r.left) / k, y: (ev.clientY - r.top) / k }; }
function fit() { const wrap = document.getElementById("stageWrap"); const k = wrap.clientWidth / W; stage.dataset.k = k; stage.style.setProperty("--k", k); }
window.addEventListener("resize", fit);

function wireLive() {
  const wrap = document.getElementById("stageWrap");
  const userTakes = () => { if (S.demo) { const keep = { bg: S.bg, open: S.phase !== "closed", tab: S.tab }; resetScene(keep); document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", "false")); } };
  wrap.addEventListener("pointermove", (e) => { if (S.demo) return; const p = toDesign(e); pointerMove(p.x, p.y); wrap.style.cursor = hit(p.x, p.y) ? "pointer" : "default"; });
  wrap.addEventListener("pointerdown", (e) => { userTakes(); wrap.focus(); const p = toDesign(e); wrap.setPointerCapture(e.pointerId); pointerDown(p.x, p.y); });
  wrap.addEventListener("pointerup", () => { if (!S.demo) pointerUp(); });
  wrap.addEventListener("wheel", (e) => { if (S.demo) return; if (S.phase === "open") { e.preventDefault(); wheel(e.deltaY); } }, { passive: false });
  wrap.addEventListener("keydown", (e) => {
    if (e.metaKey || e.ctrlKey) return;
    userTakes();
    const k = e.key;
    if (S.listen || ["k", "K", "Escape", "q", "Q", "e", "E", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "Enter", "Tab"].includes(k)) { e.preventDefault(); keyDown(k); }
  });
  document.querySelectorAll("[data-demo]").forEach((b) => b.addEventListener("click", () => {
    const d = b.dataset.demo; resetScene({ ...DEMOS[d].start, demo: d }); S.captions = true; live.playing = true;
    document.querySelectorAll("[data-demo]").forEach((x) => x.setAttribute("aria-pressed", String(x === b)));
    const pz = document.getElementById("pause"); if (pz) { pz.setAttribute("aria-pressed", "false"); pz.textContent = "Pause"; }
  }));
  const q = (id) => document.getElementById(id);
  q("restart") && q("restart").addEventListener("click", () => { resetScene({ bg: S.bg, open: true, tab: 0 }); document.querySelectorAll("[data-demo]").forEach((b) => b.setAttribute("aria-pressed", "false")); wrap.focus(); });
  q("pause") && q("pause").addEventListener("click", (e) => { live.playing = !live.playing; e.currentTarget.setAttribute("aria-pressed", String(!live.playing)); e.currentTarget.textContent = live.playing ? "Pause" : "Play"; });
  q("speed") && q("speed").addEventListener("change", (e) => { live.speed = +e.target.value; });
  document.querySelectorAll("[data-bg]").forEach((b) => b.addEventListener("click", () => { S.bg = b.dataset.bg; document.querySelectorAll("[data-bg]").forEach((x) => x.setAttribute("aria-pressed", String(x === b))); }));
  q("openclose") && q("openclose").addEventListener("click", () => { userTakes(); keyDown("K"); wrap.focus(); });
}

// recording hooks (tools/record.mjs)
window.__st = {
  demo(name, captions = true) { window.__recording = true; resetScene({ ...DEMOS[name].start, demo: name }); S.captions = captions; return name; },
  run(t) { advanceTo(t); return S.t; },
  still(name, t) { window.__recording = true; resetScene({ ...DEMOS[name].start, demo: name }); S.captions = false; advanceTo(t); cursorE.style.display = "none"; return S.t; },
  durations: DURATIONS,
  state: () => ({ t: S.t, phase: S.phase, tab: S.tab, v: S.v, b: S.b, info: S.infoId, focus: S.focusId }),
};

resetScene({ bg: "lobby", open: true, tab: 0 });
fit(); wireLive(); render();
requestAnimationFrame(frame);
document.fonts.ready.then(() => { window.isReady = true; });
