// GamemodeSelector preview UI (roblox-ui-motion-plan). SC.build(parent, { mode, page }) makes one screen out of the exported
// Figma art (art/) + the Roblox fonts, at the Figma board coordinates for pc / console / ultrawide, re-flowed for
// phone / tablet (PLAN.md §6). Every motion in PLAN.md §5 is a call on the returned ui that a demo schedules with K.at,
// and its numbers are the plan's numbers. Effects sit behind switches (SC.FX.on, ...) so variants render from this code.
// Replace the placeholder panel below with the real art; keep the shape. Worked example: reference/final_settings/preview/settings.js
(() => {
  const SC = (window.SC = {});
  SC.C = { green: "#49f365", panel: "#262626", text: "#ffffff" };
  SC.FX = { on: true };   // one switch per effect family, named after its Roblox switch in PLAN.md

  SC.build = (parent, opts = {}) => {
    const root = K.box(K.h("div", "sc-screen", parent), 0, 0, K.W, K.H);
    const panel = K.box(K.h("div", "sc-abs", root), 460, 190, 1000, 700);
    panel.style.background = SC.C.panel; panel.style.borderRadius = "24px";
    const title = K.box(K.h("div", "sc-text", panel, "GamemodeSelector"), 48, 40);
    title.style.fontSize = "56px";
    const A = { a: K.val(0), s: K.val(0.97), y: K.val(-10) };
    K.onRender(() => {
      root.style.opacity = A.a.v;
      panel.style.transform = `scale(${A.s.v})`;
      title.style.transform = `translateY(${A.y.v}px)`;
    });
    return {
      root, panel,
      // Every motion takes its start time and schedules itself, so a demo can call it at build time.
      // M1 open: fade + UIScale 0.97 -> 1 (0.22 / 0.28 s Cubic Out), title Y -10 -> 0 after 160 ms
      open(t) { K.at(t, () => { A.a.to(1, 220, "outCubic"); A.s.to(1, 280, "outCubic"); A.y.to(0, 240, "outCubic", 160); }); },
      // M13 close: fade + UIScale 1 -> 0.985 (0.17 s Cubic In)
      close(t) { K.at(t, () => { A.a.to(0, 170, "inCubic"); A.s.to(0.985, 170, "inCubic"); }); },
    };
  };
})();
