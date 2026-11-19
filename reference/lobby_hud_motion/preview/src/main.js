/* INKWAVE Lobby HUD motion preview — one frame = backdrop + Lobby HUD (+ cursor and captions for the videos). */
"use strict";

function renderFrame(sceneName, T, F, opts = {}) {
  const scene = SCENES[sceneName];
  const st = stateAt(scene, T, F);
  if (opts.device) { st.maxRows = opts.device.rows || 6; st.device = "touch"; }
  ctx.save();
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.globalAlpha = 1;
  ctx.clearRect(0, 0, W, H);
  if (opts.device) {
    drawPhone(st, opts.device);
  } else {
    ctx.drawImage(IMG.bg_lobby, 0, 0, W, H);
    if (!(st.hiddenUntil !== undefined && T < st.hiddenUntil)) drawLobbyHud(st);
    drawCover(st);
    if (scene.cursor && T < (scene.cursorUntil || 1e9)) drawCursor(scene, T);
    const cap = (scene.captions || []).find((c) => T >= c.at && T < c.until);
    if (cap && !opts.noCaption) drawCaption(cap.text, T - cap.at, cap.until - cap.at);
  }
  ctx.restore();
  return st;
}

// ---------------------------------------------------------------------------------------------- phone layout
// The builder's scaling: every top-level section keeps its centre in screen scale and scales by
// min(W / 1920, H / 1080) inside an aspect lock. dev = { w, h, zoom, playersScale, rows, topbar }.
function drawPhone(st, dev) {
  const k0 = Math.min(dev.w / 1920, dev.h / 1080);
  ctx.save();
  ctx.scale(dev.zoom, dev.zoom);
  // backdrop: cover
  const bk = Math.max(dev.w / 1920, dev.h / 1080);
  ctx.drawImage(IMG.bg_lobby, (dev.w - 1920 * bk) / 2, (dev.h - 1080 * bk) / 2, 1920 * bk, 1080 * bk);
  if (st.F.scrim) {
    const y0 = 760 / 1080 * dev.h;
    const g = ctx.createLinearGradient(0, y0, 0, dev.h);
    g.addColorStop(0, "rgba(10,7,18,0)"); g.addColorStop(1, "rgba(10,7,18,0.32)");
    ctx.fillStyle = g; ctx.fillRect(0, y0, dev.w, dev.h - y0);
  }
  const at = (cx, cy, k, fn, py) => {
    ctx.save();
    ctx.translate(cx / 1920 * dev.w, py === undefined ? cy / 1080 * dev.h : py);
    ctx.scale(k, k); ctx.translate(-cx, -cy); fn(); ctx.restore();
  };
  at(960, 842.4, k0, () => drawSpawn(st));
  // players: optionally bigger (plan R9) and kept under Roblox's top bar
  const pk = k0 * (dev.playersScale || 1);
  const pc = part("Players");
  let py = pc.ay / 1080 * dev.h;
  const topEdge = py - (pc.ay - 79) * pk;
  if (dev.clearTopbar && topEdge < dev.topbar + 6) py += dev.topbar + 6 - topEdge;
  at(pc.ax, pc.ay, pk, () => drawPlayers(st), py);
  at(200, 987, k0, () => drawCurrency(st));
  at(959.5, 991.5, k0, () => drawHotbar(st));
  const g = st.F.gear === "today" ? GEAR_TODAY : GEAR_PLAN;
  at(g.cx, g.cy, k0, () => drawGear(st), dev.clearTopbar ? Math.max(g.cy / 1080 * dev.h, dev.topbar + 6 + g.h * g.k * k0 * 0.75) : undefined);
  if (dev.topbar) {
    ctx.fillStyle = "rgba(255,80,120,0.16)"; ctx.fillRect(0, 0, dev.w, dev.topbar);
    ctx.strokeStyle = "rgba(255,80,120,0.85)"; ctx.setLineDash([6, 4]); ctx.lineWidth = 1.5;
    ctx.beginPath(); ctx.moveTo(0, dev.topbar); ctx.lineTo(dev.w, dev.topbar); ctx.stroke(); ctx.setLineDash([]);
    ctx.font = "11px Lexend, system-ui, sans-serif"; ctx.fillStyle = "rgba(255,255,255,0.95)";
    ctx.fillText("Roblox top bar zone", 8, dev.topbar - 8);
  }
  ctx.restore();
}

