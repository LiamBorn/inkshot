// Runs a scene's sim headless (no rendering) and prints the player's path, so routes can be tuned in seconds.
//   node preview/engine/tools/trace.mjs preview/scenes/fp_movement.js fp_movement [every=0.25] [actor]
import { readFileSync } from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";
const [, , file, name, everyArg, actorArg] = process.argv;
globalThis.window = globalThis.window || {}; // mk.js (imported by overlay.js) sets window.__mk at import
const E = await import(pathToFileURL(path.resolve("preview/engine/engine.js")).href);
const W = await import(pathToFileURL(path.resolve("preview/engine/world.js")).href);
const SIM = await import(pathToFileURL(path.resolve("preview/engine/sim.js")).href);
const col = new W.Collision(JSON.parse(readFileSync("preview/engine/arena/collision.json", "utf8")));
E._headless(col);
await import(pathToFileURL(path.resolve(file)).href);
const sc = E._scenes[name]; if (!sc) { console.error("no scene", name, Object.keys(E._scenes)); process.exit(1); }
const every = +(everyArg || 0.25);
// the engine merges the weapons module's META over its own table; do the same so the trace matches the browser
let meta = SIM.GUN_META;
try { const Wm = await import(pathToFileURL(path.resolve("preview/weapons/index.js")).href); if (Wm.META) meta = Object.assign({}, SIM.GUN_META, Wm.META); } catch (e) { console.error("(no weapons META: " + e.message.slice(0, 80) + ")"); }
const actors = (sc.actors || []).map((a) => SIM.newSim({ spawn: a.spawn, col, track: a.track, bots: [], meta }));
const bots = [...(sc.bots || []).map((b) => ({ at: b.at })), ...actors.map((a) => ({ at: () => ({ pos: a.pos, yaw: a.yaw }) }))];
const s = SIM.newSim({ spawn: sc.spawn, col, track: sc.track, bots, respawn: sc.respawn, meta });
const who = actorArg != null ? actors[+actorArg] : s;
const N = Math.round(sc.duration / SIM.STEP); let next = 0; const ev = [];
const st = (x) => x.grapple ? "GRAPPLE" + (x.grappleAttached ? "*" : "") : x.mantle ? (x.vault ? "VAULT" : "MANTLE") : x.wallrun ? "WALLRUN" : x.slide ? "SLIDE" : !x.grounded ? "AIR" : x.sprint ? "SPRINT" : x.speed > 2 ? "RUN" : "IDLE";
for (let i = 0; i <= N; i++) {
  const t = i * SIM.STEP;
  if (t >= next - 1e-9) { const p = who.pos; const cp = SIM.cameraPose(who); console.log(`${t.toFixed(2).padStart(6)}  pos ${p.map((v) => v.toFixed(1).padStart(7)).join("")}  spd ${who.speed.toFixed(1).padStart(5)} vy ${who.vel[1].toFixed(1).padStart(6)}  ${st(who).padEnd(9)} yaw ${who.yaw.toFixed(0).padStart(4)} fovH ${who.fovH.x.toFixed(0)} roll ${who.roll.toFixed(1)} blend ${who.viewBlend.toFixed(2)} hits ${s.hitCount}`); next += every; }
  for (const a of actors) SIM.step(a); SIM.step(s);
  for (const e of who.events) if (e.type !== "shot") ev.push(`${e.t.toFixed(2)} ${e.type}${e.speed ? " " + e.speed.toFixed(0) : ""}`);
  who.events.length = 0; s.events.length = 0; for (const a of actors) a.events.length = 0;
}
console.log("events:", ev.join(" | "));
