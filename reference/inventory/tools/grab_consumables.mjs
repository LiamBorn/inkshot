// node grab_consumables.mjs <outdir>: the consumable icons drawn by the preview (inventory.js xpFlask / coinStack / dice sticker)
import { spawn } from "node:child_process"; import { writeFileSync, mkdirSync, rmSync } from "node:fs"; import path from "node:path";
const CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", PORT = 9431, out = process.argv[2];
const profile = path.resolve(process.env.TMPDIR || "/tmp", "inv-cons-" + PORT); rmSync(profile, { recursive: true, force: true }); mkdirSync(out, { recursive: true });
const chrome = spawn(CHROME, ["--headless=new", `--remote-debugging-port=${PORT}`, `--user-data-dir=${profile}`, "--no-first-run", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
try {
  let t; for (let i = 0; i < 120; i++) { try { t = await (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json(); if (t.some((x) => x.type === "page")) break; } catch {} await sleep(250); }
  const ws = new WebSocket(t.find((x) => x.type === "page").webSocketDebuggerUrl); await new Promise((r) => (ws.onopen = r));
  let id = 0; const pend = new Map(); ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); } };
  const send = (method, params = {}) => new Promise((r) => { const i = ++id; pend.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  const ev = async (e) => (await send("Runtime.evaluate", { expression: e, returnByValue: true, awaitPromise: true })).result?.result?.value;
  await send("Page.navigate", { url: "http://127.0.0.1:8893/inventory/preview/record.html" });
  for (let i = 0; i < 200; i++) { await sleep(150); if (await ev("window.isReady === true")) break; }
  const icons = await ev(`(() => { const big = (c) => { const k = canvasOf(512, 512), g = k.getContext("2d"); const s = Math.min(480 / c.width, 480 / c.height); g.drawImage(c, (512 - c.width * s) / 2, (512 - c.height * s) / 2, c.width * s, c.height * s); return k.toDataURL("image/png"); };
    return { XpBoost: big(stickered("xp", xpFlask(), 10, 8)), CoinBoost: big(stickered("coins", coinStack(), 10, 8)), QuestReroll: big(stickered("dice2", IMG.dice, 6, 5)) }; })()`);
  for (const [k, v] of Object.entries(icons || {})) { writeFileSync(path.join(out, k + ".png"), Buffer.from(v.split(",")[1], "base64")); console.log(k); }
} finally { chrome.kill(); }
