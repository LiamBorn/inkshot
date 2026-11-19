// Weapon slots (Figma Trythis > WeaponSlots 1098:2766, added 2026-10-19 evening): the plan's §7b W1-W9 at the frame's
// values. Cards are built from the Figma paths (figma/weaponslots/dl/weaponslots.svg) in each rarity's colours: the
// square face (100 px) and the held face (the 125 px white frame with the tilted panel). In Roblox the faces are
// pictures (UI can't skew), so a switch here cross-fades the two faces while the card grows, as the build would.
// Every pose is a function of the scene clock (step / render), like the rest of the preview.
const NS = "http://www.w3.org/2000/svg";

// ------------------------------------------------------------------ rarity faces (D23)
// light: the face's top → its colour at 60 %; bottom: the zone under the band; band; pattern (colour, alpha); title
// outline. Common / Uncommon / Rare as drawn, Epic / Legendary new in the same layers.
export const TIERS = {
  Common: { light: ["#ffffff", "#d2d2d2"], bottom: ["#dddddd", "#a6a6a6", "#505050"], band: "#737373", pat: ["#c4c4c4", 0.32], stroke: "#565656" },
  Uncommon: { light: ["#bdf6c2", "#a8eea6"], bottom: ["#55eca0", "#2ee16d", "#02c914"], band: "#02c70e", pat: ["#5dc872", 0.32], stroke: "#0b7a22" },
  Rare: { light: ["#34d4ff", "#1fb2f8"], bottom: ["#2c9bf2", "#30aefa", "#2ecafc"], band: "#38d2ff", pat: ["#0a6fd8", 0.5], stroke: "#0b5bb4" },
  Epic: { light: ["#f1c4ff", "#d991ff"], bottom: ["#c77dff", "#a64dff", "#7a1fe0"], band: "#b65cff", pat: ["#7b2fd6", 0.4], stroke: "#5a1499" },
  Legendary: { light: ["#ffd76a", "#ffa81f"], bottom: ["#ff9a1a", "#f07800", "#c25400"], band: "#ffcf3a", pat: ["#b85f00", 0.42], stroke: "#8a3f00" },
};
// the name's five looks (the live WeaponName states): gradient stops
export const NAME_TIERS = {
  Legendary: ["#ffea00", "#ff8000", "#ffea00"],
  Epic: ["#ff00ee", "#9900ff", "#ff00ee"],
  Rare: ["#6efff3", "#0095ff", "#6efff3"],
  Uncommon: ["#70ff91", "#00bc2c", "#70ff91"],
  Common: ["#ffffff", "#9c9c9c", "#e0e0e0"],
};

