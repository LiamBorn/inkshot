/* InkShot Inventory v2 preview — one frame = lobby (+ HUD) or the Inventory screen, the pop-up, the splat wipes, and (for the
   videos) a cursor and captions. During a crate show the frame is an overlay only (wipes + cursor + captions on a
   transparent canvas): the 3D crate show from the crate renderer plays underneath. */
"use strict";

let LAST = null;
function renderFrame(sceneName, T, opts = {}) {
  const scene = typeof sceneName === "string" ? SCENES[sceneName] : sceneName;
  if (scene.phone) return renderPhone(scene, T, opts);
  const st = stateAt(scene, T);
  LAST = st;
  const inv = st.inv;
  const overlay = !!(inv.show && T >= inv.show.from && T < inv.show.to);
  ctx.save();
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.globalAlpha = 1;
  ctx.clearRect(0, 0, W, H);
  if (!overlay) {
    ctx.drawImage(IMG.bg_lobby, 0, 0, W, H);
    if (lobbyVisible(st)) drawLobbyHud(st.lobby);
    if (inv.shown) { drawInventory(st); drawModal(st); for (const sp of inv.sprays) drawSpray(T, sp); }
  }
  for (const w of inv.wipes) drawWipe(T, w);
  if (!opts.noCursor && scene.cursor && !hiddenCursor(scene, T)) drawCursor(scene, T);
  if (!opts.noCaption) {
    const cap = (scene.captions || []).find((c) => T >= c.at && T < c.until);
    if (cap) drawCaption(cap.text, T - cap.at, cap.until - cap.at);
  }
  ctx.restore();
  return { overlay, clip: overlay ? inv.show.clip : null, clipT: overlay ? T - inv.show.from : 0, show: inv.show };
}
const hiddenCursor = (scene, T) => (scene.cursorHide || []).some(([a, b]) => T >= a && T < b);

// ---------------------------------------------------------------------------------------------- the splat wipe
// Client.UI.SplatWipe (UiScreens.OpenWipe uses it for every menu): five splats of your ink land, it seals, a 0.35 s
// covered beat, then a splat-shaped hole blasts open on what is underneath. Simplified from the HUD redesign preview.
let WIPE_CANVAS = null;
function drawWipe(T, w) {
  const age = T - w.at;
  if (age < 0 || age > WIPE.cover + WIPE.hold + WIPE.reveal) return;
  const ink = w.color || WIPE_INK;
  const covers = [["splat1", -92, -122, 844, 0], ["splat2", 1198, 398, 844, 35], ["splat3", 1206, -144, 788, -20], ["splat4", -94, 466, 788, 60], ["splat5", 369, -51, 1181, -10]];
  if (age < WIPE.cover + 0.02) {
    covers.forEach(([art, x, y, s, rot], i) => {
      const a = age - i * 0.09;
      const p = Kit.land(a, Kit.Presets.Wipe, i % 2 ? -1 : 1);
      pose(x + s / 2, y + s / 2, { s: p.s, r: rot + p.r, a: p.a }, () => img(shade(art, ink, 0.14), x, y, s, s));
    });
    const seal = clamp((age - WIPE.cover * 0.8) / (WIPE.cover * 0.2), 0, 1);
    if (seal > 0) { ctx.fillStyle = rgba(ink, seal); ctx.fillRect(0, 0, W, H); }
  } else if (age < WIPE.cover + WIPE.hold) {
    ctx.fillStyle = rgba(ink); ctx.fillRect(0, 0, W, H);
  } else {
    const u = clamp((age - WIPE.cover - WIPE.hold) / WIPE.reveal, 0, 1);
    const size = lerp(60, 3000, outCubic(u));
    const c = WIPE_CANVAS || (WIPE_CANVAS = canvasOf(W, H)), g = c.getContext("2d");
    g.setTransform(1, 0, 0, 1, 0, 0); g.globalCompositeOperation = "source-over"; g.clearRect(0, 0, W, H);
    g.fillStyle = rgba(ink); g.fillRect(0, 0, W, H);
    g.globalCompositeOperation = "destination-out";
    g.translate(960, 540); g.rotate(u * 0.6); g.drawImage(IMG.splat1, -size / 2, -size / 2, size, size);
    ctx.drawImage(c, 0, 0);
    const ra = u < 0.3 ? 1 - u / 0.3 : 0;
    if (ra > 0) around(960, 540, size / 1024, u * 34, ra * 0.9, () => img(flat("wipe_rim", lighten(ink, 0.5)), 960 - 512, 540 - 512, 1024, 1024));
  }
}

