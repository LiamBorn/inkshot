// Renders the mm-teleport preview (preview/teleport/record.html) frame by frame in headless Chrome. The scene clock is
// stepped by hand (window.__gp.run), so every frame is exact. Run heavy renders under tools/lock.sh chrome.
//   node tools/teleport/record.mjs video <demo> <outdir> [fps]            numbered JPEGs with captions (port 9993)
//   node tools/teleport/record.mjs stills <demo> <t1,t2,...> <outdir> [caps] stills (port 9994; caps = with captions)
//   node tools/teleport/record.mjs info                                     durations and screen times (port 9994)
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { openChrome, sleep } from "./cdp.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const page = pathToFileURL(path.resolve(here, "../../preview/teleport/record.html")).href;
const [, , cmd, ...args] = process.argv;
const C = await openChrome(cmd === "video" ? 9993 : 9994, cmd);
try {
  await C.send("Page.navigate", { url: page });
  for (let i = 0; i < 300; i++) { await sleep(100); try { if (await C.evaluate("window.isReady === true")) break; } catch {} }
  await sleep(300);
  if (cmd === "info") {
    console.log(JSON.stringify(await C.evaluate("window.__gp.info()"), null, 1));
  } else if (cmd === "stills") {
    const [demo, times, out, caps] = args; mkdirSync(out, { recursive: true });
    for (const t of times.split(",").map(Number)) {
      await C.evaluate(`window.__gp.still(${JSON.stringify(demo)}, ${t}, ${caps === "caps"})`);
      const f = path.join(out, `${demo}_${t.toFixed(2)}.jpg`); writeFileSync(f, await C.shot("jpeg", 90)); console.log("still", f);
    }
  } else if (cmd === "video") {
    const [demo, out, fpsArg] = args; const fps = +(fpsArg || 30);
    rmSync(out, { recursive: true, force: true }); mkdirSync(out, { recursive: true });
    await C.evaluate(`window.__gp.demo(${JSON.stringify(demo)}, true)`);
    const dur = await C.evaluate(`window.__gp.durations[${JSON.stringify(demo)}]`);
    const n = Math.round(dur * fps), t0 = Date.now();
    for (let f = 0; f < n; f++) {
      await C.evaluate(`window.__gp.run(${f / fps})`);
      writeFileSync(path.join(out, `f${String(f).padStart(5, "0")}.jpg`), await C.shot("jpeg", 92));
      if (f % 90 === 0) console.log(demo, f, "/", n, ((Date.now() - t0) / 1000).toFixed(1) + "s");
    }
    console.log("done", demo, n, "frames");
  }
  console.log("page errors:", C.errors.length ? C.errors.join("\n") : "none");
} finally { await C.close(); }
