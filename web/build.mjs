// Front-end build step for notes-api: copies web/src to dist and stamps the build time.
// Uses only Node.js built-in modules, so `npm ci` installs nothing.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";

const stamp = new Date().toISOString();
const html = readFileSync("web/src/index.html", "utf8").replace("__BUILD_STAMP__", stamp);
mkdirSync("dist", { recursive: true });
writeFileSync("dist/index.html", html);
console.log(`Built dist/index.html (${stamp})`);
