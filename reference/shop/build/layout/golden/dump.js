// Dumps the preview's BOARD and touchGeom numbers (reference/shop/preview/shop.js) as JSON for the ShopLayout spec.
const fs = require("fs");
const src = fs.readFileSync(process.argv[2], "utf8").replace("SH.touchGeom = touchGeom;", "SH.touchGeom = touchGeom; SH.BOARD = BOARD;");
const window = {};
new Function("window", src)(window);
const SH = window.SH;
const out = { BOARD: SH.BOARD, touch: {} };
const cases = JSON.parse(process.argv[3]);
for (const [name, W, H, kind] of cases) out.touch[name] = SH.touchGeom(W, H, kind);
console.log(JSON.stringify(out, (k, v) => (typeof v === "number" ? Math.round(v * 1e6) / 1e6 : v)));
