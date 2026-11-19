const G = {"rbx_circle":[16.32,12.48,59.52,54.72],"rbx_pill":[68.16,12.48,163.2,54.72],"menu_lines":[[83.52,26.93,105.6,29.33],[83.52,32.4,105.6,34.8],[83.52,37.87,105.6,40.27]],"chat_icon":[127.68,26.4,149.76,44.16],"badge":[147.65,29.28,8.26],"tut_text":[82.56,44.16,272.64,121.92],"steps":[[95.04,177.6,29.76],[201.12,177.6,29.76],[307.2,177.6,29.76],[414.72,177.6,29.76]],"ring_w":6.24,"connectors":[[122.88,169.92,173.76,185.76],[228.48,169.92,280.32,185.76],[335.04,169.92,387.84,185.76]],"check1":[[121.08,138.12],[122.52,139.56],[124.44,147.0],[125.88,154.68],[125.4,157.08],[100.92,183.24],[94.68,189.0],[93.72,189.48],[92.52,189.0],[82.2,178.44],[79.08,176.28],[74.28,171.48],[74.52,168.84],[81.0,163.08],[82.68,162.12],[84.84,161.88],[86.28,162.6],[92.52,171.0],[94.68,171.24],[107.4,155.16],[118.44,139.56],[120.84,138.36]],"check2":[[227.64,137.88],[229.08,138.12],[230.04,140.04],[232.68,153.24],[232.68,156.12],[231.96,157.8],[203.16,188.28],[201.72,189.0],[199.56,188.76],[193.32,183.24],[181.8,171.48],[181.56,169.32],[182.04,168.36],[188.52,163.08],[191.4,161.88],[194.76,164.52],[200.28,171.48],[201.48,171.48],[203.64,169.56],[214.2,155.64],[225.0,140.28],[227.4,138.12]],"step3_text":[295.68,156.48,321.6,193.92],"segs":[{"name":"Slot L1","pts":[[904.18,42.72],[853.11,42.72],[820.22,115.68],[871.29,115.68]],"op":0.45},{"name":"Slot L2","pts":[[841.78,42.72],[790.71,42.72],[757.82,115.68],[808.89,115.68]],"op":0.45},{"name":"Slot L3","pts":[[779.38,42.72],[728.31,42.72],[695.42,115.68],[746.49,115.68]],"op":0.45},{"name":"Slot L4 (end)","pts":[[718.71,38.88],[639.36,38.88],[639.36,119.52],[682.36,119.52]],"op":0.45},{"name":"Slot R1","pts":[[1015.82,42.72],[1066.89,42.72],[1099.78,115.68],[1048.71,115.68]],"op":0.45},{"name":"Slot R2","pts":[[1078.22,42.72],[1129.29,42.72],[1162.18,115.68],[1111.11,115.68]],"op":0.45},{"name":"Slot R3","pts":[[1140.62,42.72],[1191.69,42.72],[1224.58,115.68],[1173.51,115.68]],"op":0.45},{"name":"Slot R4 (end)","pts":[[1201.29,38.88],[1280.64,38.88],[1280.64,119.52],[1237.64,119.52]],"op":0.45},{"name":"Centre Slot","pts":[[917.24,38.88],[1002.76,38.88],[1039.11,119.52],[880.89,119.52]],"op":0.66}],"red_end":[626.88,38.88,638.88,120.0],"blue_end":[1281.12,38.88,1293.12,120.0],"red_sq":[628.8,132.0,686.4,178.56],"blue_sq":[1236.96,132.96,1293.6,177.6],"hp_l":[626.88,179.52,687.84,192.48],"hp_r":[1234.56,179.52,1295.52,192.48],"timer":[907.2,133.44,1026.24,178.56],"title":[743.04,255.8,1181.76,320.12],"underline":[[651.84,353.72],[1273.92,349.88],[1271.04,355.64],[661.44,371.96]],"city_out":[[315.84,387.32],[750.72,387.32],[746.88,691.64],[320.64,692.6]],"city_in":[[337.92,410.36],[729.6,406.52],[738.24,653.24],[329.28,672.44]],"city_pic_box":[329.28,406.52,739.2,673.4],"cab_out":[[760.32,400.76],[1160.64,399.8],[1156.8,679.16],[763.2,678.2]],"cab_in":[[778.56,419.0],[1142.4,414.2],[1151.04,644.6],[769.92,662.84]],"cab_pic_box":[769.92,414.2,1152.0,663.8],"car_out":[[1187.52,399.8],[1588.8,397.88],[1584.96,680.12],[1190.4,680.12]],"car_in":[[1206.72,419.96],[1567.68,416.12],[1576.32,643.64],[1199.04,660.92]],"name_city":[341.76,625.4,434.88,659.0],"name_cab":[783.36,618.68,925.44,649.4],"name_car":[1210.56,618.68,1342.08,649.4],"vote":[[481.92,460.28],[582.72,462.2],[581.76,556.28],[480.96,558.2]],"lvl_text":[1652.16,14.4,1725.12,30.72],"lvl_icon":[1609.92,18.24,1638.72,54.72],"lvl_bar":[[1650.24,39.36],[1913.28,35.04],[1913.28,53.28],[1650.24,53.28]],"build1":[1917.12,1037.47,469.44],"build2":[1915.2,1057.92,355.2],"server":[6.72,1061.76,291.84]};
const page = await figma.getNodeByIdAsync("863:146");
await figma.setCurrentPageAsync(page);
const BX = 133278, BY = 147;
// refuse to build twice
const prior = page.children.find(n => n.name === "Pick A Map");
if (prior) return { error: "already exists", id: prior.id };
const LG = { family: "Luckiest Guy", style: "Regular" }, MSB = { family: "Montserrat", style: "SemiBold" }, MB = { family: "Montserrat", style: "Bold" };
await Promise.all([LG, MSB, MB].map(f => figma.loadFontAsync(f)));
const hex = h => ({ r: parseInt(h.slice(1, 3), 16) / 255, g: parseInt(h.slice(3, 5), 16) / 255, b: parseInt(h.slice(5, 7), 16) / 255 });
const solid = (h, o = 1) => ({ type: "SOLID", color: hex(h), opacity: o });
const shadow = (h, a, x, y, r, sp = 0) => ({ type: "DROP_SHADOW", color: { ...hex(h), a }, offset: { x, y }, radius: r, spread: sp, visible: true, blendMode: "NORMAL", showShadowBehindNode: false });
const ids = {};
function place(n, x, y) { n.x = BX + x; n.y = BY + y; return n; }
function rect(name, b, fill, r = 0) { const n = figma.createRectangle(); n.name = name; n.resize(Math.max(0.01, b[2] - b[0]), Math.max(0.01, b[3] - b[1])); place(n, b[0], b[1]); n.fills = fill ? [fill] : []; if (r) n.cornerRadius = r; return n; }
function ell(name, cx, cy, r, fill) { const n = figma.createEllipse(); n.name = name; n.resize(2 * r, 2 * r); place(n, cx - r, cy - r); n.fills = fill ? [fill] : []; return n; }
function quad(name, pts, fill) {
  const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]); const mx = Math.min(...xs), my = Math.min(...ys);
  const v = figma.createVector(); v.name = name;
  v.vectorPaths = [{ windingRule: "NONZERO", data: "M " + pts.map(p => `${(p[0] - mx).toFixed(2)} ${(p[1] - my).toFixed(2)}`).join(" L ") + " Z" }];
  place(v, mx, my); v.fills = fill ? [fill] : []; v.strokes = []; return v;
}
function txt(name, chars, font, size, fill) { const t = figma.createText(); t.name = name; t.fontName = font; t.fontSize = size; t.characters = chars; t.fills = [fill]; t.textAutoResize = "WIDTH_AND_HEIGHT"; return t; }
const rbOf = t => t.absoluteRenderBounds || t.absoluteBoundingBox;
function fitW(t, b) { let rb = rbOf(t); t.fontSize = t.fontSize * (b[2] - b[0]) / rb.width; rb = rbOf(t); t.x += BX + b[0] - rb.x; t.y += BY + b[1] - rb.y; rb = rbOf(t); return { w: +rb.width.toFixed(1), h: +rb.height.toFixed(1), tw: +(b[2] - b[0]).toFixed(1), th: +(b[3] - b[1]).toFixed(1), fs: +t.fontSize.toFixed(2) }; }
function centreOn(t, cx, cy) { const rb = rbOf(t); t.x += BX + cx - (rb.x + rb.width / 2); t.y += BY + cy - (rb.y + rb.height / 2); }
const grp = (nodes, name) => { const g = figma.group(nodes, page); g.name = name; return g; };
const report = {};

