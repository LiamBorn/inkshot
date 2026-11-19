// Page chrome under the game frame: scenario buttons, how each request is covered, passives, the build, decisions.
import { PASSIVES, WEAPONS, PASSIVE_UNLOCKS } from "./data.js";

const ui = () => window.WeaponsUI;
const el = (tag, attrs = {}, html = "") => { const e = document.createElement(tag); Object.assign(e, attrs); if (html) e.innerHTML = html; return e; };

// ---- scenario bar --------------------------------------------------------------------------------------------------
const scen = document.getElementById("scenarios");
const SCENARIOS = [
  ["▶ Watch it open (from the lobby)", () => ui().replay()],
  ["Locked gun", () => ui().locked()],
  ["Buy a gun", () => ui().buy()],
  ["Can't afford", () => ui().poor()],
  ["Skins", () => ui().skins()],
  ["Passives", () => ui().passives()],
  ["Utility", () => ui().utility()],
  ["Abilities", () => ui().abilities()],
  ["Switch loadout", () => ui().loadout2()],
  ["Reset demo", () => ui().reset()],
];
for (const [label, fn] of SCENARIOS) scen.appendChild(el("button", { type: "button", textContent: label, onclick: fn }));
scen.appendChild(el("span", { className: "sep" }));
const speed = el("label", {}, `Speed <select id="spd"><option value="1">1×</option><option value="0.5">½×</option><option value="0.25">¼×</option></select>`);
scen.appendChild(speed);
speed.querySelector("select").onchange = (e) => ui()?.speed(+e.target.value);
const jump = (name) => { document.getElementById("frame").scrollIntoView({ behavior: "smooth", block: "center" }); ui()?.[name]?.(); };

// ---- sections ----------------------------------------------------------------------------------------------------
const root = document.getElementById("sections");
const asks = [
  ["1", "Animated in InkShot's own style", "It opens with the SPAWN splat wipe, then every section lands with the game's InkSplat presets (Splat, Panel, Stamp, Dot). Guns dive into an ink puddle and surface with a spin. Buying pops a bubble padlock and floods the gun with colour. Equips stamp with ink bursts and droplets, and counters roll.", "replay"],
  ["2", "Skins and passive abilities", "The skins tray shows every skin of the gun with its rarity: owned, locked, or new. Clicking any one paints it onto the gun, even before you own it. Each gun gets 3 passive abilities, unlocked by kills with it; you equip 2.", "skins"],
  ["3", "Every category", "PRIMARY (AK, Burst Rifle, Shotgun, Sniper), SECONDARY (Pistol), UTILITY (Grenade, RPG) and ABILITIES (Ink Tempest, Tidal Slam, plus the two ability slots the HUD keeps for later). Each tab shows what you have equipped.", "abilities"],
  ["4", "The stats", "Damage Per Second, Damage, Head Damage, Fire Rate and Fire Mode, with bars against the best gun, plus magazine, reload and range. They are the same numbers the game's own stats card computes, and passives update them live.", "passives"],
  ["5", "Kills with each gun", "The cyan KILLS chip counts every kill you've made with that gun, from the profile's WeaponKills. The Mastery bar under it turns those kills into the gun's passives at 10, 50 and 150.", "skins"],
  ["6", "Buying a locked gun", "A locked gun is an ink silhouette behind a bubble padlock with its price. BUY becomes CONFIRM for 3 seconds, the same safety the shop uses. Short on coins? The button says exactly how many more you need.", "buy"],
];
const sec1 = el("section");
sec1.appendChild(el("h2", { className: "section" }, "What you asked for, and where it is"));
const grid = el("div", { className: "ask" });
for (const [n, t, p, s] of asks) {
  const it = el("div", { className: "item" }, `<div class="n">REQUEST ${n}</div><h3>${t}</h3><p>${p}</p>`);
  it.appendChild(el("button", { type: "button", className: "go", textContent: "Show me", onclick: () => jump(s) }));
  grid.appendChild(it);
}
sec1.appendChild(grid);
root.appendChild(sec1);

