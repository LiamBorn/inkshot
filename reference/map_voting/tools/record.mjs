// Renders a mock-up page frame by frame in headless Chrome over the DevTools protocol (no screen recording).
// The page exposes window.__mk = { demo(name, captions), run(t), still(name, t), durations: {name: seconds} } and sets
// window.isReady = true once its art has loaded. The scene clock is stepped by hand, so every frame is exact.
//   node tools/record.mjs <page.html> video <demo> <outdir> [fps=30] [port]
//   node tools/record.mjs <page.html> frames <demo> <t1,t2,...> <outdir> [port]
//   node tools/record.mjs <page.html> still <demo> <t> <file.jpg> [port]
//   node tools/record.mjs <page.html> list [port]                       prints the demos and their lengths
//   node tools/record.mjs <page.html> eval <demo> <t> <expr> [port]     runs the demo to t, prints the expression's value
//   node tools/record.mjs <page.html> cues <demo> <out.json> [port]     writes the demo's SFX timeline for tools/sfx.py mix
//   node tools/record.mjs <page.html> seq <demo> <t0> <t1> <outdir> [fps=30] [port]  frames t0..t1 (MK_PRE env = JS run before each shot)
//   MK_W=2340 node tools/record.mjs … still …   renders a wider stage (a 19.5:9 phone); the vote UI stays centred, sized by height
// Ports: map_voting owns 9927-9934 (9927 default). It refuses a port that already answers (a peer's Chrome).
// (Copied from reference/top3_show/tools/record.mjs on 2026-10-22; adds `seq` + MK_PRE.)
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const [, , pageArg, cmd, ...args] = process.argv;
if (!pageArg || !cmd) { console.error("usage: node tools/record.mjs <page.html> video|frames|still|list ..."); process.exit(1); }
const page = pathToFileURL(path.resolve(pageArg)).href;
const portArg = { video: args[3], frames: args[3], still: args[3], list: args[0], cues: args[2], eval: args[3], seq: args[5] }[cmd];
const PORT = +(portArg || 9927);
if (PORT < 9927 || PORT > 9934) { console.error("port must be 9927-9934 (map_voting range)"); process.exit(1); }
const PRE = process.env.MK_PRE || "";
const SW = +(process.env.MK_W || 1920); // stage width (e.g. 2340 = a 19.5:9 phone at 1080 tall); the page reads window.STAGE_W
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const profile = path.resolve(process.env.TMPDIR || "/tmp", `map-voting-record-${PORT}`);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

try { await fetch(`http://127.0.0.1:${PORT}/json/version`); console.error(`port ${PORT} already answers (another Chrome); refusing to attach`); process.exit(2); } catch { /* free */ }
try { rmSync(profile, { recursive: true, force: true }); } catch {}
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, `--window-size=${SW},1080`,
  "--hide-scrollbars", "--force-device-scale-factor=1", "--allow-file-access-from-files", "--autoplay-policy=no-user-gesture-required",
  "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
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
  await send("Emulation.setDeviceMetricsOverride", { width: SW, height: 1080, deviceScaleFactor: 1, mobile: false });
  if (SW !== 1920) await send("Page.addScriptToEvaluateOnNewDocument", { source: `window.STAGE_W = ${SW};` });
  await send("Page.navigate", { url: page });
  let ready = false;
  for (let i = 0; i < 300; i++) { await sleep(100); try { if (await evaluate("window.isReady === true")) { ready = true; break; } } catch {} }
  if (!ready) throw new Error("page never set window.isReady (errors: " + errors.join(" | ") + ")");
  await sleep(250);
  const shot = async (file) => {
    if (PRE) await evaluate(PRE);
    const r = await send("Page.captureScreenshot", { format: "jpeg", quality: 92, clip: { x: 0, y: 0, width: SW, height: 1080, scale: 1 } });
    writeFileSync(file, Buffer.from(r.data, "base64"));
  };
  if (cmd === "eval") {
    const [demo, t, expr] = args; await evaluate(`window.__mk.demo(${JSON.stringify(demo)}, true)`); await evaluate(`window.__mk.run(${+t})`);
    console.log(JSON.stringify(await evaluate(expr), null, 1));
  } else if (cmd === "cues") {
    const [demo, out] = args; const c = await evaluate(`window.__mk.cues(${JSON.stringify(demo)})`);
    writeFileSync(out, JSON.stringify(c, null, 1)); console.log("cues", c.cues.length, "->", out);
  } else if (cmd === "list") {
    console.log(JSON.stringify(await evaluate("window.__mk.durations"), null, 1));
  } else if (cmd === "frames") {
    const [demo, times, out] = args; mkdirSync(out, { recursive: true });
    await evaluate(`window.__mk.demo(${JSON.stringify(demo)}, true)`);
    for (const t of times.split(",").map(Number)) {
      await evaluate(`window.__mk.run(${t})`);
      const f = path.join(out, `${demo}_${t.toFixed(2)}.jpg`); await shot(f); console.log("frame", f);
    }
  } else if (cmd === "still") {
    const [demo, t, file] = args;
    await evaluate(`window.__mk.demo(${JSON.stringify(demo)}, true)`);
    await evaluate(`window.__mk.run(${+t})`);
    mkdirSync(path.dirname(path.resolve(file)), { recursive: true });
    await shot(file); console.log("still", file);
  } else if (cmd === "seq") {
    const [demo, t0, t1, out, fpsArg] = args; const fps = +(fpsArg || 30);
    rmSync(out, { recursive: true, force: true }); mkdirSync(out, { recursive: true });
    await evaluate(`window.__mk.demo(${JSON.stringify(demo)}, true)`);
    const n = Math.round((+t1 - +t0) * fps);
    for (let f = 0; f <= n; f++) { await evaluate(`window.__mk.run(${+t0 + f / fps})`); await shot(path.join(out, `f${String(f).padStart(5, "0")}.jpg`)); }
    console.log("done seq", demo, n + 1, "frames");
  } else if (cmd === "video") {
    const [demo, out, fpsArg] = args;
    const fps = +(fpsArg || 30);
    rmSync(out, { recursive: true, force: true }); mkdirSync(out, { recursive: true });
    await evaluate(`window.__mk.demo(${JSON.stringify(demo)}, true)`);
    const dur = await evaluate(`window.__mk.durations[${JSON.stringify(demo)}]`);
    if (!dur) throw new Error("unknown demo " + demo);
    const n = Math.round(dur * fps), t0 = Date.now();
    for (let f = 0; f < n; f++) {
      await evaluate(`window.__mk.run(${f / fps})`);
      await shot(path.join(out, `f${String(f).padStart(5, "0")}.jpg`));
      if (f % 150 === 0) console.log(demo, f, "/", n, ((Date.now() - t0) / 1000).toFixed(1) + "s");
    }
    console.log("done", demo, n, "frames");
  }
  console.log("page errors:", errors.length ? errors.join("\n") : "none");
  if (errors.length) code = 3;
  ws.close();
} catch (e) { console.error(e.message || e); code = 1; }
finally {
  const gone = new Promise((r) => chrome.once("exit", r));
  chrome.kill("SIGTERM");
  await Promise.race([gone, sleep(3000)]);
  for (let i = 0; i < 5; i++) { try { rmSync(profile, { recursive: true, force: true }); break; } catch { await sleep(400); } }
  process.exit(code);
}