// ---------- Game view (preview only) ----------
const gameView = rect("Game View (Preview Only · blurred world, not UI)", [0, 0, 1920, 1080], solid("#1E4F7A"));
ids.gameView = gameView.id;

// ---------- Tutorial Progress ----------
const tut = txt("Title", "TUTORIAL\nPROGRESS", LG, 38, solid("#FFFFFF"));
tut.textAlignHorizontal = "CENTER"; tut.lineHeight = { unit: "PIXELS", value: 40.3 };
const tb = G.tut_text; const tutW = ((tb[2] - tb[0]) - 78 * 0.0523) / 0.9986;
report.tut = fitW(tut, [tb[0], tb[1], tb[0] + tutW, tb[3]]);
tut.rotation = 3; centreOn(tut, (tb[0] + tb[2]) / 2, (tb[1] + tb[3]) / 2);
tut.strokes = [solid("#03112D")]; tut.strokeWeight = 6; tut.strokeAlign = "OUTSIDE"; tut.strokeJoin = "ROUND";
tut.effects = [shadow("#03112D", 0.95, 0, 4, 0, 1)];
const conns = G.connectors.map((b, i) => rect(`Link ${i + 1}-${i + 2}`, b, solid("#FFFFFF")));
const track = grp(conns, "Track");
const ringW = G.ring_w;
function ring(name, s, stroke, fill) { const e = ell(name, s[0], s[1], s[2], fill); e.strokes = [stroke]; e.strokeWeight = ringW; e.strokeAlign = "INSIDE"; return e; }
const st1 = grp([ring("Ring", G.steps[0], solid("#FFFFFF"), solid("#0B1E3A", 0.12)), quad("Check", G.check1, solid("#1DF585"))], "Step 1 · Done");
const st2 = grp([ring("Ring", G.steps[1], solid("#FFFFFF"), solid("#0B1E3A", 0.12)), quad("Check", G.check2, solid("#1DF585"))], "Step 2 · Done");
const s3 = G.steps[2];
const glow = ell("Glow", s3[0], s3[1], 64, { type: "GRADIENT_RADIAL", gradientTransform: [[1, 0, 0], [0, 1, 0]], gradientStops: [{ position: 0.38, color: { ...hex("#9AF8FF"), a: 0.85 } }, { position: 0.62, color: { ...hex("#5EEBFF"), a: 0.35 } }, { position: 1, color: { ...hex("#3FD8FF"), a: 0 } }] });
const s3ring = ring("Ring", s3, solid("#B4FBFF"), { type: "GRADIENT_RADIAL", gradientTransform: [[1, 0, 0], [0, 1, 0]], gradientStops: [{ position: 0, color: { ...hex("#8DF2F7"), a: 1 } }, { position: 1, color: { ...hex("#36DBE8"), a: 1 } }] });
s3ring.effects = [shadow("#62F3FF", 0.9, 0, 0, 10, 1)];
const three = txt("Number", "3", LG, 40, solid("#FFFFFF"));
report.three = fitW(three, G.step3_text);
three.effects = [shadow("#22C6D8", 0.8, 0, 0, 4, 0)];
const st3 = grp([glow, s3ring, three], "Step 3 · Current");
const st4 = grp([ring("Ring", G.steps[3], solid("#FFFFFF"), solid("#0B1E3A", 0.12))], "Step 4 · Locked");
const steps = grp([track, st1, st2, st3, st4], "Steps");
const tutorial = grp([tut, steps], "Tutorial Progress");

