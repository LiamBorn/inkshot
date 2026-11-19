// One full-page screenshot of a local HTML file in headless Chrome: node pageshot.mjs <file> <out.png> [width] [dark]
import { spawn } from "node:child_process";
import { writeFileSync, rmSync } from "node:fs";
import path from "node:path";
const [, , file, out, widthArg, dark] = process.argv;
const width = +(widthArg || 1280);
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PORT = 9365, profile = path.resolve(process.env.TMPDIR || "/tmp", "nametags-pageshot");
rmSync(profile, { recursive: true, force: true });
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--hide-scrollbars", "--no-first-run", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
try {
  let targets; for (let i = 0; i < 60; i++) { try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); break; } catch { await sleep(250); } }
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  let id = 0; const pending = new Map(); const logs = [];
  ws.onmessage = (m) => { const msg = JSON.parse(m.data); if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg.result || msg.error); pending.delete(msg.id); } else if (msg.method === "Runtime.exceptionThrown" || (msg.method === "Runtime.consoleAPICalled" && msg.params.type === "error")) logs.push(JSON.stringify(msg.params).slice(0, 400)); };
  const send = (method, params = {}) => new Promise((res) => { const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params })); });
  await send("Runtime.enable");
  await send("Emulation.setDeviceMetricsOverride", { width, height: 900, deviceScaleFactor: 1, mobile: false });
  if (dark) await send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: "dark" }] });
  await send("Page.navigate", { url: "file://" + path.resolve(file) });
  await sleep(3000); const dbg = await send("Runtime.evaluate", { expression: "location.href + \" | \" + document.body.innerText.length + \" | \" + document.readyState", returnByValue: true }); console.log("dbg", JSON.stringify(dbg.result));
  const m = await send("Page.getLayoutMetrics");
  const h = Math.ceil(m.cssContentSize.height);
  const sw = await send("Runtime.evaluate", { expression: "document.documentElement.scrollWidth", returnByValue: true });
  const r = await send("Page.captureScreenshot", { format: "jpeg", quality: 80, captureBeyondViewport: true, clip: { x: 0, y: 0, width, height: h, scale: 1 } });
  writeFileSync(out, Buffer.from(r.data, "base64"));
  console.log("height", h, "scrollWidth", sw.result.value, "errors", logs.length ? logs.join("\n") : "none");
  ws.close();
} finally { chrome.kill(); }
