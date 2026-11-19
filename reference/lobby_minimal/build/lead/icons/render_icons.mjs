// Renders the kit's line icons as white 96 x 96 PNGs on a transparent background (for Roblox ImageLabels, tinted by
// ImageColor3). Reads the path table from kit/ui.js so Studio and the preview draw the same shapes.
//   node build/lead/icons/render_icons.mjs   (port 9302)
import { spawn } from "node:child_process";
import { readFileSync, writeFileSync, rmSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
const here = path.dirname(fileURLToPath(import.meta.url));
const ui = readFileSync(path.resolve(here, "../../../kit/ui.js"), "utf8");
const block = ui.slice(ui.indexOf("const P = {") + 10, ui.indexOf("};", ui.indexOf("const P = {")) + 1);
const P = Function("return " + block)();
P.spinner = '<path d="M12 3a9 9 0 1 1-9 9"/>';
P.chevron = '<path d="M9 5l7 7-7 7"/>';
P.dot = '<circle cx="12" cy="12" r="5" fill="#fff" stroke="none"/>';
const html = `<html><body style="margin:0;background:transparent">${Object.entries(P).map(([n, p], i) =>
  `<div style="position:absolute;left:${(i % 10) * 100}px;top:${Math.floor(i / 10) * 100}px;width:96px;height:96px"><svg width="96" height="96" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${p}</svg></div>`).join("")}</body></html>`;
const file = path.resolve(process.env.TMPDIR || "/tmp", "lm_icons.html"); writeFileSync(file, html);
const PORT = 9302, CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
try { await fetch(`http://127.0.0.1:${PORT}/json/version`); console.error("port busy"); process.exit(2); } catch {}
const profile = path.resolve(process.env.TMPDIR || "/tmp", "lm-icons-profile"); rmSync(profile, { recursive: true, force: true });
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--hide-scrollbars", "--force-device-scale-factor=1", "about:blank"], { stdio: "ignore" });
try {
  let t; for (let i = 0; i < 80; i++) { try { t = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (t.some((x) => x.type === "page")) break; } catch {} await sleep(250); }
  const ws = new WebSocket(t.find((x) => x.type === "page").webSocketDebuggerUrl); await new Promise((r) => (ws.onopen = r));
  let id = 0; const pend = new Map(); ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d.result); pend.delete(d.id); } };
  const send = (method, params = {}) => new Promise((r) => { const i = ++id; pend.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  await send("Emulation.setDeviceMetricsOverride", { width: 1000, height: 400, deviceScaleFactor: 1, mobile: false });
  await send("Emulation.setDefaultBackgroundColorOverride", { color: { r: 0, g: 0, b: 0, a: 0 } });
  await send("Page.navigate", { url: "file://" + file }); await sleep(800);
  const names = Object.keys(P);
  for (let i = 0; i < names.length; i++) {
    const r = await send("Page.captureScreenshot", { format: "png", clip: { x: (i % 10) * 100, y: Math.floor(i / 10) * 100, width: 96, height: 96, scale: 1 } });
    writeFileSync(path.join(here, names[i] + ".png"), Buffer.from(r.data, "base64"));
  }
  console.log("icons", names.length, names.join(" "));
  ws.close();
} finally { chrome.kill("SIGTERM"); await sleep(500); try { rmSync(profile, { recursive: true, force: true }); } catch {} }