// Figma geometry (design px, relative to each face's top-left)
const SQ = {
  bottom: "M0 66.84L52.083 73.444L46.354 67.577L100 74.869V100H0Z",
  band: "M0 62.089L31.771 66.127L35.937 60.951L100 69.643V74.869L46.354 67.577L52.083 73.444L0 66.84Z",
  panel: "M0 0H100V100H0Z",
  box: [0, 0, 100, 100],
  tile: 9.5,
  title: { x: 50.5, y: 94.2, size: 11.13, max: 84 },
};
const HELD = {
  frame: "M0 12.7688L125 0L120.726 125H7.034Z",
  panel: "M4.301 15.5925L121.046 3.7197L117.212 121.304H11.506Z",
  bottom: "M9.117 86.25L66.174 91.589L59.826 85.244L118.173 91.755L117.211 121.303H11.506Z",
  band: "M8.774 81.229L43.837 84.2205L48.228 78.3564L118.374 85.6089L118.173 91.755L59.827 85.2449L66.174 91.59L9.117 86.2506Z",
  shine: "M4.301 15.5925L121.046 3.7197V21.6409L4.301 33.5136Z",
  box: [4.228, 3.584, 116.989, 117.832],
  tile: 8.94,
  title: { x: 64.2, y: 111.9, size: 10.2, max: 92 },
};
let uid = 0;
function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;"); }
function titleSize(t, text) { return Math.min(t.size, t.max / (0.63 * Math.max(1, text.length))); }
// one face as SVG markup: kind "sq" | "held"
function faceSVG(kind, tierName, title) {
  const T = TIERS[tierName], G = kind === "held" ? HELD : SQ, id = "w" + (++uid);
  const [bx, by, bw, bh] = G.box;
  const vb = kind === "held" ? "0 0 125 125" : "0 0 100 100";
  const ts = titleSize(G.title, title);
  const frame = kind === "held" ? `<path d="${HELD.frame}" fill="url(#${id}fr)"/>` : "";
  return `<svg xmlns="${NS}" viewBox="${vb}" width="100%" height="100%" style="overflow:visible">
<defs>
<linearGradient id="${id}fr" x1="0" y1="0" x2="0" y2="125" gradientUnits="userSpaceOnUse"><stop stop-color="#fff"/><stop offset="1" stop-color="#eef6ff"/></linearGradient>
<linearGradient id="${id}bg" x1="0" y1="${by}" x2="0" y2="${by + bh}" gradientUnits="userSpaceOnUse"><stop stop-color="${T.light[0]}"/><stop offset="0.6" stop-color="${T.light[1]}"/></linearGradient>
<linearGradient id="${id}bt" x1="0" y1="${by + bh * 0.62}" x2="0" y2="${by + bh}" gradientUnits="userSpaceOnUse"><stop stop-color="${T.bottom[0]}"/><stop offset="0.45" stop-color="${T.bottom[1]}"/><stop offset="1" stop-color="${T.bottom[2]}"/></linearGradient>
<linearGradient id="${id}pc" x1="0" y1="${by}" x2="0" y2="${by + bh}" gradientUnits="userSpaceOnUse"><stop stop-color="${T.pat[0]}" stop-opacity="${T.pat[1]}"/><stop offset="0.6" stop-color="${T.pat[0]}" stop-opacity="${T.pat[1]}"/><stop offset="0.66" stop-color="#fff" stop-opacity="0.14"/><stop offset="1" stop-color="#fff" stop-opacity="0.1"/></linearGradient>
<linearGradient id="${id}sh" x1="0" y1="${by}" x2="0" y2="${by + 18}" gradientUnits="userSpaceOnUse"><stop stop-color="#fff" stop-opacity="0.22"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="${id}sw" x1="0" y1="0" x2="1" y2="0"><stop stop-color="#fff" stop-opacity="0"/><stop offset="0.5" stop-color="#fff" stop-opacity="0.85"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="${id}bf" x1="0" y1="0" x2="1" y2="0"><stop stop-color="#fff" stop-opacity="0.95"/><stop offset="0.85" stop-color="#fff" stop-opacity="0.95"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<pattern id="${id}pt" patternUnits="userSpaceOnUse" x="${bx}" y="${by}" width="${G.tile}" height="${G.tile}"><image href="art/w/tile.png" width="${G.tile}" height="${G.tile}"/></pattern>
<mask id="${id}pm" style="mask-type:alpha" maskUnits="userSpaceOnUse"><rect x="${bx}" y="${by}" width="${bw}" height="${bh}" fill="url(#${id}pt)"/></mask>
<clipPath id="${id}cp"><path d="${G.panel}"/></clipPath>
<clipPath id="${id}cb"><path d="${G.band}"/></clipPath>
</defs>
${frame}
<g clip-path="url(#${id}cp)">
<rect x="${bx}" y="${by}" width="${bw}" height="${bh}" fill="url(#${id}bg)"/>
<path d="${G.bottom}" fill="url(#${id}bt)"/>
<g mask="url(#${id}pm)"><rect x="${bx}" y="${by}" width="${bw}" height="${bh}" fill="url(#${id}pc)"/></g>
<path d="${G.band}" fill="${T.band}"/>
<rect class="bandfill" x="${bx}" y="${by}" width="0" height="${bh}" fill="url(#${id}bf)" clip-path="url(#${id}cb)"/>
${kind === "held" ? `<path d="${HELD.shine}" fill="url(#${id}sh)"/>` : `<rect x="0" y="0" width="100" height="18" fill="url(#${id}sh)"/>`}
<rect class="sweep" x="-60" y="${by - 10}" width="46" height="${bh + 20}" fill="url(#${id}sw)" transform="skewX(-18)" opacity="0"/>
<rect class="flash" x="${bx}" y="${by}" width="${bw}" height="${bh}" fill="#ff4b4b" opacity="0"/>
</g>
<text x="${G.title.x}" y="${G.title.y + 0.74}" text-anchor="middle" font-family="'Titan One', 'FredokaLocal', sans-serif" font-size="${ts.toFixed(2)}" fill="${T.stroke}" opacity="0.9" stroke="${T.stroke}" stroke-width="1.6" stroke-linejoin="round">${esc(title)}</text>
<text x="${G.title.x}" y="${G.title.y}" text-anchor="middle" font-family="'Titan One', 'FredokaLocal', sans-serif" font-size="${ts.toFixed(2)}" fill="#fff" stroke="${T.stroke}" stroke-width="1.6" stroke-linejoin="round" paint-order="stroke">${esc(title)}</text>
</svg>`;
}
// the key badge (25 x 25, the Figma Key / Gloss paths) with its number or d-pad arrow
const BADGE = `<svg xmlns="${NS}" viewBox="401.6 20.4 25.8 26.2" width="100%" height="100%" style="overflow:visible">
<defs><linearGradient id="kgl" x1="0" y1="21" x2="0" y2="46" gradientUnits="userSpaceOnUse"><stop stop-color="#fff"/><stop offset="1" stop-color="#c9c9c9"/></linearGradient></defs>
<path d="M408.72 21.75H421.557C424.046 21.7501 426.002 23.88 425.791 26.3604L424.515 41.3604C424.327 43.5597 422.488 45.2498 420.28 45.25H407.443C404.954 45.2499 402.998 43.12 403.209 40.6396L404.485 25.6396C404.673 23.4403 406.512 21.7502 408.72 21.75Z" fill="url(#kgl)" stroke="#000" stroke-width="1.5"/>
<rect class="kflash" x="403" y="21.7" width="23" height="23.6" rx="4.5" fill="#ff4b4b" opacity="0"/>
</svg>`;
const ARROWS = { 1: "M-4.2 0L2.8 -4.6V4.6Z", 2: "M0 -4.2L4.6 2.8H-4.6Z", 3: "M4.2 0L-2.8 -4.6V4.6Z" }; // ◀ ▲ ▶

