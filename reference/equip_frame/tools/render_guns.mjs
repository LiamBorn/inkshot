// node tools/render_guns.mjs <port>  — loads preview/guns.html from a local http.server and saves art/guns/<Id>.png
import { spawn } from "node:child_process";
import { writeFileSync, mkdirSync, rmSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
const port = process.argv[2] || "8861";
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const DBG = 9378, profile = path.resolve(process.env.TMPDIR || "/tmp", "equip-guns");
const outDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "preview", "art", "guns");
mkdirSync(outDir, { recursive: true });
rmSync(profile, { recursive: true, force: true });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
try { await fetch(`http://127.0.0.1:${DBG}/json/version`); console.error(`port ${DBG} is already in use by another Chrome; refusing to attach`); process.exit(2); } catch { /* free */ }
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${DBG}`, `--user-data-dir=${profile}`, "--no-first-run", "--enable-unsafe-swiftshader", "about:blank"], { stdio: "ignore" });
try {
  let targets; for (let i = 0; i < 60; i++) { try { targets = await (await fetch(`http://127.0.0.1:${DBG}/json/list`)).json(); break; } catch { await sleep(250); } }
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  let id = 0; const pending = new Map(); const logs = [];
  ws.onmessage = (m) => { const msg = JSON.parse(m.data); if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg.result || msg.error); pending.delete(msg.id); } else if (msg.method === "Runtime.exceptionThrown" || (msg.method === "Runtime.consoleAPICalled" && msg.params.type === "error")) logs.push(JSON.stringify(msg.params).slice(0, 300)); };
  const send = (method, params = {}) => new Promise((res) => { const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params })); });
  await send("Runtime.enable");
  await send("Page.navigate", { url: `http://127.0.0.1:${port}/guns.html` });
  let renders = null;
  for (let i = 0; i < 80 && !renders; i++) { await sleep(250); const r = await send("Runtime.evaluate", { expression: "window.RENDERS || null", returnByValue: true }); renders = r.result && r.result.value; }
  if (!renders) throw new Error("no renders; errors: " + logs.join("\n"));
  for (const [gun, url] of Object.entries(renders)) writeFileSync(path.join(outDir, gun + ".png"), Buffer.from(url.split(",")[1], "base64"));
  console.log("saved", Object.keys(renders).join(", "), "errors:", logs.length ? logs.join("\n") : "none");
  ws.close();
} finally { chrome.kill(); }
