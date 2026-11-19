// Renders build/art/textures.html in headless Chrome and writes every texture as a PNG into build/art/png/.
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
const here = path.dirname(fileURLToPath(import.meta.url));
const page = "file://" + path.resolve(here, "../build/art/textures.html");
const out = path.resolve(here, "../build/art/png");
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const PORT = 9381, profile = path.resolve(process.env.TMPDIR || "/tmp", "titles-tex-chrome");
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
rmSync(profile, { recursive: true, force: true });
mkdirSync(out, { recursive: true });
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--allow-file-access-from-files", "--no-first-run", "about:blank"], { stdio: "ignore" });
try {
  let targets; for (let i = 0; i < 80; i++) { try { targets = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (targets.some((t) => t.type === "page")) break; } catch {} await sleep(250); }
  const ws = new WebSocket(targets.find((t) => t.type === "page").webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  let id = 0; const pending = new Map();
  ws.onmessage = (m) => { const msg = JSON.parse(m.data); if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); } };
  const send = (method, params = {}) => new Promise((res) => { const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params })); });
  await send("Page.navigate", { url: page });
  await sleep(1500);
  const r = await send("Runtime.evaluate", { expression: "JSON.stringify(makeTextures())", returnByValue: true });
  if (r.result.exceptionDetails) throw new Error(JSON.stringify(r.result.exceptionDetails).slice(0, 500));
  const tex = JSON.parse(r.result.result.value);
  for (const [name, url] of Object.entries(tex)) { writeFileSync(path.join(out, name + ".png"), Buffer.from(url.split(",")[1], "base64")); }
  console.log(Object.keys(tex).length, "textures");
  ws.close();
} finally { chrome.kill(); }