// ---------- Match Bar ----------
const segNodes = G.segs.map(s => quad(s.name, s.pts, solid("#000A28", s.op)));
const killTrack = grp(segNodes, "Slots");
const redEnd = rect("Red End", G.red_end, solid("#F24F66")); redEnd.effects = [shadow("#FF3B55", 0.85, 0, 0, 7, 0)];
const blueEnd = rect("Blue End", G.blue_end, solid("#38D4F6")); blueEnd.effects = [shadow("#2FD0FF", 0.85, 0, 0, 7, 0)];
function player(nm, sq, hp, base, rim, glowC, avBox) {
  const s = rect("Square", sq, solid(base)); s.strokes = [solid(rim)]; s.strokeWeight = 2.2; s.strokeAlign = "INSIDE";
  if (glowC) s.effects = [shadow(glowC, 0.9, 0, 0, 9, 1)];
  const av = rect("Avatar (placeholder)", avBox, solid("#FFFFFF", 0.3));
  const tr = rect("Track", hp, solid("#0B1622"), (hp[3] - hp[1]) / 2);
  const f = rect("Fill", [hp[0] + 2, hp[1] + 2, hp[2] - 2, hp[3] - 2], solid("#08E237"), (hp[3] - hp[1] - 4) / 2);
  const bar = grp([tr, f], "Health Bar");
  return { g: grp([s, av, bar], nm), av };
}
const rs = G.red_sq, bs = G.blue_sq;
const redP = player("Red Player", rs, G.hp_l, "#D94F5C", "#F26A74", "#FF3B4E", [rs[0] + 6, rs[1] + 1, rs[2] - 6, rs[3]]);
const blueP = player("Blue Player", bs, G.hp_r, "#2789AD", "#3ACAEF", null, [bs[0] + 3, bs[1] + 2, bs[2] - 3, bs[3]]);
ids.redAvatar = redP.av.id; ids.blueAvatar = blueP.av.id;
const timer = txt("Timer", "0:24", LG, 50, solid("#FFFFFF"));
report.timer = fitW(timer, G.timer);
timer.strokes = [solid("#0B2D55")]; timer.strokeWeight = 2.5; timer.strokeAlign = "OUTSIDE"; timer.effects = [shadow("#05213F", 0.5, 0, 2, 2, 0)];
const matchBar = grp([killTrack, redEnd, blueEnd, redP.g, blueP.g, timer], "Match Bar");

