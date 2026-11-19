// (copied from reference/party_invite_plan/preview/pu.js on 2026-11-18 for today's lobby + helpers; unchanged below)
// (copied from reference/party_ui/preview/partyui.js on 2026-11-11 for its helpers: N, T, TB, shape, ink, device, avatar)
// PartyUI preview engine (roblox-ui-motion-plan, 2026-11-08). Draws the user's Figma "PartyUI" (Splatoon UI › InkShot,
// GROUP 1761:1812) from its own shapes (SVG paths exported from Figma) in Roblox's FredokaOne, plus today's live lobby
// (PLAY 1727:38, the party squares, the Leaderboard 1443:69 at PlayersSize 1.3, the Matching Bar 1528:1946) and the new
// party-invite notification under the leaderboard. Every motion of PLAN.md §5 (M#) and every ink splat (I#) is a call on
// the returned ui that schedules itself with K.at; the numbers are the plan's numbers. Switches: PU.FX.
(() => {
  const PU = (window.PU = {});
  const FS = 1.155; // Figma Fredoka -> Roblox FredokaOne size (the importer's factor)
  const C = (PU.C = {
    panel: "rgba(10,10,10,.95)", panelHex: "#0a0a0a", tabOff: "rgba(0,0,0,.35)", card: "rgba(58,63,64,.72)", tag: "rgba(5,5,5,.95)",
    white: "#ffffff", red: "#ff3d5e", green: "#49f365", crown: "#ffd21f", grey: "#8c8c8c", user: "#7e8485", tabOffText: "#5b5b5b",
    search: "#8a8a8a", lb: "rgba(18,20,24,.95)", ink: "#141418", greyTag: "#55595e", lime: "#b2f02c",
  });
  PU.FX = { ink: true, blur: true, inkSize: 1, wipe: true };
  // pad / key hints (PLAN §6; set from the code map's free keys)
  PU.KEYS = { party: "P", accept: "J", decline: "N", padAccept: "Y" }; // code map §7.2: J / N / Y free in the lobby; P only acts in matches

  // ---------- shapes exported from Figma (SVG_STRING path data, read 2026-11-08) ----------
  const P = (PU.P = {
    header: { vb: [462, 50], d: "M1.91306 0L35.3523 0.993085L68.7916 0.176906L102.231 0.2734L135.67 1.03329L169.109 0.599067L202.549 1.4836L236.001 0.908652L269.44 0.924735L302.88 1.0936L336.319 1.05741L369.758 0.611129L403.198 0.977002L436.637 1.08958L458.921 0.788035L461.62 11.0486L460.742 21.3091L459.353 31.5696L462 41.8342L458.506 49.0753L425.067 49.0954L391.627 49.7025L358.188 49.7708L324.749 49.5014L291.297 50L257.857 49.3929L224.418 49.8673L190.979 48.6652L157.539 49.0471L124.1 48.5807L90.6608 48.8662L57.2084 48.9265L23.7691 48.9345L4.21922 49.3326L3.05304 39.0721L2.24064 28.8075L2.69925 18.547L0 8.28643L1.91306 0Z" },
    count: { vb: [128, 30], d: "M0.530026 0L9.79459 0.595851L19.0592 0.106143L28.3237 0.16404L37.5883 0.619974L46.8528 0.35944L56.1174 0.890158L65.3856 0.545191L74.6502 0.554841L83.9147 0.65616L93.1793 0.634448L102.444 0.366677L111.708 0.586201L120.973 0.653747L127.147 0.472821L127.895 6.62914L127.651 12.7855L127.267 18.9418L128 25.1005L127.032 29.4452L117.767 29.4572L108.503 29.8215L99.2383 29.8625L89.9737 29.7009L80.7055 30L71.441 29.6357L62.1764 29.9204L52.9118 29.1991L43.6473 29.4283L34.3827 29.1484L25.1181 29.3197L15.85 29.3559L6.58539 29.3607L1.16896 29.5995L0.845863 23.4432L0.620784 17.2845L0.747845 11.1282L0 4.97186L0.530026 0Z" },
    label: { vb: [220, 35], d: "M0.910982 0L16.8344 0.695159L32.7579 0.123834L48.6814 0.19138L64.6049 0.723303L80.5283 0.419347L96.4518 1.03852L112.381 0.636057L128.305 0.647314L144.228 0.765519L160.152 0.74019L176.075 0.42779L191.999 0.683902L207.922 0.762705L218.534 0.551624L219.819 7.734L219.401 14.9164L218.74 22.0987L220 29.2839L218.336 34.3527L202.413 34.3668L186.489 34.7917L170.566 34.8396L154.642 34.651L138.713 35L122.789 34.575L106.866 34.9071L90.9422 34.0656L75.0188 34.333L59.0953 34.0065L43.1718 34.2063L27.2421 34.2486L11.3186 34.2542L2.00915 34.5328L1.45383 27.3504L1.06697 20.1652L1.28536 12.9829L0 5.8005L0.910982 0Z" },
    tab: { vb: [115, 50], d: "M0.476195 0L8.79983 0.993085L17.1235 0.176906L25.4471 0.2734L33.7707 1.03329L42.0943 0.599067L50.418 1.4836L58.7449 0.908652L67.0685 0.924735L75.3921 1.0936L83.7158 1.05741L92.0394 0.611129L100.363 0.977002L108.687 1.08958L114.234 0.788035L114.905 11.0486L114.687 21.3091L114.341 31.5696L115 41.8342L114.13 49.0753L105.807 49.0954L97.483 49.7025L89.1594 49.7708L80.8358 49.5014L72.5089 50L64.1852 49.3929L55.8616 49.8673L47.538 48.6652L39.2143 49.0471L30.8907 48.5807L22.5671 48.8662L14.2402 48.9265L5.91656 48.9345L1.05024 49.3326L0.759955 39.0721L0.557735 28.8075L0.671892 18.547L0 8.28643L0.476195 0Z" },
    search: { vb: [400, 50], d: "M1.65633 0L30.6081 0.993085L59.5598 0.176906L88.5116 0.2734L117.463 1.03329L146.415 0.599067L175.367 1.4836L204.33 0.908652L233.282 0.924735L262.233 1.0936L291.185 1.05741L320.137 0.611129L349.089 0.977002L378.041 1.08958L397.334 0.788035L399.671 11.0486L398.911 21.3091L397.708 31.5696L400 41.8342L396.975 49.0753L368.023 49.0954L339.071 49.7025L310.12 49.7708L281.168 49.5014L252.205 50L223.253 49.3929L194.301 49.8673L165.349 48.6652L136.398 49.0471L107.446 48.5807L78.4942 48.8662L49.5311 48.9265L20.5793 48.9345L3.653 49.3326L2.64332 39.0721L1.93995 28.8075L2.33701 18.547L0 8.28643L1.65633 0Z" },
    back: { vb: [265.3, 83.5], d: "M1.09854 0L20.3004 1.65793L39.5022 0.29534L58.7041 0.456435L77.9059 1.72506L97.1078 1.00013L116.31 2.47683L135.519 1.51698L154.721 1.54382L173.923 1.82574L193.125 1.76533L212.326 1.02027L231.528 1.63108L250.73 1.81903L263.526 1.31561L265.076 18.4454L264.572 35.5751L263.775 52.7048L265.294 69.8413L263.288 81.9301L244.086 81.9637L224.884 82.9772L205.682 83.0913L186.481 82.6416L167.271 83.4739L148.069 82.4604L128.868 83.2524L109.666 81.2455L90.4639 81.8831L71.262 81.1045L52.0602 81.5811L32.8508 81.6818L13.649 81.6952L2.4228 82.3597L1.75315 65.23L1.28664 48.0935L1.54999 30.9638L0 13.834L1.09854 0Z" },
    // leaderboard bars (Leaderboard 1443:69): the bar sits at `box` inside its viewBox (a 1.92 px shadow margin)
    lbRow: { vb: [264, 42], box: [3.84, 1.92, 256, 34], d: "M12.2208 1.91992H259.84V35.9199H3.83984L7.9759 18.9831L12.2208 1.91992Z" },
    lbHead: { vb: [264, 42], box: [3.84, 1.92, 256, 34], d: "M3.83984 1.91992H259.84L255.486 18.9831L259.84 35.9199H3.84154L8.19528 18.9831L3.83984 1.91992Z" },
    lbYou: { vb: [342, 44], box: [3.84, 1.92, 334, 36], d: "M12.2116 1.91992H337.84V37.9199H3.83984L7.97135 19.9199L10.0915 10.9199L12.2116 1.91992Z" },
    crown: { vb: [19.6, 13.07], d: "M0 3.266L4.899 7.3485L9.798 0L14.697 7.3485L19.596 3.266L17.963 13.064L1.633 13.064L0 3.266Z" },
    tagPoly: [[0, 0], [184.17, 0], [197.23, 26.12], [0, 26.12]],
  });

  // ---------- small DOM + tween helpers ----------
  const f2 = (v) => Math.round(v * 100) / 100;
  // a placed element with tweened offset (dx, dy), scale s, alpha a, rotation r
  const N = (PU.N = (parent, x, y, w, h, o = {}) => {
    const e = K.h(o.tag || "div", "pu-abs" + (o.cls ? " " + o.cls : ""), parent, o.html);
    K.box(e, x, y, w, h);
    const n = { e, x, y, w, h, dx: K.val(o.dx || 0), dy: K.val(o.dy || 0), s: K.val(o.s == null ? 1 : o.s), a: K.val(o.a == null ? 1 : o.a), r: K.val(0) };
    if (o.origin) e.style.transformOrigin = o.origin;
    if (o.z != null) e.style.zIndex = o.z;
    let shown = true;
    K.onRender(() => {
      const a = n.a.v;
      if (a < 0.003) { if (shown) { e.style.display = "none"; shown = false; } return; }
      if (!shown) { e.style.display = ""; shown = true; }
      e.style.opacity = a > 0.999 ? "1" : a.toFixed(3);
      let tf = `translate(${f2(n.dx.v)}px,${f2(n.dy.v)}px)`;
      if (Math.abs(n.s.v - 1) > 1e-4) tf += ` scale(${n.s.v.toFixed(4)})`;
      if (n.r.v) tf += ` rotate(${n.r.v.toFixed(2)}deg)`;
      e.style.transform = tf;
    });
    n.move = (x2, y2) => { n.x = x2; n.y = y2; e.style.left = x2 + "px"; e.style.top = y2 + "px"; };
    return n;
  });
  const svgShape = (PU.shape = (parent, key, x, y, w, h, fill, o = {}) => {
    const p = P[key];
    let bx = x, by = y, bw = w, bh = h;
    if (p.box) { const sx = w / p.box[2], sy = h / p.box[3]; bx = x - p.box[0] * sx; by = y - p.box[1] * sy; bw = p.vb[0] * sx; bh = p.vb[1] * sy; }
    const n = N(parent, bx, by, bw, bh, { ...o, cls: "pu-svg" });
    n.e.innerHTML = `<svg viewBox="0 0 ${p.vb[0]} ${p.vb[1]}" preserveAspectRatio="none"><path d="${p.d}" fill="${fill}"/></svg>`;
    n.path = n.e.querySelector("path");
    if (o.shadow) n.e.style.filter = o.shadow;
    return n;
  });
  // text: Figma box top-left (x, y), Figma size `size` -> FredokaOne at size*FS (o.raw: size is already px)
  const T = (PU.T = (parent, txt, x, y, size, color, o = {}) => {
    const fs = o.raw ? size : size * FS;
    const n = N(parent, x, y - (o.raw ? 0 : 0.105 * fs), null, null, o);
    n.e.className = "pu-abs pu-t" + (o.cls ? " " + o.cls : "");
    n.e.style.fontSize = f2(fs) + "px"; n.e.style.color = color; n.e.textContent = txt;
    if (o.shadow) n.e.style.textShadow = o.shadow;
    if (o.stroke) { n.e.style.webkitTextStroke = o.stroke; n.e.style.paintOrder = "stroke fill"; }
    return n;
  });
  // text centred in a box (x, y, w, h)
  const TB = (PU.TB = (parent, txt, x, y, w, h, size, color, o = {}) => {
    const fs = o.raw ? size : size * FS;
    const n = N(parent, x, y, w, h, o);
    n.e.className = "pu-abs pu-t";
    Object.assign(n.e.style, { display: "flex", alignItems: "center", justifyContent: o.left ? "flex-start" : o.right ? "flex-end" : "center", fontSize: f2(fs) + "px", color, paddingTop: f2(fs * 0.06) + "px" });
    const sp = K.h("span", "", n.e); sp.textContent = txt; n.sp = sp;
    // FitLine: a label that would spill past its box shrinks to fit it (Roblox: the UiScale FitLine the lobby already uses)
    if (o.fit !== false && w) {
      let done = false; const pad = o.pad == null ? Math.min(w * 0.06, 12) : o.pad;
      K.onRender(() => { if (done || document.fonts.status !== "loaded") return; const sw = sp.offsetWidth; if (sw > 0) { done = true; const room = w - 2 * pad - (o.reserve || 0); if (sw > room) n.e.style.fontSize = f2((fs * room) / sw) + "px"; } });
    }
    if (o.shadow) n.e.style.textShadow = o.shadow;
    return n;
  });

  // ---------- avatars (placeholder blocky headshots; the live game uses rbxthumb:// AvatarHeadShot 150) ----------
  const shade = (hex, k) => { const c = hex.replace("#", ""); const v = [0, 2, 4].map((i) => Math.max(0, Math.min(255, Math.round(parseInt(c.slice(i, i + 2), 16) * k)))); return "#" + v.map((x) => x.toString(16).padStart(2, "0")).join(""); };
  PU.avatarSVG = (a) => {
    const hair = {
      cap: `<path d="M24 36 C24 14 76 14 76 36 L76 31 L24 31 Z" fill="${a.hc}"/><rect x="18" y="29" width="46" height="8" rx="4" fill="${shade(a.hc, 0.8)}"/>`,
      spiky: `<path d="M24 38 L26 18 L34 26 L39 11 L47 23 L54 9 L60 23 L68 13 L70 26 L77 21 L76 38 Z" fill="${a.hc}"/>`,
      bob: `<path d="M23 54 L23 31 C23 13 77 13 77 31 L77 54 L70 54 L70 33 L30 33 L30 54 Z" fill="${a.hc}"/>`,
      beanie: `<path d="M24 36 C24 13 76 13 76 36 Z" fill="${a.hc}"/><rect x="23" y="31" width="54" height="8" rx="3" fill="${shade(a.hc, 0.78)}"/><circle cx="50" cy="12" r="5.5" fill="${shade(a.hc, 1.2)}"/>`,
      buzz: `<rect x="27" y="21" width="46" height="11" rx="9" fill="${a.hc}"/>`,
      long: `<path d="M22 66 L22 30 C22 12 78 12 78 30 L78 66 L71 66 L71 33 L29 33 L29 66 Z" fill="${a.hc}"/>`,
      horns: `<rect x="27" y="21" width="46" height="9" rx="6" fill="${a.hc}"/><path d="M28 24 L22 8 L36 20 Z" fill="${shade(a.hc, 1.3)}"/><path d="M72 24 L78 8 L64 20 Z" fill="${shade(a.hc, 1.3)}"/>`,
      none: "",
    }[a.hair || "none"];
    const extra = a.ex === "glasses" ? `<rect x="33" y="38" width="14" height="11" rx="3" fill="none" stroke="#111" stroke-width="2.6"/><rect x="53" y="38" width="14" height="11" rx="3" fill="none" stroke="#111" stroke-width="2.6"/><path d="M47 42 L53 42" stroke="#111" stroke-width="2.4"/>`
      : a.ex === "shades" ? `<rect x="32" y="38" width="15" height="9" rx="2" fill="#111"/><rect x="53" y="38" width="15" height="9" rx="2" fill="#111"/><path d="M47 41 L53 41" stroke="#111" stroke-width="2.4"/>` : "";
    const eyes = a.ex === "shades" ? "" : `<rect x="38" y="40" width="5.5" height="8.5" rx="2.7" fill="#1b1b1b"/><rect x="56.5" y="40" width="5.5" height="8.5" rx="2.7" fill="#1b1b1b"/>`;
    return `<svg viewBox="0 0 100 100"><rect width="100" height="100" fill="${a.bg}"/><circle cx="50" cy="36" r="44" fill="#fff" opacity=".09"/>` +
      `<path d="M12 100 C12 79 26 73 50 73 C74 73 88 79 88 100 Z" fill="${a.sh}"/><rect x="42" y="63" width="16" height="13" fill="${shade(a.sk, 0.85)}"/>` +
      `<rect x="27" y="21" width="46" height="46" rx="11" fill="${a.sk}"/>${hair}${eyes}${extra}` +
      `<path d="M41 55 Q50 62 59 55" stroke="#1b1b1b" stroke-width="3" fill="none" stroke-linecap="round"/></svg>`;
  };
  const avatar = (PU.avatar = (parent, a, x, y, w, h, o = {}) => {
    const n = N(parent, x, y, w, h, o);
    n.e.className = "pu-abs pu-av";
    n.e.innerHTML = PU.avatarSVG(a);
    // the stroke is drawn over the picture with an overlay ring (inset shadows sit under children)
    const ring = K.h("div", "pu-abs", n.e); Object.assign(ring.style, { inset: "0", borderRadius: "50%", boxShadow: `inset 0 0 0 ${f2(o.sw || 2.6)}px rgba(0,0,0,.7)` });
    if (o.radius != null) { n.e.style.borderRadius = o.radius; ring.style.borderRadius = o.radius; }
    return n;
  });

  // ---------- people (made-up demo players; the live list is real data) ----------
  const A = (bg, sk, hair, hc, sh, ex) => ({ bg, sk, hair, hc, sh, ex });
  PU.ME = { id: "me", name: "Liam", user: "LiamBorn", av: A("#3a6ea5", "#f1c08f", "cap", "#e8473a", "#2b2d38") };
  PU.PEOPLE = [
    { id: "ink", name: "InkDasher", user: "InkDasher_YT", friend: 1, where: "here", wins: 14, av: A("#7a3fb8", "#f6d36b", "spiky", "#2a2a2a", "#e94f9a") },
    { id: "sq", name: "SquidKid_7", user: "SquidKid_7", friend: 1, where: "here", wins: 12, av: A("#1f8a70", "#c98c5c", "beanie", "#ffb02e", "#24324a") },
    { id: "sp", name: "SplatQueen", user: "SplatQueen", friend: 1, where: "here", wins: 8, av: A("#c2366b", "#f3c9a1", "long", "#5b2c1a", "#ffffff") },
    { id: "nova", name: "NovaBlast", user: "NovaBlast2012", friend: 1, where: "here", wins: 6, av: A("#24395c", "#8d5a3b", "buzz", "#151515", "#3dd6c5", "shades") },
    { id: "zap", name: "ZapZap", user: "ZapZapZoe", friend: 1, where: "here", wins: 5, av: A("#d98a1f", "#f6d36b", "bob", "#7b3fbf", "#1e1e28") },
    { id: "kel", name: "Kelpie", user: "KelpieKid", friend: 1, where: "match", wins: 3, av: A("#2d6b3f", "#e2a978", "cap", "#2d7be8", "#f1f1f1") },
    { id: "tid", name: "TidalWave", user: "TidalWave88", friend: 1, where: "here", wins: 4, av: A("#1b6fb3", "#f1c08f", "none", "#000", "#ff8a3d", "glasses") },
    { id: "il", name: "Inkling42", user: "Inkling42", friend: 1, where: "here", wins: 9, av: A("#b8402f", "#f6d36b", "horns", "#f4f4f4", "#3b3b46") },
    { id: "man", name: "Mango", user: "MangoMadness", friend: 1, where: "roblox", wins: 0, av: A("#e3a21a", "#c98c5c", "spiky", "#ff6a00", "#2a2a2a") },
    { id: "moss", name: "Moss", user: "MossyMoss", friend: 1, where: "match", wins: 2, av: A("#4f6b2a", "#f3c9a1", "beanie", "#3d7a2a", "#c9c9c9") },
    { id: "bolt", name: "BoltBuddy", user: "BoltBuddy", friend: 1, where: "roblox", wins: 0, av: A("#3c3f8f", "#f6d36b", "buzz", "#ffd21f", "#d6d6ff") },
    { id: "peb", name: "Pebble", user: "PebbleTheGreat", friend: 1, where: "roblox", wins: 0, av: A("#6b6b74", "#8d5a3b", "bob", "#1d1d1d", "#ff3d5e") },
    // others in this lobby server (the ALL tab)
    { id: "turf", name: "TurfLord", user: "TurfLord99", where: "here", wins: 9, av: A("#4c2a85", "#c98c5c", "cap", "#111", "#ffd21f") },
    { id: "glim", name: "Glimmer", user: "GlimmerGG", where: "here", wins: 7, av: A("#c94ca4", "#f1c08f", "long", "#f4e04d", "#20202a") },
    { id: "roll", name: "RollerRiot", user: "RollerRiot", where: "here", wins: 7, av: A("#2a7ab8", "#f6d36b", "none", "#000", "#e94b3c", "shades") },
    { id: "brine", name: "Brine", user: "BrineTime", where: "here", wins: 6, av: A("#1f5f5b", "#e2a978", "spiky", "#3ad1c4", "#2b2d38") },
    { id: "cos", name: "Cosmo", user: "CosmoChroma", where: "here", wins: 5, av: A("#38207a", "#8d5a3b", "buzz", "#151515", "#b2f02c") },
    { id: "dew", name: "Dew", user: "DewDrop_7", where: "here", wins: 4, av: A("#3a8f3f", "#f3c9a1", "bob", "#a35a2a", "#f4f4f4") },
    { id: "spr", name: "Spritz", user: "SpritzBlitz", where: "here", wins: 4, av: A("#d45a2a", "#f6d36b", "beanie", "#20a4f3", "#24324a") },
    { id: "pix", name: "Pixel", user: "PixelPuddle", where: "here", wins: 3, av: A("#5a5a6e", "#f1c08f", "cap", "#b2f02c", "#3a3a48", "glasses") },
    { id: "gloop", name: "Gloop", user: "GloopGang", where: "here", wins: 3, av: A("#7f2f9e", "#c98c5c", "horns", "#ff3d5e", "#1e1e28") },
    { id: "rush", name: "Rush", user: "RushRiptide", where: "here", wins: 2, av: A("#b8402f", "#f3c9a1", "spiky", "#f4f4f4", "#2a6fb3") },
    { id: "sor", name: "Sorbet", user: "SorbetSplash", where: "here", wins: 2, av: A("#e86fa1", "#f6d36b", "long", "#ffffff", "#7a3fb8") },
    { id: "fizz", name: "Fizz", user: "FizzyInk", where: "here", wins: 1, av: A("#2a9d8f", "#8d5a3b", "none", "#000", "#ffd21f") },
    { id: "mar", name: "Marlin", user: "MarlinMayhem", where: "here", wins: 1, av: A("#24395c", "#e2a978", "cap", "#ff8a3d", "#f1f1f1") },
  ];
  PU.person = (id) => (id === "me" ? PU.ME : PU.PEOPLE.find((p) => p.id === id));
  // the FRIENDS tab: friends here first, then friends in a match, then friends elsewhere on Roblox (PLAN §4)
  PU.list = (tab, exclude = []) => {
    const order = { here: 0, match: 1, roblox: 2 };
    const pool = PU.PEOPLE.filter((p) => !exclude.includes(p.id));
    if (tab === "friends") return pool.filter((p) => p.friend).sort((a, b) => order[a.where] - order[b.where]);
    return pool.filter((p) => p.where === "here").sort((a, b) => (b.friend || 0) - (a.friend || 0) || a.name.localeCompare(b.name));
  };

  // ---------- ink splat (the game's InkSplat art, tinted): land 0.12 s, hold 0.35 s, dry 0.42 s ----------
  let splatN = 0;
  const INK = (PU.ink = (parent, before, cx, cy, size, color, o = {}) => {
    if (!PU.FX.ink) return null;
    size *= PU.FX.inkSize;
    const n = N(parent, cx - size / 2, cy - size / 2, size, size, { s: 0.35, a: 0 });
    n.e.className = "pu-abs pu-splat";
    const img = `url(art/ink/splat${o.which || ((splatN++ % 5) + 1)}.webp)`;
    n.e.style.webkitMaskImage = img; n.e.style.maskImage = img; n.e.style.background = color;
    n.r.set(o.rot == null ? 0 : o.rot);
    if (before && before.parentNode === parent) parent.insertBefore(n.e, before);
    n.a.to(1, 50, "linear"); n.s.to(1, 120, "outBack");
    const hold = o.hold == null ? 350 : o.hold;
    n.a.to(0, 420, "inQuad", 120 + hold); n.s.to(0.9, 420, "inQuad", 120 + hold);
    return n;
  });
  // a bar's left-end splat (the user's rule, 11-04): ~10 % of the bar height in, mid-height, 1.45 x its height, behind it
  PU.inkLeft = (parent, before, x, y, h, color, o = {}) => INK(parent, before, x + 0.1 * h, y + h / 2, 1.45 * h, color, o);

  // ---------- device frames for the phone / tablet / ultrawide demos (from FinalSettings' FS.device) ----------
  PU.device = (stage, kind, label) => {
    const spec = {
      pc: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      tv: { W: 1920, H: 1080, x: 0, y: 0, dw: 1920, dh: 1080 },
      phone: { W: 1097, H: 507, dw: 1730, dh: 800, r: 70, b: 22 },
      tablet: { W: 1067, H: 800, dw: 1160, dh: 870, r: 46, b: 26 },
      ultrawide: { W: 2520, H: 1080, dw: 1840, dh: 789, r: 16, b: 14 },
    }[kind];
    if (spec.x == null) { spec.x = (1920 - spec.dw) / 2; spec.y = (1080 - spec.dh) / 2 + (label ? -14 : 0); }
    if (kind !== "pc" && kind !== "tv") {
      const bd = N(stage, 0, 0, 1920, 1080); bd.e.style.background = "radial-gradient(circle at 50% 40%, #2b2f3a, #101116)";
      const fr = N(stage, spec.x - spec.b, spec.y - spec.b, spec.dw + 2 * spec.b, spec.dh + 2 * spec.b, { cls: "pu-device" }); fr.e.style.borderRadius = spec.r + "px";
      if (label) { const l = N(stage, spec.x, spec.y + spec.dh + spec.b + 16, spec.dw, 30, { cls: "pu-device-label" }); l.e.textContent = label; }
    }
    const el = K.h("div", "pu-abs", stage); K.box(el, spec.x, spec.y, spec.W, spec.H);
    const zoom = spec.dw / spec.W;
    el.style.transformOrigin = "0 0"; el.style.transform = `scale(${zoom}, ${spec.dh / spec.H})`; el.style.overflow = "hidden";
    if (kind === "phone" || kind === "tablet") el.style.borderRadius = (spec.r - spec.b) / zoom + "px";
    return { el, W: spec.W, H: spec.H, zoom, x: spec.x, y: spec.y };
  };
  // a K.centre that works for elements inside a scaled device frame (K.centre already reads real client rects)
  PU.at = (el) => () => K.centre(el.e || el);
})();