// ------------------------------------------------------------------ curves
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const lerp = (a, b, u) => a + (b - a) * u;
const u01 = (t, d) => clamp(t / d, 0, 1);
const outCubic = (u) => 1 - Math.pow(1 - u, 3);
const outQuart = (u) => 1 - Math.pow(1 - u, 4);
const outBack = (u, s = 1.70158) => 1 + (s + 1) * Math.pow(u - 1, 3) + s * Math.pow(u - 1, 2);
function pop(t, dur, from, peak) { if (t <= 0) return from; const u = t / dur; if (u >= 1) return 1; return u < 0.55 ? lerp(from, peak, outQuart(u / 0.55)) : lerp(peak, 1, outCubic((u - 0.55) / 0.45)); }
function bump(t, dur, peak) { if (t <= 0 || t >= dur) return 1; const u = t / dur; return u < 0.3 ? lerp(1, peak, outQuart(u / 0.3)) : lerp(peak, 1, outCubic((u - 0.3) / 0.7)); }
const shake = (t, dur, amp, hz = 26) => (t <= 0 || t >= dur ? 0 : amp * (1 - t / dur) * Math.sin(2 * Math.PI * hz * t));
// the live critically damped slot spring (GameplayHUDNew.SlotSpring K 420): exact step
function springStep(s, v, target, dt, k = 420) {
  const w = Math.sqrt(k), d = s - target, e = Math.exp(-w * dt), kk = (v + w * d) * dt;
  return [target + (d + kk) * e, (v - w * kk) * e];
}

