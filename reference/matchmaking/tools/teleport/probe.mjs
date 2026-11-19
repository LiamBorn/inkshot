// Evaluates expressions in the preview after a still (debugging aid). node tools/teleport/probe.mjs <demo> <t> <expr>  (port 9994)
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { openChrome, sleep } from "./cdp.mjs";
const here = path.dirname(fileURLToPath(import.meta.url));
const page = pathToFileURL(path.resolve(here, "../../preview/teleport/record.html")).href;
const [, , demo, t, expr] = process.argv;
const C = await openChrome(9994, "probe");
try {
  await C.send("Page.navigate", { url: page });
  for (let i = 0; i < 300; i++) { await sleep(100); try { if (await C.evaluate("window.isReady === true")) break; } catch {} }
  await C.evaluate(`window.__gp.still(${JSON.stringify(demo)}, ${+t}, false)`);
  console.log(JSON.stringify(await C.evaluate(expr)));
  console.log("page errors:", C.errors.length ? C.errors.join("\n") : "none");
} finally { await C.close(); }