// ---------------------------------------------------------------------------------------------- annotations
function drawCaption(str, age, dur) {
  const a = Math.min(1, age / 0.15, (dur - age) / 0.2);
  if (a <= 0) return;
  ctx.save();
  ctx.globalAlpha = a;
  ctx.font = `30px ${FONT}`;
  const w = ctx.measureText(str).width + 44;
  const x = 960 - w / 2, y = 30;
  rr(x, y, w, 54, 27);
  ctx.fillStyle = "rgba(12,9,26,0.86)"; ctx.fill();
  ctx.lineWidth = 2; ctx.strokeStyle = "rgba(255,255,255,0.35)"; ctx.stroke();
  ctx.fillStyle = "#fff"; ctx.textBaseline = "middle"; ctx.fillText(str, x + 22, y + 28);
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
  drawPointer(x, y, (scene.clicks || []).map((c) => T - c));
}
function drawPointer(x, y, ages = []) {
  let s = 1;
  for (const age of ages) {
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

// ---------------------------------------------------------------------------------------------- phone mock
// The same screen on a phone (852×393 logical, e.g. iPhone 15 landscape), at true proportions: the Board fits the
// height (16:9 = 699×393), the lobby fills the sides; phone mode scales the heading + grid ×1.3 and the card ×1.8.
const PHONE_SCREEN = { w: 1704, h: 786 };   // 2 px per logical px
let PHONE_CANVAS = null;
function phoneMap(x, y) {
  // design (Board) px -> video px
  const k = PHONE_SCREEN.h / 1080, bw = 1920 * k;
  const sx = (W - PHONE_SCREEN.w) / 2, sy = (H - PHONE_SCREEN.h) / 2 + 30;
  return [sx + (PHONE_SCREEN.w - bw) / 2 + x * k, sy + y * k];
}
function renderPhone(scene, T, opts) {
  const st = stateAt(scene, T);
  LAST = st;
  const off = PHONE_CANVAS || (PHONE_CANVAS = canvasOf(W, H));
  const main = ctx;
  setCtx(off.getContext("2d"));
  ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.globalAlpha = 1; ctx.clearRect(0, 0, W, H);
  PHONE = true; MODAL_DIM = 0;
  try { if (st.inv.shown) { drawInventory(st); drawModal(st); for (const sp of st.inv.sprays) drawSpray(T, sp); } }
  finally { PHONE = false; setCtx(main); }
  ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.globalAlpha = 1;
  ctx.fillStyle = vgrad(0, H, [[0, [28, 26, 44]], [1, [12, 11, 22]]]); ctx.fillRect(0, 0, W, H);
  const sx = (W - PHONE_SCREEN.w) / 2, sy = (H - PHONE_SCREEN.h) / 2 + 30;
  rr(sx - 34, sy - 30, PHONE_SCREEN.w + 68, PHONE_SCREEN.h + 60, 96); ctx.fillStyle = "#0b0b10"; ctx.fill();
  ctx.lineWidth = 6; ctx.strokeStyle = "#3a3a48"; ctx.stroke();
  ctx.save(); rr(sx, sy, PHONE_SCREEN.w, PHONE_SCREEN.h, 70); ctx.clip();
  drawBackdrop(0); // (makes sure the cached backdrop exists)
  const bd = genArt("backdrop", W, H, () => {});
  ctx.drawImage(bd, sx, sy, PHONE_SCREEN.w, PHONE_SCREEN.h);
  if (MODAL_DIM > 0) { ctx.fillStyle = `rgba(4,3,12,${MODAL_DIM})`; ctx.fillRect(sx, sy, PHONE_SCREEN.w, PHONE_SCREEN.h); }
  const k = PHONE_SCREEN.h / 1080, bw = W * k;
  ctx.drawImage(off, sx + (PHONE_SCREEN.w - bw) / 2, sy, bw, PHONE_SCREEN.h);
  rr(sx - 4, sy + PHONE_SCREEN.h / 2 - 90, 34, 180, 17); ctx.fillStyle = "#0b0b10"; ctx.fill();
  ctx.restore();
  for (const c of scene.clicks || []) {
    const age = T - c;
    if (age < -0.25 || age > 0.5) continue;
    const [x, y] = cursorAt(scene, c);
    const [px, py] = phoneMap(x, y);
    const a = age < 0 ? (age + 0.25) / 0.25 : 1 - age / 0.5;
    ctx.beginPath(); ctx.arc(px, py, 26 + (age > 0 ? 40 * outCubic(age / 0.5) : 0), 0, 7);
    ctx.fillStyle = `rgba(255,255,255,${0.35 * a})`; ctx.fill();
    ctx.lineWidth = 3; ctx.strokeStyle = `rgba(255,255,255,${0.8 * a})`; ctx.stroke();
  }
  ctx.restore();
  if (!opts.noCaption) {
    const cap = (scene.captions || []).find((c) => T >= c.at && T < c.until);
    if (cap) drawCaption(cap.text, T - cap.at, cap.until - cap.at);
  }
  return { overlay: false, clip: null, clipT: 0 };
}

// ---------------------------------------------------------------------------------------------- stills
const STILLS = {
  v2_lobby_button: { scene: "open", t: 1.0 },
  v2_wipe: { scene: "open", t: 2.4 },
  v2_landing: { scene: "open", t: 3.4 },
  v2_rest: { scene: "open", t: 5.0 },
  v2_hover_slot: { scene: "open", t: 5.8 },
  v2_card_koi: { scene: "card", t: 2.4 },
  v2_odds_top: { scene: "card", t: 5.2 },
  v2_odds_end: { scene: "card", t: 8.9 },
  v2_max_12: { scene: "max", t: 2.9 },
  v2_max_7: { scene: "max", t: 6.9 },
  v2_max_3: { scene: "max", t: 10.9 },
  v2_max_1: { scene: "max", t: 14.9 },
  v2_use7_press: { scene: "use7", t: 3.12 },
  v2_return_gap: { scene: "use7", t: 21.0 },
  v2_details: { scene: "consumable", t: 4.6 },
  v2_active: { scene: "consumable", t: 7.9 },
  v2_timer_slot: { scene: "consumable", t: 10.5 },
  v2_phone_rest: { scene: "phone", t: 0.6 },
  v2_phone_card: { scene: "phone", t: 3.0 },
  v2_phone_odds: { scene: "phone", t: 6.0 },
};

async function boot(canvas) {
  await document.fonts.load(`40px ${FONT}`);
  await loadAssets(ASSETS);
  setCtx(canvas.getContext("2d"));
  return true;
}
