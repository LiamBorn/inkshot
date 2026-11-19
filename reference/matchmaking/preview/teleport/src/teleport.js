// Matchmaking, mm-teleport: everything from MATCH FOUND! to playing in the match server, and back to the lobby.
// Plan brief: reference/matchmaking/CONTRACT.md; notes: reference/matchmaking/notes/mm-teleport.md.
//   teleport: banner MATCH FOUND! -> TELEPORTING... -> lime SplatWipe -> Teleport screen -> (between servers) ->
//             arrival loading screen (LOADING, WAITING FOR PLAYERS 3/4 -> 4/4) -> blur reveal -> mode line + Equip -> ROUND 1
//   solo:     an EXAMPLE solo card -> banner SOLO · STARTING... -> Teleport screen -> arrival YOU VS BOTS
//   return:   results -> LOBBY -> RETURNING TO LOBBY -> a lobby server's arrival -> the lobby's full opening
// The scene clock is stepped by hand (window.__gp.run(t)) in fixed 1/240 s steps, so every recorded frame is exact.
import * as K from "./kit.js";
import { createLobby, createWipes, el, sv, css, px, u01, pop, LOBBY_INK } from "./lobby.js";
import * as SC from "./screens.js";
const { lerp, outCubic, outQuart, inCubic, inOutSine } = K;
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x)); // (kit.js's clamp has no default bounds)
const W = 1920, H = 1080, DT = 1 / 240;
const TANG = "#ff8a14"; // the player's team ink in these videos (Tangerine, as the LoadoutSelect preview)

// ------------------------------------------------------------------ stage layers (bottom to top)
const stage = document.getElementById("stage");
const view = el("div", "", stage); view.id = "view";
const canvasLayer = () => { const c = el("canvas", "layer", view); c.width = W; c.height = H; return c; };
const worldCv = canvasLayer();                  // the 3D world stand-ins (lobby, Tidewater, results, Gamemodes screen)
const lobbyRoot = el("div", "layer full", view); // the live lobby HUD (LobbyHUDNew)
const bannerRoot = el("div", "layer full", view); // the Matchmaking Banner (Figma 1160:242)
const fxCv = canvasLayer();                    // ink rings + droplets (InkSplat)
const matchCv = canvasLayer();                  // match UI: the mode line, today's Equip frame, ROUND 1
const screenCv = canvasLayer();                 // the Teleport screen / arrival loading screen
const wipeCv = canvasLayer();                  // the SplatWipe
const overSvg = sv("svg", { class: "layer", width: W, height: H, viewBox: `0 0 ${W} ${H}` }, stage);
const clickRing = sv("circle", { r: 0, fill: "none", stroke: "#fff", "stroke-width": 4, opacity: 0 }, overSvg);
const cursorE = el("div", "cursor", stage, `<svg width="38" height="50" viewBox="0 0 38 50"><path d="M3 3 L3 40 L12.5 31 L19 46 L25.5 43 L19 28.5 L32 28.5 Z" fill="#fff" stroke="#111" stroke-width="3" stroke-linejoin="round"/></svg>`);
const capE = el("div", "cap", stage); const tagE = el("div", "tag", stage); const standE = el("div", "standin", stage);
const lobby = createLobby(lobbyRoot, fxCv);
const wipes = createWipes(wipeCv);

// ------------------------------------------------------------------ art
const LEVELS = { lobby: [0, 6, 12, 20, 28], tide: [0, 6, 12, 20, 28], results: [0, 6, 12, 20, 28], modes: [0, 12, 28] };
const WIMG = {}; const EQ = [];
const loadImg = (src) => new Promise((res, rej) => { const im = new Image(); im.onload = () => res(im); im.onerror = () => rej(new Error(src)); im.src = src; });
async function loadArt() {
  const jobs = [];
  for (const [k, levels] of Object.entries(LEVELS)) { WIMG[k] = {}; for (const b of levels) jobs.push(loadImg(`art/world/${k}_b${b}.jpg`).then((im) => { WIMG[k][b] = im; })); }
  for (let i = 0; i <= 72; i++) jobs.push(loadImg(`art/equip/eq_${String(i).padStart(3, "0")}.webp`).then((im) => { EQ[i] = im; }));
  jobs.push(SC.loadScreenArt());
  for (const k of ["splat3", "droplet"]) jobs.push(loadImg(`art/ls/${k}.webp`).then((im) => { WIMG[k] = im; }));
  await Promise.all(jobs);
}
const tintC = new Map();
function tinted(im, color) {
  const key = im.src + color; if (tintC.has(key)) return tintC.get(key);
  const c = document.createElement("canvas"); c.width = im.width; c.height = im.height; const g = c.getContext("2d");
  g.drawImage(im, 0, 0); g.globalCompositeOperation = "source-in"; g.fillStyle = color; g.fillRect(0, 0, c.width, c.height);
  tintC.set(key, c); return c;
}

// ------------------------------------------------------------------ the world: pre-blurred levels cross-faded
function drawWorld(ctx, layers) {
  ctx.clearRect(0, 0, W, H);
  ctx.fillStyle = "#0b0c1e"; ctx.fillRect(0, 0, W, H);
  for (const L of layers) {
    const lv = LEVELS[L.k]; const b = clamp(L.blur || 0, 0, lv[lv.length - 1]);
    let i = 0; while (i < lv.length - 2 && b > lv[i + 1]) i++;
    const u = lv.length > 1 ? clamp((b - lv[i]) / (lv[i + 1] - lv[i])) : 0;
    ctx.save(); ctx.globalAlpha = L.alpha === undefined ? 1 : L.alpha;
    const z = L.zoom || 1, cx = L.cx || 960, cy = L.cy || 540;
    ctx.translate(cx, cy); ctx.scale(z, z); ctx.translate(-cx, -cy);
    ctx.drawImage(WIMG[L.k][lv[i]], 0, 0, W, H);
    if (u > 0.002) { ctx.globalAlpha *= u; ctx.drawImage(WIMG[L.k][lv[i + 1]], 0, 0, W, H); }
    ctx.restore();
    if (L.dark) { ctx.fillStyle = `rgba(4,6,16,${(L.dark * (L.alpha === undefined ? 1 : L.alpha)).toFixed(3)})`; ctx.fillRect(0, 0, W, H); }
    if (L.scrim) { // today's Equip frame scrim (LoadoutSelect .scrim, opacity 0.34 at full)
      const g = ctx.createRadialGradient(960, 454, 0, 960, 454, 1150); g.addColorStop(0, "rgba(4,10,24,0.2)"); g.addColorStop(1, "rgba(4,8,20,0.78)");
      ctx.save(); ctx.globalAlpha = 0.34 * L.scrim; ctx.fillStyle = g; ctx.fillRect(0, 0, W, H); ctx.restore();
    }
    if (L.draw) L.draw(ctx);
  }
}