// ------------------------------------------------------------------ the row
const RIGHT = 1883, BOTTOM = 1016, GAP = 20, NAME_GAP = 8;
export function makeWeapons(view) {
  const css = (e, o) => Object.assign(e.style, o);
  const mk = (tag, cls, parent, html) => { const e = document.createElement(tag); if (cls) e.className = cls; if (html != null) e.innerHTML = html; parent.appendChild(e); return e; };
  const root = mk("div", "wrow", view);
  css(root, { position: "absolute", left: 0, top: 0, width: "1920px", height: "1080px", pointerEvents: "none", transformOrigin: `${RIGHT}px ${BOTTOM}px`, transform: "scale(1.15)" });
  // the name: a black outline layer under a gradient layer, a glow bar behind
  const nameE = mk("div", "", root); css(nameE, { position: "absolute", top: (BOTTOM - 29) + "px", height: "29px", width: "420px" });
  const glowE = mk("i", "", nameE); css(glowE, { position: "absolute", right: "0", top: "13px", height: "10px", filter: "blur(9px)", transformOrigin: "100% 50%" });
  const nameOut = mk("span", "", nameE); const nameFill = mk("span", "", nameE);
  for (const s of [nameOut, nameFill]) css(s, { position: "absolute", right: "0", top: "0", font: "23.7px/29px FredokaLocal, Fredoka, sans-serif", whiteSpace: "nowrap", transformOrigin: "100% 60%" });
  css(nameOut, { color: "transparent", WebkitTextStroke: "2.2px #000", textShadow: "0 2px 0 rgba(0,0,0,0.42)" });
  css(nameFill, { WebkitBackgroundClip: "text", backgroundClip: "text", color: "transparent", backgroundSize: "200% 100%" });
  const cards = [];
  for (let i = 1; i <= 3; i++) {
    const c = mk("div", "wcard", root);
    css(c, { position: "absolute", transformOrigin: "50% 100%" });
    const sq = mk("div", "", c); css(sq, { position: "absolute", left: "0", top: "0", width: "100%", height: "100%", filter: "drop-shadow(0 2px 2.2px rgba(10,42,90,0.22))" });
    const held = mk("div", "", c); css(held, { position: "absolute", left: "0", top: "0", width: "100%", height: "100%", filter: "drop-shadow(0 2px 2.3px rgba(10,42,90,0.28))", transformOrigin: "50% 50%" });
    const gun = mk("img", "", c); css(gun, { position: "absolute", transformOrigin: "50% 70%", filter: "drop-shadow(0 2px 1.5px rgba(0,0,0,0.25))" });
    const badge = mk("div", "", c, BADGE); css(badge, { position: "absolute", width: "25px", height: "25px", transformOrigin: "50% 50%" });
    const num = mk("span", "", badge); css(num, { position: "absolute", left: "0", top: "-1px", width: "25px", textAlign: "center", font: "20px/27px FredokaLocal, Fredoka, sans-serif", color: "#000" });
    const arrow = document.createElementNS(NS, "svg"); arrow.setAttribute("viewBox", "-12.5 -12.5 25 25");
    css(arrow, { position: "absolute", left: "0", top: "0", width: "25px", height: "25px", display: "none" });
    const ap = document.createElementNS(NS, "path"); ap.setAttribute("d", ARROWS[i]); ap.setAttribute("fill", "#000"); arrow.appendChild(ap); badge.appendChild(arrow);
    num.textContent = String(i);
    cards.push({ i, e: c, sq, held, gun, badge, num, arrow, faceKey: "" });
  }
  const measure = document.createElement("canvas").getContext("2d");
  let S = null;
  function fresh() {
    S = {
      on: false, introAt: -100, heldIdx: 1, prevHeld: 1, selAt: -9, nameAt: -9, prevName: null,
      slots: {
        1: { gun: "talon", title: "", tier: "Legendary", name: "Assassin's Talon" },
        2: { gun: "pistol", title: "", tier: "Uncommon", name: "Ink Pistol" },
        3: { gun: "shotgun", title: "", tier: "Rare", name: "Pump Shotgun" },
      },
      size: { 1: 125, 2: 100, 3: 100 }, vel: { 1: 0, 2: 0, 3: 0 }, heldA: { 1: 1, 2: 0, 3: 0 },
      reloadAt: -9, reloadDur: 1.6, refuse: { slot: 0, at: -9 }, flip: { slot: 0, at: -9, next: null, swapped: true },
      pad: false, padAt: -9,
    };
  }
  fresh();
  function setFace(card, slot, force) {
    const key = `${slot.tier}|${slot.title}|${slot.gun}`;
    if (!force && key === card.faceKey) return;
    card.faceKey = key;
    card.sq.innerHTML = faceSVG("sq", slot.tier, slot.title);
    card.held.innerHTML = faceSVG("held", slot.tier, slot.title);
    card.gun.src = `art/w/gun_${slot.gun}.png`;
    card.sqParts = { sweep: card.sq.querySelector(".sweep"), flash: card.sq.querySelector(".flash"), band: card.sq.querySelector(".bandfill") };
    card.heldParts = { sweep: card.held.querySelector(".sweep"), flash: card.held.querySelector(".flash"), band: card.held.querySelector(".bandfill") };
  }
  const A = {
    show(introAt) { S.on = true; S.introAt = introAt; },
    select(t, i) { if (i === S.heldIdx) return; S.prevHeld = S.heldIdx; S.heldIdx = i; S.selAt = t; S.prevName = S.slots[S.prevHeld].name ? { ...S.slots[S.prevHeld] } : null; S.nameAt = t; },
    reload(t, dur) { S.reloadAt = t; if (dur) S.reloadDur = dur; },
    refuse(t, i) { S.refuse = { slot: i, at: t }; },
    loadout(t, i, next) { S.flip = { slot: i, at: t, next, swapped: false }; },
    pad(t, on) { S.pad = on; S.padAt = t; },
  };
  function step(dt) {
    for (let i = 1; i <= 3; i++) {
      const target = i === S.heldIdx ? 125 : 100;
      [S.size[i], S.vel[i]] = springStep(S.size[i], S.vel[i], target, dt);
      S.heldA[i] = clamp(S.heldA[i] + (i === S.heldIdx ? 1 : -1) * dt / 0.12, 0, 1);
    }
  }
  function render(t) {
    root.style.display = S.on ? "" : "none";
    if (!S.on) return;
    const it = t - S.introAt;
    // layout from the fixed right edge (live rule), 20 px apart, bottoms on one line
    let x = RIGHT;
    const box = {};
    for (let i = 3; i >= 1; i--) { const w = S.size[i]; box[i] = { x: x - w, w }; x -= w + GAP; }
    for (const card of cards) {
      const i = card.i, slot = S.slots[i];
      // W5: the flip swaps the face at its half way point
      const fl = S.flip.slot === i ? t - S.flip.at : 99;
      if (S.flip.slot === i && !S.flip.swapped && fl >= 0.15) { S.slots[i] = S.flip.next; S.flip.swapped = true; }
      setFace(card, S.slots[i]);
      const b = box[i], w = b.w, a = S.heldA[i];
      // W1: rise 36 px and pop in, left to right; the held frame snaps on as it lands
      const ci = it - (i - 1) * 0.07;
      const intro = pop(ci, 0.28, 0, 1.12), rise = ci <= 0 ? 36 : 36 * (1 - outCubic(u01(ci, 0.28)));
      // W2: the selection pop; W4: the end-of-reload pop; W5: the flip and its pop; W6: the refused shake
      const st = t - S.selAt, isNew = i === S.heldIdx;
      let s = intro * (isNew ? bump(st, 0.25, 1.06) : 1);
      const rt = t - S.reloadAt, reloadEnd = rt - S.reloadDur;
      if (isNew && S.reloadAt > 0) s *= bump(reloadEnd, 0.2, 1.04);
      const flipX = fl >= 0 && fl < 0.3 ? Math.abs(Math.cos(Math.PI * fl / 0.3)) : 1;
      if (fl >= 0.3) s *= bump(fl - 0.3, 0.25, 1.08);
      const rf = S.refuse.slot === i ? t - S.refuse.at : 99;
      const dx = shake(rf, 0.3, 3);
      css(card.e, { left: b.x + "px", top: (BOTTOM - w) + "px", width: w + "px", height: w + "px", opacity: ci <= 0 ? 0 : 1,
        transform: `translate(${dx.toFixed(2)}px, ${rise.toFixed(2)}px) scale(${(s * Math.max(flipX, 0.02)).toFixed(4)}, ${s.toFixed(4)})` });
      // faces: the square one fades into the framed, tilted one (the frame unfolds from x0.92)
      card.sq.style.opacity = (1 - a).toFixed(3);
      const snap = isNew && it < 0.6 ? pop(ci - 0.12, 0.25, 0.9, 1.04) : 1;
      card.held.style.opacity = a.toFixed(3);
      card.held.style.transform = `scale(${(lerp(0.92, 1, a) * snap).toFixed(4)})`;
      // the gun: as drawn on the panel; it hops +8 deg / 6 px on selection and dips 3 px while reloading
      // live 2026-10-19/20: bigger guns lying along the card's diagonal (GunSquare / GunHeld), idle guns 50 % see-through
      const ratio = card.gun.naturalWidth && card.gun.naturalHeight ? card.gun.naturalWidth / card.gun.naturalHeight : 1.1;
      const gw = lerp(1.18, 1.22, a) * w, gh = gw / ratio;
      const gx = lerp(0.5, 0.512, a) * w - gw / 2, gy = lerp(0.42, 0.43, a) * w - gh / 2;
      const hop = isNew && st >= 0 && st < 0.3 ? 1 - outBack(st / 0.3, 1.6) : 0;
      const reloading = isNew && rt >= 0 && rt < S.reloadDur;
      const dip = reloading ? 3 * outCubic(u01(rt, 0.2)) : isNew && reloadEnd >= 0 && reloadEnd < 0.25 ? 3 * (1 - outBack(reloadEnd / 0.25, 2)) : 0;
      css(card.gun, { left: gx + "px", top: gy + "px", width: gw + "px", height: gh + "px", opacity: lerp(0.5, 1, a).toFixed(3),
        transform: `translateY(${(-6 * hop + dip).toFixed(2)}px) rotate(${(-8 + 8 * hop).toFixed(2)}deg)` });
      // the badge: at the face's top-right; sinks and pops on its key; flips to the d-pad arrow on a gamepad
      const by = lerp(-12.6, -8.25 * w / 125, a);
      const sink = isNew && st >= 0 && st < 0.04 ? 2 : 0;
      const bs = (ci <= 0.1 ? 0 : pop(ci - 0.1, 0.25, 0, 1.2)) * (isNew ? bump(st - 0.04, 0.25, 1.2) : 1);
      const pf = t - S.padAt, flipping = pf >= 0 && pf < 0.22;
      const showPad = S.pad ? (!flipping || pf >= 0.11) : (flipping && pf < 0.11);
      const bflip = flipping ? Math.abs(Math.cos(Math.PI * pf / 0.22)) : 1;
      // the badge sits at x 87.5 of a 100 card / 109.2 of the 125 frame
      css(card.badge, { left: (lerp(87.5 / 100, 109.2 / 125, a) * w).toFixed(2) + "px", top: (by + sink).toFixed(2) + "px",
        transform: `scale(${bs.toFixed(4)}, ${(bs * Math.max(bflip, 0.02)).toFixed(4)})` });
      card.num.style.display = showPad ? "none" : ""; card.arrow.style.display = showPad ? "" : "none";
      const kf = card.badge.querySelector(".kflash"); kf.setAttribute("opacity", (rf > 0 && rf < 0.35 ? 0.8 * (1 - rf / 0.35) : 0).toFixed(3));
      // effects on both faces: the selection shine, W8 the rarity sheen, W6 the red flash, W4 the band fill
      const tier = S.slots[i].tier, sheenTier = tier === "Epic" || tier === "Legendary";
      const sh = isNew && st >= 0 && st < 0.35 ? st / 0.35 : null;
      const sp = sheenTier && it > 1 ? ((t + i * 0.9) % 3) / 0.6 : 2;
      const sweepU = sh != null ? sh : sp < 1 ? sp : null;
      for (const parts of [card.sqParts, card.heldParts]) {
        const span = parts === card.heldParts ? 125 : 100;
        if (sweepU != null) { parts.sweep.setAttribute("x", (lerp(-40, span + 40, sweepU) + 0.33 * span).toFixed(2)); parts.sweep.setAttribute("opacity", (sh != null ? 1 : 0.55).toFixed(2)); }
        else parts.sweep.setAttribute("opacity", "0");
        parts.flash.setAttribute("opacity", (rf > 0 && rf < 0.35 ? 0.55 * (1 - rf / 0.35) : 0).toFixed(3));
        if (isNew && rt >= 0 && rt < S.reloadDur + 0.2) {
          const done = rt >= S.reloadDur;
          parts.band.setAttribute("width", ((done ? 1 : rt / S.reloadDur) * span).toFixed(2));
          parts.band.setAttribute("opacity", (done ? 1 - (rt - S.reloadDur) / 0.2 : 1).toFixed(3));
        } else parts.band.setAttribute("width", "0");
      }
    }
    // the name: right-aligned 8 px left of slot 1; the old name drops and fades, the new one stamps in, the glow sweeps
    const left1 = box[1].x;
    css(nameE, { left: (left1 - NAME_GAP - 420) + "px" });
    const nt = t - S.nameAt;
    const ni = it - 0.42; // W1: the name lands after the cards
    const showing = S.slots[S.heldIdx];
    let label = showing, stamp = 1, alpha = 1, drop = 0, sweep = 1;
    if (nt >= 0 && nt < 0.08 && S.prevName) { label = S.prevName; alpha = 1 - nt / 0.08; drop = 8 * nt / 0.08; }
    else if (nt >= 0.08 && nt < 0.5) { const u = nt - 0.08; stamp = u < 0.18 ? lerp(1.25, 1, outCubic(u / 0.18)) : 1; alpha = Math.min(1, u / 0.05); sweep = outCubic(u01(u, 0.3)); }
    if (ni < 0.2) { stamp = ni <= 0 ? 1.5 : lerp(1.5, 1, outCubic(ni / 0.2)); alpha = ni <= 0 ? 0 : Math.min(1, ni / 0.08); sweep = outCubic(u01(ni, 0.3)); }
    const g = NAME_TIERS[label.tier];
    const drift = sheenTier(label.tier) && it > 1 ? (t * 12) % 200 : 0;
    nameFill.style.backgroundImage = `linear-gradient(90deg, ${g[0]}, ${g[1]} 25%, ${g[2]} 50%, ${g[1]} 75%, ${g[0]})`;
    nameFill.style.backgroundPosition = `${drift.toFixed(1)}% 0`;
    for (const sEl of [nameOut, nameFill]) { sEl.textContent = label.name; sEl.style.transform = `translateY(${drop.toFixed(2)}px) scale(${stamp.toFixed(4)})`; sEl.style.opacity = alpha.toFixed(3); }
    measure.font = "23.7px FredokaLocal";
    const textW = measure.measureText(label.name).width;
    css(glowE, { width: Math.max(0, textW + 32) + "px", right: "-16px", background: `linear-gradient(90deg, ${g[0]}, ${g[1]} 50%, ${g[2]})`, opacity: (alpha * 0.8).toFixed(3),
      clipPath: `inset(0 0 0 ${((1 - sweep) * 100).toFixed(1)}%)` });
  }
  function sheenTier(t) { return t === "Epic" || t === "Legendary"; }
  return { A, step, render, reset() { fresh(); for (const c of cards) c.faceKey = ""; root.style.display = "none"; } };
}
