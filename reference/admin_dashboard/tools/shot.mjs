// node tools/shot.mjs <url> <out.jpg> [width] [script-json]
// One screenshot of a page in headless Chrome. script-json: [{"wait":ms},{"eval":"js"},{"shot":"file.jpg","clip":"#stageWrap"}...]
import { spawn } from "node:child_process";
import { writeFileSync, rmSync } from "node:fs";
import path from "node:path";
const [, , url, out, widthArg, scriptArg] = process.argv;
const width = +(widthArg || 1400);
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const DBG = 9382, profile = path.resolve(process.env.TMPDIR || "/tmp", "admin-dash-shot");
rmSync(profile, { recursive: true, force: true });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
try { await fetch(`http://127.0.0.1:${DBG}/json/version`); console.error(`port ${DBG} is already in use by another Chrome; refusing to attach`); process.exit(2); } catch { /* free */ }
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${DBG}`, `--user-data-dir=${profile}`, "--hide-scrollbars", "--no-first-run", "--enable-unsafe-swiftshader", "about:blank"], { stdio: "ignore" });
try {
  let targets; for (let i = 0; i < 60; i++) { try { targets = await (await fetch(`http://127.0.0.1:${DBG}/json/list`)).json(); break; } catch { await sleep(250); } }
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  let id = 0; const pending = new Map(); const logs = [];
  ws.onmessage = (m) => { const msg = JSON.parse(m.data); if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg.result || msg.error); pending.delete(msg.id); } else if (msg.method === "Runtime.exceptionThrown" || (msg.method === "Runtime.consoleAPICalled" && (msg.params.type === "error" || msg.params.type === "warning"))) logs.push(JSON.stringify(msg.params).slice(0, 500)); else if (msg.method === "Log.entryAdded") logs.push(msg.params.entry.level + ": " + msg.params.entry.text + " " + (msg.params.entry.url || "")); };
  const send = (method, params = {}) => new Promise((res) => { const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params })); });
  await send("Runtime.enable"); await send("Log.enable");
  await send("Emulation.setDeviceMetricsOverride", { width, height: 1000, deviceScaleFactor: 1, mobile: false });
  await send("Page.navigate", { url });
  await sleep(2500);
  const steps = scriptArg ? JSON.parse(scriptArg) : [{ shot: out, clip: "#stageWrap" }];
  for (const s of steps) {
    if (s.wait) await sleep(s.wait);
    if (s.eval) { const r = await send("Runtime.evaluate", { expression: s.eval, returnByValue: true, awaitPromise: true }); if (r.result && r.result.value !== undefined) console.log("eval:", JSON.stringify(r.result.value).slice(0, 6000)); if (r.exceptionDetails) console.log("eval error", JSON.stringify(r.exceptionDetails).slice(0, 300)); }
    if (s.shot) {
      let clip = null;
      if (s.clip) { const r = await send("Runtime.evaluate", { expression: `(()=>{const r=document.querySelector(${JSON.stringify(s.clip)}).getBoundingClientRect();return {x:r.left+scrollX,y:r.top+scrollY,width:r.width,height:r.height}})()`, returnByValue: true }); clip = { ...r.result.value, scale: 1 }; }
      if (!clip) { const m = await send("Page.getLayoutMetrics"); clip = { x: 0, y: 0, width, height: Math.ceil(m.cssContentSize.height), scale: 1 }; }
      const r = await send("Page.captureScreenshot", { format: "jpeg", quality: 82, captureBeyondViewport: true, clip });
      writeFileSync(s.shot, Buffer.from(r.data, "base64"));
      console.log("shot", s.shot);
    }
  }
  console.log("errors:", logs.length ? logs.join("\n") : "none");
  ws.close();
} finally { chrome.kill(); }
