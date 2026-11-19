// Drives headless Chrome over the DevTools protocol: renders preview/record.html frame by frame (copied from
// reference/hud_redesign/tools; stills can carry a phone `device`).
//   node record.mjs stills <outdir>
//   node record.mjs video <scene> <outdir> [fps] [mode]
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const page = process.env.PAGE || "http://127.0.0.1:8873/record.html";
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PORT = 9363;
const profile = path.resolve(process.env.TMPDIR || "/tmp", "ipsafe-chrome");

const [, , cmd, ...args] = process.argv;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function main() {
  rmSync(profile, { recursive: true, force: true });
  const chrome = spawn(CHROME, [
    "--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`,
    "--window-size=1920,1080", "--hide-scrollbars", "--force-device-scale-factor=1",
    "--allow-file-access-from-files", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--disable-gpu-vsync", "--no-first-run", "--no-default-browser-check", "about:blank",
  ], { stdio: "ignore" });
  try {
    let targets;
    for (let i = 0; i < 160; i++) {
      try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (targets.some((t) => t.type === "page")) break; } catch {}
      await sleep(250);
    }
    const tab = targets.find((t) => t.type === "page");
    const ws = new WebSocket(tab.webSocketDebuggerUrl);
    await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
    let id = 0;
    const pending = new Map();
    const events = [];
    ws.onmessage = (m) => {
      const msg = JSON.parse(m.data);
      if (msg.id && pending.has(msg.id)) { const { res, rej } = pending.get(msg.id); pending.delete(msg.id); msg.error ? rej(new Error(JSON.stringify(msg.error))) : res(msg.result); }
      else if (msg.method) events.push(msg);
    };
    const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pending.set(i, { res, rej }); ws.send(JSON.stringify({ id: i, method, params })); });
    const evaluate = async (expr) => {
      const r = await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true });
      if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || JSON.stringify(r.exceptionDetails));
      return r.result.value;
    };
    await send("Page.enable");
    await send("Runtime.enable");
    await send("Emulation.setDeviceMetricsOverride", { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false });
    await send("Page.navigate", { url: page });
    for (let i = 0; i < 200; i++) { await sleep(100); try { if (await evaluate("window.isReady === true")) break; } catch {} }
    const errs = events.filter((e) => e.method === "Runtime.exceptionThrown");
    if (errs.length) console.error("page errors:", JSON.stringify(errs.map((e) => e.params.exceptionDetails.exception?.description)).slice(0, 2000));
    const shot = async (file, format = "png", quality = 92) => {
      const r = await send("Page.captureScreenshot", { format, quality: format === "jpeg" ? quality : undefined, clip: { x: 0, y: 0, width: 1920, height: 1080, scale: 1 }, captureBeyondViewport: false });
      writeFileSync(file, Buffer.from(r.data, "base64"));
    };
    if (cmd === "stills") {
      const out = args[0]; mkdirSync(out, { recursive: true });
      const stills = await evaluate("window.stills()");
      for (const [name, s] of Object.entries(stills)) {
        await evaluate(`window.renderAt(${JSON.stringify(s.scene)}, ${s.t}, ${JSON.stringify(s.mode)}, ${JSON.stringify(s.device || null)})`);
        await shot(path.join(out, name + ".png"));
        console.log("still", name);
      }
    } else if (cmd === "frame") {
      const [scene, t, mode, file] = args;
      await evaluate(`window.renderAt(${JSON.stringify(scene)}, ${+t}, ${JSON.stringify(mode || "after")})`);
      await shot(file);
      console.log("frame", file);
    } else if (cmd === "video") {
      const [scene, out, fpsArg, mode] = args;
      const fps = +(fpsArg || 30);
      mkdirSync(out, { recursive: true });
      const durs = await evaluate("window.sceneInfo()");
      const n = Math.round(durs[scene] * fps);
      const t0 = Date.now();
      for (let f = 0; f < n; f++) {
        await evaluate(`window.renderAt(${JSON.stringify(scene)}, ${f / fps}, ${JSON.stringify(mode || "after")})`);
        await shot(path.join(out, `f${String(f).padStart(5, "0")}.jpg`), "jpeg", 93);
        if (f % 60 === 0) console.log(scene, f, "/", n, ((Date.now() - t0) / 1000).toFixed(1) + "s");
      }
      console.log("done", scene, n, "frames");
    }
    ws.close();
  } finally {
    const gone = new Promise((r) => chrome.once("exit", r));
    chrome.kill("SIGTERM");
    await Promise.race([gone, sleep(5000)]);
  }
}
main().catch((e) => { console.error(e); process.exit(1); });
