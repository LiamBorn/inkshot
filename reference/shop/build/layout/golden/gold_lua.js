// Golden touch boxes for ShopLayout.spec, straight from the approved preview (reference/shop/preview/shop.js touchGeom).
const fs = require("fs");
const src = fs.readFileSync(process.argv[2], "utf8");
const window = {};
new Function("window", src)(window);
const SH = window.SH;
const r = (v) => Math.round(v * 1000) / 1000;
const B = (a) => `{ ${a.slice(0, 4).map(r).join(", ")} }`;
const add = (o, b) => [o[0] + b[0], o[1] + b[1], b[2], b[3]];
const ctr = (cx, cy, w, h) => [cx - w / 2, cy - h / 2, w, h];
function gold(name, vw, vh, kind) {
  const k = (kind === "phone" ? 507 : 800) / vh, W = vw * k, H = vh * k, G = SH.touchGeom(W, H, kind);
  const F = G.F, fo = F.box, boxes = {};
  boxes["Featured"] = F.box;
  boxes["Featured.FeaturedTag"] = add(fo, F.tag.box);
  boxes["Featured.RarityTag"] = add(fo, F.rarity.box);
  boxes["Featured.Timer.Pill"] = add(fo, F.timer.pill);
  boxes["Featured.Price.BuyBtn"] = add(fo, F.buy.box);
  boxes["Featured.Price.Discount"] = add(fo, F.disc.box);
  boxes["Featured.Price.OldPrice"] = ctr(fo[0] + F.oldTag.c[0], fo[1] + F.oldTag.c[1], F.oldTag.w, F.oldTag.h);
  boxes["Featured.SplatOnBorder"] = ctr(fo[0] + F.onBorder[0], fo[1] + F.onBorder[1], F.onBorder[2], F.onBorder[3]);
  boxes["DailyDeals.Header"] = G.heads.deals.box;
  boxes["CurrencyPacks.Header"] = G.heads.packs.box;
  for (const [sec, list] of [["DailyDeals", G.cards.deals], ["CurrencyPacks", G.cards.packs]]) list.forEach((c, i) => {
    const p = `${sec}.Card${i + 1}`, o = c.box;
    boxes[p] = c.box;
    boxes[p + ".Face"] = add(o, G.card.face);
    boxes[p + ".Face.Item"] = add(o, G.card.item);
    boxes[p + ".BuyBtn"] = add(o, G.card.buy.box);
  });
  boxes["Left.BackBtn"] = G.back.box;
  for (const [n, c] of [["Coins", G.cur.coin], ["Gems", G.cur.gem]]) {
    boxes[`Right.${n}.Icon`] = c.icon; boxes[`Right.${n}.Holder`] = c.hold; boxes[`Right.${n}.PlusBtn`] = c.plus;
  }
  ["SplatTopLeft", "SplatTopRight", "SplatBottomRight"].forEach((n, i) => { const b = G.behind[i]; boxes["SplatsBehind." + n] = ctr(b[0], b[1], b[2], b[3]); });
  const lines = Object.entries(boxes).map(([p, b]) => `\t\t\t["${p}"] = ${B(b)},`).join("\n");
  return `\t${name} = {\n\t\tView = Vector2.new(${vw}, ${vh}), K = ${r(k * 1e3) / 1e3}, W = ${r(W)}, H = ${r(H)}, ContentW = ${r(G.contentW)}, MaxScroll = ${r(G.maxScroll)},\n\t\tStrip = { ${r(G.stripY[0])}, ${r(G.stripY[1])} }, TagScale = ${r(G.tagScale)}, CardTag = { ${r(8 * G.u)}, ${r(9 * G.u)} },\n\t\tBoxes = {\n${lines}\n\t\t},\n\t},`;
}
console.log(`local GOLD = {\n${gold("Phone", 844, 390, "phone")}\n${gold("Tablet", 1024, 768, "tablet")}\n}`);