// passives table
const sec2 = el("section");
sec2.appendChild(el("h2", { className: "section" }, "Passive abilities (new)"));
sec2.appendChild(el("p", { className: "muted", style: "font-family:system-ui,sans-serif;font-size:14.5px;line-height:1.5;max-width:860px;margin:4px 0 10px" },
  `Every gun gets three. They unlock with kills on that gun (${PASSIVE_UNLOCKS.join(" / ")}), you equip two, and they stay with the gun in every loadout. They are small feel upgrades (reload, spread, zoom, charge, fuse), never raw damage. The server checks every unlock against your saved kills, so they can't be faked.`));
const order = ["InkAK", "InkBurstRifle", "InkShotgun", "InkSniper", "InkPistol", "InkGrenade", "InkRPG"];
let rows = order.map((id) => `<tr><td><b>${WEAPONS[id].name}</b></td>${PASSIVES[id].map((p) => `<td><b>${p.name}</b><br>${p.text}<br><span class="muted">${p.detail}</span></td>`).join("")}</tr>`).join("");
sec2.appendChild(el("div", { className: "card tablewrap" }, `<table class="ptable"><thead><tr><th>GUN</th><th>I · ${PASSIVE_UNLOCKS[0]} KILLS</th><th>II · ${PASSIVE_UNLOCKS[1]} KILLS</th><th>III · ${PASSIVE_UNLOCKS[2]} KILLS</th></tr></thead><tbody>${rows}</tbody></table>`));
root.appendChild(sec2);

// build summary
const sec3 = el("section");
sec3.appendChild(el("h2", { className: "section" }, "How it gets built"));
const g3 = el("div", { className: "grid2" });
g3.appendChild(el("div", { className: "card" }, `<h2>What changes in the game</h2><ul>
<li>A new screen, <b>WeaponsScreen</b>, replaces the Loadouts page and the Loadout editor. The old two go to Drafts, and one switch brings them back.</li>
<li>The lobby's <b>Loadout</b> button reads <b>Weapons</b>, with a red ! when a gun becomes affordable.</li>
<li>The 4 saved loadouts, the equip and select requests and the coin purchase all stay exactly as they are.</li>
<li>One data addition: the passives you equip per gun (profile v9) and one request to save them, checked by the server.</li>
<li>Passive gameplay effects come in a later step, behind their own switch.</li></ul>`));
g3.appendChild(el("div", { className: "card" }, `<h2>Order of work</h2><ol class="steps">
<li>Contracts: passive data, the screen's model, its menu rules</li>
<li>Template built in Studio from the art already uploaded (jelly frames, splash, BACK, coin and gem, padlock, check)</li>
<li>The screen's code and motion, tested on copies first</li>
<li>Server: profile v9, the save-passives request, specs</li>
<li>Wire it into the lobby, then a full test run and a lobby playtest</li>
<li>Later: passive effects in combat, then a TEST FIRE button into the showroom</li></ol>`));
sec3.appendChild(g3);
root.appendChild(sec3);

