// Node module hooks: resolve the browser import map of INKWAVE ("three" + "three/addons/") to the repo's vendored copy.
// Usage: node --import ./tools/register-three.mjs … with INKWAVE_SRC pointing at an extracted source tree.
import { pathToFileURL } from 'node:url';
import path from 'node:path';

const root = process.env.INKWAVE_SRC;

export async function resolve(specifier, context, next) {
  if (specifier === 'three') return next(pathToFileURL(path.join(root, 'vendor/three/build/three.module.js')).href, context);
  if (specifier.startsWith('three/addons/')) {
    return next(pathToFileURL(path.join(root, 'vendor/three/jsm', specifier.slice('three/addons/'.length))).href, context);
  }
  return next(specifier, context);
}
