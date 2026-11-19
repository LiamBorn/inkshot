// Renders the matchmaking lobby preview (preview/lobby/record.html) frame by frame in headless Chrome over the DevTools
// protocol. The scene clock is stepped by hand (window.__gp.run), so every frame is exact. Copied from
// reference/lobby_hud_new/tools/record.mjs (2026-10-20) with mm-lobby's ports.
//   node tools/lobby/record.mjs frames <demo> <t1,t2,...> <outdir>             stills of one demo (with captions) at those times
//   node tools/lobby/record.mjs video <demo> <outdir> [fps] [slow] [captions]  numbered JPEGs (slow 2 = half speed)
//   node tools/lobby/record.mjs still <scene> <t> <file>                       one still, no cursor / captions
//   node tools/lobby/record.mjs phone <scene> <t> <mul> <file>                 a 19.5:9 phone screen (1920 x 887 = 844 x 390 pt)
// Ports (reference/matchmaking/CONTRACT.md): 9991 = video, 9992 = frames / still / phone. Refuses a port that already
// answers (another session's Chrome). Wrap heavy runs in tools/lock.sh chrome.
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const page = pathToFileURL(path.resolve(here, "../../preview/lobby/record.html")).href;
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const [, , cmd, ...args] = process.argv;
const PORT = cmd === "video" ? 9991 : 9992;
const profile = path.resolve(process.env.TMPDIR || "/tmp", `mm-lobby-record-${PORT}`);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

try { await fetch(`http://127.0.0.1:${PORT}/json/version`); console.error(`port ${PORT} already answers (another Chrome); refusing to attach`); process.exit(2); } catch { /* free */ }
rmSync(profile, { recursive: true, force: true });
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--window-size=1920,1080",
  "--hide-scrollbars", "--force-device-scale-factor=1", "--allow-file-access-from-files", "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
try {
  let targets;
  for (let i = 0; i < 160; i++) { try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (targets.some((t) => t.type === "page")) break; } catch {} await sleep(250); }
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
  let id = 0; const pending = new Map(); const errors = [];
  ws.onmessage = (m) => {
    const msg = JSON.parse(m.data);
    if (msg.id && pending.has(msg.id)) { const { res, rej } = pending.get(msg.id); pending.delete(msg.id); msg.error ? rej(new Error(JSON.stringify(msg.error))) : res(msg.result); }
    else if (msg.method === "Runtime.exceptionThrown") errors.push(msg.params.exceptionDetails.exception?.description || msg.params.exceptionDetails.text);
    else if (msg.method === "Log.entryAdded" && msg.params.entry.level === "error") errors.push(msg.params.entry.text + " " + (msg.params.entry.url || ""));
  };
  const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pending.set(i, { res, rej }); ws.send(JSON.stringify({ id: i, method, params })); });
  const evaluate = async (expr) => {
    const r = await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || JSON.stringify(r.exceptionDetails));
    return r.result.value;
  };
  await send("Page.enable"); await send("Runtime.enable"); await send("Log.enable");
  await send("Emulation.setDeviceMetricsOverride", { width: 1920, height: 1080, deviceScaleFactor: 1, mobile: false });
  await send("Page.navigate", { url: page });
  for (let i = 0; i < 300; i++) { await sleep(100); try { if (await evaluate("window.isReady === true")) break; } catch {} }
  await sleep(300);
  const shot = async (file, format = "jpeg", h = 1080) => {
    const r = await send("Page.captureScreenshot", { format, quality: format === "jpeg" ? 92 : undefined, clip: { x: 0, y: 0, width: 1920, height: h, scale: 1 } });
    writeFileSync(file, Buffer.from(r.data, "base64"));
  };
  if (cmd === "frames") {
    const [demo, times, out] = args; mkdirSync(out, { recursive: true });
    await evaluate(`window.__gp.demo(${JSON.stringify(demo)}, true)`);
    for (const t of times.split(",").map(Number)) {
      await evaluate(`window.__gp.run(${t})`); await sleep(60);
      const f = path.join(out, `${demo}_${t.toFixed(2)}.jpg`); await shot(f); console.log("frame", f);
    }
  } else if (cmd === "still") {
    const [scene, t, file] = args;
    await evaluate(`window.__gp.still(${JSON.stringify(scene)}, ${+t})`); await sleep(500);
    await evaluate(`window.__gp.still(${JSON.stringify(scene)}, ${+t})`); await sleep(200);
    await shot(file, file.endsWith(".png") ? "png" : "jpeg"); console.log("still", file);
  } else if (cmd === "phone") {
    const [scene, t, mul, file] = args;
    await evaluate(`window.__gp.still(${JSON.stringify(scene)}, ${+t})`);
    await evaluate(`window.__gp.phone(${+mul})`); await sleep(300);
    await shot(file, file.endsWith(".png") ? "png" : "jpeg", 887); console.log("phone", file);
  } else if (cmd === "video") {
    const [demo, out, fpsArg, slowArg, capArg] = args;
    const fps = +(fpsArg || 30), slow = +(slowArg || 1), captions = capArg === "captions";
    rmSync(out, { recursive: true, force: true }); mkdirSync(out, { recursive: true });
    await evaluate(`window.__gp.demo(${JSON.stringify(demo)}, ${captions})`);
    const dur = await evaluate(`window.__gp.durations[${JSON.stringify(demo)}]`);
    const n = Math.round(dur * slow * fps), t0 = Date.now();
    for (let f = 0; f < n; f++) {
      await evaluate(`window.__gp.run(${f / (fps * slow)})`);
      await shot(path.join(out, `f${String(f).padStart(5, "0")}.jpg`));
      if (f % 90 === 0) console.log(demo, f, "/", n, ((Date.now() - t0) / 1000).toFixed(1) + "s");
    }
    console.log("done", demo, n, "frames");
  }
  console.log("page errors:", errors.length ? errors.join("\n") : "none");
  ws.close();
} finally {
  const gone = new Promise((r) => chrome.once("exit", r));
  chrome.kill("SIGTERM");
  await Promise.race([gone, sleep(5000)]);
}
