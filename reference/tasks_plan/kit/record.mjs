// Renders a kit page (screens/<name>/record.html) frame by frame in headless Chrome over the DevTools protocol.
// The page's clock is stepped by hand (window.__gp.run), so every frame is exact.
//   node kit/record.mjs <page.html> <port> video <demo> <outdir> [fps=30] [slow=1] [captions|nocaptions]
//   node kit/record.mjs <page.html> <port> frames <demo> <t1,t2,...> <outdir> [captions|nocaptions]
//   node kit/record.mjs <page.html> <port> still <demo> <t> <file.jpg|png> [captions|nocaptions]
//   node kit/record.mjs <page.html> <port> phone <demo> <t> <file.jpg|png>     (19.5:9 phone canvas, 1920 x 887)
// Ports: give every plan its own pair (videos / stills) and write them in PLAN.md §9; other sessions record at the same time.
// Refuses a port that already answers (a peer's Chrome).
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const [, , pageArg, portArg, cmd, ...args] = process.argv;
if (!pageArg || !portArg || !cmd) { console.error("usage: record.mjs <page.html> <port> video|frames|still|phone ..."); process.exit(1); }
const page = pathToFileURL(path.resolve(pageArg)).href;
const PORT = +portArg;
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const profile = path.resolve(process.env.TMPDIR || "/tmp", `plan-record-${PORT}`);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const capFlag = (a) => a !== "nocaptions";

try { await fetch(`http://127.0.0.1:${PORT}/json/version`); console.error(`port ${PORT} already answers (another Chrome); refusing to attach`); process.exit(2); } catch { /* free */ }
rmSync(profile, { recursive: true, force: true });
const phone = cmd === "phone";
const W = 1920, H = phone ? 887 : 1080;
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, `--window-size=${W},${H}`,
  "--hide-scrollbars", "--force-device-scale-factor=1", "--allow-file-access-from-files", "--no-first-run", "--no-default-browser-check",
  ...(process.env.CHROME_FLAGS || "").split(/\s+/).filter(Boolean),   // e.g. CHROME_FLAGS="--disable-gpu" (software compositing)
  "about:blank"], { stdio: "ignore" });
let code = 0;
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
  await send("Emulation.setDeviceMetricsOverride", { width: W, height: H, deviceScaleFactor: 1, mobile: false });
  await send("Page.navigate", { url: page });
  for (let i = 0; i < (cmd === "page" ? 10 : 200); i++) { await sleep(100); try { if (await evaluate("window.isReady === true")) break; } catch {} }
  await sleep(250);
  // headless Chrome can stall on a screenshot (seen 2026-11-04: frame 336 of a phone video never came back, both processes
  // idle): give each capture 30 s, retry twice, then fail loudly instead of hanging the render forever
  const withTimeout = (p, ms, what) => Promise.race([p, new Promise((_, rej) => setTimeout(() => rej(new Error(`${what} timed out after ${ms} ms`)), ms))]);
  const shot = async (file) => {
    const png = file.endsWith(".png");
    for (let tries = 1; ; tries++) {
      try {
        const r = await withTimeout(send("Page.captureScreenshot", { format: png ? "png" : "jpeg", quality: png ? undefined : 92, clip: { x: 0, y: 0, width: W, height: H, scale: 1 } }), 20000, "captureScreenshot");
        writeFileSync(file, Buffer.from(r.data, "base64")); return;
      } catch (e) { if (tries >= 2) throw e; console.error("retrying screenshot:", e.message); await sleep(500); }
    }
  };
  if (cmd === "page") { // node kit/record.mjs <page.html> <port> page <out.jpg> [width] [height]: a plain page screenshot (no kit clock)
    const [file, wArg, hArg] = args; const pw = +(wArg || 1280), ph = +(hArg || 3000);
    await send("Emulation.setDeviceMetricsOverride", { width: pw, height: ph, deviceScaleFactor: 1, mobile: false });
    await sleep(1500);
    const r = await send("Page.captureScreenshot", { format: "jpeg", quality: 80, clip: { x: 0, y: 0, width: pw, height: ph, scale: 1 } });
    writeFileSync(file, Buffer.from(r.data, "base64")); console.log("page", file);
  }
  if (phone) await evaluate("window.__gp.phone(true)");
  if (cmd === "frames") {
    const [demo, times, out, cap] = args; mkdirSync(out, { recursive: true });
    await evaluate(`window.__gp.demo(${JSON.stringify(demo)}, ${capFlag(cap)})`);
    for (const t of times.split(",").map(Number)) {
      await evaluate(`window.__gp.run(${t})`);
      const f = path.join(out, `${demo}_${t.toFixed(2)}.jpg`); await shot(f); console.log("frame", f);
    }
  } else if (cmd === "still" || cmd === "phone") {
    const [demo, t, file, cap] = args;
    await evaluate(`window.__gp.demo(${JSON.stringify(demo)}, ${phone ? false : capFlag(cap)})`);
    await evaluate(`window.__gp.run(${+t})`);
    mkdirSync(path.dirname(path.resolve(file)), { recursive: true });
    await shot(file); console.log(cmd, file);
  } else if (cmd === "video") {
    // startFrame > 0 resumes a stalled render: frames are a pure function of time, so frame f is the same picture either way
    const [demo, out, fpsArg, slowArg, cap, startArg] = args;
    const fps = +(fpsArg || 30), slow = +(slowArg || 1), start = +(startArg || 0);
    if (!start) rmSync(out, { recursive: true, force: true });
    mkdirSync(out, { recursive: true });
    const dur = await evaluate(`window.__gp.demo(${JSON.stringify(demo)}, ${capFlag(cap)})`);
    const n = Math.round(dur * slow * fps), t0 = Date.now();
    if (start) console.log(demo, "resuming at frame", start, "/", n);
    for (let f = start; f < n; f++) {
      await evaluate(`window.__gp.run(${f / (fps * slow)})`);
      await shot(path.join(out, `f${String(f).padStart(5, "0")}.jpg`));
      if (f % 150 === 0) console.log(demo, f, "/", n, ((Date.now() - t0) / 1000).toFixed(1) + "s");
    }
    console.log("done", demo, n, "frames");
  } else if (cmd !== "page") { console.error("unknown command", cmd); code = 1; }
  console.log("page errors:", errors.length ? errors.join("\n") : "none");
  if (errors.length) code = code || 3;
  ws.close();
} catch (e) { console.error(e); code = 1; } finally {
  const gone = new Promise((r) => chrome.once("exit", r));
  chrome.kill("SIGTERM");
  await Promise.race([gone, sleep(5000)]);
  for (let i = 0; i < 5; i++) { try { rmSync(profile, { recursive: true, force: true }); break; } catch { await sleep(400); } } // Chrome may still be writing
}
process.exit(code);
