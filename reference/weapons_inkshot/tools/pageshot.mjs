// Screenshot of the built plan page (preview/check.html) in headless Chrome, for a look before publishing.
//   node tools/pageshot.mjs <out.png> [width] [scrollY] ["<js run first>"]   (scrollY -1: leave the scroll to the js)
// Port 9917 (weapons_inkshot's spare; refuses a port that already answers).
import { spawn } from "node:child_process";
import { writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const page = pathToFileURL(path.resolve(here, "../preview/check.html")).href;
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PORT = +(process.env.SHOT_PORT || 9918);
const profile = path.resolve(process.env.TMPDIR || "/tmp", "weapons-inkshot-pageshot-" + PORT);
const [, , out, wArg, yArg, js] = process.argv;
const width = +(wArg || 1280), scrollY = +(yArg || 0);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
try { await fetch(`http://127.0.0.1:${PORT}/json/version`); console.error(`port ${PORT} already answers; refusing`); process.exit(2); } catch { /* free */ }
rmSync(profile, { recursive: true, force: true });
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, `--window-size=${width},900`,
  "--hide-scrollbars", "--allow-file-access-from-files", "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
try {
  let targets;
  for (let i = 0; i < 160; i++) { try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (targets.some((t) => t.type === "page")) break; } catch {} await sleep(250); }
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
  let id = 0; const pending = new Map(); const errors = [];
  ws.onmessage = (m) => { const msg = JSON.parse(m.data);
    if (msg.id && pending.has(msg.id)) { const { res, rej } = pending.get(msg.id); pending.delete(msg.id); msg.error ? rej(new Error(JSON.stringify(msg.error))) : res(msg.result); }
    else if (msg.method === "Runtime.exceptionThrown") errors.push(msg.params.exceptionDetails.exception?.description || msg.params.exceptionDetails.text); };
  const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pending.set(i, { res, rej }); ws.send(JSON.stringify({ id: i, method, params })); });
  const evaluate = async (expr) => { const r = await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.text); return r.result.value; };
  await send("Page.enable"); await send("Runtime.enable");
  await send("Emulation.setDeviceMetricsOverride", { width, height: 900, deviceScaleFactor: 1, mobile: width < 600 });
  await send("Page.navigate", { url: page });
  for (let i = 0; i < 200; i++) { await sleep(100); try { if (await evaluate("window.isReady === true")) break; } catch {} }
  await sleep(500);
  if (js) await evaluate(js);
  if (scrollY >= 0) await evaluate(`window.scrollTo(0, ${scrollY})`); await sleep(900);   // scrollY < 0: the js scrolls
  const r = await send("Page.captureScreenshot", { format: "png" });
  writeFileSync(out, Buffer.from(r.data, "base64"));
  console.log("shot", out, "overflow:", await evaluate("document.documentElement.scrollWidth > innerWidth"), "errors:", errors.length ? errors.join(" | ") : "none");
  ws.close();
} finally { chrome.kill("SIGTERM"); await sleep(800); }
