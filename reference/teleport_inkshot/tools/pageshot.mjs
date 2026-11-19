// One full-page look at preview/check.html in headless Chrome (port 9906; refuses a port that already answers).
//   node tools/pageshot.mjs <out.png> [width] [theme light|dark]
import { spawn } from "node:child_process";
import { writeFileSync, rmSync, mkdirSync, cpSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
const here = path.dirname(fileURLToPath(import.meta.url));
const tmpdir = path.resolve(process.env.TMPDIR || "/tmp", "teleport-inkshot-page");
rmSync(tmpdir, { recursive: true, force: true }); mkdirSync(tmpdir, { recursive: true });
cpSync(path.resolve(here, "../preview/check.html"), path.join(tmpdir, "check.html"));
mkdirSync(path.join(tmpdir, "videos"));
for (const p of ["open", "cursor", "pick", "states", "devices", "looks"]) cpSync(path.resolve(here, `../videos/poster_${p}.jpg`), path.join(tmpdir, `videos/poster_${p}.jpg`));
const page = pathToFileURL(path.join(tmpdir, "check.html")).href;
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", PORT = 9906;
const [, , out, wArg, theme] = process.argv; const width = +(wArg || 1280);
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
  if (theme) await send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: theme }] });
  await send("Page.navigate", { url: page }); await sleep(6000); const rd = await send("Runtime.evaluate", { expression: "JSON.stringify({ready: !!window.isReady, three: !!document.querySelector(\".tp-gl\"), w400: (function(){return 0})()})", returnByValue: true }); console.log("state", rd.result.value);
  const m = await send("Runtime.evaluate", { expression: "JSON.stringify({h: document.documentElement.scrollHeight, w: document.documentElement.scrollWidth})", returnByValue: true });
  const { h, w } = JSON.parse(m.result.value); console.log("page", w, "x", h);
  await send("Emulation.setDeviceMetricsOverride", { width, height: h, deviceScaleFactor: 1, mobile: false }); await sleep(800);
  const r = await send("Page.captureScreenshot", { format: "jpeg", quality: 70, captureBeyondViewport: true });
  writeFileSync(out, Buffer.from(r.data, "base64")); console.log("errors:", errs.length ? errs.join("\n") : "none");
  ws.close();
} finally { chrome.kill("SIGTERM"); await sleep(500); }
