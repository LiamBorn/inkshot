"""planner_dd.js = the skill's planner.js + PARAMS.dedupe (shop2-import, 2026-11-11).
Identical pictures share ONE sheet slot and ONE key: same layers (visible, not cut / moved / hidden text), same
shapes (vector paths, sizes, transforms relative to the picture's node), same paints / strokes / effects / opacity /
blend; colours are ignored for tinted pictures (exported white). Each element keeps its own geometry (a duplicate
gets its node's box + the canonical's render-bound offsets) and its own tint. FinalShop's 17 cards share most art,
so the sheet shrinks by ~3x. Keys are R1..Rn over the UNIQUE pictures; rects.txt lists only those.
usage: python3 make_planner_dd.py  ->  planner_dd.js;  python3 fill_dd.py params.json [--mode tree|sheet|plan] ..."""
import os
SKILL = os.path.expanduser("~/.claude/skills/figma-roblox-ui-import/scripts/planner.js")
src = open(SKILL, encoding="utf-8").read()

def once(old, new):
    global src
    assert src.count(old) == 1, old[:60]
    src = src.replace(old, new)

DEDUPE = r"""
// PARAMS.dedupe (shop2-import 2026-11-11): identical pictures share one sheet slot + key.
const hashStr = s => { let h = 0; for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) >>> 0; return h.toString(36); };
const mul = (A, B) => [[A[0][0] * B[0][0] + A[0][1] * B[1][0], A[0][0] * B[0][1] + A[0][1] * B[1][1], A[0][0] * B[0][2] + A[0][1] * B[1][2] + A[0][2]],
  [A[1][0] * B[0][0] + A[1][1] * B[1][0], A[1][0] * B[0][1] + A[1][1] * B[1][1], A[1][0] * B[0][2] + A[1][1] * B[1][2] + A[1][2]]];
function paintSig(p, tint) {
  const o = [p.type, r2(p.opacity === undefined ? 1 : p.opacity), p.blendMode || ''];
  if (p.type === 'SOLID') { if (!tint) o.push(col(p.color).join()); }
  else if (p.type === 'IMAGE') o.push(p.imageHash, p.scaleMode, JSON.stringify(p.imageTransform || null), p.scalingFactor, p.rotation, JSON.stringify(p.filters || null));
  else if (p.gradientStops) o.push(JSON.stringify(p.gradientStops.map(s => [r2(s.position), col(s.color).join(), r2(s.color.a)])), JSON.stringify(p.gradientTransform.map(r => r.map(r2))));
  return o.join(':');
}
function sigOf(job) {
  const drop = new Set([...(job.hide || []), ...AWAY]);
  const T0 = inv(job.node.absoluteTransform);
  const parts = [job.mode, job.tint ? 'T' : 'C'];
  const walk = (n, top) => {
    if (!top && (n.visible === false || drop.has(n.id))) return;
    const s = [n.type, r2(n.width), r2(n.height)];
    if (!top) s.push(mul(T0, n.absoluteTransform).flat().map(v => Math.round(v * 20) / 20).join(','), 'opacity' in n ? r2(n.opacity) : 1);
    if ('isMask' in n && n.isMask) s.push('mask' + (n.maskType || ''));
    if ('blendMode' in n) s.push(n.blendMode);
    if ('fills' in n && Array.isArray(n.fills)) s.push(visFills(n).map(p => paintSig(p, job.tint)).join('|'));
    if (job.mode !== 'fill') {
      if ('strokes' in n && Array.isArray(n.strokes)) s.push(visStrokes(n).map(p => paintSig(p, job.tint)).join('|') + '/' + (typeof n.strokeWeight === 'number' ? n.strokeWeight : 'mx') + (n.strokeAlign || ''));
      if ('effects' in n) s.push(JSON.stringify(visEffects(n).map(e => [e.type, e.radius, e.spread, e.offset, e.color && col(e.color).join(), e.color && r2(e.color.a)])));
      if ('vectorPaths' in n) { try { s.push(hashStr(JSON.stringify(n.vectorPaths))); } catch (err) { s.push('vp' + n.id); } }
      if (n.type === 'BOOLEAN_OPERATION') s.push(n.booleanOperation);
      if ('cornerRadius' in n) s.push(typeof n.cornerRadius === 'number' ? n.cornerRadius : [n.topLeftRadius, n.topRightRadius, n.bottomLeftRadius, n.bottomRightRadius].join());
      if (n.type === 'ELLIPSE') s.push(JSON.stringify(n.arcData));
      if (n.type === 'TEXT') s.push(n.characters + JSON.stringify(n.fontName) + String(n.fontSize));
      if ('clipsContent' in n) s.push(n.clipsContent ? 'clip' : '');
    }
    parts.push(s.join(';'));
    if (job.mode !== 'fill' && 'children' in n) for (const c of n.children) walk(c, false);
  };
  walk(job.node, true);
  return parts.join('\n');
}
const UNIQUE = [];            // canonical job per sheet slot
if (PARAMS.dedupe) {
  const seen = new Map();
  for (const job of jobs) {
    const sig = sigOf(job);
    if (seen.has(sig)) job.dupOf = seen.get(sig);
    else { seen.set(sig, job); job.slot = UNIQUE.length; UNIQUE.push(job); }
  }
} else jobs.forEach(job => { job.slot = UNIQUE.length; UNIQUE.push(job); });
"""
# 1. compute signatures right before the tree output (so tree mode reports the unique count too)
once("if (PARAMS.mode === 'tree') {", DEDUPE + "\nif (PARAMS.mode === 'tree') {")
once("return { elements: elements.length, pictures: jobs.length, tree:",
     "return { elements: elements.length, pictures: jobs.length, unique: UNIQUE.length, tree:")
