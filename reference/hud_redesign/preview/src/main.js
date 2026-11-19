/* INKWAVE Gameplay HUD redesign preview — one frame = background + HUD (+ video captions). */
"use strict";

function renderFrame(sceneName, T, F) {
  const scene = SCENES[sceneName];
  const st = stateAt(scene, T, F);
  ctx.save();
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.globalAlpha = 1;
  ctx.clearRect(0, 0, W, H);
  ctx.drawImage(IMG[scene.bg], 0, 0, W, H);
  // the splatted stretch of the respawn scene: the death screen isn't part of this redesign, so the view dims
  if (st.dryAt !== null && (st.wipe === null || T < st.wipe.at + st.wipe.cover)) {
    const a = clamp((T - st.dryAt - 0.4) / 0.5, 0, 1) * 0.55;
    if (a > 0) { ctx.fillStyle = `rgba(20,6,30,${a})`; ctx.fillRect(0, 0, W, H); }
  }
  drawHud(st);
  if (st.caption && T >= st.caption.at && T < st.caption.until) drawCaption(st.caption.text, T - st.caption.at, st.caption.until - st.caption.at);
  ctx.restore();
  return st;
}
// A video annotation (not HUD): a small dark chip low in the middle of the screen.
function drawCaption(str, age, dur) {
  const a = Math.min(1, age / 0.15, (dur - age) / 0.2);
  if (a <= 0) return;
  ctx.save();
  ctx.globalAlpha = a;
  ctx.font = `30px ${FONT}`;
  const w = ctx.measureText(str).width + 44;
  const x = 960 - w / 2, y = 700;
  rr(x, y, w, 52, 26);
  ctx.fillStyle = "rgba(12,9,26,0.82)"; ctx.fill();
  ctx.lineWidth = 2; ctx.strokeStyle = "rgba(255,255,255,0.35)"; ctx.stroke();
  ctx.fillStyle = "#fff"; ctx.textBaseline = "middle"; ctx.fillText(str, x + 22, y + 27);
  ctx.restore();
}

const STILLS = {
  before_double_splat: { scene: "fight", t: 4.55, mode: "before" },
  after_double_splat: { scene: "fight", t: 4.55, mode: "after" },
  before_special_low_hp: { scene: "fight", t: 9.4, mode: "before" },
  after_special_low_hp: { scene: "fight", t: 9.4, mode: "after" },
  before_countdown: { scene: "clock", t: 19.12, mode: "before" },
  after_countdown: { scene: "clock", t: 19.12, mode: "after" },
  before_calm: { scene: "fight", t: 18.4, mode: "before" },
  after_calm: { scene: "fight", t: 18.4, mode: "after" },
  after_match_start_assembling: { scene: "intro", t: 1.25, mode: "after" },
  after_one_minute: { scene: "clock", t: 4.6, mode: "after" },
  after_special_cooldown: { scene: "fight", t: 12.2, mode: "after" },
  after_weapon_switch: { scene: "fight", t: 13.45, mode: "after" },
  after_respawn_reveal: { scene: "respawn", t: 8.0, mode: "after" },
};

async function boot(canvas) {
  await document.fonts.load(`40px ${FONT}`);
  await loadAssets(ASSETS);
  setCtx(canvas.getContext("2d"));
  return true;
}