// ------------------------------------------------------------------ the Matchmaking Banner (Figma 1160:242)
// A copy of mm-lobby's Banner (preview/lobby/src/mm.js, notes/mm-lobby.md §3 B1-B9), so mm_banner hands over to these
// videos without a seam: FredokaOne at 0.925 x the Figma px with the tops lowered to Fredoka's baseline, B1 land
// (Splat, Turn 6, x4; pale ring + navy drops behind the panel), B7 MATCH FOUND! (lime status, frozen timer, punch,
// a lime band along the Top Edge, lime ring + 14 drops, the ✖ dries at +0.12 s), B8 TELEPORTING... (lime, dots).
const BN = { x: 658, y: 60, pw: 596.5535, ph: 102.2663 }, BN_CX = BN.pw / 2, BN_CY = BN.ph / 2;
const BANNER_LAND = { ...K.Presets.Splat, Turn: 6 }, FK = 0.925, GREY = "#8c8f9c";
const STATUS = { search: "MATCHMAKING...", bots: "ADDING BOTS...", found: "MATCH FOUND!", tp: "TELEPORTING...", start: "STARTING..." };
const STATUS_COLOR = { search: GREY, bots: GREY, found: LOBBY_INK, tp: LOBBY_INK, start: GREY };
const clock = (n) => `${Math.floor(n / 60)}:${String(n % 60).padStart(2, "0")}`;
const bannerFxCv = (() => { const c = document.createElement("canvas"); c.className = "layer"; c.width = W; c.height = H; view.insertBefore(c, bannerRoot); return c; })();
const banner = (() => {
  const r = el("div", "abs", bannerRoot);
  css(r, { left: px(BN.x), top: px(BN.y), width: "605px", height: "111px", transformOrigin: `${px(BN_CX)} ${px(BN_CY)}` });
  const sh = el("div", "abs", r); css(sh, { left: "8.02px", top: "9.02px", width: "595.55px", height: "100.26px", background: "rgba(228,228,228,0.44)" });
  const panel = el("div", "abs", r); css(panel, { left: 0, top: 0, width: px(BN.pw), height: px(BN.ph), background: "#030919", overflow: "hidden" });
  const ht = el("img", "", panel); ht.src = "art/banner/halftone.png";
  css(ht, { position: "absolute", left: 0, top: "36.09px", width: px(BN.pw), height: "66.17px", objectFit: "cover", opacity: 0.09 });
  const gr = el("div", "abs", panel); css(gr, { left: 0, top: 0, width: "100%", height: "100%", background: "url(art/banner/grain.png) top left / 128px 128px", opacity: 0.08 });
  const glow = el("div", "abs", panel); css(glow, { left: 0, top: 0, width: "100%", height: "30px", background: "linear-gradient(rgba(178,240,44,0.5), rgba(178,240,44,0))", opacity: 0 });
  const edge = el("div", "abs", panel); css(edge, { left: 0, top: 0, width: "100%", height: "2.005px", background: "rgba(255,255,255,0.06)" });
  const band = el("div", "abs", panel);
  css(band, { left: "-200px", top: "-1px", width: "190px", height: "6px", borderRadius: "3px", background: "linear-gradient(90deg, rgba(178,240,44,0), #f4ffc4 60%, #b2f02c 85%, rgba(178,240,44,0))", boxShadow: "0 0 16px 5px rgba(178,240,44,0.65)", opacity: 0 });
  const icon = el("img", "", r); icon.src = "art/banner/mode_icon.svg";
  css(icon, { position: "absolute", left: "17.045px", top: "15.039px", width: "96.25px", height: "77.196px", transformOrigin: "50% 55%" });
  const bt = (text, o) => { const e = el("div", "bt", r, text); css(e, o); return e; };
  const modeE = bt("2V2", { left: "129.78px", top: "17.99px", fontSize: px(37 * FK), color: "#fff", transformOrigin: "0% 60%" });
  const statusE = bt(STATUS.search, { left: "133.89px", top: "54.92px", fontSize: px(29.3 * FK), color: GREY, transformOrigin: "0% 60%" });
  const timerE = bt("0:00", { left: "396.57px", top: "29.76px", fontSize: px(41.8 * FK), color: "#fff", transformOrigin: "50% 60%" });
  const xW = el("div", "abs", r); css(xW, { left: "536px", top: "26px", width: "50px", height: "50px", transformOrigin: "50% 50%" });
  const xJ = el("div", "abs", xW); css(xJ, { left: 0, top: 0, width: "50px", height: "50px", borderRadius: "5px", overflow: "hidden", background: "linear-gradient(#f53b30, #a20e0a)", transformOrigin: "50% 85%" });
  const xL = el("div", "bt", xJ, "X"); css(xL, { left: "25px", top: "27px", fontSize: px(40 * FK), color: "#fff", textShadow: "0 2px 0 rgba(0,0,0,0.45)", lineHeight: "50px", transform: "translate(-50%, -50%)" });
  const B = {
    reset() {
      this.shown = false; this.landAt = -100; this.fx = []; this.mode = "2V2"; this.st = "search"; this.statusAt = -100; this.statusSlide = true;
      this.searchAt = 0; this.frozen = null; this.punchAt = -100; this.foundAt = -100; this.xGoneAt = null; this.hideAt = null;
    },
    secs(t) { return this.frozen !== null ? this.frozen : Math.max(0, Math.floor(t - this.searchAt + 1e-6)); },
    land(t, mode) {
      this.reset(); this.shown = true; this.landAt = t; this.mode = mode; this.statusAt = t + 0.36; this.searchAt = t;
      const hit = t + BANNER_LAND.Hit * 4 * 0.75;
      this.fx.push({ kind: "ring", rx: 330, ry: 84, color: "rgba(236,234,255,0.95)", at: hit, ts: 1.6, width: 10 });
      this.fx.push({ kind: "drops", r: 300, color: "#1d2550", at: hit, list: K.drops(9, { Distance: [0.12, 0.42], Size: [11, 19] }, 17), o: { Squash: 0.32, Gravity: 0 }, ts: 1.6 });
    },
    at(t, mode, secs) { this.reset(); this.shown = true; this.mode = mode; this.searchAt = t - secs; this.statusSlide = false; }, // already up (settled)
    setStatus(t, key) { this.st = key; this.statusAt = t; this.statusSlide = false; },
    found(t) {
      this.frozen = this.secs(t); this.setStatus(t, "found"); this.foundAt = t; this.punchAt = t; this.xGoneAt = t + 0.12;
      this.fx.push({ kind: "ring", rx: 345, ry: 96, color: LOBBY_INK, at: t, ts: 1.5, width: 14 });
      this.fx.push({ kind: "drops", r: 300, color: LOBBY_INK, at: t, list: K.drops(14, { Distance: [0.2, 0.7], Size: [11, 21] }, 23), o: { Squash: 0.34, Gravity: 700 }, ts: 1.4 });
    },
    teleporting(t) { this.setStatus(t, "tp"); if (this.xGoneAt === null) this.xGoneAt = t; },
    renderFx(t) {
      const ctx = bannerFxCv.getContext("2d"); ctx.clearRect(0, 0, W, H);
      if (!this.shown || (this.hideAt !== null && t >= this.hideAt)) return;
      const cx = BN.x + BN_CX, cy = BN.y + BN_CY;
      for (const f of this.fx) {
        const lt = t - f.at; if (lt < 0) continue;
        if (f.kind === "ring") {
          const Bu = K.burst(lt, f.ts); if (Bu.a <= 0.001) continue;
          ctx.save(); ctx.globalAlpha = Bu.a; ctx.strokeStyle = f.color; ctx.lineWidth = f.width * (0.4 + 0.6 * Bu.a);
          ctx.beginPath(); ctx.ellipse(cx, cy, f.rx * Bu.s, f.ry * Bu.s, 0, 0, Math.PI * 2); ctx.stroke(); ctx.restore();
        } else for (const d of f.list) {
          const q = K.drop(lt, d, f.r, f.o, f.ts); if (!q) continue;
          ctx.save(); ctx.globalAlpha = q.a; ctx.translate(cx + q.x, cy + q.y); ctx.rotate(q.rot * Math.PI / 180);
          ctx.beginPath(); ctx.ellipse(0, 0, Math.max(0.1, q.w / 2), Math.max(0.1, q.h / 2), 0, 0, Math.PI * 2); ctx.fillStyle = f.color; ctx.fill();
          ctx.lineWidth = 2.2; ctx.strokeStyle = "#0a0712"; ctx.stroke();
          ctx.beginPath(); ctx.ellipse(-q.w * 0.12, -q.h * 0.18, Math.max(0.1, q.w * 0.16), Math.max(0.1, q.h * 0.14), 0, 0, Math.PI * 2); ctx.fillStyle = "rgba(255,255,255,0.75)"; ctx.fill();
          ctx.restore();
        }
      }
    },
    render(t) {
      this.renderFx(t);
      if (!this.shown || (this.hideAt !== null && t >= this.hideAt)) { r.style.display = "none"; return; }
      r.style.display = "";
      const lt = t - this.landAt;
      let s = 1, rot = 0, a = 1;
      const L = K.land(lt, BANNER_LAND, 4, 1); s *= L.s; rot += L.r; a *= L.a;
      s *= K.punch(t - this.punchAt, 1.05, 1.4);
      css(r, { opacity: a.toFixed(3), transform: `rotate(${rot.toFixed(2)}deg) scale(${s.toFixed(4)})` });
      const I = K.land(lt - 0.2, K.Presets.Dot, 3);
      css(icon, { opacity: I.a.toFixed(3), transform: `scale(${(I.s * K.punch(t - this.foundAt, 1.18, 1.4)).toFixed(4)})` });
      const ms = lt - 0.28; modeE.textContent = this.mode;
      css(modeE, { opacity: ms < 0 ? 0 : 1, transform: `scale(${(ms >= 0 ? pop(ms, 0.32, 1.5, 0.94) : 1).toFixed(4)})` });
      let stxt = STATUS[this.st];
      if (stxt.endsWith("...")) stxt = stxt.slice(0, -3) + ".".repeat(1 + (Math.floor(Math.max(0, t - this.statusAt) * 3) % 3));
      statusE.textContent = stxt; statusE.style.color = STATUS_COLOR[this.st];
      let sa = 1, sx = 0, ssc = 1;
      if (this.statusSlide) { const u = t - this.statusAt; sa = u01(u, 0.2); sx = -14 * (1 - outCubic(u01(u, 0.3))); }
      else ssc = pop(t - this.statusAt, 0.3, 1.3, 0.96);
      css(statusE, { opacity: sa.toFixed(3), transform: `translate(${px(sx)}, 0px) scale(${ssc.toFixed(4)})` });
      const sec = this.secs(t); timerE.textContent = clock(sec);
      const tt = lt - 0.42; let tsc = tt < 0 ? 1 : pop(tt, 0.3, 1.4, 0.95);
      if (this.frozen === null && sec >= 1) tsc *= K.punch(t - (this.searchAt + sec), 1.12, 1);
      css(timerE, { opacity: tt < 0 ? 0 : 1, transform: `scale(${tsc.toFixed(4)})` });
      const XL = K.land(lt - 0.48, K.Presets.Dot, 3);
      let xs = XL.s, xa = XL.a;
      if (this.xGoneAt !== null) { const D = K.dry(t - this.xGoneAt, 2); xs *= D.s; xa *= D.a; }
      css(xW, { opacity: xa.toFixed(3), transform: `scale(${xs.toFixed(4)})` });
      const fl = t - this.foundAt;
      if (fl >= 0 && fl < 0.6) { band.style.opacity = (fl < 0.5 ? 1 : 1 - (fl - 0.5) / 0.1).toFixed(3); band.style.left = px(lerp(-190, BN.pw + 20, outCubic(fl / 0.5))); }
      else band.style.opacity = 0;
      const g = fl < 0 ? 0 : fl < 0.12 ? fl / 0.12 : Math.max(0, 1 - (fl - 0.12) / 1.0);
      glow.style.opacity = g.toFixed(3);
      edge.style.background = g > 0.001 ? `rgba(178,240,44,${(0.06 + 0.94 * g).toFixed(3)})` : "rgba(255,255,255,0.06)";
    },
    step() {},
  };
  B.reset();
  return B;
})();
function stamp(u) { // a text stamp: 1.3 -> 0.96 -> 1 in 0.3 s (full speed: it is feedback)
  if (u <= 0) return 1.3;
  if (u < 0.1) return lerp(1.3, 0.96, outQuart(u / 0.1));
  return lerp(0.96, 1, outCubic(clamp((u - 0.1) / 0.2)));
}

