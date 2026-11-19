// One full-page look at page/check.html in headless Chrome (port 9989; refuses a port that already answers).
//   node tools/pageshot.mjs <out.png> [width] [maxHeight]
import { spawn } from "node:child_process";
import { writeFileSync, rmSync, mkdirSync, cpSync, existsSync, readdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
const here = path.dirname(fileURLToPath(import.meta.url));
const tmpdir = path.resolve(process.env.TMPDIR || "/tmp", "fp-rework-page");
rmSync(tmpdir, { recursive: true, force: true }); mkdirSync(path.join(tmpdir, "videos"), { recursive: true });
cpSync(path.resolve(here, "../page/check.html"), path.join(tmpdir, "check.html"));
if (existsSync(path.resolve(here, "../page/art"))) cpSync(path.resolve(here, "../page/art"), path.join(tmpdir, "art"), { recursive: true });
const vd = path.resolve(here, "../videos");
if (existsSync(vd)) for (const f of readdirSync(vd)) if (f.endsWith(".jpg")) cpSync(path.join(vd, f), path.join(tmpdir, "videos", f));
const page = pathToFileURL(path.join(tmpdir, "check.html")).href;
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", PORT = 9989;
const [, , out, wArg, hArg, yArg] = process.argv; const width = +(wArg || 1280), maxH = +(hArg || 12000), y0 = +(yArg || 0);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
try { await fetch(`http://127.0.0.1:${PORT}/json/version`); console.error("port busy"); process.exit(2); } catch {}
const profile = path.join(tmpdir, "profile");
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--hide-scrollbars", "--allow-file-access-from-files", "--no-first-run", "about:blank"], { stdio: "ignore" });
try {
  let targets; for (let i = 0; i < 160; i++) { try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (targets.some((t) => t.type === "page")) break; } catch {} await sleep(250); }
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl); await new Promise((r) => (ws.onopen = r));
  let id = 0; const pend = new Map(); const errs = [];
  ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d.result); pend.delete(d.id); } else if (d.method === "Runtime.exceptionThrown") errs.push(d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text); };
  const send = (method, params = {}) => new Promise((r) => { const i = ++id; pend.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  await send("Page.enable"); await send("Runtime.enable");
  await send("Emulation.setDeviceMetricsOverride", { width, height: 900, deviceScaleFactor: 1, mobile: false });
  await send("Page.navigate", { url: page }); await sleep(4000);
  const m = await send("Runtime.evaluate", { expression: "JSON.stringify({h: document.documentElement.scrollHeight, w: document.documentElement.scrollWidth})", returnByValue: true });
  const { h, w } = JSON.parse(m.result.value);
  const H = Math.min(h - y0, maxH);
  await send("Emulation.setDeviceMetricsOverride", { width, height: Math.min(h, y0 + H), deviceScaleFactor: 1, mobile: false }); await sleep(800);
  const r = await send("Page.captureScreenshot", { format: "jpeg", quality: 80, captureBeyondViewport: true, clip: { x: 0, y: y0, width, height: H, scale: 1 } });
  writeFileSync(out, Buffer.from(r.data, "base64"));
  console.log("shot", out, "page", w, "x", h, "(scrollWidth > width means horizontal overflow)", "errors:", errs.length ? errs.join(" | ") : "none");
  ws.close();
} finally { chrome.kill("SIGTERM"); await sleep(500); try { rmSync(tmpdir, { recursive: true, force: true }); } catch {} }
