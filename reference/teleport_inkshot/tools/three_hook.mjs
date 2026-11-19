// Node resolve hook: bare 'three' / 'three/addons/*' -> INKWAVE's vendored copy (reference/inkwave/vendor/three).
import { pathToFileURL } from 'node:url';
import path from 'node:path';
const V = path.resolve(import.meta.dirname, '../../inkwave/vendor/three');
export async function resolve(spec, ctx, next) {
  if (spec === 'three') return { url: pathToFileURL(path.join(V, 'build/three.module.js')).href, shortCircuit: true };
  if (spec.startsWith('three/addons/')) return { url: pathToFileURL(path.join(V, 'jsm', spec.slice(13))).href, shortCircuit: true };
  return next(spec, ctx);
}
