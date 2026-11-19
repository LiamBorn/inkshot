// Drives headless Chrome over the DevTools protocol: renders preview/record.html frame by frame.
//   node record.mjs stills <outdir>
//   node record.mjs frame <scene> <t> <file.png>
//   node record.mjs video <scene> <outdir> [fps]      -> fNNNNN.jpg, or fNNNNN.png (transparent overlay during a crate
//                                                       show) + overlay.json { frame: [clip, clipT] } for compose.py
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";

const HTTP = process.env.PREVIEW_URL || "http://127.0.0.1:8894/inventory_v2/preview/record.html";
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PORT = +(process.env.CDP_PORT || 9468);
const profile = path.resolve(process.env.TMPDIR || "/tmp", "inv2-chrome-" + PORT);
const [, , cmd, ...args] = process.argv;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function main() {
  rmSync(profile, { recursive: true, force: true });
  const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--window-size=1920,1080",
    "--hide-scrollbars", "--force-device-scale-factor=1", "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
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
    const errs = () => events.filter((e) => e.method === "Runtime.exceptionThrown" || (e.method === "Runtime.consoleAPICalled" && e.params.type === "error")).map((e) => e.params.exceptionDetails?.exception?.description || e.params.args?.map((a) => a.value || a.description).join(" "));
    await send("Page.enable"); await send("Runtime.enable");
    await send("Emulation.setDeviceMetricsOverride", { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false });
    await send("Emulation.setDefaultBackgroundColorOverride", { color: { r: 0, g: 0, b: 0, a: 0 } });
    await send("Page.navigate", { url: HTTP });
    let ok = false;
    for (let i = 0; i < 300 && !ok; i++) { await sleep(100); try { ok = await evaluate("window.isReady === true"); const le = await evaluate("window.loadError || null"); if (le) { console.error("loadError:", le); break; } } catch {} }
    if (errs().length) console.error("page errors:", JSON.stringify(errs()).slice(0, 3000));
    if (!ok) throw new Error("page not ready");
    const shot = async (file, format = "png", quality = 93) => { const r = await send("Page.captureScreenshot", { format, quality: format === "jpeg" ? quality : undefined, clip: { x: 0, y: 0, width: 1920, height: 1080, scale: 1 } }); writeFileSync(file, Buffer.from(r.data, "base64")); };
    const render = async (scene, t, opts) => { try { return await evaluate(`window.renderAt(${JSON.stringify(scene)}, ${t}, ${JSON.stringify(opts || {})})`); } catch (e) { console.error(errs().join("\n").slice(0, 3000)); throw e; } };
    if (cmd === "stills") {
      const out = args[0]; mkdirSync(out, { recursive: true });
      const stills = await evaluate("window.stills()");
      for (const [name, s] of Object.entries(stills)) { await render(s.scene, s.t, { noCaption: true }); await shot(path.join(out, name + ".png")); console.log("still", name); }
    } else if (cmd === "frame") {
      const [scene, t, file] = args; const r = await render(scene, +t, { noCaption: args[3] === "nocap" }); await shot(file); console.log("frame", file, JSON.stringify(r));
    } else if (cmd === "video") {
      const [scene, out, fpsArg] = args; const fps = +(fpsArg || 30);
      mkdirSync(out, { recursive: true });
      const durs = await evaluate("window.sceneInfo()"); const n = Math.round(durs[scene] * fps);
      const overlay = {}; const t0 = Date.now();
      for (let f = 0; f < n; f++) {
        const r = await render(scene, f / fps);
        const name = `f${String(f).padStart(5, "0")}`;
        if (r.overlay) { await shot(path.join(out, name + ".png"), "png"); overlay[name] = [r.clip, r.clipT]; }
        else await shot(path.join(out, name + ".jpg"), "jpeg", 93);
        if (f % 90 === 0) console.log(scene, f, "/", n, ((Date.now() - t0) / 1000).toFixed(1) + "s");
      }
      writeFileSync(path.join(out, "overlay.json"), JSON.stringify(overlay));
      console.log("done", scene, n, "frames", Object.keys(overlay).length, "overlay");
    }
    ws.close();
  } finally {
    const gone = new Promise((r) => chrome.once("exit", r));
    chrome.kill("SIGTERM");
    await Promise.race([gone, sleep(5000)]);
  }
}
main().catch((e) => { console.error(e); process.exit(1); });