// ---------------------------------------------------------------------------------------------- annotations
// A video annotation (not HUD): a small dark chip in the middle of the screen.
function drawCaption(str, age, dur) {
  const a = Math.min(1, age / 0.15, (dur - age) / 0.2);
  if (a <= 0) return;
  ctx.save();
  ctx.globalAlpha = a;
  ctx.font = `30px ${FONT}`;
  const w = ctx.measureText(str).width + 44;
  const x = 960 - w / 2, y = 470;
  rr(x, y, w, 52, 26);
  ctx.fillStyle = "rgba(12,9,26,0.82)"; ctx.fill();
  ctx.lineWidth = 2; ctx.strokeStyle = "rgba(255,255,255,0.35)"; ctx.stroke();
  ctx.fillStyle = "#fff"; ctx.textBaseline = "middle"; ctx.fillText(str, x + 22, y + 27);
  ctx.restore();
}
function cursorAt(scene, T) {
  const k = scene.cursor;
  if (T <= k[0][0]) return [k[0][1], k[0][2]];
  for (let i = 1; i < k.length; i++) {
    if (T <= k[i][0]) {
      const u = inOutSine((T - k[i - 1][0]) / (k[i][0] - k[i - 1][0]));
      return [lerp(k[i - 1][1], k[i][1], u), lerp(k[i - 1][2], k[i][2], u)];
    }
  }
  const l = k[k.length - 1];
  return [l[1], l[2]];
}
function drawCursor(scene, T) {
  const [x, y] = cursorAt(scene, T);
  let s = 1;
  for (const c of scene.clicks || []) {
    const age = T - c;
    if (age >= 0 && age < 0.18) s = 0.86;
    if (age >= 0 && age < 0.45) {
      ctx.beginPath(); ctx.arc(x + 4, y + 4, 10 + 40 * outCubic(age / 0.45), 0, Math.PI * 2);
      ctx.lineWidth = 3; ctx.strokeStyle = `rgba(255,255,255,${0.8 * (1 - age / 0.45)})`; ctx.stroke();
    }
  }
  ctx.save();
  ctx.translate(x, y); ctx.scale(1.5 * s, 1.5 * s);
  ctx.beginPath();
  ctx.moveTo(0, 0); ctx.lineTo(0, 22); ctx.lineTo(5.5, 17); ctx.lineTo(9.5, 26); ctx.lineTo(13, 24.5); ctx.lineTo(9, 15.5); ctx.lineTo(16, 15.5); ctx.closePath();
  ctx.fillStyle = "#fff"; ctx.fill(); ctx.lineWidth = 1.6; ctx.strokeStyle = "#111"; ctx.stroke();
  ctx.restore();
}
// Today's deploy splatter, sketched (not part of this plan): lime ink closes over the screen.
function drawCover(st) {
  if (st.cover === null || st.T < st.cover) return;
  const age = st.T - st.cover;
  const spots = [[960, 540, 2.1, "splat1", 0], [420, 300, 1.4, "splat2", 0.05], [1500, 320, 1.5, "splat3", 0.08], [480, 860, 1.5, "splat4", 0.1], [1460, 860, 1.6, "splat5", 0.12]];
  for (const [x, y, k, art, d] of spots) {
    const u = clamp((age - d) / 0.4, 0, 1);
    if (u <= 0) continue;
    const s = outQuart(u) * k * 900;
    img(shade(art, SPAWN_INK, 0.2), x - s / 2, y - s / 2, s, s, 1);
  }
}

// ---------------------------------------------------------------------------------------------- stills
const PHONE = { w: 844, h: 390, zoom: 2, topbar: 58 };
const STILLS = {
  before_rest: { scene: "events", t: 0.5, mode: "before" },
  after_rest: { scene: "events", t: 0.5, mode: "after" },
  before_hover_shop: { scene: "hover", t: 4.3, mode: "before" },
  after_hover_shop: { scene: "hover", t: 4.3, mode: "after" },
  after_open_hotbar_landing: { scene: "open", t: 1.2, mode: "after" },
  after_open_spawn_landing: { scene: "open", t: 1.62, mode: "after" },
  after_idle_spawn_shine: { scene: "open", t: 4.55, mode: "after" },
  after_soon_notice: { scene: "hover", t: 6.25, mode: "after" },
  after_gamepad_select: { scene: "hover", t: 16.35, mode: "after" },
  after_spawn_hover_drip: { scene: "drip", t: 2.08, mode: "after" },
  after_spawn_hover_drip_falling: { scene: "drip", t: 2.62, mode: "after" },
  after_coins_earned: { scene: "events", t: 1.15, mode: "after" },
  after_badge_new: { scene: "events", t: 3.2, mode: "after" },
  after_rank_up: { scene: "events", t: 6.97, mode: "after" },
  after_spawn_press: { scene: "spawn", t: 1.34, mode: "after" },
  after_spawn_hud_dries: { scene: "spawn", t: 1.78, mode: "after" },
  after_vote: { scene: "vote", t: 2.45, mode: "after" },
  phone_before: { scene: "events", t: 0.5, mode: "before", device: Object.assign({}, PHONE) },
  phone_after: { scene: "events", t: 0.5, mode: "after", device: Object.assign({}, PHONE, { playersScale: 1.45, rows: 4, clearTopbar: true }) },
};

async function boot(canvas) {
  await document.fonts.load(`40px ${FONT}`);
  await loadAssets(ASSETS);
  setCtx(canvas.getContext("2d"));
  return true;
}
