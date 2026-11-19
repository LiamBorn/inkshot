// Simulates ShopLayout's top-bar clearance (local, no Studio): for each importer size x device mode, where the row,
// the counters, BACK and the board's content land on the screen (GUI px), vs Roblox's 58 px bar (LobbyLayout.spec).
const fs = require("fs");
const src = fs.readFileSync(process.argv[2], "utf8");
const window = {}; new Function("window", src)(window); const SH = window.SH;
const BAR = 58, BAND = BAR + 1, MINPT = 14, MINTOUCH = 44;
const SIZES = [["iPhone SE",667,375],["iPhone 15 safe",734,372],["Android 20:9",844,390],["iPad 4:3",1024,768],["iPad Air",1180,820],
  ["Console 720p",1280,720],["Steam Deck",1280,800],["PC 1080p",1920,1080],["21:9",2560,1080],["Ultrawide 1440",3440,1440],["4K",3840,2160]];
const CONTENT_TOP = 91; // the real template's topmost non-decor, non-coins part (Featured.Art's top), design px
const RIGHT_X = 1414;    // the coins / gems group's left edge on the board, design px
let problems = 0;
const bad = (m) => { problems++; console.log("  PROBLEM " + m); };
for (const [name, W, H] of SIZES) {
  for (const device of ["MouseKeyboard", "Gamepad", "Touch", "Console"]) {
    let mode;
    if (device === "Touch") mode = H < 500 ? "Phone" : "Tablet";
    else if (device === "Console") mode = "Console";
    else mode = W / H > 16 / 9 + 0.02 ? "Wide" : "Board";
    if (mode === "Phone" || mode === "Tablet") {
      const Hc = mode === "Phone" ? 507 : 800, rowTop = mode === "Phone" ? 58 : 118 - 4 * 1.3;
      let k = Hc / H, top = 0, cleared = false;
      if (rowTop / k < BAND) { k = (Hc - rowTop) / (H - BAND); top = BAND - rowTop / k; cleared = true; }
      const Wc = W * k, G = SH.touchGeom(Wc, Hc, mode.toLowerCase());
      const gy = (y) => top + y / k, gx = (x) => x / k;
      const row = gy(G.stripY[0]), bottom = gy(Hc);
      const coinX = gx(G.cur.coin.icon[0]), coinY = gy(G.cur.coin.icon[1]), gemTop = gy(G.cur.gem.icon[1]);
      const back = G.back.box, minTouch = MINTOUCH * k, bh = Math.max(back[3], minTouch), backTop = gy(back[1] + back[3] / 2 - bh / 2), backBot = gy(back[1] + back[3] / 2 + bh / 2);
      // card stack: item bottom / name / sub / price (the 14 pt / 44 pt floors, sub and name pushed up above the price)
      const u = G.u, minText = MINPT * k, buyTop = 228 * u, itemBot = 52 * u + G.card.item[3];
      const subH = 1.155 * Math.max(G.subFs, minText), nameH = 1.155 * Math.max(G.nameFs, minText);
      let subY = 207 * u + 10.5 * u - subH / 2; if (subY + subH > buyTop + 0.5) subY = buyTop - subH;
      let nameY = 183 * u + 12 * u - nameH / 2; if (nameY + nameH > subY + 0.5) nameY = subY - nameH;
      const priceBot = buyTop + Math.max(58 * u, minTouch);
      console.log(`${name.padEnd(15)} ${device.padEnd(13)} ${mode.padEnd(7)} k ${k.toFixed(3)} ${cleared ? "CLEARED" : "       "} row top ${row.toFixed(1)} bottom ${bottom.toFixed(1)} | coins x ${coinX.toFixed(0)}/${(W / 2).toFixed(0)} y ${coinY.toFixed(1)} gem top ${gemTop.toFixed(1)} | BACK ${backTop.toFixed(1)}..${backBot.toFixed(1)} | card: item ${itemBot.toFixed(1)} name ${nameY.toFixed(1)}..${(nameY + nameH).toFixed(1)} sub ${subY.toFixed(1)}..${(subY + subH).toFixed(1)} price ${buyTop.toFixed(1)}..${priceBot.toFixed(1)} / ${300 * u}`);
      if (row < BAR + 0.5) bad("row under the bar");
      if (coinX < W / 2 && coinY < BAR + 0.5) bad("coins in the left half under the bar");
      if (gemTop < -2.5) bad("gem icon off the top");
      if (backBot > H + 2.5) bad("BACK off the bottom");
      if (backTop < gy(G.stripY[1]) - 0.5) bad("BACK rises into the row");
      if (nameY < itemBot - 1) bad("name runs into the item art");
      if (priceBot > 300 * u + 0.5) bad("price past the card");
    } else {
      const s = mode === "Console" ? 0.92 : 1;
      let fx = W * (1 - s) / 2, fw = W * s, fy = H * (1 - s) / 2, fh = H * s, px = Math.min(fw / 1920, fh / 1080), cleared = false;
      if (fy + (fh - 1080 * px) / 2 + CONTENT_TOP * px < BAND) { const b = fy + fh; fy = Math.max(fy, BAND); fh = b - fy; px = Math.min(fw / 1920, fh / 1080); cleared = true; }
      const bx = fx + (fw - 1920 * px) / 2, by = fy + (fh - 1080 * px) / 2;
      const contentTop = by + CONTENT_TOP * px, rightX = mode === "Wide" ? W - (1920 - RIGHT_X) * px : bx + RIGHT_X * px;
      console.log(`${name.padEnd(15)} ${device.padEnd(13)} ${mode.padEnd(7)} px ${px.toFixed(3)} ${cleared ? "CLEARED" : "       "} board (${bx.toFixed(0)}, ${by.toFixed(1)} ${(1920 * px).toFixed(0)}x${(1080 * px).toFixed(0)}) content top ${contentTop.toFixed(1)} | coins x ${rightX.toFixed(0)}/${(W / 2).toFixed(0)}`);
      if (contentTop < BAR + 0.5) bad("board content under the bar");
      if (rightX < W / 2) bad("coins in the left half");
      if (by + 1080 * px > H + 0.5 || bx < -0.5) bad("board off screen");
    }
  }
}
console.log(problems + " problem(s)");
