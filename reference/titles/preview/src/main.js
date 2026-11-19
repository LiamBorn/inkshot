// Boot: wait for the inlined Roblox fonts and pictures, then render frames on demand.
async function boot(canvas) {
  const fams = Object.values(FONTS);
  await Promise.all(fams.map((f) => document.fonts.load(`40px ${f}`, "Liam DEV </>")));
  await Promise.all(Object.entries(ASSETS).map(([k, src]) => new Promise((res) => {
    const im = new Image();
    im.onload = () => { IMG[k] = im; res(); };
    im.onerror = () => res();
    im.src = src;
  })));
  window._ctx = canvas.getContext("2d");
}
function renderFrame(scene, t) {
  const ctx = window._ctx;
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.globalAlpha = 1;
  ctx.globalCompositeOperation = "source-over";
  ctx.filter = "none";
  ctx.fillStyle = "#000";
  ctx.fillRect(0, 0, 1920, 1080);
  SCENES[scene].draw(ctx, t);
}
