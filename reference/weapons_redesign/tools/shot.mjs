// Screenshot a URL in headless Chrome: node shot.mjs <url> <out.jpg> [width] [height] [waitMs] [evalBeforeShot]
// (adapted from reference/hud_redesign/tools/pageshot.mjs; viewport-sized shot, prints console errors)
import { spawn } from "node:child_process";
import { writeFileSync, rmSync } from "node:fs";
import path from "node:path";
const [, , url, out, wArg, hArg, waitArg, evalArg] = process.argv;
const width = +(wArg || 1600), height = +(hArg || 900), wait = +(waitArg || 3000);
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PORT = 9400 + Math.floor(Math.random() * 500), profile = path.resolve(process.env.TMPDIR || "/tmp", "weapons-shot-" + PORT);
rmSync(profile, { recursive: true, force: true });
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--hide-scrollbars", "--no-first-run", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
try {
  let targets; for (let i = 0; i < 80; i++) { try { const ver = await (await fetch(`http://127.0.0.1:${PORT}/json/version`)).json(); if (!String(ver.webSocketDebuggerUrl || "").length) throw 0; targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (targets.find((t) => t.type === "page")) break; } catch { } await sleep(250); }
  // never drive a browser we didn't start: exactly one page, still on about:blank
  const pages = targets.filter((t) => t.type === "page"); if (pages.length !== 1 || pages[0].url !== "about:blank") throw new Error("debug port " + PORT + " is not our fresh Chrome: " + JSON.stringify(pages.map((p) => p.url)));
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  let id = 0; const pending = new Map(); const logs = [];
  ws.onmessage = (m) => { const msg = JSON.parse(m.data); if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg.result || msg.error); pending.delete(msg.id); } else if (msg.method === "Runtime.exceptionThrown" || (msg.method === "Runtime.consoleAPICalled" && (msg.params.type === "error" || msg.params.type === "warning"))) logs.push(JSON.stringify(msg.params).slice(0, 600)); else if (msg.method === "Log.entryAdded") logs.push(JSON.stringify(msg.params.entry).slice(0, 400)); };
  const send = (method, params = {}) => new Promise((res) => { const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params })); });
  await send("Runtime.enable"); await send("Log.enable");
  await send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: false });
  await send("Page.navigate", { url });
  await sleep(wait);
  if (evalArg) { const r = await send("Runtime.evaluate", { expression: evalArg, awaitPromise: true, returnByValue: true }); if (process.env.EVALOUT) writeFileSync(process.env.EVALOUT, typeof r.result?.value === "string" ? r.result.value : JSON.stringify(r.result?.value ?? r)); console.log("eval:", JSON.stringify(r.result?.value ?? r).slice(0, 500)); await sleep(+(process.env.AFTER || 600)); }
  const t = await send("Runtime.evaluate", { expression: "document.title", returnByValue: true });
  let r;
  if (process.env.FULL) { const m = await send("Page.getLayoutMetrics"); const hh = Math.ceil(m.cssContentSize.height); r = await send("Page.captureScreenshot", { format: "jpeg", quality: 80, captureBeyondViewport: true, clip: { x: 0, y: 0, width, height: hh, scale: 1 } }); }
  else r = await send("Page.captureScreenshot", { format: "jpeg", quality: 85 });
  writeFileSync(out, Buffer.from(r.data, "base64"));
  console.log("title", t.result?.value, "errors", logs.length ? "\n" + logs.join("\n") : "none");
  ws.close();
} finally { chrome.kill(); }
