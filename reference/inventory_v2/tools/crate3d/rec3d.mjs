// Drives headless Chrome over CDP: renders preview/record.html (served on http://127.0.0.1:8863) frame by frame.
//   node record.mjs frame <scene> <t> <file.png>
//   node record.mjs frames <scene> <t1,t2,...> <outdir>
//   node record.mjs video <scene> <outdir> [fps] [from] [to]     (from/to = frame indices, for parallel workers)
// Env: CDP_PORT (default 9371) so several workers can run at once.
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";

const HTTP = process.env.PREVIEW_URL || "http://127.0.0.1:8894/inventory_v2/tools/crate3d/inv3d.html";
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PORT = +(process.env.CDP_PORT || 9467);
const profile = path.resolve(process.env.TMPDIR || "/tmp", "crates-chrome-" + PORT);
const [, , cmd, ...args] = process.argv;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function main() {
  rmSync(profile, { recursive: true, force: true });
  const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--window-size=1920,1080",
    "--hide-scrollbars", "--force-device-scale-factor=1", "--disable-gpu-vsync",
    "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
  try {
    let targets;
    for (let i = 0; i < 160; i++) { try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (targets.some((t) => t.type === "page")) break; } catch {} await sleep(250); }
    const tab = targets.find((t) => t.type === "page");
    const ws = new WebSocket(tab.webSocketDebuggerUrl);
    await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
    let id = 0; const pending = new Map(); const events = [];
    ws.onmessage = (m) => { const msg = JSON.parse(m.data); if (msg.id && pending.has(msg.id)) { const { res, rej } = pending.get(msg.id); pending.delete(msg.id); msg.error ? rej(new Error(JSON.stringify(msg.error))) : res(msg.result); } else if (msg.method) events.push(msg); };
    const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pending.set(i, { res, rej }); ws.send(JSON.stringify({ id: i, method, params })); });
    const evaluate = async (expr) => { const r = await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || JSON.stringify(r.exceptionDetails)); return r.result.value; };
    const dumpErrors = () => {
      const logs = events.filter((e) => e.method === "Runtime.exceptionThrown" || (e.method === "Runtime.consoleAPICalled" && e.params.type === "error"));
      if (logs.length) console.error("page errors:", JSON.stringify(logs.map((e) => e.params.exceptionDetails?.exception?.description || e.params.args?.map((a) => a.value || a.description).join(" "))).slice(0, 3000));
    };
    await send("Page.enable"); await send("Runtime.enable");
    await send("Emulation.setDeviceMetricsOverride", { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false });
    await send("Page.navigate", { url: HTTP });
    let ok = false;
    for (let i = 0; i < 300 && !ok; i++) {
      await sleep(100);
      try { ok = await evaluate("window.isReady === true"); const le = await evaluate("window.loadError || null"); if (le) { console.error("loadError:", le); break; } } catch {}
    }
    dumpErrors();
    if (!ok) throw new Error("page not ready");
    const shot = async (file, format = "png", quality = 92) => { const r = await send("Page.captureScreenshot", { format, quality: format === "jpeg" ? quality : undefined, clip: { x: 0, y: 0, width: 1920, height: 1080, scale: 1 } }); writeFileSync(file, Buffer.from(r.data, "base64")); };
    const render = async (scene, t) => { try { await evaluate(`window.renderAt(${JSON.stringify(scene)}, ${t})`); } catch (e) { dumpErrors(); throw e; } };
    if (cmd === "frame") {
      const [scene, t, file] = args; const t0 = Date.now();
      await render(scene, +t); await shot(file); console.log("frame", file, Date.now() - t0, "ms");
    } else if (cmd === "frames") {
      const [scene, ts, out] = args; mkdirSync(out, { recursive: true });
      for (const t of ts.split(",")) { const t0 = Date.now(); await render(scene, +t); await shot(path.join(out, `${scene}_${(+t).toFixed(2)}.jpg`), "jpeg", 90); console.log(scene, t, Date.now() - t0, "ms"); }
    } else if (cmd === "video") {
      const [scene, out, fpsArg, fromArg, toArg] = args; const fps = +(fpsArg || 30);
      mkdirSync(out, { recursive: true });
      const durs = await evaluate("window.sceneInfo()"); const n = Math.round(durs[scene] * fps);
      const from = fromArg ? +fromArg : 0, to = toArg ? Math.min(+toArg, n) : n;
      const t0 = Date.now();
      for (let f = from; f < to; f++) {
        await render(scene, f / fps);
        await shot(path.join(out, `f${String(f).padStart(5, "0")}.jpg`), "jpeg", 93);
        if ((f - from) % 60 === 0) console.log(scene, f, "/", to, ((Date.now() - t0) / 1000).toFixed(1) + "s");
      }
      console.log("done", scene, from, to, n);
    }
    ws.close();
  } finally { const gone = new Promise((r) => chrome.once("exit", r)); chrome.kill("SIGTERM"); await Promise.race([gone, sleep(5000)]); }
}
main().catch((e) => { console.error(String(e)); process.exit(1); });