// ---- decisions -----------------------------------------------------------------------------------------------------
const DECISIONS = [
  ["D1", "How should the screen be built?", ["Studio-native, from the art already uploaded (fastest, matches this preview)", "Build it in Figma first, then import it"]],
  ["D2", "Multiple loadouts?", ["Keep the 4 loadouts as the 1–4 pips (same as today)", "One loadout only"]],
  ["D3", "The old Loadout and Loadout Edit screens", ["Move both to Drafts, with a switch to bring them back", "Keep them registered too"]],
  ["D4", "The Weapon Shop", ["Keep it as it is for now; later it becomes the crates & bundles shop", "Stop selling guns there now", "Remove it"]],
  ["D5", "Passive rules", ["3 per gun, unlocked at 10 / 50 / 150 kills, 2 equipped", "Equip only 1", "All unlocked passives always on", "Also buyable with coins"]],
  ["D6", "Passive effects in combat", ["Real effects in a later step behind a switch (screen and equipping first)", "Display only for now", "Ship the effects with the screen"]],
  ["D7", "The 21 passives in the table", ["Use them as listed", "I'll send changes"]],
  ["D8", "Locked guns", ["Show full stats, skins and passives before buying", "Hide skins until owned"]],
  ["D9", "Buy confirmation", ["Two presses: BUY, then CONFIRM within 3 s (like the shop)", "A confirm popup", "One press"]],
  ["D10", "TEST FIRE button (opens the showroom room with this gun)", ["Yes, as a later step", "No"]],
  ["D11", "Kills on the Abilities tab", ["Count special kills too (small server change)", "Weapons only"]],
  ["D12", "The lobby button", ["Rename “Loadout” to “Weapons”, add the red ! for affordable or new", "Keep “Loadout”"]],
  ["D13", "Backdrop behind the gun", ["Dark spotlight behind the stage, for contrast", "Keep the bright lobby view"]],
  ["D14", "How the gun idles", ["Gentle sway around the three-quarter view", "Full spin like the shop"]],
  ["D15", "RIVALS extras: Contracts, a Statistics page, Favorites", ["Not now (kills and mastery cover the core)", "Add a Statistics page later", "Add Contracts later"]],
  ["D16", "NEW badges on skins and passives", ["Yes, with a small “seen” list saved in the profile", "No badges"]],
];
const KEY = "inkshot-weapons-decisions";
let picks = {};
try { picks = JSON.parse(localStorage.getItem(KEY) || "{}") || {}; } catch { picks = {}; }
const save = () => { try { localStorage.setItem(KEY, JSON.stringify(picks)); } catch {} };
const sec4 = el("section");
sec4.appendChild(el("h2", { className: "section" }, "Decisions"));
sec4.appendChild(el("p", { className: "muted", style: "font-family:system-ui,sans-serif;font-size:14.5px;margin:4px 0 6px" }, "The first option in each is my recommendation and is picked already. Change any, then copy your answers and paste them back to me."));
for (const [id, q, opts] of DECISIONS) {
  const d = el("div", { className: "dec" }, `<div class="q"><b>${id}</b> · ${q}</div>`);
  const o = el("div", { className: "opts" });
  opts.forEach((text, i) => {
    const b = el("button", { type: "button", className: "opt" + ((picks[id] ?? 0) === i ? " on" : ""), id: `${id}-${i}` }, text + (i === 0 ? '<span class="rec">RECOMMENDED</span>' : ""));
    b.onclick = () => { picks[id] = i; save(); for (const x of o.children) x.classList.toggle("on", x === b); };
    o.appendChild(b);
  });
  d.appendChild(o);
  sec4.appendChild(d);
}
const bar = el("div", { className: "copybar" });
const status = el("span", {}, "");
const copy = el("button", { type: "button", id: "copyAnswers", textContent: "Copy my answers" });
const answers = () => "Weapons screen decisions:\n" + DECISIONS.map(([id, q, opts]) => `${id} ${q} → ${opts[picks[id] ?? 0]}`).join("\n");
const out = el("textarea", { id: "answersText", readOnly: true, style: "position:absolute;left:-9999px;width:1px;height:1px" });
copy.onclick = () => {
  const text = answers();
  const fallback = () => { out.value = text; out.style.cssText = "display:block;width:100%;height:160px;margin-top:8px;font-size:13px"; out.select(); status.textContent = "Couldn't copy automatically. The answers are selected below: press Ctrl+C or ⌘C."; };
  try { navigator.clipboard.writeText(text).then(() => (status.textContent = "Copied. Paste it into the chat."), fallback); } catch { fallback(); }
};
bar.append(status, copy);
sec4.append(bar, out);
root.appendChild(sec4);

root.appendChild(el("p", { className: "foot" }, `The guns are the game's real meshes, exported from the WIP place on 2026-10-13. The numbers, prices, skins, crates and rarities are copied from its configs. The player in the demo is made up: 2,450 coins, owns the AK, Burst Rifle, Pistol and Grenade, 128 kills with the AK. The full plan is in <code>reference/weapons_redesign/PLAN.md</code>.`));
