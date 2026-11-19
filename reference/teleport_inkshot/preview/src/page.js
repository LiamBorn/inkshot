// Page controls for the Teleporting preview: Live (mouse + keys) by default, the six recorded demos in real time,
// and the Look / Motion / Key-cap options (they apply to Live).
(function () {
  const whenReady = () => new Promise((r) => { if (window.isReady) r(); else document.addEventListener("tp-ready", r, { once: true }); });
  whenReady().then(() => {
    const gp = window.__gp, clock = document.getElementById("clock");
    const opts = { look: "A", variant: "A", device: "kbm" };
    let raf = 0;
    const press = (sel, on) => document.querySelectorAll(sel).forEach((b) => b.setAttribute("aria-pressed", on(b) ? "true" : "false"));
    const goLive = () => {
      cancelAnimationFrame(raf);
      gp.live(); gp.look(opts.look); gp.variant(opts.variant); gp.device(opts.device);
      press("[data-demo]", () => false); press("#liveBtn", () => true);
      clock.textContent = "Live: move over the stage, click a marker or press 1-4 / 0, tap M or click the X.";
    };
    const play = (name) => {
      cancelAnimationFrame(raf);
      gp.demo(name, true);
      press("[data-demo]", (b) => b.dataset.demo === name); press("#liveBtn", () => false);
      const dur = gp.durations[name], t0 = performance.now();
      const tick = (now) => {
        const t = Math.min(dur, (now - t0) / 1000);
        gp.run(t); clock.textContent = `Demo · ${t.toFixed(1)} / ${dur} s`;
        if (t < dur) raf = requestAnimationFrame(tick);
      };
      raf = requestAnimationFrame(tick);
    };
    document.getElementById("liveBtn").onclick = goLive;
    document.querySelectorAll("[data-demo]").forEach((b) => { b.onclick = () => play(b.dataset.demo); });
    for (const k of ["look", "variant", "device"]) {
      document.querySelectorAll(`[data-${k}]`).forEach((b) => {
        b.onclick = () => { opts[k] = b.dataset[k]; press(`[data-${k}]`, (x) => x.dataset[k] === opts[k]); goLive(); };
      });
    }
    goLive();
  });
})();