// ------------------------------------------------------------------ match UI: the mode line, today's Equip frame, ROUND 1
const SPAWN_BOX = { x: 806, y: 778, w: 307, h: 128 }; // LoadoutSelect's own SPAWN (C7, 959.5 x 842, 275 x 100) + its glow
let spawnCrop = null;
function outlined(ctx, text, x, y, size, fill, stroke = 14, spacing = 1) {
  ctx.font = `${size}px FredokaOne`; ctx.letterSpacing = spacing + "px"; ctx.lineJoin = "round";
  ctx.lineWidth = stroke; ctx.strokeStyle = "#0a0712"; ctx.strokeText(text, x, y); ctx.fillStyle = fill; ctx.fillText(text, x, y);
}
function drawMatch(ctx, M, t) {
  ctx.clearRect(0, 0, W, H);
  if (!M) return;
  // the mode line (D10): stamps in at the top, dries with the Equip frame
  if (M.line && t >= M.line.at) {
    const lt = t - M.line.at; let s = stamp(lt), a = clamp(lt / 0.06);
    if (M.line.dryAt !== undefined && t >= M.line.dryAt) { const D = K.dry(t - M.line.dryAt, 1.6); s *= D.s; a *= D.a; }
    ctx.save(); ctx.globalAlpha = a; ctx.translate(960, 60); ctx.scale(s, s);
    ctx.textBaseline = "middle"; ctx.font = "40px FredokaOne"; ctx.letterSpacing = "2px";
    const parts = M.line.parts; const widths = parts.map(([txt]) => ctx.measureText(txt).width);
    let x = -widths.reduce((p, q) => p + q, 0) / 2;
    parts.forEach(([txt, col], i) => { ctx.textAlign = "left"; outlined(ctx, txt, x, 0, 40, col, 9, 2); x += widths[i]; });
    ctx.restore();
  }
  // today's Equip frame (LoadoutSelect), frames grabbed from its own preview
  if (M.equip && t >= M.equip.at) {
    const E = M.equip; const idx = clamp(Math.floor((t - E.at) * 30), 0, E.hold);
    let s = 1, a = 1;
    if (E.dryAt !== undefined && t >= E.dryAt) { const D = K.dry(t - E.dryAt, 1.6); s = D.s; a = D.a; }
    if (a > 0.003) {
      ctx.save(); ctx.globalAlpha = a; ctx.translate(960, 560); ctx.scale(s, s); ctx.translate(-960, -560);
      ctx.drawImage(EQ[idx], 0, 0, W, H);
      if (E.pressAt !== undefined && t >= E.pressAt && spawnCrop) {
        const B = SPAWN_BOX; const ps = K.press(t - E.pressAt, 1);
        ctx.clearRect(B.x, B.y, B.w, B.h);
        ctx.translate(B.x + B.w / 2, B.y + B.h / 2); ctx.scale(ps, ps); ctx.drawImage(spawnCrop, -B.w / 2, -B.h / 2);
      }
      ctx.restore();
    }
  }
  // ROUND 1 -> GO!: a stamp (full speed) over a splat of the player's team ink (1/4 speed)
  if (M.round && t >= M.round.at) {
    const R = M.round; const lt = t - R.at;
    let a = 1, s2 = 1; if (t >= R.dryAt) { const D = K.dry(t - R.dryAt, 1.6); a = D.a; s2 = D.s; }
    const L = K.land(lt, K.Presets.Splat, 4, 1); // the 1/4-speed ink look (InkSplat TimeScale 4)
    ctx.save(); ctx.globalAlpha = L.a * a * 0.95; ctx.translate(960, 470); ctx.rotate((L.r - 8) * Math.PI / 180); ctx.scale(L.s * s2, L.s * s2);
    ctx.drawImage(tinted(WIMG.splat3, R.ink), -330, -330, 660, 660);
    ctx.globalAlpha *= 0.5; ctx.drawImage(tinted(WIMG.splat3, "#ffd2a0"), -120, -170, 200, 200);
    ctx.restore();
    const go = t >= R.goAt;
    const txt = go ? "GO!" : R.text;
    const st = go ? stamp(t - R.goAt) * K.punch(t - R.goAt - 0.3, 1.08, 1) : stamp(lt - 0.08);
    ctx.save(); ctx.globalAlpha = clamp((lt - 0.08) / 0.06) * a; ctx.translate(960, 478); ctx.scale(st * s2, st * s2);
    ctx.textAlign = "center"; ctx.textBaseline = "middle"; outlined(ctx, txt, 0, 0, go ? 170 : 140, "#ffffff", 20, 2);
    ctx.restore();
  }
}

