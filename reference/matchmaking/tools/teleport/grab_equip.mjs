// Grabs today's Equip frame (LoadoutSelect) from its own preview, reference/loadout_select/preview (read-only), as
// transparent PNG frames: the lobby backdrop, its scrim, cursor, captions and wipe are hidden, so only the frame's UI
// is captured. Used as the labelled stand-in on arrival in the match server (D10: today's Equip frame, unchanged).
//   node tools/teleport/grab_equip.mjs <outdir> <t0> <t1> <fps>      (port 9994)
import { mkdirSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { openChrome, sleep } from "./cdp.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const page = pathToFileURL(path.resolve(here, "../../../loadout_select/preview/record.html")).href;
const [, , out, t0a, t1a, fpsA] = process.argv;
const t0 = +t0a, t1 = +t1a, fps = +(fpsA || 30);
mkdirSync(out, { recursive: true });
const C = await openChrome(9994, "grab");
try {
  await C.send("Emulation.setDefaultBackgroundColorOverride", { color: { r: 0, g: 0, b: 0, a: 0 } });
  await C.send("Page.navigate", { url: page });
  for (let i = 0; i < 200; i++) { await sleep(100); try { if (await C.evaluate("window.isReady === true && !!window.__ls")) break; } catch {} }
  await sleep(300);
  await C.evaluate(`(() => {
    const s = document.createElement("style");
    s.textContent = "html,body,.stagewrap,#stage{background:transparent!important} #stage .bg,#stage .scrim,#stage .border,#stage .death,#stage .hud,#stage .wipe,.cursor,.caption,.toast,.endcard{display:none!important}";
    document.head.appendChild(s);
    window.__ls.demo("join", false);
    return true;
  })()`);
  const n = Math.round((t1 - t0) * fps);
  for (let f = 0; f <= n; f++) {
    const t = t0 + f / fps;
    await C.evaluate(`window.__ls.run(${t.toFixed(4)})`);
    writeFileSync(path.join(out, `eq_${String(f).padStart(3, "0")}.png`), await C.shot("png"));
  }
  console.log("grabbed", n + 1, "frames", t0, "->", t1);
  console.log("page errors:", C.errors.length ? C.errors.join("\n") : "none");
} finally { await C.close(); }