// ---------- Title ----------
const title = txt("Title", "PICK A MAP", LG, 70, solid("#FFFFFF"));
report.title = fitW(title, G.title);
title.strokes = [solid("#0C305B")]; title.strokeWeight = 5; title.strokeAlign = "OUTSIDE"; title.strokeJoin = "ROUND";
title.effects = [shadow("#082448", 0.85, 3, 5, 1, 1)];
const underline = quad("Underline", G.underline, solid("#E8F4FF", 0.32));
const titleG = grp([underline, title], "Header");

// ---------- Map Cards ----------
function name(label, b) { const t = txt("Name", label, LG, 34, solid("#FFFFFF")); const r = fitW(t, b); t.effects = [shadow("#000000", 0.55, 2, 3, 4, 0)]; report["name_" + label] = r; return t; }
const cityFrame = quad("Frame (selected · white)", G.city_out, solid("#FFFFFF"));
const cityPic = quad("Picture (placeholder)", G.city_in, solid("#6F86A8"));
const vb = G.vote; const vsh = quad("Shadow", vb.map(p => [p[0] + 8.5, p[1] + 8.5]), solid("#3A0A14", 0.72));
const vsq = quad("Square", vb, solid("#DF4C4C")); vsq.strokes = [solid("#FA5A5C")]; vsq.strokeWeight = 4.3; vsq.strokeAlign = "INSIDE";
const vav = rect("Avatar (placeholder)", [vb[0][0] + 6.7, vb[0][1] + 7.7, vb[0][0] + 6.7 + 87.4, vb[0][1] + 7.7 + 85.4], solid("#FFFFFF", 0.3));
ids.voteAvatar = vav.id; ids.cityPic = cityPic.id;
const voter = grp([vsh, vsq, vav], "Voter 1");
const voters = grp([voter], "Voters");
const card1 = grp([cityFrame, cityPic, name("CITY", G.name_city), voters], "Card 1 · City (Selected)");
const cabFrame = quad("Frame", G.cab_out, solid("#00051A"));
const cabPic = quad("Picture (placeholder)", G.cab_in, solid("#6F86A8")); ids.cabPic = cabPic.id;
const card2 = grp([cabFrame, cabPic, name("CABINS", G.name_cab)], "Card 2 · Cabins");
const carFrame = quad("Frame", G.car_out, solid("#00051A"));
const carPic = quad("Picture (empty)", G.car_in, solid("#0C1832"));
const card3 = grp([carFrame, carPic, name("CARGO", G.name_car)], "Card 3 · Cargo");
const cards = grp([card1, card2, card3], "Map Cards");

// ---------- Level ----------
const lvIcon = rect("Avatar Icon (placeholder)", G.lvl_icon, solid("#FFFFFF", 0.3)); ids.lvlIcon = lvIcon.id;
const lvTxt = txt("Label", "LEVEL 1", LG, 18, solid("#FFFFFF")); report.level = fitW(lvTxt, G.lvl_text); lvTxt.effects = [shadow("#05213F", 0.5, 0, 1.5, 2, 0)];
const lvBar = quad("XP Track", G.lvl_bar, solid("#0A1E3C", 0.6));
const level = grp([lvBar, lvIcon, lvTxt], "Level");