// ------------------------------------------------------------------ cards / buttons drawn over a world picture
function drawCard(ctx, c, t) { // the EXAMPLE solo card on the Gamemodes screen (hover lift + white stroke, press)
  const hov = c.hov.v; const ps = K.press(t - c.pressAt, 1);
  const s = (1 + 0.04 * hov) * ps, lift = -6 * hov;
  ctx.save(); ctx.translate(c.x + c.w / 2, c.y + c.h / 2 + lift); ctx.scale(s, s);
  ctx.drawImage(WIMG.modes[0], c.x, c.y, c.w, c.h, -c.w / 2, -c.h / 2, c.w, c.h);
  // SOLO chip over the card's ARCADE chip, and the stroke
  ctx.fillStyle = "#0a0712"; SC.roundRect(ctx, c.chip.x - c.x - c.w / 2 - 2, c.chip.y - c.y - c.h / 2 - 2, c.chip.w + 4, c.chip.h + 4, 7); ctx.fill();
  ctx.fillStyle = "#b2f02c"; SC.roundRect(ctx, c.chip.x - c.x - c.w / 2, c.chip.y - c.y - c.h / 2, c.chip.w, c.chip.h, 5); ctx.fill();
  ctx.font = "18px FredokaOne"; ctx.letterSpacing = "1px"; ctx.fillStyle = "#0a0712"; ctx.textAlign = "center"; ctx.textBaseline = "middle";
  ctx.fillText("SOLO", c.chip.x - c.x - c.w / 2 + c.chip.w / 2, c.chip.y - c.y - c.h / 2 + c.chip.h / 2 + 1);
  if (hov > 0.01) { ctx.globalAlpha = hov; ctx.lineWidth = 6; ctx.strokeStyle = "#fff"; SC.roundRect(ctx, -c.w / 2 - 3, -c.h / 2 - 3, c.w + 6, c.h + 6, 10); ctx.stroke(); ctx.globalAlpha = 1; }
  ctx.restore();
  // the EXAMPLE sticker (not a live card)
  ctx.save(); ctx.translate(c.x + 18, c.y - 6 + lift); ctx.rotate(-0.06);
  ctx.font = "24px FredokaOne"; ctx.letterSpacing = "1px"; const tw = ctx.measureText("EXAMPLE").width;
  ctx.fillStyle = "#ffe240"; SC.roundRect(ctx, -10, -22, tw + 20, 36, 8); ctx.fill(); ctx.lineWidth = 3; ctx.strokeStyle = "#0a0712"; ctx.stroke();
  ctx.fillStyle = "#0a0712"; ctx.textAlign = "left"; ctx.textBaseline = "middle"; ctx.fillText("EXAMPLE", 0, -3);
  ctx.restore();
}
function drawButtonCrop(ctx, k, b, t) { // a button baked into a capture, lifted out so it can be pressed
  const hov = b.hov.v; const s = (1 + 0.04 * hov) * K.press(t - b.pressAt, 1);
  ctx.save(); ctx.translate(b.x + b.w / 2, b.y + b.h / 2); ctx.scale(s, s);
  ctx.drawImage(WIMG[k][0], b.x, b.y, b.w, b.h, -b.w / 2, -b.h / 2, b.w, b.h);
  ctx.restore();
}