# 2. the sheet loop runs over the unique pictures; duplicates take the canonical's key and render offsets
once("jobs.forEach((job, index) => {\n  const key = 'R' + (index + 1);\n  job.el.img = key;",
     "UNIQUE.forEach((job, index) => {\n  const key = 'R' + (index + 1);\n  job.el.img = key;")
once("    if (job.mode === 'raster') Object.assign(job.el, geom(job.node, job.el._parent, [rb.x - box.x - 1, rb.y - box.y - 1, rw, rh], job.el._parentEl));\n    return;",
     "    if (job.mode === 'raster') Object.assign(job.el, geom(job.node, job.el._parent, [rb.x - box.x - 1, rb.y - box.y - 1, rw, rh], job.el._parentEl));\n    job.inNode = [rb.x - box.x - 1, rb.y - box.y - 1, rw, rh];\n    return;")
once("  if (job.mode === 'raster') Object.assign(job.el, geom(job.node, job.el._parent, inNode, job.el._parentEl));\n  cx += rw + PAD;",
     "  if (job.mode === 'raster') Object.assign(job.el, geom(job.node, job.el._parent, inNode, job.el._parentEl));\n  job.inNode = inNode;\n  cx += rw + PAD;")
once("if (PARAMS.mode !== 'plan') {\n  sheet.resizeWithoutConstraints(",
     "for (const job of jobs) if (job.dupOf) {\n  const c = job.dupOf;\n  job.el.img = c.el.img;\n"
     "  if (job.mode === 'raster' && c.inNode) Object.assign(job.el, geom(job.node, job.el._parent, c.inNode, job.el._parentEl));\n}\n"
     "if (PARAMS.mode !== 'plan') {\n  sheet.resizeWithoutConstraints(")
# 3. report counts
once("const meta = { elements: elements.length,", "const meta = { pictures: jobs.length, unique: UNIQUE.length, elements: elements.length,")
open("planner_dd.js", "w", encoding="utf-8").write(src)
print("planner_dd.js", len(src), "chars")