// ---------- Build info ----------
function small(nm, chars, spec, right, size) {
  const t = txt(nm, chars, MSB, size, solid("#DAD6D2", 0.82));
  let rb = rbOf(t); t.fontSize = t.fontSize * spec[2] / rb.width; rb = rbOf(t);
  t.x += (right ? BX + spec[0] - (rb.x + rb.width) : BX + spec[0] - rb.x); t.y += BY + spec[1] - rb.y;
  t.strokes = [solid("#141414", 0.55)]; t.strokeWeight = 1.2; t.strokeAlign = "OUTSIDE"; t.textAlignHorizontal = right ? "RIGHT" : "LEFT";
  report[nm] = +t.fontSize.toFixed(2); return t;
}
const b1 = small("Commit", "feat(news): update newsfeed visuals and improve layout consistency", G.build1, true, 14);
const b2 = small("Branch", "feature/polish-up-game-loop (b9702591)", G.build2, true, 19);
const sv = small("Server Id", "27bc70cc-3707-4f95-8844-29ca912b7be6", G.server, false, 15);
const build = grp([sv, b1, b2], "Build Info");

// ---------- Roblox core top bar ----------
const rc = G.rbx_circle; const rbtn = ell("Button", (rc[0] + rc[2]) / 2, (rc[1] + rc[3]) / 2, (rc[2] - rc[0]) / 2, solid("#121215", 0.9));
const lcx = (rc[0] + rc[2]) / 2, lcy = (rc[1] + rc[3]) / 2;
const lo = rect("Outer", [lcx - 9.6, lcy - 9.6, lcx + 9.6, lcy + 9.6], solid("#FFFFFF"), 2.4);
const li = rect("Hole", [lcx - 2.9, lcy - 2.9, lcx + 2.9, lcy + 2.9], solid("#FFFFFF"));
const logo = figma.subtract([lo, li], page); logo.name = "Roblox Logo";
logo.rotation = -16; const lrb = logo.absoluteBoundingBox; logo.x += BX + lcx - (lrb.x + lrb.width / 2); logo.y += BY + lcy - (lrb.y + lrb.height / 2);
const rbxBtn = grp([rbtn, logo], "Roblox Button");
const pill = rect("Pill", G.rbx_pill, solid("#121215", 0.9), (G.rbx_pill[3] - G.rbx_pill[1]) / 2);
const lines = G.menu_lines.map((b, i) => rect(`Line ${i + 1}`, b, solid("#FFFFFF"), 1.2));
const menuIcon = grp(lines, "Menu Icon");
const ci = G.chat_icon;
const chat = figma.createNodeFromSvg(`<svg width="${(ci[2] - ci[0]).toFixed(2)}" height="${(ci[3] - ci[1]).toFixed(2)}" viewBox="0 0 23 18.5" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M4 1.2 H19 A2.8 2.8 0 0 1 21.8 4 V11.6 A2.8 2.8 0 0 1 19 14.4 H13.8 L11.5 17.2 L9.2 14.4 H4 A2.8 2.8 0 0 1 1.2 11.6 V4 A2.8 2.8 0 0 1 4 1.2 Z" stroke="white" stroke-width="2.1" stroke-linejoin="round"/><path d="M6.2 6.2 H16.8 M6.2 9.6 H13.4" stroke="white" stroke-width="2.1" stroke-linecap="round"/></svg>`);
chat.name = "Chat Icon"; page.appendChild(chat); place(chat, ci[0], ci[1]);
const bd = G.badge; const badgeC = ell("Dot", bd[0], bd[1], bd[2], solid("#4F75E6"));
const one = txt("Count", "1", MB, 11, solid("#FFFFFF")); one.textAlignHorizontal = "CENTER"; centreOn(one, bd[0], bd[1]);
const badge = grp([badgeC, one], "Chat Badge");
const menu = grp([pill, menuIcon, chat, badge], "Menu Pill");
const rbx = grp([rbxBtn, menu], "Roblox Top Bar (core UI, not ours)");

// ---------- Reference (hidden, locked) ----------
const ref = rect("Reference (hidden · game view at 0.96, centred band y 35)", [0, 35, 1920, 1045], solid("#000000", 0.2)); ids.reference = ref.id;

// ---------- Board group ----------
const board = grp([gameView, tutorial, matchBar, titleG, cards, level, build, rbx, ref], "Pick A Map");
const mask = rect("Screen Mask", [0, 0, 1920, 1080], solid("#000000")); mask.isMask = true; board.insertChild(0, mask);
gameView.locked = true; ref.visible = false; ref.locked = true;
ids.board = board.id;
const bb = board.absoluteBoundingBox;
return { ids, report, board: { x: bb.x, y: bb.y, w: bb.width, h: bb.height }, count: board.findAll(() => true).length };
