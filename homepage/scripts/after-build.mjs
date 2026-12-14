// Runs after `npm run build` on Netlify. On the staging site (STAGING=true) it tells search
// engines not to index anything, so staging never competes with aisafetysweden.se.
import { appendFileSync, writeFileSync } from "node:fs";

if (process.env.STAGING === "true") {
  appendFileSync("dist/_headers", "/*\n  X-Robots-Tag: noindex, nofollow\n");
  writeFileSync("dist/robots.txt", "User-agent: *\nDisallow: /\n");
  console.log("STAGING=true: added noindex header and a disallow-all robots.txt");
}