// ------------------------------------------------------------------ the demos
const DUEL_LINE = [["TIDEWATER", "#ffffff"], ["  ·  ", "#c9c3ff"], ["2V2 DUEL", "#b2f02c"]];
function teleportScreen(o) { return SC.prepare({ tint: 0.62, opaqueDur: 0.5, dev: "liam", ...o }); }
const MIN = 10; // ReplicatedFirst.LoadingScreen MinSeconds (owner pick 2026-10-11)
const readyFloor = (on) => on + MIN - SC.T.ReadyHold - SC.T.FadeDur; // the fade ends MIN s after the screen's first frame

const DEMOS = {};
// ---- 1. into a 2v2 match
{
  // the banner's beats are mm-lobby's (B7 MATCH FOUND!, B8 TELEPORTING... 1.2 s later, the lime wipe 0.9 s after that)
  const found = 0.7, tp = found + 1.2, wipeAt = tp + 0.9, on = wipeAt + 0.62, fz = [5.95, 7.15], last = 10.6;
  const R = Math.max(last + 0.4, readyFloor(on)), F = R + 0.32;
  const sp = teleportScreen({
    on, freeze: fz, opaqueAt: 5.35, dots: { at: on + 0.14, burstAt: 7.45 }, logoAt: 7.52, uiAt: on + 0.26,
    bubbleRaw: [[on + 0.48, "liam", "Tip: Duels are first to 3 rounds. No respawns in a round!"], [7.35, "liam", "Hey! You made it. Grab your gun, the round starts soon."]],
    labels: [[on, "TELEPORTING"], [7.2, "LOADING"], [9.1, "WAITING FOR PLAYERS"]],
    right: [[on, ""], [7.2, "%"], [9.1, "roster"]],
    progress: [[on, 0.08], [4.2, 0.2], [5.1, 0.32], [5.9, 0.4], [7.2, 0.4], [7.7, 0.62], [8.5, 0.86], [9.1, 0.9]],
    roster: { from: 9.1, n: 4, arrive: [9.1, 9.1, 9.1, last], inks: [SC.TANGERINE, SC.TANGERINE, SC.COBALT, SC.COBALT], you: 0 },
    status: [[on, ["2V2 DUEL", "  ·  TIDEWATER"]]],
    readyAt: R,
  });
  const eqAt = F + 0.35, spawnAt = eqAt + 1.7, wipe2 = spawnAt + 0.15, opened = wipe2 + 0.62 + 0.25, roundAt = opened + 0.25, dur = roundAt + 2.4;
  DEMOS.teleport = {
    dur, tag: "Matchmaking · Teleport 1  Into a 2v2 match", screen: sp,
    setup() { lobby.reset(); banner.at(0, "2V2", 12); },
    events: [
      [found, () => banner.found(G.t)],
      [tp, () => banner.teleporting(G.t)],
      [wipeAt, () => wipes.add(G.t, BN.x + BN_CX, BN.y + BN_CY, LOBBY_INK, 0.2)],
      [on, () => { banner.hideAt = G.t; lobby.setVisible(false); }],
      [spawnAt, () => { S.M.equip.pressAt = G.t; lobby.fx.ring(959.5, 842, 150, LOBBY_INK, G.t, 1.2, 12); }],
      [wipe2, () => { S.M.equip.dryAt = G.t + 0.05; S.M.line.dryAt = G.t + 0.05; wipes.add(G.t, 959.5, 842, TANG, 0.25); }],
    ],
    world(t) {
      if (t < on) return [{ k: "lobby" }];
      if (t < fz[0]) return [{ k: "lobby", blur: 22, dark: 0.12 }];
      if (t < wipe2 + 0.62) { const u = outCubic(clamp((t - F - 0.3) / 1.4)); return [{ k: "tide", blur: lerp(28, 14, u), dark: 0.14 * u, scrim: u }]; }
      return [{ k: "tide", zoom: 1 + 0.03 * clamp((t - wipe2 - 0.62) / 3) }];
    },
    match: { line: { at: F + 0.1, parts: DUEL_LINE }, equip: { at: eqAt, hold: 30 }, round: { at: roundAt, goAt: roundAt + 1.15, dryAt: roundAt + 2.0, text: "ROUND 1", ink: TANG } },
    cursor: [[0, 1500, 640], [eqAt + 0.7, 1240, 760], [spawnAt - 0.3, 1000, 856], [spawnAt + 0.6, 1000, 856], [spawnAt + 1.4, 1360, 900]],
    cursorShow: [eqAt + 0.5, spawnAt + 0.9],
    clicks: [spawnAt],
    cap: [
      [0, tp, "A 2v2 search finds a match: <span class=k>MATCH FOUND!</span> · the clock stops · the ✖ dries away", "mid"],
      [tp, on + 0.1, "<b>TELEPORTING...</b> · then today's lime SPAWN wipe covers the screen", "mid"],
      [on + 0.1, 5.35, "The <b>Teleport screen</b>: the lobby blurred under an ink tint, 3 gooey ink dots, a dev tip, mode + map", "top"],
      [5.35, fz[0], "Before the client leaves, the backdrop turns <b>solid</b>: only the GUI makes the trip", "top"],
      [fz[0], fz[1], "Between servers Roblox shows this GUI <b>frozen</b> (SetTeleportGui) · live 2–6 s", "top"],
      [fz[1], 9.1, "New server: <b>GetArrivingTeleportGui</b> takes the same screen over · the dots pop into the logo", "top"],
      [9.1, last + 0.35, "<b>WAITING FOR PLAYERS 3/4</b>: one bar segment per player, in their team's ink", "top"],
      [last + 0.35, F, "4/4 · READY waits for the <b>10 s minimum</b>, counted from the Teleport screen's first frame", "top"],
      [F, spawnAt, "Tidewater comes into focus: <b>TIDEWATER · 2V2 DUEL</b> + today's Equip frame", "low"],
      [spawnAt, roundAt, "SPAWN: the frame dries away, your team's ink wipe covers", "low"],
      [roundAt, dur, "<b>ROUND 1</b> · GO!", "low"],
    ],
    stand: [[F, dur, "<b>STAND-IN</b> Tidewater stage render (the map's source)"], [eqAt, wipe2 + 0.4, "<b>STAND-IN</b> today's Equip frame (LoadoutSelect), unchanged"]],
  };
}
// ---- 2. a solo mode (D5): no search, your own server
{
  const card = { x: 1174, y: 642, w: 392, h: 210, chip: { x: 1470, y: 654, w: 84, h: 23 } };
  const close = 1.3, landAt = close + 0.17, tp = landAt + 1.13, wipeAt = tp + 0.8, on = wipeAt + 0.62, fz = [6.6, 7.7];
  const R = Math.max(10.9, readyFloor(on)), F = R + 0.32;
  const bots = [9.4, 9.65, 9.85, 10.05, 10.25];
  const sp = teleportScreen({
    on, freeze: fz, opaqueAt: 6.0, dots: { at: on + 0.14, burstAt: 8.0 }, logoAt: 8.07, uiAt: on + 0.26, dev: "night",
    bubbleRaw: [[on + 0.48, "night", "Tip: solo matches are you vs bots. Try a new gun!"], [7.9, "night", "If you're reading this, you're early. Respect."]],
    labels: [[on, "TELEPORTING"], [7.75, "LOADING"], [9.1, "ADDING BOTS"], [10.5, "YOU VS BOTS"]],
    right: [[on, ""], [7.75, "%"], [9.1, "roster"]],
    progress: [[on, 0.1], [4.9, 0.24], [6.0, 0.4], [7.75, 0.4], [8.3, 0.66], [9.0, 0.9]],
    roster: { from: 9.1, n: 6, arrive: [9.1, ...bots], inks: [SC.TANGERINE, SC.BOT, SC.BOT, SC.BOT, SC.BOT, SC.BOT], you: 0 },
    status: [[on, ["SOLO", "  ·  FREE FOR ALL  ·  TIDEWATER"]]],
    readyAt: R,
  });
  const dur = F + 1.9;
  DEMOS.solo = {
    dur, tag: "Matchmaking · Teleport 2  A solo mode (D5)", screen: sp,
    setup() { lobby.reset(); lobby.G.hidden = true; S.card = { ...card, hov: new K.Ease(0, 0.1, 0.12), pressAt: -100 }; },
    events: [
      [0.72, () => { S.card.hov.target = 1; }],
      [1.05, () => { S.card.pressAt = G.t; lobby.fx.ring(card.x + card.w / 2, card.y + card.h / 2, 120, LOBBY_INK, G.t, 1.2, 10); lobby.fx.drops(card.x + card.w / 2, card.y + card.h / 2, 110, LOBBY_INK, G.t, 9, 13, { ts: 1.3, Gravity: 900 }); }],
      [close, () => { S.card.hov.target = 0; lobby.quickPop(G.t); }],
      [landAt, () => { banner.land(G.t, "SOLO"); banner.st = "start"; banner.frozen = 0; }],
      [tp, () => banner.teleporting(G.t)],
      [wipeAt, () => wipes.add(G.t, BN.x + BN_CX, BN.y + BN_CY, LOBBY_INK, 0.2)],
      [on, () => { banner.hideAt = G.t; lobby.setVisible(false); }],
    ],
    world(t) {
      if (t < on) {
        const L = [{ k: "lobby" }];
        if (t < close + 0.3) {
          const u = clamp((t - close) / 0.25), a = 1 - u, z = 1 - 0.06 * u;
          L.push({ k: "modes", alpha: a, zoom: z, draw: (ctx) => { if (a > 0.01) { ctx.save(); ctx.globalAlpha = a; ctx.translate(960, 540); ctx.scale(z, z); ctx.translate(-960, -540); drawCard(ctx, S.card, t); ctx.restore(); } } });
        }
        return L;
      }
      if (t < fz[0]) return [{ k: "lobby", blur: 22, dark: 0.12 }];
      const u = outCubic(clamp((t - F - 0.3) / 1.4)); return [{ k: "tide", blur: lerp(28, 14, u), dark: 0.14 * u, scrim: u }];
    },
    match: { line: { at: F + 0.1, parts: [["TIDEWATER", "#ffffff"], ["  ·  ", "#c9c3ff"], ["SOLO FREE FOR ALL", "#b2f02c"]] }, equip: { at: F + 0.35, hold: 30 } },
    cursor: [[0, 1460, 980], [0.62, card.x + 190, card.y + 128], [1.4, card.x + 196, card.y + 132], [2.3, 1500, 560]],
    cursorShow: [0, 2.3],
    clicks: [1.05],
    cap: [
      [0, close, "Gamemodes: a card marked <b>SOLO</b> (an example)", "edge"],
      [close, tp, "No search at all: the banner lands with <b>SOLO · STARTING...</b>", "mid"],
      [tp, on + 0.25, "<b>TELEPORTING...</b> · the lime wipe · a reserved server just for you", "mid"],
      [on + 0.25, fz[0], "The same Teleport screen: <b>SOLO · FREE FOR ALL · TIDEWATER</b>", "top"],
      [fz[0], fz[1], "Between servers (frozen GUI)", "top"],
      [fz[1], 9.1, "Your own server: LOADING", "top"],
      [9.1, 10.9, "Bots fill the match at once: <b>ADDING BOTS</b> → <b>YOU VS BOTS</b>", "top"],
      [10.9, F, "The 10 s minimum holds READY (counted from the Teleport screen)", "top"],
      [F, dur, "In: <b>TIDEWATER · SOLO FREE FOR ALL</b> + today's Equip frame", "low"],
    ],
    stand: [[0, close + 0.25, "<b>EXAMPLE</b> Figma Gamemodes (962:26) + a SOLO chip (not live)"], [F, dur, "<b>STAND-IN</b> Tidewater render · today's Equip frame"]],
  };
}
// ---- 3. back to the lobby (D11)
{
  const btn = { x: 1577, y: 967, w: 303, h: 76 };
  const click = 1.3, on = 2.07, fz = [4.7, 5.8], R = Math.max(8.6, readyFloor(on)), F = R + 0.32;
  const sp = teleportScreen({
    on, freeze: fz, opaqueAt: 4.1, dots: { at: 2.2, burstAt: 6.05 }, logoAt: 6.12, uiAt: 2.32, dev: "night",
    bubbleRaw: [[2.6, "night", "GG! Your coins and quest progress are saved."], [6.0, "night", "Win or lose, the next one's yours."]],
    labels: [[on, "RETURNING TO LOBBY"], [5.85, "LOADING"]],
    right: [[on, ""], [5.85, "%"]],
    progress: [[on, 0.1], [3.0, 0.25], [4.0, 0.4], [5.85, 0.4], [7.0, 0.6], [8.5, 0.8], [10.0, 0.94], [R - 0.25, 1]],
    status: [[on, ["+60 COINS", "  ·  quests saved"]]],
    readyAt: R,
  });
  DEMOS.return = {
    dur: F + 2.9, tag: "Matchmaking · Teleport 3  Back to the lobby", screen: sp,
    setup() { lobby.reset(); lobby.hideAll(); S.btn = { ...btn, hov: new K.Ease(0, 0.1, 0.12), pressAt: -100 }; },
    events: [
      [0.95, () => { S.btn.hov.target = 1; }],
      [click, () => { S.btn.pressAt = G.t; lobby.fx.ring(btn.x + btn.w / 2, btn.y + btn.h / 2, 120, LOBBY_INK, G.t, 1.2, 10); }],
      [1.45, () => { S.btn.hov.target = 0; wipes.add(G.t, btn.x + btn.w / 2, btn.y + btn.h / 2, LOBBY_INK, 0.2); }],
      [F + 0.05, () => lobby.enterAll(G.t)],
    ],
    world(t) {
      if (t < on) return [{ k: "results", draw: (ctx) => drawButtonCrop(ctx, "results", S.btn, t) }];
      if (t < fz[0]) return [{ k: "results", blur: 22, dark: 0.12 }];
      const u = outCubic(clamp((t - F - 0.3) / 1.4)); return [{ k: "lobby", blur: 28 * (1 - u) }];
    },
    match: null,
    cursor: [[0, 1250, 640], [0.9, btn.x + 170, btn.y + 46], [1.6, btn.x + 176, btn.y + 50], [2.1, 1500, 760]],
    cursorShow: [0, 1.6],
    clicks: [click],
    cap: [
      [0, click, "Match over: today's results show, then <b>LOBBY</b> (or the end of the results)", "mid"],
      [click, on + 0.3, "The lime wipe covers · the server sends everyone back to a lobby server", "mid"],
      [on + 0.3, fz[0], "<b>RETURNING TO LOBBY</b>: the same Teleport screen · your rewards were saved first", "top"],
      [fz[0], fz[1], "Between servers (frozen GUI)", "top"],
      [fz[1], R, "A lobby server: the loading screen V2 (no studio card on a return) · the 10 s minimum holds", "top"],
      [R, F + 2.9, "The blur clears and the lobby plays its <b>full opening</b>", "top"],
    ],
    stand: [[0, on, "<b>STAND-IN</b> today's match-end show (Studio capture)"]],
  };
}

