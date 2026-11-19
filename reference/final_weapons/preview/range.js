// The Test Range preview (PLAN.md §5f): RG.build(parent, { W, H, item }) draws the separate area TEST takes the player to,
// in 3-D (three.js, window.THREE, loaded by record.html) and the range HUD over it in the FinalWeapons pieces (the dark jagged
// panel, the red ribbons, the red BACK shape as EXIT, the cyan name tag, a rarity chip). Like the rest of the preview it is a
// pure function of time: every event is scheduled with K.at and every frame is drawn from K.val tweens and (t - t0) in one
// K.onRender. Units are studs. The range is client-only (★ D19 route A): your avatar, dummies with 200 HP (a player's) and
// head / body hit zones, the gun's real numbers (BalanceConfig), the match's look (ink beam, red Ink hit numbers, goo burst).
(() => {
  const RG = (window.RG = {});
  const INK = "#34d3ee", INK2 = "#1a9fc0";
  RG.INK = INK;

  RG.build = (parent, opts = {}) => {
    const T3 = window.THREE, L = FW.lib, K2 = K;
    const W = opts.W || 1920, H = opts.H || 1080, it = opts.item || FW.DATA.tabs[0].items[3];
    const root = L.div(parent, "fw-abs", 0, 0, W, H); root.style.overflow = "hidden";
    root.style.background = "linear-gradient(180deg, #52b1ff 0%, #9fd8ff 46%, #e9f7ff 70%)";
    const cv = document.createElement("canvas"); cv.className = "fw-gl"; cv.width = W; cv.height = H; cv.style.width = W + "px"; cv.style.height = H + "px"; root.appendChild(cv);
    const R3 = new T3.WebGLRenderer({ canvas: cv, antialias: true, alpha: true, preserveDrawingBuffer: true });
    R3.setPixelRatio(1); R3.setSize(W, H, false); R3.shadowMap.enabled = true; R3.shadowMap.type = T3.PCFSoftShadowMap;
    const scene = new T3.Scene();
    scene.fog = new T3.Fog(0xdff2ff, 90, 230);
    const cam = new T3.PerspectiveCamera(60, W / H, 0.1, 600);
    scene.add(new T3.HemisphereLight(0xe8f4ff, 0x8a96a8, 1.35));
    const sun = new T3.DirectionalLight(0xffffff, 1.6); sun.position.set(18, 40, 16); sun.castShadow = true;
    sun.shadow.mapSize.set(2048, 2048); Object.assign(sun.shadow.camera, { left: -40, right: 40, top: 40, bottom: -90, near: 1, far: 140 }); sun.target.position.set(0, 0, -40);
    scene.add(sun, sun.target);
    const mat = (c, o = {}) => new T3.MeshStandardMaterial(Object.assign({ color: c, roughness: 0.75, metalness: 0.02 }, o));
    const box = (w, h, d, m, x = 0, y = 0, z = 0, cast = true) => { const b = new T3.Mesh(new T3.BoxGeometry(w, h, d), m); b.position.set(x, y, z); b.castShadow = cast; b.receiveShadow = true; return b; };
    const canvasTex = (w, h, draw) => { const c = document.createElement("canvas"); c.width = w; c.height = h; draw(c.getContext("2d"), w, h); const t = new T3.CanvasTexture(c); t.colorSpace = T3.SRGBColorSpace; t.anisotropy = 8; return t; };

    // ---------- the range: a 64 x 170 stud lane hall (sniper room: dummies at 12, 25, 50 studs; a strafing dummy at 35) ----------
    const floorTex = canvasTex(1024, 2720, (g, w, h) => {
      g.fillStyle = "#dfe5ee"; g.fillRect(0, 0, w, h);
      const s = 1024 / 64;   // px per stud
      g.strokeStyle = "#c6cedb"; g.lineWidth = 2;
      for (let x = 0; x <= 64; x += 4) { g.beginPath(); g.moveTo(x * s, 0); g.lineTo(x * s, h); g.stroke(); }
      for (let z = 0; z <= 170; z += 4) { g.beginPath(); g.moveTo(0, z * s); g.lineTo(w, z * s); g.stroke(); }
      // lane lines and distance marks (studs from the spawn pad at z = 0, which sits 10 studs into the hall)
      g.fillStyle = "#ffffff"; [-12, 12].forEach((lx) => g.fillRect((32 + lx) * s - 3, 0, 6, h - 12 * s));
      g.fillStyle = "#2fdd78"; g.font = "bold 150px FredokaOne, sans-serif"; g.textAlign = "center"; g.textBaseline = "middle";
      [[12, "12"], [25, "25"], [50, "50"], [100, "100"]].forEach(([d, l]) => { const y = (10 + d) * s; g.fillStyle = "#2fdd78"; g.fillRect(4 * s, y - 3, 56 * s, 6); g.save(); g.translate(58 * s, y - 70); g.fillText(l, 0, 0); g.restore(); });
      g.fillStyle = "#151515"; g.beginPath(); g.arc(32 * s, 10 * s, 3.4 * s, 0, Math.PI * 2); g.fill();
      g.strokeStyle = "#2fdd78"; g.lineWidth = 10; g.beginPath(); g.arc(32 * s, 10 * s, 3.4 * s, 0, Math.PI * 2); g.stroke();
    });
    const floor = new T3.Mesh(new T3.PlaneGeometry(64, 170), mat(0xffffff, { map: floorTex, roughness: 0.9 }));
    floor.rotation.x = -Math.PI / 2; floor.position.set(0, 0, -75); floor.receiveShadow = true; scene.add(floor);
    const wallM = mat(0xf4f6fa), trimM = mat(0x2fdd78), darkM = mat(0x151515);
    [-32, 32].forEach((x) => { scene.add(box(1, 12, 170, wallM, x, 6, -75, false)); scene.add(box(1.2, 1.2, 170, trimM, x * 0.985, 12, -75, false)); });
    // the back wall: your green with "TEST RANGE" and a halftone-ish band
    const backTex = canvasTex(2048, 512, (g, w, h) => { g.fillStyle = "#2fdd78"; g.fillRect(0, 0, w, h); g.fillStyle = "#26c46a"; for (let i = 0; i < 40; i++) for (let j = 0; j < 8; j++) { g.beginPath(); g.arc(30 + i * 52, 30 + j * 60, 6 + (j % 3), 0, 7); g.fill(); }
      g.fillStyle = "#ffffff"; g.font = "bold 230px FredokaOne, sans-serif"; g.textAlign = "center"; g.textBaseline = "middle"; g.fillText("TEST RANGE", w / 2, h / 2 + 10); });
    scene.add(box(64, 20, 1, mat(0xffffff, { map: backTex }), 0, 10, -160, false));
    // pillars + side cover crates (scale cues)
    [[-20, -30], [20, -30], [-20, -62], [20, -62], [-20, -98], [20, -98]].forEach(([x, z]) => scene.add(box(2.5, 9, 2.5, wallM, x, 4.5, z)));
    [[-24, -18, 4], [24, -40, 5], [-25, -75, 4], [26, -120, 6]].forEach(([x, z, s]) => { scene.add(box(s, s * 0.7, s, mat(0xc9a77c), x, s * 0.35, z)); });
    scene.add(box(10, 0.4, 3, mat(0xff3d5e), 0, 0.2, 5.5, false));   // the EXIT pad behind you (your BACK red)

    // ---------- the dummies: Roblox-style blocky figures, 200 HP, a target on the chest ----------
    const targetTex = canvasTex(256, 256, (g) => { g.fillStyle = "#e8ebf1"; g.fillRect(0, 0, 256, 256); [[100, "#ff3d5e"], [72, "#ffffff"], [44, "#ff3d5e"], [18, "#ffffff"]].forEach(([r, c]) => { g.fillStyle = c; g.beginPath(); g.arc(128, 128, r, 0, 7); g.fill(); }); });
    const faceTex = canvasTex(128, 128, (g) => { g.fillStyle = "#e8ebf1"; g.fillRect(0, 0, 128, 128); g.fillStyle = "#151515"; g.fillRect(36, 48, 14, 22); g.fillRect(78, 48, 14, 22); g.fillRect(44, 90, 40, 8); });
    const bodyM = mat(0xe8ebf1), limbM = mat(0xc9ced8);
    const dummies = [];
    function makeDummy(x, z, o = {}) {
      const gD = new T3.Group(); gD.position.set(x, 0, z);
      const body = new T3.Group(); gD.add(body);
      body.add(box(1, 2, 1, limbM, -0.5, 1, 0), box(1, 2, 1, limbM, 0.5, 1, 0));
      const torso = box(2, 2, 1, [bodyM, bodyM, bodyM, bodyM, mat(0xffffff, { map: targetTex }), bodyM], 0, 3, 0); body.add(torso);
      body.add(box(1, 2, 1, limbM, -1.5, 3, 0), box(1, 2, 1, limbM, 1.5, 3, 0));
      body.add(box(1.2, 1.2, 1.2, [bodyM, bodyM, bodyM, bodyM, mat(0xffffff, { map: faceTex }), bodyM], 0, 4.6, 0));
      const base = new T3.Mesh(new T3.CylinderGeometry(1.6, 1.8, 0.25, 24), darkM); base.position.y = 0.12; base.receiveShadow = true; gD.add(base);
      scene.add(gD);
      const d = { g: gD, body, x0: x, z0: z, hp: K2.val(200), alive: true, deadAt: -9, backAt: -9, flash: -9, strafe: o.strafe || 0, hits: [], total: 0, totalAt: -9, hitN: 0, decals: [] };
      dummies.push(d); return d;
    }
    const DUM = { near: makeDummy(-5, -12), mid: makeDummy(4, -25), mover: makeDummy(13, -35, { strafe: 5 }), far: makeDummy(-2, -50) };
    const dPos = (d, t) => { const x = d.x0 + (d.strafe ? d.strafe * Math.sin((t - 0) * 1.3) : 0); return new T3.Vector3(x, 0, d.z0); };
    RG.dummies = DUM;

    // ---------- you: the blocky avatar (as the try-out capture: pink top, white trousers) holding the tested gun ----------
    const skin = mat(0xf0c7a4), top = mat(0xff8cc4), pants = mat(0xf7f7f7), hair = mat(0x3b2a20);
    const me = new T3.Group(); scene.add(me);
    const legL = box(1, 2, 1, pants, -0.5, 1, 0), legR = box(1, 2, 1, pants, 0.5, 1, 0);
    me.add(legL, legR, box(2, 2, 1, top, 0, 3, 0), box(1.2, 1.2, 1.2, skin, 0, 4.6, 0), box(1.25, 0.45, 1.25, hair, 0, 5.1, 0.05));
    const armR = new T3.Group(); armR.position.set(1.5, 3.9, 0); me.add(armR); armR.add(box(1, 2, 1, skin, 0, -1, 0));
    const armL = new T3.Group(); armL.position.set(-1.5, 3.9, 0); me.add(armL); armL.add(box(1, 2, 1, skin, 0, -1, 0));
    // the Ink Sniper (Ivory set: dark body, ivory panels, long barrel, scope)
    const gun = new T3.Group(); armR.add(gun); gun.position.set(-0.2, -2.05, -0.15);
    const gD = mat(0x2b2e3b, { roughness: 0.55 }), gI = mat(0xeeeeee, { roughness: 0.5 });
    gun.add(box(0.45, 0.6, 2.6, gD, 0, 0, -0.7), box(0.5, 0.25, 1.6, gI, 0, 0.32, -0.6), box(0.4, 0.9, 0.5, gD, 0, -0.55, 0.2), box(0.42, 0.5, 1.1, gI, 0, -0.05, 0.95));
    const barrel = new T3.Mesh(new T3.CylinderGeometry(0.11, 0.11, 2.6, 12), gD); barrel.rotation.x = Math.PI / 2; barrel.position.set(0, 0.05, -3.2); gun.add(barrel);
    const scope = new T3.Mesh(new T3.CylinderGeometry(0.18, 0.18, 1.3, 14), gD); scope.rotation.x = Math.PI / 2; scope.position.set(0, 0.62, -0.7); gun.add(scope);
    const tip = new T3.Object3D(); tip.position.set(0, 0.05, -4.5); gun.add(tip);
    me.traverse((o) => { if (o.isMesh) o.castShadow = true; });

    // ---------- ink: beams, decals, droplets, goo bursts, the grenade (all drawn from (t - t0)) ----------
    const inkM = new T3.MeshStandardMaterial({ color: INK, roughness: 0.25, metalness: 0.05, emissive: 0x0b5f73, emissiveIntensity: 0.35 });
    const fx = [];   // { t0, dur, mesh, step(u, t) }
    const addFx = (mesh, t0, dur, step) => { mesh.visible = false; scene.add(mesh); fx.push({ t0, dur, mesh, step }); };
    const decal = (pos, normal, r, t0, life = 99) => {
      const m = new T3.Mesh(new T3.CircleGeometry(r, 20), new T3.MeshStandardMaterial({ color: INK, roughness: 0.3, transparent: true, polygonOffset: true, polygonOffsetFactor: -2 }));
      m.position.copy(pos).addScaledVector(normal, 0.02); m.lookAt(pos.clone().add(normal)); m.receiveShadow = true;
      addFx(m, t0, life, (u, t) => { const g2 = Math.min(1, (t - t0) / 0.12); m.scale.setScalar(0.3 + 0.7 * (1 - Math.pow(1 - g2, 3))); });
      return m;
    };
    const droplets = (pos, n, spread, t0, color = INK) => { for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2 + i, up = 4 + (i % 3) * 2, sp = spread * (0.6 + 0.4 * ((i * 7) % 5) / 5);
      const m = new T3.Mesh(new T3.SphereGeometry(0.18 + 0.06 * (i % 3), 8, 6), color === INK ? inkM : mat(color)); const v = new T3.Vector3(Math.cos(a) * sp, up, Math.sin(a) * sp);
      addFx(m, t0, 0.7, (u, t) => { const s2 = t - t0; m.position.set(pos.x + v.x * s2, Math.max(0.1, pos.y + v.y * s2 - 14 * s2 * s2), pos.z + v.z * s2); m.scale.setScalar(1 - 0.7 * u); }); } };
    const beam = (from, to, t0) => { const len = from.distanceTo(to); const m = new T3.Mesh(new T3.CylinderGeometry(0.14, 0.14, len, 10, 1, true), new T3.MeshBasicMaterial({ color: INK, transparent: true }));
      const mid = from.clone().add(to).multiplyScalar(0.5); m.position.copy(mid); m.quaternion.setFromUnitVectors(new T3.Vector3(0, 1, 0), to.clone().sub(from).normalize());
      addFx(m, t0, 0.22, (u) => { m.material.opacity = 1 - u; m.scale.set(1 - 0.6 * u, 1, 1 - 0.6 * u); });
      const flash = new T3.Mesh(new T3.SphereGeometry(0.55, 12, 10), new T3.MeshBasicMaterial({ color: 0xbff6ff, transparent: true }));
      flash.position.copy(from); addFx(flash, t0, 0.12, (u) => { flash.material.opacity = 1 - u; flash.scale.setScalar(1 + u); }); };

    // ---------- the HUD (HTML over the canvas, in your FinalWeapons pieces) ----------
    const hud = L.div(root, "fw-abs", 0, 0, W, H);
    const hudA = K2.val(0); K2.onRender(() => (hud.style.opacity = hudA.v));
    const titleT = L.txt(hud, "TEST RANGE", [51, 46, 600, 62], 50.9); titleT.style.textShadow = "0 4px 0 rgba(0,0,0,.25)";
    const Rk = FW.RANK[it.rank];
    const chip = L.div(hud, "fw-abs", 51, 118, 420, 46);
    const chipS = L.shape(chip, "tab", 0, 0, 150, 46, Rk.face); L.txt(chip, Rk.label, [0, 0, 150, 46], 20, "#fff", "c").style.textShadow = "0 2px 0 rgba(0,0,0,.35)";
    const nmG = L.div(chip, "fw-abs", 160, -14, 230, 76.7); L.shape(nmG, "nameTag", 0, 0, 230, 76.7, FW.C.name, [3.84, 7.68, "rgba(0,0,0,.4)"], ["#fff", 3]);
    L.txt(nmG, it.name, [12, 38, 200, 35], 28, "#151515", "c");
    const status = L.txt(hud, it.owned ? "YOURS · range kills don't count" : "TRY BEFORE YOU BUY", [51, 176, 600, 30], 22, "#ffffff"); status.style.textShadow = "0 2px 0 rgba(0,0,0,.35)";
    // the DPS meter: your Panel Right with three ribbons (live numbers)
    const meter = L.div(hud, "fw-abs", 1676, 34, 230, 371 * 0.82);
    L.shape(meter, "panelR", 0, 0, 230, 371 * 0.82, FW.C.panel, [7.68, 13.44, "rgba(0,0,0,.35)"]);
    const mRows = [["DAMAGE PER SECOND", 0], ["TOTAL DAMAGE", 1], ["HEADSHOTS", 2]].map(([lab, j]) => {
      const y = 12 + j * 96; const rg = L.div(meter, "fw-abs", 22, y + 58, 197, 40);
      L.shape(rg, "ribbon", 0, 0, 197, 40, FW.C.ribbon, [2.88, 4.8, "rgba(0,0,0,.35)"], ["#fff", 2.4]);
      const lt = L.txt(rg, lab, [0, 0, 197, 40], 14, "#fff", "c"); lt.style.transform = "rotate(-2.5deg)";
      const v = K2.val(0), vt = L.txt(meter, "0", [0, y + 8, 240, 52], 44, "#fff", "c");
      K2.onRender(() => { vt.textContent = j === 0 ? v.v.toFixed(1) : K.fmt(Math.round(v.v)); });
      return v; });
    // keys + EXIT (your red BACK shape) + BUY (a locked item: buy it right here)
    const keys = L.div(hud, "fw-abs", 360, H - 64, 1200, 44);
    keys.innerHTML = [["LMB", "Fire"], ["RMB", "Zoom"], ["R", "Reload"], ["G", "Grenade"], ["X", "Ability"], ["T", "Reset"], ["B", "Exit"]].map(([k, l]) => `<span class="fw-key"><b>${k}</b>${l}</span>`).join("");
    keys.style.display = "flex"; keys.style.gap = "26px"; keys.style.justifyContent = "center"; [...keys.children].forEach((c) => (c.style.position = "static"));
    const exitG = L.div(hud, "fw-abs", 17, H - 110, 265.29, 83.47);
    const exitSp = L.stayingSplat(L.splatEl(exitG, 0.075 * 83.47, 41.7, 119, 119, 9, FW.C.red), 9);
    L.shape(exitG, "back", 0, 0, 265.29, 83.47, FW.C.red); L.txt(exitG, "EXIT", [0, 0, 265.29, 83.47], 40, "#fff", "c");
    const exitN = L.node(exitG, { origin: "50% 50%" });
    const buyG = L.div(hud, "fw-abs", W - 300, H - 116, 260, 84);
    const buySp = L.stayingSplat(L.splatEl(buyG, 6, 42, 120, 120, 9, FW.C.green), 9);
    L.shape(buyG, "test", 0, 0, 260, 84, FW.C.green, [4, 6, "rgba(0,0,0,.35)"]);
    const bl = L.txt(buyG, K.fmt(it.price || 0), [0, 0, 260, 84], 38, "#fff", "c"); const ci = document.createElement("img"); ci.src = "art/icon_coin.png"; ci.style.width = ci.style.height = "40px"; ci.style.marginRight = "8px"; bl.prepend(ci);
    const buyN = L.node(buyG, { origin: "50% 50%" }); if (it.owned) buyG.style.display = "none";
    // crosshair: the sniper's charge ring (the class rig's charge arc)
    const cross = L.div(hud, "fw-abs", W / 2 - 60, H / 2 - 60, 120, 120);
    cross.innerHTML = `<svg width="120" height="120" viewBox="0 0 120 120"><circle cx="60" cy="60" r="34" fill="none" stroke="rgba(0,0,0,.35)" stroke-width="7"/><circle id="cg" cx="60" cy="60" r="34" fill="none" stroke="${INK}" stroke-width="5" stroke-linecap="round" transform="rotate(-90 60 60)" stroke-dasharray="0 999"/>${[[60, 14, 60, 26], [60, 94, 60, 106], [14, 60, 26, 60], [94, 60, 106, 60]].map(([a, b, c, d]) => `<line x1="${a}" y1="${b}" x2="${c}" y2="${d}" stroke="#fff" stroke-width="4" stroke-linecap="round"/>`).join("")}<circle cx="60" cy="60" r="3.5" fill="#fff"/></svg>`;
    const cg = cross.querySelector("#cg"), charge = K2.val(0);
    // the scope view (ADS on the sniper): a dark ring vignette
    const scopeV = L.div(hud, "fw-abs", 0, 0, W, H); scopeV.style.background = "radial-gradient(circle at 50% 50%, transparent 0, transparent 360px, rgba(10,12,18,.92) 372px)"; scopeV.style.opacity = 0;
    hud.insertBefore(scopeV, hud.firstChild);
    K2.onRender(() => { const c2 = 2 * Math.PI * 34; cg.setAttribute("stroke-dasharray", `${c2 * charge.v} 999`); cross.style.opacity = hudA.v; scopeV.style.opacity = K.clamp((zoomV.v - 0.4) / 0.4); });
    // per-dummy HP bars and hit numbers (red Ink, beside the shoulder; the 2 s running total)
    const over = L.div(root, "fw-abs", 0, 0, W, H); over.style.pointerEvents = "none";
    dummies.forEach((d) => { d.bar = L.div(over, "fw-hp", 0, 0, 92, 12); d.fill = L.div(d.bar, "fw-hpfill", 0, 0, 92, 12); d.num = L.div(over, "fw-hit", 0, 0); d.num.style.opacity = 0; d.numV = K2.val(0); });

    // ---------- camera: the arrival (a Super Jump landing, wide -> your shoulder), then the shoulder rig aiming at targets ----------
    const AIM = { x: K2.val(-5), y: K2.val(3), z: K2.val(-12) }, introV = K2.val(0), zoomV = K2.val(0), recoil = K2.val(0), throwV = K2.val(0);
    const meY = K2.val(opts.landing ? 80 : 0); let landAt = -9;
    const pivot = new T3.Vector3(), tmp = new T3.Vector3();
    function aimAt(t, target, ms = 360) { K2.at(t, () => { AIM.x.to(target.x, ms, "inOutCubic"); AIM.y.to(target.y, ms, "inOutCubic"); AIM.z.to(target.z, ms, "inOutCubic"); }); }
    const headOf = (d, t) => dPos(d, t).add(new T3.Vector3(0, 4.6, 0.3)), chestOf = (d, t) => dPos(d, t).add(new T3.Vector3(0, 3.1, 0.55));

    // ---------- events ----------
    let total = 0, heads = 0, firstHit = -1;
    function hit(t, d, dmg, head, at) {
      K2.at(t, () => {
        if (!d.alive) return;
        total += dmg; if (head) heads += 1; if (firstHit < 0) firstHit = t;
        mRows[1].to(total, 300, "outQuad"); mRows[2].to(heads, 200, "outQuad");
        d.flash = t; const left = Math.max(0, d.hp.b - dmg); d.hp.to(left, 200, "outQuad");
        // the running total within 2 s (your 10-29 hit numbers)
        d.total = t - d.totalAt < 2 ? d.total + dmg : dmg; d.totalAt = t; d.numV.set(0); d.numV.to(1, 2000, "linear"); d.num.textContent = d.total; d.num.style.fontSize = (head ? 64 : 48) + "px"; d.numHead = head;
        const p = at || (head ? headOf(d, t) : chestOf(d, t));
        { const dm = decal(p.clone().add(new T3.Vector3(0, 0, head ? 0.32 : 0)), new T3.Vector3(0, 0, 1), head ? 0.35 : 0.5, t); d.g.position.copy(dPos(d, t)); d.g.updateMatrixWorld(true); d.body.attach(dm); d.decals.push(dm); }
        droplets(p, 6, 3, t);
        if (left <= 0) { d.alive = false; d.deadAt = t; gooBurst(dPos(d, t), t); }
      });
    }
    function gooBurst(pos, t0) {
      droplets(pos.clone().add(new T3.Vector3(0, 3, 0)), 14, 7, t0);
      const pud = decal(pos.clone().add(new T3.Vector3(0, 0.03, 0)), new T3.Vector3(0, 1, 0), 3.2, t0 + 0.08);
      const ball = new T3.Mesh(new T3.SphereGeometry(1, 18, 14), new T3.MeshStandardMaterial({ color: INK, transparent: true, roughness: 0.2 }));
      ball.position.copy(pos).add(new T3.Vector3(0, 3, 0)); addFx(ball, t0, 0.35, (u) => { ball.scale.setScalar(1 + 3.4 * u); ball.material.opacity = 0.9 * (1 - u); });
      return pud;
    }
    // a sniper shot: charge 0.65 s (the ring fills), then the beam, the recoil, the hit
    RG.snipe = (t, d, head, dmg) => {
      K2.at(t, () => { charge.set(0); charge.to(1, 650, "linear"); });
      const tf = t + 0.65;
      K2.at(tf, () => { charge.to(0, 80, "outQuad"); recoil.set(1); recoil.to(0, 260, "outCubic");
        tip.getWorldPosition(tmp); const to = head ? headOf(d, tf) : chestOf(d, tf); beam(tmp.clone(), to, tf); });
      hit(tf + 0.02, d, dmg, head);
      return tf;
    };
    RG.aimAt = (t, d, head, ms = 360, lead = 0) => K2.at(t, () => { const p = head ? headOf(d, t + lead) : chestOf(d, t + lead); AIM.x.to(p.x, ms, "inOutCubic"); AIM.y.to(p.y, ms, "inOutCubic"); AIM.z.to(p.z, ms, "inOutCubic"); });
    RG.zoom = (t, on) => K2.at(t, () => zoomV.to(on ? 1 : 0, on ? 220 : 180, "outCubic"));
    RG.grenade = (t, d) => {
      const from = new T3.Vector3(1.6, 4.2, -0.6), land = dPos(d, t).add(new T3.Vector3(1.4, 0.35, 1.6)), m = new T3.Group();
      m.add(box(0.6, 0.8, 0.6, mat(0x2b2e3b)), box(0.64, 0.25, 0.64, mat(0xeeeeee), 0, 0.1, 0));
      K2.at(t, () => { throwV.set(0); throwV.to(1, 300, "outCubic"); throwV.to(0, 300, "inOutCubic", 300); });
      addFx(m, t + 0.12, 0.83, (u, tt) => { const s2 = Math.min(1, (tt - t - 0.12) / 0.5); if (s2 < 1) { m.position.lerpVectors(from, land, s2); m.position.y += 6 * Math.sin(Math.PI * s2); } else { const b = (tt - t - 0.62) / 0.33; m.position.copy(land).add(new T3.Vector3(0.6 * b, 0.6 * Math.sin(Math.PI * Math.min(1, b)), 0.4 * b)); } m.rotation.x = tt * 9; });
      const te = t + 0.95;
      K2.at(te, () => { const c = land.clone(); const blast = new T3.Mesh(new T3.SphereGeometry(1, 24, 18), new T3.MeshStandardMaterial({ color: INK, transparent: true, roughness: 0.2, emissive: 0x0b5f73, emissiveIntensity: 0.4 }));
        blast.position.copy(c); addFx(blast, te, 0.45, (u) => { blast.scale.setScalar(0.5 + 5.5 * (1 - Math.pow(1 - u, 3))); blast.material.opacity = 0.85 * (1 - u * u); });
        decal(new T3.Vector3(c.x, 0.03, c.z), new T3.Vector3(0, 1, 0), 5.5, te); droplets(c.clone().add(new T3.Vector3(0, 1, 0)), 16, 8, te); });
      hit(te + 0.03, d, 140, false);
      return te;
    };
    RG.reset = (t) => K2.at(t, () => { dummies.forEach((d) => { d.hp.to(200, 300, "outQuad"); if (!d.alive) { d.alive = true; d.backAt = t; } d.total = 0; });
      fx.forEach((f) => { if (f.t0 < t && f.dur > 50) f.dur = (t - f.t0) + 0.35; }); total = 0; heads = 0; firstHit = -1; mRows.forEach((v) => v.to(0, 260, "outQuad")); });
    RG.landing = (t) => { landAt = t; K2.at(t - 0.55, () => { meY.set(46); meY.to(0, 550, "inQuad"); });
      { const tr = new T3.Mesh(new T3.CylinderGeometry(0.5, 1.1, 1, 12, 1, true), new T3.MeshBasicMaterial({ color: INK, transparent: true, side: T3.DoubleSide }));
        addFx(tr, t - 0.55, 0.8, (u, tt) => { const y = meY.v, top = Math.min(60, y + 26 * (1 - Math.max(0, u - 0.6) / 0.4)); tr.scale.set(1, Math.max(0.1, top - y), 1); tr.position.set(0, y + 2.5 + (top - y) / 2, walkZ.v); tr.material.opacity = 0.75 * (u < 0.7 ? 1 : (1 - u) / 0.3); });
        const ring = new T3.Mesh(new T3.RingGeometry(2.6, 3.4, 40), new T3.MeshBasicMaterial({ color: INK, transparent: true, side: T3.DoubleSide })); ring.rotation.x = -Math.PI / 2; ring.position.set(0, 0.05, 0);
        addFx(ring, t - 0.55, 1.0, (u) => { ring.scale.setScalar(u < 0.55 ? 1 + 0.15 * Math.sin(u * 30) : 1 + 1.6 * (u - 0.55) / 0.45); ring.material.opacity = u < 0.55 ? 0.9 : 0.9 * (1 - (u - 0.55) / 0.45); }); } K2.at(t, () => { droplets(new T3.Vector3(0, 0.4, 0), 14, 7, t); decal(new T3.Vector3(0, 0.02, 0), new T3.Vector3(0, 1, 0), 3, t, 1.2); }); };
    RG.intro = (t, ms = 1100) => K2.at(t, () => { introV.set(0); introV.to(1, ms, "inOutCubic"); });
    RG.hud = (t, on = true) => K2.at(t, () => hudA.to(on ? 1 : 0, on ? 220 : 160, on ? "outQuad" : "inQuad"));
    RG.exitPress = (t) => K2.at(t, () => { exitN.tap(); exitSp.click(null, FW.C.red, 0); });
    RG.exitHover = (t, on) => K2.at(t, () => exitN.hov.to(on ? 1 : 0, 100, "outQuad"));
    RG.buyHover = (t, on) => K2.at(t, () => { buyN.hov.to(on ? 1 : 0, 100, "outQuad"); });
    RG.el = { exit: exitG, buy: buyG };
    // the walk-in (a few steps forward to the first lane after landing)
    const walkZ = K2.val(0);
    RG.walk = (t, dz, ms) => K2.at(t, () => walkZ.to(walkZ.b + dz, ms, "inOutCubic"));

    // ---------- one render per frame ----------
    K2.onRender((t) => {
      // you
      const px = 0, pz = walkZ.v;
      me.position.set(px, meY.v, pz);
      const tx = AIM.x.v, ty = AIM.y.v, tz = AIM.z.v;
      const yaw = Math.atan2(-(tx - px), -(tz - pz));
      me.rotation.y = yaw;
      const walking = Math.abs(walkZ.v - walkZ.b) > 0.01 ? 1 : 0, sw = walking * Math.sin(t * 11) * 0.6;
      legL.rotation.x = sw; legR.rotation.x = -sw;
      const pitch = Math.atan2(ty - 4.2, Math.hypot(tx - px, tz - pz));
      armR.rotation.set(Math.PI / 2 + pitch + 0.18 * recoil.v - 1.6 * throwV.v, 0, 0); armL.rotation.set(Math.PI / 2.25 + pitch, 0, -0.45);
      gun.rotation.x = -Math.PI / 2 - 0.05 + 0.1 * recoil.v; gun.visible = throwV.v < 0.2;
      me.visible = zoomV.v < 0.55;   // ADS on the sniper = the scope view (your avatar hides)
      // camera: shoulder rig (2.6 right, 1.1 up, 8.5 back), ADS pulls in (1.7, 0.7, 4.6) with FOV 60 -> 30; intro blends from the wide shot
      pivot.set(px, meY.v + 4.4, pz);
      const z = zoomV.v, ox = 3.3 - 2.3 * z, oy = 1.7 - 1.1 * z, oz = 10.5 - 10 * z;
      const c = Math.cos(yaw), s = Math.sin(yaw);
      const rigPos = new T3.Vector3(pivot.x + ox * c + oz * s, pivot.y + oy, pivot.z - ox * s + oz * c);
      const wide = new T3.Vector3(-9, 30, 30), wideLook = new T3.Vector3(0, meY.v + 2, -14);
      const iv = introV.v;
      cam.position.lerpVectors(wide, rigPos, iv);
      const look = new T3.Vector3().lerpVectors(wideLook, new T3.Vector3(tx, ty, tz), iv);
      cam.fov = 60 - 30 * z; cam.updateProjectionMatrix(); cam.lookAt(look);
      // dummies: strafe, flash, die (sink into the puddle), come back (rise)
      dummies.forEach((d) => {
        const p = dPos(d, t); d.g.position.copy(p);
        const fl = t - d.flash < 0.12 ? 1 : 0; d.body.children.forEach((m) => { if (m.material && !Array.isArray(m.material)) m.material.emissive && m.material.emissive.setHex(fl ? 0x226677 : 0); });
        let sc = 1, y = 0;
        if (!d.alive) { const u = Math.min(1, (t - d.deadAt) / 0.3); sc = 1 - 0.9 * u; y = -1.5 * u; }
        else if (t - d.backAt < 0.45) { const u = (t - d.backAt) / 0.45; sc = 0.1 + 0.9 * (1 - Math.pow(1 - u, 3)); y = -1.5 * (1 - u); }
        d.body.scale.set(sc, sc, sc); d.body.position.y = y;
        // HP bar and the running total over the head (projected)
        const hp = p.clone().add(new T3.Vector3(0, 6.2, 0)).project(cam), sx = (hp.x + 1) / 2 * W, sy = (1 - hp.y) / 2 * H, vis = hp.z < 1 && d.alive;
        const bw = Math.max(46, Math.min(110, 5200 / Math.max(10, cam.position.distanceTo(p)) * (30 / cam.fov) * 1.4));
        L.place(d.bar, sx - bw / 2, sy - 6, bw, 12); d.bar.style.opacity = vis ? hudA.v : 0; d.fill.style.transform = `scaleX(${d.hp.v / 200})`;
        const nu = d.numV.v, sp = p.clone().add(new T3.Vector3(1.8, 4.2, 0)).project(cam);
        L.place(d.num, (sp.x + 1) / 2 * W + 10, (1 - sp.y) / 2 * H - 30 - 26 * Math.min(1, nu * 4));
        d.num.style.opacity = nu > 0 && nu < 1 ? Math.min(1, nu * 12) * (nu > 0.8 ? (1 - nu) / 0.2 : 1) : 0;
        d.num.style.transform = `scale(${1 + 0.35 * Math.max(0, 1 - nu * 8)}) rotate(${d.numHead ? -6 : -3}deg)`;
      });
      // effects
      fx.forEach((f) => { const u = (t - f.t0) / f.dur; f.mesh.visible = u >= 0 && u < 1; if (f.mesh.visible) f.step(u, t); });
      // the live DPS (damage since the first hit / time, at least 1 s)
      mRows[0].set(firstHit < 0 ? 0 : total / Math.max(1, t - firstHit));
      R3.render(scene, cam);
    });
    return { root, hud, hudA, dummies: DUM };
  };
})();
