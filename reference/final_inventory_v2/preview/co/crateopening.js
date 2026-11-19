// (final_inventory_v2 copy of reference/crate_opening/preview/crateopening.js, 2026-11-11 round 7; only the top bar path changed: art/topbar.png)
// Crate opening preview engine (roblox-ui-motion-plan, 2026-11-11). Draws the user's Figma "CrateOpeningUI"
// (Splatoon UI › InkShot, GROUP 1969:38, "Crate Rewards" 1971:314) from its own card art (preview/art/cards: the five
// rarity cards exported from the frame) in Roblox's FredokaOne, over today's live lobby (PartyUI's PU.lobby: the plate,
// the avatar, PLAY, the bar with INVENTORY, coins / gems, the leaderboard). The motion copies the Rivals case opening
// measured in source/REFERENCE.md: crates thrown out of the player in a ring, a short charge (your seam glow), crates
// opening one at a time, cards popping out, a hold, then (your addition) every card pulled into the INVENTORY button.
// Every number is PLAN.md §5 (M#, E#); switches in CO.SW match the Roblox switches in PLAN.md §7 / §8.
(() => {
  const CO = (window.CO = {});
  const ART = "art/";
  const FS = 1.155; // Figma Fredoka -> Roblox FredokaOne (the importer's factor)
  const f2 = (v) => Math.round(v * 100) / 100;
  // FredokaOne advance widths (em) for ' '..'~' (kit/fonts/FredokaOne-Regular.ttf); in Roblox: TextService:GetTextSize
  const FW = [0.253,0.267,0.429,0.749,0.475,0.838,0.748,0.208,0.384,0.384,0.503,0.527,0.238,0.433,0.237,0.526,0.608,0.407,0.609,0.608,0.592,0.530,0.560,0.561,0.582,0.560,0.238,0.237,0.627,0.478,0.627,0.512,0.908,0.765,0.646,0.679,0.704,0.638,0.637,0.714,0.699,0.257,0.549,0.639,0.587,0.870,0.720,0.775,0.632,0.830,0.631,0.583,0.731,0.726,0.783,0.999,0.741,0.686,0.643,0.348,0.528,0.348,0.526,0.826,0.482,0.596,0.592,0.517,0.598,0.573,0.450,0.585,0.605,0.255,0.252,0.536,0.327,0.851,0.606,0.600,0.582,0.582,0.457,0.489,0.449,0.606,0.638,0.793,0.567,0.604,0.586,0.381,0.217,0.381,0.651];
  const textW = (CO.textW = (t, fs) => { let w = 0; for (const ch of t) { const k = ch.charCodeAt(0) - 32; w += k >= 0 && k < FW.length ? FW[k] : 0.6; } return (w + 0.24) * fs; });
  const lerp = (a, b, p) => a + (b - a) * p;

  // ---------- rarities: the card art's own colours (Figma RaritiesBackground / RaritiesMain) ----------
  const R = (CO.R = {
    Common: { i: 0, border: "#4d4d4d", face: "#e9e9e9", ink: "#d7dbe2", file: "card_common.png", s2: 360 },
    Uncommon: { i: 1, border: "#44be5a", face: "#01f511", ink: "#3ddc5a", file: "card_uncommon.png", s2: 400 },
    Rare: { i: 2, border: "#4467be", face: "#0192f5", ink: "#2e95fa", file: "card_rare.png", s2: 400 },
    Epic: { i: 3, border: "#7844be", face: "#bc01f5", ink: "#b23cf5", file: "card_epic.png", s2: 330 },
    Legendary: { i: 4, border: "#c58c3c", face: "#f58f01", ink: "#ffa21a", file: "card_legendary.png", s2: 420 },
  });
  const TIERS = (CO.TIERS = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]);

  // ---------- guns: the default pictures (Figma's Render placeholders) and their Render boxes (fractions of the card) ----------
  const GUN = (CO.GUN = {
    InkAK: { file: "InkAK.png", short: "AK", box: [0.071, 0.21, 0.862, 0.438] },
    InkBurstRifle: { file: "InkBurstRifle.png", short: "Burst Rifle", box: [0.067, 0.139, 0.855, 0.57] },
    InkShotgun: { file: "InkShotgun.png", short: "Shotgun", box: [0.067, 0.164, 0.861, 0.521] },
    InkRPG: { file: "InkRPG.png", short: "RPG", box: [0.07, 0.21, 0.86, 0.44] },
    InkSniper: { file: "InkSniper.png", short: "Sniper", box: [0.07, 0.265, 0.86, 0.33] },
    InkPistol: { file: "InkPistol.png", short: "Pistol", box: [0.18, 0.147, 0.633, 0.573] },
  });
  const IT = (CO.IT = (gun, skin, tier, dup = 0) => ({ gun, skin, tier, dup, name: skin + " " + GUN[gun].short }));
  // the Street Paint Crate (CrateConfig): Value 1,500, a duplicate refunds 750; its accents for the crate + floor ink
  CO.CRATE = { id: "StreetPaint", name: "Street Paint Crate", accent: "#c6ff3d", accent2: "#ff4fa3", refund: 750 };
  // ★ D23 (picks round): the Koi Crate opens the same way; its chest drawn at case size (the user's model: red lacquer,
  // gold trim, a latch, the lid on its back hinge). CrateConfig KoiCrate: Value 5,000, a duplicate refunds 2,500.
  CO.KOI = { id: "KoiCrate", name: "Koi Crate", accent: "#ff3b3b", accent2: "#fff3e2", refund: 2500, style: "koi" };
  // your frame's eight + two more Street Paint skins for x10 (best first: the order the slots are filled in)
  CO.X10 = [IT("InkAK", "Wildstyle", "Legendary"), IT("InkBurstRifle", "Throw-Up", "Epic"), IT("InkShotgun", "Bubble Letters", "Rare"),
    IT("InkRPG", "Hazard Tape", "Rare"), IT("InkSniper", "Checker Tag", "Uncommon"), IT("InkPistol", "Stencil", "Uncommon"),
    IT("InkShotgun", "Traffic Cone", "Common"), IT("InkAK", "Chalk", "Common"), IT("InkPistol", "Primer Grey", "Common"),
    IT("InkBurstRifle", "Brick Red", "Common", 750)];
  CO.X8 = CO.X10.slice(0, 8);
  CO.KOI5 = [IT("InkAK", "Koi Pond", "Legendary"), IT("InkSniper", "Golden Carp", "Epic"), IT("InkShotgun", "Lotus", "Rare"),
    IT("InkSniper", "Tide", "Uncommon"), IT("InkShotgun", "Bamboo", "Common", 2500)];
  CO.X5 = [IT("InkBurstRifle", "Throw-Up", "Epic"), IT("InkRPG", "Hazard Tape", "Rare"), IT("InkSniper", "Checker Tag", "Uncommon"),
    IT("InkPistol", "Stencil", "Uncommon"), IT("InkAK", "Chalk", "Common", 750)];

  // ---------- switches (PLAN §5 / §8; the Roblox switch named in brackets) ----------
  CO.SW = {
    ink: true,        // [CrateBurst.InkFx] the 2-D ink on the cards (pop splats, trails, the INVENTORY splat)
    world: true,      // [CrateInk, live] the world ink: landing splats, columns, goo fireworks (today's VFX v2)
    shine: true,      // [CardShine, live 11-08] Legendary cards shine like PLAY
    collect: "Inventory", // [CrateBurst.CollectTo] "Inventory" (★) | "Player" (Rivals: the cards zip back into you)
    spawn: "ground",  // [CrateBurst.Spawn] round 4 (the user, 11-11: "it'll spawn the same way as it shows in the video
                      // (Spawning directly on the ground)") | "throw" = rounds 1-3 (thrown out of you)
    place: "crate",   // [CrateBurst.CardPlace] round 3 (the user, 11-11: "Have the cards appear above the crate"): "crate" =
                      // each card floats over its own crate, the best in the crate nearest you | "slots" = round 2 (your frame's 10 slots)
    reopen: true,     // [CrateBurst.Reopen] ★ D11: the Inventory comes back on that crate's pop-up after the collect
    plusTag: false,   // [CrateBurst.PlusTag] round 5 (the user, 11-11: "Remove the +4 UI ... how many items get put into the
                      // Inventory"): no count over INVENTORY | true = rounds 1-4 (a green "+N" ink tag that dried in 1.2 s)
    hint: true,       // [CrateBurst.SkipHint] the "skip" chip while the show runs
    skins: true,      // [★ D6, picks round 11-11] the card shows the gun wearing its skin (in game a ViewportFrame +
                      // SkinLook.apply; here tools/skin_guns.py recolours the gun picture with the skin's Ivory / Dark look)
  };

  // ---------- timing (seconds; PLAN §5) ----------
  const T = (CO.T = {
    ok: 0.15,          // CrateResult Ok after the press (the preview's assumption; live 0.1-0.3 s)
    lead: 0.35,        // ★ MenuLead for the burst (live 1.6 s waited for the old splat wipe); StartAt = Ok + lead
    throwGap: 0.05, fly: 0.5, arc: 0.55,     // rounds 1-3: thrown out of you (arc = peak height / throw distance)
    spawnGap: 0.035, pop: 0.18, rock: 0.3,   // round 4 (★): each crate appears ON THE GROUND at its spot, 35 ms apart
                                             // (the video: ≈ 2 frames), pops 0.18 s and rocks to rest in 0.3 s
    settle: 0.1, charge: 1.5, thumps: [0.3, 0.75, 1.2],
    openGap: 0.09, beat: 0.3,                // the best one opens last, after a 0.3 s beat
    cardFly: 0.3, nameIn: 0.16, dupIn: 0.3,
    hold: 3.2, holdBig: 4.0,                 // after the last card lands (Legendary in the opening = holdBig)
    hudIn: 0.25, gap: 0.08, pull: 0.42,      // the collect
    reopen: 0.5,                             // after the last arrival (★ D10): the last splat + icon punch finish first
                                             // (0.9 s in rounds 1-4, while the "+N" tag was on screen)
  });

  // ---------- your frame's slots (board px: card centre x, y, card size) and which slots each count uses ----------
  const SL = (CO.SL = [[960, 300, 210], [620.5, 405.5, 165], [1300.5, 405.5, 165], [330, 640, 200], [1590, 640, 200],
    [760, 665, 150], [1160, 665, 150], [960, 860, 180], [560, 860, 165], [1360, 860, 165]]);
  const SUB = (CO.SUB = { 1: [0], 2: [1, 2], 3: [0, 1, 2], 4: [0, 1, 2, 7], 5: [0, 1, 2, 3, 4], 6: [0, 1, 2, 3, 4, 7],
    7: [0, 1, 2, 3, 4, 5, 6], 8: [0, 1, 2, 3, 4, 5, 6, 7], 9: [0, 1, 2, 3, 4, 5, 6, 8, 9], 10: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9] });
  const SOLO = { 1: 1.3, 2: 1.1 }; // x1: the one card is the hero, 1.3 x; x2: 1.1 x

  // ---------- the crate ring (lobby capture px: the avatar's feet ≈ (958, 815), body 815-1100 x 480-820) ----------
  // angles in screen terms: 0 = right, 90 = toward the camera; the far side behind the avatar (−90 ± 35°) stays empty
  const RING = {
    1: [-25], 2: [-150, -30], 3: [-150, -30, 90], 4: [-150, -30, 35, 145], 5: [-155, -25, 25, 155, 90],
    6: [-160, -20, 20, 160, 60, 120], 7: [-160, -125, -55, -20, 30, 150, 90], 8: [-165, -135, -45, -15, 20, 160, 60, 120],
    9: [-168, -140, -40, -12, 15, 165, 50, 130, 90], 10: [-168, -140, -40, -12, 15, 165, 45, 70, 110, 135],
  };
  // round 3 (cards over their crates): no two crates in one screen column below x10, so no card hides another's crate;
  // the nearest spot (90°, in front of you) takes the best item from x3 up
  const RING_CRATE = {
    1: [-25], 2: [-140, -40], 3: [-150, -30, 90], 4: [-155, -25, 65, 115], 5: [-165, -125, -55, -15, 90],
    6: [-165, -125, -55, -15, 65, 115], 7: [-170, -135, -45, -10, 40, 90, 140], 8: [-170, -140, -40, -10, 25, 70, 110, 155],
    9: [-170, -140, -40, -10, 20, 55, 90, 125, 160], 10: [-168, -140, -40, -12, 15, 165, 45, 70, 110, 135],
  };
  const RC = [958, 760], CHEST = [958, 600];
  const CARD_ON_CRATE = 0.72;  // round 6 (the user, 11-11: "Scale down the Item Frames just a little bit"): 10 % smaller,
                               // 0.72 x the crate's width (0.8 in rounds 3-5; the video's ≈ 0.75 x its case)

  // ---------- device geometry: board (your 1920 x 1080 frame) and world (the lobby capture, cover-fitted) ----------
  CO.geom = (kind, W, H) => {
    const g = { kind, W, H };
    g.tv = kind === "tv" || kind === "console" ? 0.92 : 1;
    g.s = Math.min(W / 1920, H / 1080) * g.tv;
    g.ox = W / 2 - 960 * g.s; g.oy = H / 2 - 540 * g.s;
    g.card = kind === "phone" ? 1.12 : kind === "tablet" ? 1.15 : 1;
    g.spread = kind === "phone" ? 1.2 : 1;   // phones use the spare width (19.5:9)
    g.lift = 0;
    g.touch = kind === "phone" || kind === "tablet";
    g.pt = kind === "phone" ? 844 / W : kind === "tablet" ? 1024 / W : 1;       // canvas px -> pt
    g.nameMin = g.touch ? 14 / g.pt : 0;                                          // names ≥ 14 pt on touch screens
    g.nameK = kind === "tv" || kind === "console" ? 1.1 : 1;
    g.k = Math.max(W / 1920, H / 1080); g.wx = W / 2 - 960 * g.k; g.wy = H / 2 - 540 * g.k;
    g.world = (x, y) => [g.wx + x * g.k, g.wy + y * g.k];
    g.board = (x, y) => [g.ox + (960 + (x - 960) * g.spread) * g.s, g.oy + (y + g.lift) * g.s];
    g.slot = (i, n) => {
      const [x, y0, sz] = SL[SUB[n][i]];
      const y = (n === 1 ? y0 + 10 : y0) + (g.touch && y0 >= 800 ? 40 : 0);   // touch: the bottom row moves 40 px down, clear of the bigger names
      const [cx, cy] = g.board(x, y);
      return [cx, cy, sz * g.s * g.card * (SOLO[n] || 1)];
    };
    return g;
  };

  // ---------- a placed node with tweened offset / scale / rotation / alpha (+ separate squash sx, sy) ----------
  const M = (CO.M = (parent, x, y, w, h, o = {}) => {
    const e = K.h(o.tag || "div", "co-abs" + (o.cls ? " " + o.cls : ""), parent, o.html);
    K.box(e, x, y, w, h);
    const n = { e, x, y, w, h, dx: K.val(o.dx || 0), dy: K.val(o.dy || 0), s: K.val(o.s == null ? 1 : o.s), sx: K.val(1), sy: K.val(1),
      a: K.val(o.a == null ? 1 : o.a), r: K.val(o.r || 0) };
    if (o.origin) e.style.transformOrigin = o.origin;
    let shown = true;
    K.onRender(() => {
      const a = n.a.v;
      if (a < 0.003) { if (shown) { e.style.display = "none"; shown = false; } return; }
      if (!shown) { e.style.display = ""; shown = true; }
      e.style.opacity = a > 0.999 ? "1" : a.toFixed(3);
      let tf = `translate(${f2(n.dx.v)}px,${f2(n.dy.v)}px)`;
      if (n.r.v) tf += ` rotate(${n.r.v.toFixed(2)}deg)`;
      const sx = n.s.v * n.sx.v, sy = n.s.v * n.sy.v;
      if (Math.abs(sx - 1) > 1e-4 || Math.abs(sy - 1) > 1e-4) tf += ` scale(${sx.toFixed(4)},${sy.toFixed(4)})`;
      e.style.transform = tf;
    });
    return n;
  });
  const img = (parent, src, x, y, w, h, o = {}) => { const n = M(parent, x, y, w, h, { ...o, tag: "img", cls: "co-img" }); n.e.src = src; return n; };

  // ---------- ink: the game's splat pictures (InkSplat kit), tinted ----------
  let splatN = 0;
  const splat = (CO.splat = (parent, cx, cy, w, h, color, o = {}) => {
    const n = M(parent, cx - w / 2, cy - h / 2, w, h, { s: o.s0 == null ? 0.35 : o.s0, a: 0, r: o.rot || 0, cls: "co-splat" });
    const im = `url(pu/art/ink/splat${o.which || ((splatN++ % 5) + 1)}.webp)`;
    n.e.style.webkitMaskImage = im; n.e.style.maskImage = im; n.e.style.background = color;
    if (o.before && o.before.parentNode === parent) parent.insertBefore(n.e, o.before);
    return n;
  });
  // land 0.12 s Back Out, hold, dry (fade + shrink 0.9) — the InkSplat timing the menus use
  const inkPop = (CO.inkPop = (parent, cx, cy, size, color, o = {}) => {
    if (!CO.SW.ink && !o.world) return null;
    const n = splat(parent, cx, cy, size, size * (o.squash || 1), color, o);
    const hold = o.hold == null ? 350 : o.hold, peak = o.peak || 1;
    n.a.to(o.alpha || 1, 50, "linear"); n.s.to(peak, 120, "outBack");
    if (hold >= 0) { n.a.to(0, o.dry || 420, "inQuad", 120 + hold); n.s.to(peak * 0.9, o.dry || 420, "inQuad", 120 + hold); }
    return n;
  });
  // droplets flung out, falling under gravity (0.45 s)
  const drops = (CO.drops = (parent, cx, cy, count, spread, color, o = {}) => {
    if (!CO.SW.ink && !o.world) return;
    for (let i = 0; i < count; i++) {
      const ang = (o.up ? -Math.PI / 2 : 0) + ((i + 0.5) / count - 0.5) * (o.cone || Math.PI * 2) + Math.sin(i * 12.9898) * 0.25;
      const d = spread * (0.7 + 0.5 * Math.abs(Math.sin(i * 78.233))), sz = spread * (0.09 + 0.05 * Math.abs(Math.cos(i * 3.7)));
      const n = M(parent, cx - sz / 2, cy - sz / 2, sz, sz, { a: 0 }); n.e.style.cssText += `border-radius:50%;background:${color};`;
      const p = K.val(0), dur = o.dur || 450;
      n.a.to(1, 40, "linear"); p.to(1, dur, "linear");
      K.onRender(() => { const q = p.v; n.dx.set(Math.cos(ang) * d * Math.min(1, q * 1.6)); n.dy.set(Math.sin(ang) * d * Math.min(1, q * 1.6) + (o.gravity == null ? 1 : o.gravity) * d * 0.9 * q * q); });
      n.s.to(0.4, dur, "inQuad"); n.a.to(0, 160, "inQuad", dur - 160);
    }
  });

  // ---------- the crate (a stand-in for the Street Paint placeholder crate; the Koi chest opens the same way) ----------
  // the Street Paint crate as the game builds it today (Client.Crates.CrateModels placeholder, 3.4 studs: WoodPlanks body
  // #C9935B, dark frame #2B2B33, lid #BB8650, a pink and a cyan spray stripe, the lime ink-drop "?" badge, the lime Seam);
  // ReplicatedStorage.CrateModels.<CrateId> replaces it when your real model exists (the Koi Crate already has yours)
  const CRATE_BODY = (c) => `<svg viewBox="0 0 120 112" width="100%" height="100%">
    <rect x="6" y="40" width="108" height="66" rx="3" fill="#c9935b"/>
    <path d="M9 53 H111 M9 66 H111 M9 79 H111 M9 92 H111" stroke="#a87749" stroke-width="1.6" opacity=".8"/>
    <path d="M30 40 V53 M74 53 V66 M46 66 V79 M88 79 V92 M36 92 V106" stroke="#a87749" stroke-width="1.4" opacity=".7"/>
    <rect x="6" y="40" width="108" height="66" rx="3" fill="none" stroke="#2b2b33" stroke-width="5"/>
    <path d="M8 59 L112 56" stroke="#ff4fa3" stroke-width="3.2" stroke-linecap="round"/>
    <path d="M8 88 L112 91" stroke="#3df0ff" stroke-width="3.2" stroke-linecap="round"/>
    <rect x="52.5" y="55" width="15" height="15" transform="rotate(45 60 62.5)" fill="${c.accent}"/>
    <circle cx="60" cy="75" r="14.5" fill="${c.accent}"/>
    <text x="60" y="82.5" text-anchor="middle" font-family="FredokaOne" font-size="20" fill="#1d2a0a">?</text>
    <rect x="3" y="98" width="15" height="10" rx="2" fill="#2b2b33"/><rect x="102" y="98" width="15" height="10" rx="2" fill="#2b2b33"/>
  </svg>`;
  const CRATE_LID = (c) => `<svg viewBox="0 0 120 36" width="100%" height="100%">
    <rect x="2" y="8" width="116" height="24" rx="3" fill="#bb8650" stroke="#2b2b33" stroke-width="4"/>
    <path d="M6 16 H114 M6 24 H114" stroke="#9c6c3e" stroke-width="1.6" opacity=".8"/>
    <rect x="50" y="24" width="20" height="9" rx="2" fill="#2b2b33"/>
    <path d="M10 31 H110" stroke="${c.accent}" stroke-width="2.4" opacity=".9"/>
  </svg>`;
  // the Koi Crate as your model looks in the game (ReplicatedStorage.CrateModels.KoiCrate: a long black chest with white
  // koi and red spots, white corner caps with red squares, dark straps, the lid on its back hinge, a red seam)
  const KOI_BODY = () => `<svg viewBox="0 0 120 112" width="100%" height="100%">
    <rect x="3" y="102" width="114" height="6" rx="2" fill="#0b0b0f"/>
    <rect x="4" y="58" width="112" height="46" rx="4" fill="#17171d" stroke="#0a0a0d" stroke-width="2.5"/>
    <path d="M14 76 q11 -9 24 0 q-13 9 -24 0 Z" fill="#f1f1f4"/><path d="M38 76 l7 -5 v10 Z" fill="#f1f1f4"/>
    <circle cx="21" cy="75" r="2.4" fill="#e3262e"/><circle cx="28" cy="78" r="1.9" fill="#e3262e"/>
    <path d="M104 92 q-11 -9 -24 0 q13 9 24 0 Z" fill="#f1f1f4"/><path d="M80 92 l-7 -5 v10 Z" fill="#f1f1f4"/>
    <circle cx="96" cy="91" r="2.4" fill="#e3262e"/><circle cx="90" cy="94" r="1.8" fill="#e3262e"/>
    <path d="M52 66 q7 -5 14 0 q-7 5 -14 0 Z" fill="#f1f1f4" opacity=".9"/><circle cx="57" cy="66" r="1.6" fill="#e3262e"/>
    <rect x="36" y="58" width="7" height="46" fill="#26262f"/><rect x="77" y="58" width="7" height="46" fill="#26262f"/>
    <rect x="4" y="58" width="12" height="12" rx="2" fill="#e6e6ec"/><rect x="104" y="58" width="12" height="12" rx="2" fill="#e6e6ec"/>
    <rect x="4" y="92" width="12" height="12" rx="2" fill="#e6e6ec"/><rect x="104" y="92" width="12" height="12" rx="2" fill="#e6e6ec"/>
    <rect x="7.5" y="61.5" width="5" height="5" fill="#e3262e"/><rect x="107.5" y="61.5" width="5" height="5" fill="#e3262e"/>
    <rect x="7.5" y="95.5" width="5" height="5" fill="#e3262e"/><rect x="107.5" y="95.5" width="5" height="5" fill="#e3262e"/>
  </svg>`;
  const KOI_LID = () => `<svg viewBox="0 0 120 36" width="100%" height="100%">
    <path d="M3 32 V18 Q3 9 13 9 H107 Q117 9 117 18 V32 Z" fill="#1c1c23" stroke="#0a0a0d" stroke-width="2.5"/>
    <path d="M22 20 q9 -6 19 0 q-10 6 -19 0 Z" fill="#f1f1f4"/><circle cx="28" cy="19.5" r="1.7" fill="#e3262e"/>
    <path d="M98 22 q-9 -6 -19 0 q10 6 19 0 Z" fill="#f1f1f4"/><circle cx="92" cy="21.5" r="1.7" fill="#e3262e"/>
    <rect x="3" y="12" width="12" height="18" rx="2" fill="#e6e6ec"/><rect x="105" y="12" width="12" height="18" rx="2" fill="#e6e6ec"/>
    <rect x="36" y="9" width="7" height="23" fill="#26262f"/><rect x="77" y="9" width="7" height="23" fill="#26262f"/>
  </svg>`;
  function buildCrate(parent, S, crate) {
    const w = S, h = S * 112 / 120, koi = crate.style === "koi";
    const n = M(parent, -w / 2, -h, w, h, { origin: "50% 100%", a: 0 });   // anchored at its bottom centre
    const glow = M(n.e, 0.08 * w, (crate.style === "koi" ? 0.43 : 0.27) * h, 0.84 * w, 0.2 * h, { a: 0 }); glow.e.style.cssText += "border-radius:50%;filter:blur(" + f2(S * 0.05) + "px);";
    const body = M(n.e, 0, 0, w, h, { html: koi ? KOI_BODY(crate) : CRATE_BODY(crate) });
    const seamY = koi ? 0.515 : 0.355;   // the Koi chest is long and low: its lid seats at 0.52 of the box
    const seam = M(n.e, 0.06 * w, seamY * h, 0.88 * w, Math.max(2, 0.03 * h), { a: 0 }); seam.e.style.borderRadius = "3px";
    const lid = M(n.e, 0, 0, w, w * 36 / 120, { html: koi ? KOI_LID(crate) : CRATE_LID(crate), origin: "50% 22%" });
    lid.e.style.top = f2((koi ? 0.52 : 0.36) * h - w * 36 / 120 * 0.92) + "px";
    return { n, body, lid, seam, glow, w, h };
  }

  // ---------- one reward card: your card art + the gun picture + the name (+ a duplicate's coin pill) ----------
  CO.nameFs = (S, g, solo) => {
    const fs = 0.115 * FS * S * g.nameK / (solo || 1) * (solo ? 1.08 : 1);
    return g.nameMin ? Math.max(fs, g.nameMin) : fs;
  };
  CO.card = (parent, it, S, g, o = {}) => {
    const r = R[it.tier];
    const c = M(parent, -S / 2, -S / 2, S, S, { cls: "co-card", a: o.a == null ? 1 : o.a });
    const m = (S * 40) / r.s2, W2 = (S * (r.s2 + 80)) / r.s2;
    const art = img(c.e, ART + "cards/" + r.file, -m, -m, W2, W2);
    let shine = null;
    if (it.tier === "Legendary" && CO.SW.shine) {
      const ins = 0.03 * S;
      shine = M(c.e, ins, ins, S - 2 * ins, S - 2 * ins, { cls: "co-shine", a: 1 });
      shine.e.style.clipPath = `polygon(0 0, 91% 0, 100% 9%, 100% 100%, 9% 100%, 0 91%)`;
      const band = K.h("div", "", shine.e); band.style.width = f2(0.22 * S) + "px"; band.style.left = f2(-0.4 * S) + "px";
      band.style.transform = "rotate(20deg)"; shine.band = band; shine.x = K.val(-0.4 * S);
      K.onRender(() => { band.style.left = f2(shine.x.v) + "px"; });
    }
    const [bx, by, bw, bh] = GUN[it.gun].box;
    const gunFile = CO.SW.skins && !o.plain ? "skins/" + it.gun + "_" + it.skin.replace(/[\s\-]/g, "") + ".png" : "guns/" + GUN[it.gun].file;
    const gun = img(c.e, ART + gunFile, bx * S, by * S, bw * S, bh * S); gun.e.style.objectFit = "cover";
    // the name: Figma Fredoka Bold ≈ 0.115 x the card, white, a dark OUTSIDE stroke (0.14 x its size); touch: ≥ 14 pt, long names wrap
    const fs = CO.nameFs(S, g, o.solo);
    // round 7: where the name goes comes from CO.plan (o.name: under or over the card, a small sideways nudge, the text)
    const np = o.name || { text: it.name, pos: "below", dx: 0 };
    const nbw = Math.max(3 * S, textW(np.text, fs) + fs);    // wide enough that a long name stays centred (nowrap)
    const nm = M(c.e, S / 2 - nbw / 2 + np.dx, np.pos === "above" ? -0.025 * S - fs * 1.1 : S * 1.025, nbw, fs * 1.1,
      { a: o.nameA == null ? 1 : o.nameA, html: np.text, cls: "co-name" });
    nm.e.style.fontSize = f2(fs) + "px"; nm.e.style.webkitTextStrokeWidth = f2(fs * 0.24) + "px";
    let pill = null;
    if (it.dup) {
      const ph = Math.max(fs * 1.2, 0.17 * S), pw = ph * 3.1;
      // a duplicate: a coin sticker on the card's top-right corner (turned 8°), "+750"
      pill = M(c.e, S - pw * 0.62, -ph * 0.42, pw, ph, { cls: "co-pill", s: o.pillS == null ? 1 : o.pillS, origin: "50% 50%", r: 8 });
      pill.e.style.boxShadow = `0 ${f2(ph * 0.08)}px ${f2(ph * 0.2)}px rgba(0,0,0,.45)`;
      pill.e.innerHTML = `<img src="pu/art/lobby/coin_icon.png" style="width:${f2(ph * 0.82)}px;height:${f2(ph * 0.82)}px"><span style="font-size:${f2(ph * 0.62)}px">+${K.fmt(it.dup)}</span>`;
    }
    return { c, art, gun, nm, pill, shine, S, it };
  };

  // CardShine (live module, 11-08): PLAY's timing — a 0.8 s linear pass every 2 s, a narrow band tilted 20°, 0.9 white
  const shineLoop = (card, from, until) => {
    if (!card.shine) return;
    const S = card.S;
    for (let t = from; t < until - 0.2; t += 2) K.at(t, () => { card.shine.x.set(-0.45 * S); card.shine.x.to(1.15 * S, 800, "linear"); });
  };

  // ---------- the scene: today's lobby (PU.lobby) with the burst's layers between the world and the HUD ----------
  CO.scene = (parent, o = {}) => {
    const kind = o.kind || "pc", W = o.W || K.W, H = o.H || K.H;
    const g = CO.geom(kind, W, H);
    const L = PU.lobby(parent, { kind: kind === "console" ? "tv" : kind, W, H });
    const mk = () => { const e = K.h("div", "co-layer", L.root.e); K.box(e, 0, 0, W, H); L.root.e.insertBefore(e, L.hud.e); return e; };
    const sc = { g, L, W, H, kind, floor: mk(), world: mk(), crates: mk(), cards: mk(), fx: mk(), crateList: [] };
    // above the HUD: the collect (cards fly into the bar), its trail and the +N tag
    sc.top = K.h("div", "co-layer", L.root.e); K.box(sc.top, 0, 0, W, H);
    // Roblox's own top bar (drawn by Roblox; from your FinalInventory frame's art)
    const tb = kind === "phone" ? 0.8 : kind === "tablet" ? 0.9 : g.s / g.tv;   // FinalInventory's sizes for the same art
    img(L.root.e, "art/topbar.png", 0, 0, 240 * tb, 64 * tb);
    if (o.hudHidden !== false) { L.hud.a.set(0); }   // HideLobbyHud (your 10-13 pick): the lobby buttons wait until the collect
    return sc;
  };

  // ---------- the skip chip (PC: Space / click, console: A, touch: tap) ----------
  CO.hint = (sc, t0, t1) => {
    if (!CO.SW.hint) return;
    const g = sc.g, f = g.touch ? Math.max(g.s * 1.25, 14 / g.pt / 24) : g.s, h = 50 * f;
    const label = g.touch ? "Tap to skip" : sc.kind === "console" || sc.kind === "tv" ? "Skip" : "Skip";
    const w = (g.touch ? 220 : 170) * f;
    const n = M(sc.fx, sc.W / 2 - w / 2, sc.H - (g.touch ? 30 : 46) * f * (sc.kind === "console" ? 1.6 : 1) - h, w, h, { a: 0, cls: "co-hint" });
    n.e.style.justifyContent = "center"; n.e.style.fontSize = f2(24 * f) + "px"; n.e.style.paddingTop = f2(2 * f) + "px";
    const glyph = sc.kind === "console" ? `<span class="co-glyph" style="width:${f2(32 * f)}px;height:${f2(32 * f)}px;font-size:${f2(18 * f)}px">A</span>`
      : g.touch ? "" : `<span class="co-keycap" style="padding:0 ${f2(8 * f)}px;height:${f2(30 * f)}px;font-size:${f2(17 * f)}px">Space</span>`;
    n.e.innerHTML = glyph + `<span>${label}</span>`;
    K.at(t0, () => { n.a.to(1, 160, "outQuad"); });
    K.at(t1, () => { n.a.to(0, 140, "inQuad"); });
    return n;
  };

  // ---------- the show: everything from StartAt (t0). items = best first. o.skipAt: a press that skips ahead ----------
  // ---------- the layout of one opening: crate spots (world), card slots (board), which crate holds which item ----------
  CO.plan = (sc, items) => {
    const g = sc.g, n = items.length;
    // the ring: crate spots in the world (lobby capture px -> canvas), far ones smaller (depth)
    // round 3 (cards over their crates): a wider ring, so the cards over neighbouring crates overlap less
    const radius = n === 1 ? 300 : CO.SW.place === "crate" ? 400 + 22 * n : 360 + 13 * n;
    const spots = (CO.SW.place === "crate" ? RING_CRATE : RING)[n].map((deg, k) => {
      const a = (deg * Math.PI) / 180, d = Math.sin(a);
      const wx = RC[0] + radius * Math.cos(a), wy = RC[1] + radius * 0.31 * Math.sin(a);
      const [x, y] = g.world(wx, wy);
      return { k, deg, a, x, y, size: (n === 1 ? 190 : 172) * (1 + 0.3 * d) * g.k * (g.touch ? 1.05 : 1) };
    });
    // which crate holds which item: match slot angles to crate angles around the avatar (short, uncrossed flights)
    const centre = g.board(960, 610);
    const slotXY = items.map((_, i) => g.slot(i, n));
    const ang = (x, y, cx, cy) => Math.atan2(y - cy, x - cx);
    const sAng = slotXY.map(([x, y]) => ang(x, y, centre[0], centre[1]));
    const cAng = spots.map((s) => ang(s.x, s.y, g.world(RC[0], RC[1])[0], g.world(RC[0], RC[1])[1]));
    const sOrd = sAng.map((v, i) => [v, i]).sort((a, b) => a[0] - b[0]).map((p) => p[1]);
    const cOrd = cAng.map((v, i) => [v, i]).sort((a, b) => a[0] - b[0]).map((p) => p[1]);
    const wrap = (x) => { while (x > Math.PI) x -= 2 * Math.PI; while (x < -Math.PI) x += 2 * Math.PI; return x; };
    let bestRot = 0, bestCost = Infinity;
    for (let rot = 0; rot < n; rot++) { let c = 0; for (let j = 0; j < n; j++) c += Math.abs(wrap(sAng[sOrd[j]] - cAng[cOrd[(j + rot) % n]])); if (c < bestCost) { bestCost = c; bestRot = rot; } }
    const crateOf = new Array(n); for (let j = 0; j < n; j++) crateOf[sOrd[j]] = cOrd[(j + bestRot) % n];
    let names = null;
    if (CO.SW.place === "crate") {
      // round 3: every card floats over its own crate (the Rivals look, the user's 2:26 screenshot). The best item takes
      // the crate nearest your camera (the biggest card), then down by nearness; ties go to the more central crate.
      const near = spots.map((sp, k) => [Math.sin(sp.a) - 0.02 * Math.abs(Math.cos(sp.a)), k]).sort((a, b) => b[0] - a[0]).map((q) => q[1]);
      near.forEach((k, r) => { crateOf[r] = k; });
      // tiers by distance: the farther the crate, the higher its card floats, so far cards clear the near ones
      // fewer crates = bigger cards (x1 1.3, x2 1.2, x3-x6 1.15); on touch screens the cards follow the world (names stay >= 14 pt)
      const kn = n === 1 ? 1.3 : n === 2 ? 1.2 : n <= 6 ? 1.15 : 1, kd = g.kind === "phone" ? 1 : g.card;
      items.forEach((_, i) => {
        const sp = spots[crateOf[i]], S = sp.size * CARD_ON_CRATE * kn * kd;
        const top = sp.y - sp.size * 0.93;                         // the crate's top edge (its open lid)
        const tier = n === 1 ? 0 : (0.5 - 0.5 * Math.sin(sp.a)) * 0.8 * S;
        slotXY[i] = [sp.x, top - 0.1 * S - S / 2 - tier, S];
      });
      names = CO.placeNames(g, items, slotXY, spots, crateOf);
    }
    return { spots, slotXY, crateOf, names };
  };

  // ---------- round 7 (the user, 11-11: "Yes, fix it": names overlapped on phones at ×10; from ×7 the back cards' names
  // hid behind nearer cards on every screen). Every name stays readable: nearest card first, its name goes under the card
  // (the video) unless a nearer card or an already placed name would cover it; else over the card; a sideways nudge of up
  // to 0.3 × the card takes the last overlap. Touch screens (names at the 14 pt floor), ×7 and more: the skin name only
  // (the gun is in the picture). Names stay below Roblox's top bar and inside the screen. ----------
  CO.placeNames = (g, items, slotXY, spots, crateOf) => {
    const n = items.length, solo = n <= 2 ? SOLO[n] : null, short = g.touch && n >= 7;
    const ord = items.map((_, i) => i).sort((a, b) => spots[crateOf[b]].y - spots[crateOf[a]].y);   // nearest first
    const box = (i) => { const [x, y, S] = slotXY[i]; return [x - S / 2, y - S / 2, x + S / 2, y + S / 2]; };
    const ov = (a, b) => Math.max(0, Math.min(a[2], b[2]) - Math.max(a[0], b[0])) * Math.max(0, Math.min(a[3], b[3]) - Math.max(a[1], b[1]));
    const topLimit = 70 * g.s, margin = 8 * g.s, placed = [], out = new Array(n);
    ord.forEach((i, j) => {
      const it = items[i], [x, y, S] = slotXY[i], text = short ? it.skin : it.name, fs = CO.nameFs(S, g, solo);
      const w = textW(text, fs), h = fs * 1.1;
      let pill = null;
      if (it.dup) { const ph = Math.max(fs * 1.2, 0.17 * S), pw = ph * 3.1, px = x + S / 2 - pw * 0.62, py = y - S / 2 - ph * 0.42; pill = [px, py, px + pw, py + ph]; }
      let best = null;
      for (const pos of ["below", "above"]) for (const k of [0, -0.1, 0.1, -0.2, 0.2, -0.3, 0.3]) {
        const dx = k * S, top = pos === "below" ? y + 0.525 * S : y - 0.525 * S - h, r = [x + dx - w / 2, top, x + dx + w / 2, top + h];
        let hid = 0;
        ord.forEach((m, jm) => { if (m !== i) hid += ov(r, box(m)) * (jm < j ? 1 : 0.5); });   // nearer cards cover it; farther ones it covers
        placed.forEach((q) => { hid += ov(r, q); });
        if (pill) hid += ov(r, pill);
        let cost = hid / (w * h) + (pos === "above" ? 0.01 : 0) + 0.02 * Math.abs(k);
        if (r[1] < topLimit || r[0] < margin || r[2] > g.W - margin) cost += 1;
        if (!best || cost < best.cost - 1e-6) best = { cost, pos, dx, r, hid: hid / (w * h) };
      }
      placed.push(best.r);
      out[i] = { text, pos: best.pos, dx: best.dx, hidden: best.hid };
    });
    return out;
  };

  CO.burst = (sc, t0, items, o = {}) => {
    const g = sc.g, n = items.length, L = sc.L, crate = o.crate || CO.CRATE;
    const best = items[0], bigHold = R[best.tier].i >= 4;
    const { spots, slotXY, crateOf, names } = CO.plan(sc, items);
    // ★ D21 (picks round): what another player sees — each card is a world card over its own crate (BillboardGui,
    // nearer = bigger), and at the end the cards zip back into the opener like the video
    // watchers see the same cards: since round 3 everyone's cards float over their crates (CO.plan)

    // ---- times ----
    const throwOrder = spots.map((s, k) => [s.deg, k]).sort((a, b) => a[0] - b[0]).map((p) => p[1]);
    const ground = CO.SW.spawn === "ground";
    const throwAt = new Array(n); throwOrder.forEach((k, j) => { throwAt[k] = t0 + (ground ? T.spawnGap : T.throwGap) * j; });
    const landAt = throwAt.map((t) => t + (ground ? T.pop : T.fly));
    const chargeAt = Math.max(...landAt) + T.settle;
    // open order: worst first (items are best first), the best last after a beat
    const openAt = new Array(n);
    for (let j = 0; j < n; j++) { const i = n - 1 - j; openAt[i] = chargeAt + T.charge + T.openGap * j + (i === 0 && n > 1 ? T.beat : 0); }
    let skip = o.skipAt != null && o.skipAt < Math.max(...openAt) ? o.skipAt : null;
    if (skip != null) { const s0 = Math.max(skip + 0.12, chargeAt > skip ? chargeAt : skip + 0.12); for (let i = 0; i < n; i++) openAt[i] = Math.min(openAt[i], s0 + 0.03 * (n - 1 - i)); }
    const arriveAt = openAt.map((t) => t + 0.04 + T.cardFly);
    const lastArrive = Math.max(...arriveAt);
    let holdEnd = lastArrive + (bigHold ? T.holdBig : T.hold);
    if (o.collectAt != null) holdEnd = Math.min(holdEnd, Math.max(o.collectAt, lastArrive + 0.2));
    const pullStart = holdEnd + T.hudIn;
    const order = items.map((_, i) => i).reverse();                       // worst first, the best last
    const pullAt = new Array(n); order.forEach((i, j) => { pullAt[i] = pullStart + T.gap * j; });
    const pullDur = o.watcher ? 0.16 : T.pull;                             // watchers: the video's zip (≈ 0.1-0.2 s)
    const reachAt = pullAt.map((t) => t + pullDur);
    const lastReach = Math.max(...reachAt);
    const times = { t0, throwAt, landAt, chargeAt, openAt, arriveAt, lastArrive, holdEnd, pullStart, pullAt, reachAt, lastReach, end: lastReach + T.reopen };

    // ---- crates: thrown out of the avatar, landing on ink, the charge (seam climbs to the rarity), opening one by one ----
    const chest = g.world(CHEST[0], CHEST[1]);
    const zOrder = spots.map((s, k) => [s.y, k]).sort((a, b) => a[0] - b[0]).map((p) => p[1]);
    const crates = new Array(n);
    zOrder.forEach((k) => {
      const s = spots[k];
      const holder = K.h("div", "co-abs", sc.crates); holder.style.left = f2(s.x) + "px"; holder.style.top = f2(s.y) + "px";
      const cr = buildCrate(holder, s.size, crate);
      const floor = splat(sc.floor, s.x, s.y - s.size * 0.03, s.size * 1.55, s.size * 0.5, crate.accent, { s0: 0.3, which: 1 + (k % 5) });
      crates[k] = { s, holder, cr, floor };
    });
    const item = (k) => items[crateOf.indexOf(k)];
    const p = spots.map(() => K.val(0));
    spots.forEach((s, k) => {
      const { cr } = crates[k];
      const x0 = chest[0] - s.x, y0 = chest[1] - s.y, dist = Math.hypot(x0, y0), arc = T.arc * dist * 0.6 + 90 * g.k;
      const spin = (k % 2 ? 1 : -1) * (200 + 40 * (k % 3));
      if (ground) {
        // M5 (round 4): it appears on the ground at its spot: UIScale-like ScaleTo 0.6 -> 1 (0.18 s Back Out), a tilt
        // of ±8° that rocks to rest (0.3 s), its floor ink right away
        const tilt = (k % 2 ? 1 : -1) * (6 + 3 * (k % 3));
        K.at(throwAt[k], () => {
          cr.n.a.to(1, 50, "linear"); cr.n.s.set(0.6); cr.n.s.to(1, T.pop * 1000, "outBack");
          cr.n.r.set(0); cr.n.r.play((q) => tilt * Math.cos(q * Math.PI * 2.5) * (1 - q) * (1 - q), T.rock * 1000);
          if (CO.SW.world) { const f = crates[k].floor; f.a.to(0.92, 60, "linear"); f.s.to(1, 140, "outBack"); drops(sc.floor, s.x, s.y - s.size * 0.08, 4, s.size * 0.45, crate.accent, { world: true, up: true, cone: Math.PI * 0.9 }); }
        });
      } else K.at(throwAt[k], () => { cr.n.a.to(1, 60, "linear"); p[k].set(0); p[k].to(1, T.fly * 1000, "linear"); });
      K.onRender(() => {
        const q = p[k].v; if (q <= 0 || q >= 1) { if (q >= 1) { cr.n.dx.set(0); } return; }
        cr.n.dx.set(x0 * (1 - q)); cr.n.dy.set(y0 * (1 - q) - arc * 4 * q * (1 - q));
        cr.n.r.set(spin * Math.pow(1 - q, 2)); cr.n.s.set(0.5 + 0.5 * q);
      });
      // M6 landing (rounds 1-3, thrown): squash 1.18 / 0.80 -> 1 (0.20 s Back Out), its floor ink (E2), four drops
      if (!ground) K.at(landAt[k], () => {
        cr.n.dx.set(0); cr.n.dy.set(0); cr.n.r.set(0); cr.n.s.set(1);
        cr.n.sx.set(1.18); cr.n.sy.set(0.8); cr.n.sx.to(1, 200, "outBack"); cr.n.sy.to(1, 200, "outBack");
        if (CO.SW.world) { const f = crates[k].floor; f.a.to(0.92, 60, "linear"); f.s.to(1, 140, "outBack"); drops(sc.floor, s.x, s.y - s.size * 0.1, 4, s.size * 0.5, crate.accent, { world: true, up: true, cone: Math.PI * 0.9 }); }
      });
      // M7 charge: three thumps for every crate at once (your 10-12 picks D6 / D7), the seam climbs: white -> up to Rare -> the real tier
      const tier = R[item(k).tier], tierI = tier.i;
      const seamCols = ["#ffffff", R[TIERS[Math.min(tierI, 2)]].face, tier.face];
      T.thumps.forEach((dt, j) => K.at(chargeAt + dt, () => {
        if (skip != null && chargeAt + dt > skip) return;
        cr.n.sy.set(0.88); cr.n.sx.set(1.08); cr.n.sy.to(1.05, 90, "outQuad"); cr.n.sx.to(0.97, 90, "outQuad"); cr.n.sy.to(1, 120, "outBack", 90); cr.n.sx.to(1, 120, "outBack", 90);
        cr.n.dy.to(-0.13 * s.size, 90, "outQuad"); cr.n.dy.to(0, 110, "inQuad", 90);
        cr.seam.e.style.background = seamCols[j]; cr.seam.e.style.boxShadow = `0 0 ${f2(s.size * (0.05 + 0.04 * j))}px ${f2(s.size * 0.02 * (j + 1))}px ${seamCols[j]}`;
        cr.seam.a.to([0.45, 0.7, 1][j], 80, "outQuad");
        if (j === 2 && tierI >= 3) { cr.glow.e.style.background = tier.face; cr.glow.a.set(0.9); cr.glow.a.to(0.25, 260, "outQuad"); }   // Epic+ leaks a flash on the last thump
      }));
      // a faint rattle between the thumps, building up (± up to 2.2°)
      K.at(chargeAt, () => cr.n.r.play((q) => Math.sin(q * Math.PI * 2 * 12) * 2.2 * q, T.charge * 1000));
    });

    // ---- the open (M8) + the card's flight to your slot (M9) ----
    const cards = items.map((it, i) => {
      const [sx, sy, S] = slotXY[i];
      const holder = K.h("div", "co-abs", sc.cards); holder.style.left = f2(sx) + "px"; holder.style.top = f2(sy) + "px";
      const cd = CO.card(holder, it, S, g, { a: 0, nameA: 0, pillS: 0, solo: n <= 2 ? SOLO[n] : null, name: names && names[i] });
      return { ...cd, holder, sx, sy, q: K.val(0), drift: K.val(0), from: [0, 0], i };
    });
    if (o.watcher || CO.SW.place === "crate") cards.slice().sort((a, b) => spots[crateOf[a.i]].y - spots[crateOf[b.i]].y).forEach((cd) => sc.cards.appendChild(cd.holder));
    items.forEach((it, i) => {
      const k = crateOf[i], s = spots[k], { cr } = crates[k], card = cards[i], tier = R[it.tier], tierI = tier.i;
      const top = [s.x, s.y - s.size * 0.75];
      K.at(openAt[i], () => {
        cr.n.r.set(0); cr.n.r.play(() => 0, 1);
        cr.lid.sy.to(-0.85, 170, "outBack"); cr.lid.e.style.filter = "brightness(.62)";
        cr.seam.a.to(0, 120, "linear");
        cr.glow.e.style.background = tier.face; cr.glow.a.to(0.85, 90, "outQuad"); cr.glow.a.to(0.45, 500, "inQuad", 300);
        cr.n.sy.set(1.08); cr.n.sy.to(1, 180, "outBack");
        if (CO.SW.world) {
          inkPop(sc.world, top[0], s.y - s.size * 0.45, s.size * (1.0 + 0.12 * tierI), tier.ink, { world: true, hold: 220 + 40 * tierI, squash: 0.85 });
          drops(sc.world, top[0], top[1] + s.size * 0.25, 4 + 2 * tierI, s.size * 0.7, tier.ink, { world: true, up: true, cone: Math.PI * 1.1 });
          // E4 the rarity column (today's CrateGeyser / CrateGeyserBig, slim and faint) for Rare and up
          if (tierI >= 2) {
            const big = tierI >= 4, cw = s.size * (big ? 0.34 : 0.17), ch = big ? s.y + 40 : s.size * 2.6;
            const col = M(sc.world, s.x - cw / 2, s.y - s.size * 0.45 - ch, cw, ch, { a: 0, origin: "50% 100%" });
            col.e.style.cssText += `background:linear-gradient(0deg, ${tier.face}cc 0%, ${tier.face}55 55%, ${tier.face}00 100%);border-radius:${f2(cw / 2)}px;filter:blur(${f2(cw * 0.12)}px);`;
            col.sy.set(0.2); col.sy.to(1, 260, "outCubic"); col.a.to(big ? 0.75 : 0.45, 120, "outQuad"); col.a.to(0, 500, "inQuad", big ? 1900 : 900);
            if (big) [0.35, 0.65].forEach((dt, j) => K.after(dt * 1000, () => drops(sc.world, s.x + (j ? 70 : -60) * g.k, Math.max(60 * g.k, s.y - s.size * 3.4 - 90 * j * g.k), 12, s.size * 0.9, j ? crate.accent2 : tier.face, { world: true, dur: 700, gravity: 0.6 })));
          }
        }
      });
      // the card leaves the crate and flies to its slot: 0.30 s Cubic Out on an arc, UIScale 0.35 -> 1 Back Out, fade 0.08
      card.from = [top[0] - card.sx, top[1] - card.sy];
      K.at(openAt[i] + 0.04, () => {
        card.c.a.to(1, 80, "linear"); card.c.s.set(0.35); card.c.s.to(1, (T.cardFly + 0.06) * 1000, "outBack");
        card.q.set(0); card.q.to(1, T.cardFly * 1000, "outCubic");
      });
      K.onRender(() => {
        const q = card.q.v; if (q <= 0) { card.holder.style.transform = `translate(${f2(card.from[0])}px,${f2(card.from[1])}px)`; return; }
        const [fx, fy] = card.from, cxp = fx * 0.35, cyp = Math.min(fy, 0) - (o.watcher || CO.SW.place === "crate" ? 26 : 110) * g.s;
        const bx = (1 - q) * (1 - q) * fx + 2 * (1 - q) * q * cxp, by = (1 - q) * (1 - q) * fy + 2 * (1 - q) * q * cyp;
        card.holder.style.transform = `translate(${f2(bx)}px,${f2(by - card.drift.v)}px)`;
      });
      K.at(arriveAt[i], () => {
        card.drift.to(6 * g.s, 800, "outCubic");                                 // Rivals' slow settle after the pop
        card.nm.a.set(0); card.nm.dy.set(6 * g.s); card.nm.a.to(1, 120, "outQuad"); card.nm.dy.to(0, 140, "outCubic");
        if (card.pill) { card.pill.s.to(1, 200, "outBack", (T.dupIn - 0.06) * 1000); }
        // E5 the card's own ink: Rare+ a splat behind it in its colour, Epic+ drops, Legendary the shine loop
        if (tierI >= 2) inkPop(sc.cards, card.sx, card.sy - card.drift.v, card.S * (1.25 + 0.1 * tierI), tier.ink, { hold: 260 + 60 * tierI, before: card.holder, rot: (i * 47) % 360 });
        if (tierI >= 3) drops(sc.cards, card.sx, card.sy, 6 + 2 * tierI, card.S * 0.75, tier.ink, { cone: Math.PI * 2, gravity: 0.5 });
        if (tierI === 3 && card.shine == null) { /* Epic: one sheen pass (your FinalWeapons rule) */ }
      });
      if (tierI >= 4) shineLoop(card, arriveAt[i] + 0.35, holdEnd);
    });

    // ---- the collect (M11-M14): the HUD comes back, every card is pulled into INVENTORY (a duplicate turns into coins) ----
    const tabs = L.tabs || {}, inv = tabs.inventory, curC = L.cur && L.cur.coin;
    const hudPt = (x, y) => (g.tv < 1 ? [sc.W / 2 + (x - sc.W / 2) * 0.9, sc.H / 2 + (y - sc.H / 2) * 0.9] : [x, y]);
    const target = inv ? hudPt(inv.cx, inv.cy) : [sc.W / 2, sc.H - 80];
    const coinAt = curC ? hudPt(curC.icon[0], curC.icon[1]) : [60, sc.H - 100];
    if (!o.watcher) K.at(holdEnd, () => {
      L.hud.a.to(1, 220, "outQuad"); L.hud.dy.set(26 * g.s); L.hud.dy.to(0, T.hudIn * 1000, "outCubic");
      cards.forEach((cd) => sc.top.appendChild(cd.holder));   // the cards ride above the returning bar until they are pulled in
    });
    // watchers: the Legendary+ feed line (today's CrateFeedToast) 0.35 s after the best one opens
    if (o.watcher && R[best.tier].i >= 4) {
      const u = g.s, tw = 560 * u, th = 52 * u, x0 = sc.W / 2 - tw / 2, y0 = 118 * u;
      const toast = M(sc.top, x0, y0, tw, th, { a: 0, dy: -14 * u, cls: "co-hint" });
      toast.e.style.justifyContent = "center"; toast.e.style.fontSize = f2(23 * u) + "px"; toast.e.style.background = "rgba(15,15,20,.9)";
      toast.e.innerHTML = `<span style="width:${f2(12 * u)}px;height:${f2(12 * u)}px;border-radius:3px;background:${R[best.tier].face}"></span><span>${o.opener || "Liam"} unboxed <span style="color:${R[best.tier].face}">${best.name}</span></span>`;
      K.at(openAt[0] + 0.35, () => { toast.a.to(1, 200, "outQuad"); toast.dy.to(0, 240, "outCubic"); });
      K.at(openAt[0] + 3.6, () => { toast.a.to(0, 200, "inQuad"); toast.dy.to(-10 * u, 200, "inQuad"); });
    }
    let newCount = 0, coinTotal = 0;
    items.forEach((it, i) => {
      const card = cards[i], tier = R[it.tier];
      if (o.watcher) {
        // M12w: zips back into the opener (0.16 s Quad In, UIScale -> 0.25), a streak in its rarity colour, a white sparkle
        const q = K.val(0), trail = [];
        K.at(pullAt[i], () => { q.set(0); q.to(1, pullDur * 1000, "inQuad"); card.c.s.to(0.25, pullDur * 1000, "inQuad"); card.nm.a.to(0, 80, "linear"); card.c.a.to(0, 60, "linear", (pullDur - 0.06) * 1000); });
        K.onRender(() => {
          const v = q.v; if (v <= 0) return;
          const sx0 = card.sx, sy0 = card.sy - card.drift.v, ex = chest[0] - sx0, ey = chest[1] - sy0;
          card.holder.style.transform = `translate(${f2(ex * v)}px,${f2(ey * v - card.drift.v)}px)`;
          const step = Math.floor(v * 8);
          while (trail.length < step && trail.length < 7) {
            const tv = (trail.length + 0.5) / 8, sz = card.S * (0.2 - 0.015 * trail.length);
            const d = M(sc.fx, sx0 + ex * tv - sz / 2, sy0 + ey * tv - sz / 2, sz, sz, { a: 0.95 }); d.e.style.cssText += `border-radius:50%;background:${tier.face};`;
            d.s.to(0.3, 260, "inQuad"); d.a.to(0, 260, "inQuad"); trail.push(d);
          }
        });
        K.at(reachAt[i], () => inkPop(sc.fx, chest[0], chest[1], 70 * g.s, "#ffffff", { hold: 60, dry: 220, world: true }));
        return;
      }
      if (it.dup) {
        coinTotal += it.dup;
        // M13 a duplicate: the card pops into coins (UIScale 1 -> 1.12 -> 0, 0.18 s), "+750" rises, 6 coins fly to your coin bar
        K.at(pullAt[i], () => {
          card.c.s.to(1.12, 70, "outQuad"); card.c.s.to(0, 120, "inQuad", 70); card.c.a.to(0, 100, "linear", 90);
          const rise = M(sc.top, card.sx - 120, card.sy - card.S * 0.2, 240, 40, { a: 0, html: `+${K.fmt(it.dup)}`, cls: "co-name" });
          rise.e.style.fontSize = f2(Math.max(34 * g.s, g.nameMin)) + "px"; rise.e.style.color = "#ffd84a"; rise.e.style.webkitTextStrokeWidth = f2(7 * g.s) + "px";
          rise.a.to(1, 80, "linear"); rise.dy.to(-30 * g.s, 900, "outCubic"); rise.a.to(0, 200, "inQuad", 700);
          for (let j = 0; j < 6; j++) {
            const cs = 44 * g.s * (g.touch ? 1.3 : 1);
            const coin = img(sc.top, "pu/art/lobby/coin_icon.png", card.sx - cs / 2, card.sy - cs / 2, cs, cs, { a: 0 });
            const q = K.val(0), ox = Math.cos(j * 1.05) * card.S * 0.35, oy = Math.sin(j * 1.05) * card.S * 0.35;
            K.after(40 * j, () => { coin.a.to(1, 60, "linear"); q.to(1, 500, "inQuad"); coin.s.to(0.6, 500, "inQuad"); coin.a.to(0, 80, "linear", 440); });
            K.onRender(() => { const v = q.v; if (v <= 0) return; const ex = coinAt[0] - card.sx, ey = coinAt[1] - card.sy, mx = ox * 2.2, my = oy * 2.2 - 60 * g.s;
              coin.dx.set(2 * (1 - v) * v * mx + v * v * ex); coin.dy.set(2 * (1 - v) * v * my + v * v * ey); });
          }
        });
        K.at(pullAt[i] + 0.5, () => {
          if (!curC) return;
          const from = 151009, to = from + coinTotal, cv = K.val(from); cv.to(to, 600, "outCubic");
          K.onRender(() => { curC.text.e.textContent = K.fmt(cv.v); });
          const ic = curC.text; ic.s.set(1.12); ic.s.to(1, 220, "outBack");
          inkPop(sc.top, coinAt[0], coinAt[1], 70 * g.s * (g.touch ? 1.4 : 1), "#fcc604", { hold: 120 });
        });
        return;
      }
      newCount++;
      // M12 pulled into INVENTORY: it rises a little, then dives in (0.42 s Quad In), shrinking to the icon (UIScale 0.2) and turning 12°
      const q = K.val(0), tilt = (i % 2 ? 1 : -1) * 12;
      K.at(pullAt[i], () => { q.set(0); q.to(1, T.pull * 1000, "inQuad"); card.c.s.to(0.2, T.pull * 1000, "inQuad"); card.c.r.to(tilt, T.pull * 1000, "inQuad");
        card.nm.a.to(0, 120, "linear"); card.c.a.to(0, 80, "linear", (T.pull - 0.08) * 1000); });
      const trail = [];
      K.onRender(() => {
        const v = q.v; if (v <= 0) return;
        const sx0 = card.sx, sy0 = card.sy - card.drift.v, ex = target[0] - sx0, ey = target[1] - sy0, cx = 0.15 * ex, cy = -120 * g.s;
        const x = 2 * (1 - v) * v * cx + v * v * ex, y = 2 * (1 - v) * v * cy + v * v * ey;
        card.holder.style.transform = `translate(${f2(x)}px,${f2(y - card.drift.v)}px)`;
        // E7 an ink trail in its colour: a dot every ~1/7 of the way, each drying in 0.3 s
        const step = Math.floor(v * 12);
        while (trail.length < step && trail.length < 11 && CO.SW.ink) {
          const tv = (trail.length + 0.5) / 12, tx = sx0 + 2 * (1 - tv) * tv * cx + tv * tv * ex, ty = sy0 + 2 * (1 - tv) * tv * cy + tv * tv * ey;
          const sz = card.S * (0.15 - 0.009 * trail.length);
          const d = M(sc.top, tx - sz / 2, ty - sz / 2, sz, sz, { a: 0.95 }); d.e.style.cssText += `border-radius:50%;background:${tier.ink};`;
          d.s.to(0.3, 240, "inQuad"); d.a.to(0, 240, "inQuad");
          trail.push(d);
        }
      });
      // arrival: the INVENTORY icon punches (1 -> 1.16 -> 1), a splat in the card's colour behind it
      K.at(reachAt[i], () => {
        if (inv) { inv.icon.s.set(1.16); inv.icon.s.to(1, 180, "outBack"); }
        inkPop(sc.top, target[0], target[1], 118 * (inv ? inv.f : g.s), tier.ink, { hold: 120 });
      });
    });
    // M14 the "+N" tag over INVENTORY (new skins only): a green splat with the number, pops 0.28 s Back Out, rises, dries at +1.2 s
    if (CO.SW.plusTag && newCount > 0 && !o.watcher) K.at(lastReach + 0.05, () => {
      const u = (inv ? inv.f : g.s) * (g.touch ? 1.15 : 1), x = target[0] + 58 * u, y = target[1] - 66 * u;
      const tg = splat(sc.top, x, y, 112 * u, 112 * u, "#49f365", { s0: 0, which: 1 }); tg.a.set(1); tg.s.to(1, 280, "outBack"); tg.dy.to(-14 * u, 1000, "outCubic");
      const tx = M(sc.top, x - 38 * u, y - 23 * u, 76 * u, 46 * u, { a: 0, s: 0, cls: "co-tag" }); tx.e.textContent = "+" + newCount;
      tx.e.style.cssText += `font-size:${f2(32 * u)}px;background:#49f365;border-radius:${f2(23 * u)}px;box-shadow:0 0 0 ${f2(3 * u)}px #141418;padding-top:${f2(2 * u)}px;`;
      tx.a.to(1, 80, "linear"); tx.s.to(1, 280, "outBack"); tx.dy.to(-14 * u, 1000, "outCubic");
      [tg, tx].forEach((nn) => { nn.a.to(0, 300, "inQuad", 1200); });
    });
    // M15 the empty crates melt into their ink (ScaleY 1 -> 0 + fade, 0.35 s Quad In, 50 ms apart), the floor ink dries (0.5 s)
    zOrder.forEach((k, j) => K.at(holdEnd + 0.1 + 0.05 * j, () => {
      const { cr, floor } = crates[k]; cr.n.sy.to(0, 350, "inQuad"); cr.n.a.to(0, 300, "inQuad", 50); floor.a.to(0, 500, "inQuad", 150); floor.s.to(0.85, 500, "inQuad", 150);
    }));
    return { times, cards, crates, spots, crateOf, target };
  };

  // ---------- the hold, drawn at rest (stills, the scaling demo): open crates on their ink, every card in its slot ----------
  CO.rest = (sc, items, o = {}) => {
    const g = sc.g, crate = o.crate || CO.CRATE;
    const { spots, slotXY, crateOf, names } = CO.plan(sc, items);
    if (o.crates !== false) spots.map((s, k) => [s.y, k]).sort((a, b) => a[0] - b[0]).forEach(([, k]) => {
      const s = spots[k], tier = R[items[crateOf.indexOf(k)].tier];
      const holder = K.h("div", "co-abs", sc.crates); holder.style.left = f2(s.x) + "px"; holder.style.top = f2(s.y) + "px";
      const cr = buildCrate(holder, s.size, crate); cr.n.a.set(1);
      cr.lid.sy.set(-0.85); cr.lid.e.style.filter = "brightness(.62)";
      cr.glow.e.style.background = tier.face; cr.glow.a.set(0.45);
      if (o.floor !== false) { const f = splat(sc.floor, s.x, s.y - s.size * 0.03, s.size * 1.55, s.size * 0.5, crate.accent, { s0: 1, which: 1 + (k % 5) }); f.a.set(0.92); }
    });
    const order = items.map((_, i) => i);
    if (CO.SW.place === "crate") order.sort((a, b) => spots[crateOf[a]].y - spots[crateOf[b]].y);   // far cards first
    const cards = [];
    order.forEach((i) => {
      const it = items[i], [sx, sy, S] = slotXY[i];
      const holder = K.h("div", "co-abs", sc.cards); holder.style.left = f2(sx) + "px"; holder.style.top = f2(sy - 6 * g.s) + "px";
      cards[i] = CO.card(holder, it, S, g, { solo: items.length <= 2 ? SOLO[items.length] : null, name: names && names[i] });
    });
    if (o.shineAt != null) cards.forEach((c) => { if (c.shine) { K.at(o.shineAt, () => { c.shine.x.set(-0.45 * c.S); c.shine.x.to(1.15 * c.S, 800, "linear"); }); } });
    return { cards, spots, slotXY };
  };

  // ---------- a whole opening for the demos: optional Inventory press first (your FinalInventory pop-up) ----------
  // o: { kind, W, H, parent, items, press (s, the Open button press), inv (show the Inventory), skipAt, collectAt, cursor }
  CO.opening = (S, o = {}) => {
    const parent = o.parent || S.stage, kind = o.kind || "pc", W = o.W || K.W, H = o.H || K.H;
    const watcher = !!o.watcher;
    const sc = CO.scene(parent, { kind, W, H, hudHidden: !watcher });   // a watcher keeps their own HUD
    const items = o.items || CO.X10, n = items.length, press = o.press == null ? 0.8 : o.press;
    const card = o.card == null ? 3 : o.card, owned = o.owned || 12;     // the Inventory card (3 = Street Paint, 1 = Koi)
    let ui = null;
    if (o.inv !== false && !watcher) {
      const counts = FI.DATA.demo.slice(); counts[card] = owned;
      const mode = kind === "console" ? "console" : kind === "tv" ? "console" : kind;
      ui = FI.build(parent, Object.assign({ mode, popup: card, counts, coins: 151009 }, kind === "phone" || kind === "tablet" ? { W, H } : {}, kind === "console" ? { safeScale: 0.92 } : {}));
      const key = "b" + Math.max(0, FI.useCounts(owned).indexOf(n));
      if (o.cursorPress !== false && !sc.g.touch && kind !== "console") { S.cursor.show(0.05, W * 0.62, H * 0.85); S.hover(press - 0.25, () => ui.el.btn(key), null, 420); ui.selectBtn(press - 0.25, key); S.cursor.click(press); S.cursor.hide(press + 0.45); }
      ui.openCrates(press, key, T.ok);
    }
    const t0 = press + T.ok + T.lead;
    const show = CO.burst(sc, t0, items, { skipAt: o.skipAt, collectAt: o.collectAt, crate: o.crate, watcher, opener: o.opener });
    if (!watcher) CO.hint(sc, t0 + 0.2, show.times.holdEnd);
    if (ui && CO.SW.reopen && o.reopen !== false) ui.returnFrom(show.times.end, card, owned - n, items.reduce((a, it) => a + (it.dup || 0), 0));
    return { sc, ui, show, t0 };
  };


  CO.device = (stage, kind, label) => PU.device(stage, kind, label);
})();