// ------------------------------------------------------------------ the scene clock
let G = null, S = null, current = "teleport", captions = true;
function newSim(name) {
  G = { t: 0 }; S = { name, fired: 0, M: null };
  const d = DEMOS[name];
  lobby.reset(); lobby.setVisible(true); wipes.clear(); banner.reset(); lobby.fx.clear();
  S.M = d.match ? JSON.parse(JSON.stringify(d.match)) : null;
  S.ev = d.events.slice().sort((a, b) => a[0] - b[0]);
  d.setup();
  return G;
}
function stepSim(dt) {
  G.t += dt; lobby.G.t = G.t;
  while (S.fired < S.ev.length && S.ev[S.fired][0] <= G.t + 1e-9) { S.ev[S.fired][1](); S.fired++; }
  lobby.step(dt); banner.step(dt);
  if (S.card) S.card.hov.step(dt);
  if (S.btn) S.btn.hov.step(dt);
}
function render() {
  const t = G.t, d = DEMOS[current];
  drawWorld(worldCv.getContext("2d"), d.world(t));
  lobby.render(t);
  banner.render(t);
  drawMatch(matchCv.getContext("2d"), S.M, t);
  SC.drawScreen(screenCv.getContext("2d"), d.screen, t);
  wipes.render(t);
  // cursor
  const show = d.cursor && captions !== "nocursor" && t >= d.cursorShow[0] && t <= d.cursorShow[1];
  if (show) {
    const c = d.cursor; let x = c[0][1], y = c[0][2];
    for (let i = 0; i < c.length - 1; i++) {
      const [t0, x0, y0] = c[i], [t1, x1, y1] = c[i + 1];
      if (t >= t0 && t <= t1) { const u = inOutSine(u01(t - t0, t1 - t0)); x = lerp(x0, x1, u); y = lerp(y0, y1, u); break; }
      if (t > t1) { x = x1; y = y1; }
    }
    let cs = 1;
    for (const ct of d.clicks) { const lt = t - ct; if (lt >= 0 && lt < 0.18) cs = Math.min(cs, 1 - 0.18 * Math.sin(Math.PI * lt / 0.18)); }
    const fade = clamp(Math.min(t - d.cursorShow[0], d.cursorShow[1] - t) / 0.2);
    cursorE.style.display = ""; css(cursorE, { transform: `translate(${px(x)}, ${px(y)}) scale(${cs.toFixed(3)})`, opacity: fade.toFixed(3) });
    const last = d.clicks.filter((ct) => ct <= t).pop();
    if (last !== undefined && t - last < 0.45) { const u = (t - last) / 0.45; clickRing.setAttribute("cx", x + 4); clickRing.setAttribute("cy", y + 4); clickRing.setAttribute("r", (10 + 34 * outCubic(u)).toFixed(1)); clickRing.setAttribute("opacity", (0.9 * (1 - u)).toFixed(3)); }
    else clickRing.setAttribute("opacity", 0);
  } else { cursorE.style.display = "none"; clickRing.setAttribute("opacity", 0); }
  // captions, tag, stand-in labels
  if (captions === true) {
    const c = d.cap.find(([a, b]) => t >= a && t < b);
    if (c) { capE.style.display = ""; capE.className = "cap " + (c[3] || "top"); capE.innerHTML = c[2]; capE.style.opacity = clamp(Math.min(t - c[0], c[1] - t) / 0.2, 0, 1).toFixed(3); } else capE.style.display = "none";
    tagE.style.display = ""; tagE.textContent = d.tag;
    const s = (d.stand || []).filter(([a, b]) => t >= a && t < b);
    if (s.length) { standE.style.display = ""; standE.innerHTML = s.map((e) => e[2]).join("<br>"); standE.style.opacity = clamp(Math.min(...s.map((e) => Math.min(t - e[0], e[1] - t))) / 0.2, 0, 1).toFixed(3); } else standE.style.display = "none";
  } else { capE.style.display = "none"; tagE.style.display = "none"; standE.style.display = "none"; }
}
function run(t) {
  if (!G || S.name !== current || t < G.t - 1e-6) newSim(current);
  while (G.t + DT <= t + 1e-9) stepSim(DT);
  render();
}
window.__gp = {
  durations: Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, +v.dur.toFixed(2)])),
  demo(name, caps) { current = name; captions = caps === undefined ? true : caps; G = null; run(0); },
  run,
  still(name, t, caps = false) { current = name; captions = caps; G = null; run(t); },
  state() { return { t: G.t, M: S.M, fired: S.fired, n: S.ev.length }; },
  info() { return Object.fromEntries(Object.entries(DEMOS).map(([k, v]) => [k, { dur: v.dur, on: v.screen.on, ready: v.screen.readyAt, freeze: v.screen.freeze }])); },
};
await loadArt();
{ // the Equip frame's own SPAWN, lifted out of the held frame so the press can squash it
  const c = document.createElement("canvas"); c.width = SPAWN_BOX.w; c.height = SPAWN_BOX.h;
  c.getContext("2d").drawImage(EQ[30], SPAWN_BOX.x, SPAWN_BOX.y, SPAWN_BOX.w, SPAWN_BOX.h, 0, 0, SPAWN_BOX.w, SPAWN_BOX.h); spawnCrop = c;
}
const imgs = [...document.images];
await Promise.all(imgs.map((im) => (im.complete ? 0 : new Promise((r) => { im.onload = im.onerror = r; }))));
await document.fonts.load('40px "FredokaLocal"'); await document.fonts.load("30px FredokaOne"); await document.fonts.ready;
window.__gp.demo("teleport", false);
window.isReady = true;
