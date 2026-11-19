// Renders the LobbyHUDNew motion preview (preview/record.html) frame by frame in headless Chrome over the DevTools
// protocol. The scene clock is stepped by hand (window.__gp.run), so every frame is exact.
//   node tools/record.mjs frames <demo> <t1,t2,...> <outdir>             stills of one demo at those times
//   node tools/record.mjs video <demo> <outdir> [fps] [slow] [captions]  numbered JPEGs (slow 2 = half speed)
//   node tools/record.mjs still <scene> <t> <file>                       one settled still, no demo cursor
// Port 9965 (this plan's; 9955/9956 gameplay_hud_trythis, 9365 gameplay_hud_new, 9343 hud_redesign, 9377-9379 equip, 9381/9382 admin, 9386/9387 gameplay_new, 9391 settings, 9395/9396 loadout, 9925/9926 loadout_select, 9935-9937 deathscreen, 9905/9906 teleport, 9400-9899 weapons). Refuses a port that already answers (a peer's Chrome).
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const page = pathToFileURL(path.resolve(here, "../preview/record.html")).href;
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PORT = 9965;
const profile = path.resolve(process.env.TMPDIR || "/tmp", "lobby-hud-new-record");
const [, , cmd, ...args] = process.argv;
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
  for (let i = 0; i < 200; i++) { await sleep(100); try { if (await evaluate("window.isReady === true")) break; } catch {} }
  await sleep(300);
  const shot = async (file, format = "jpeg") => {
    const r = await send("Page.captureScreenshot", { format, quality: format === "jpeg" ? 92 : undefined, clip: { x: 0, y: 0, width: 1920, height: 1080, scale: 1 } });
    writeFileSync(file, Buffer.from(r.data, "base64"));
  };
  if (cmd === "frames") {
    const [demo, times, out] = args; mkdirSync(out, { recursive: true });
    await evaluate(`window.__gp.demo(${JSON.stringify(demo)}, true)`);
    for (const t of times.split(",").map(Number)) {
      await evaluate(`window.__gp.run(${t})`);
      const f = path.join(out, `${demo}_${t.toFixed(2)}.jpg`); await shot(f); console.log("frame", f);
    }
  } else if (cmd === "still") { // node tools/record.mjs still <scene> <t> <file>  (no demo, no cursor)
    const [scene, t, file, bg] = args;
    if (bg) await evaluate(`window.__gp.setBg(${JSON.stringify(bg)})`);
    await evaluate(`window.__gp.still(${JSON.stringify(scene)}, ${+t})`);
    await shot(file, file.endsWith(".png") ? "png" : "jpeg"); console.log("still", file);
  } else if (cmd === "phone") { // node tools/record.mjs phone <scene> <t> <mul> <file>: a 19.5:9 phone screen (1920 x 887)
    const [scene, t, mul, file] = args;
    await evaluate(`window.__gp.still(${JSON.stringify(scene)}, ${+t})`);
    await evaluate(`window.__gp.phone(${+mul})`);
    const r = await send("Page.captureScreenshot", { format: "jpeg", quality: 92, clip: { x: 0, y: 0, width: 1920, height: 887, scale: 1 } });
    writeFileSync(file, Buffer.from(r.data, "base64")); console.log("phone", file);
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
