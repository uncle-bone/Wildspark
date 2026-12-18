#!/usr/bin/env node
// Reduce QuestDropRates' ForeverDB static table to numeric creature records.
// Usage: node generate_wildinfo_forever_rates.mjs Database.lua ForeverDropRates.lua [QuestDropRatesVersion]
// The source Database.lua is GPL-3.0 data from ForeverDB.net; preserve its
// attribution and include the full license with the addon package.

import fs from "node:fs";

const [sourcePath, outputPath, sourceVersion = "unknown"] = process.argv.slice(2);
if (!sourcePath || !outputPath) {
  console.error("Usage: node generate_wildinfo_forever_rates.mjs Database.lua output.lua [QuestDropRatesVersion]");
  process.exit(2);
}

const lines = fs.readFileSync(sourcePath, "utf8").split(/\r?\n/);
const buildLine = lines.find((line) => /ForeverDB\.net.*build/i.test(line));
const build = (buildLine?.match(/build\s+([0-9.]+)/i)?.[1] ?? "unknown").replace(/\.+$/, "");
const releaseDate = new Date().toISOString().slice(0, 10);
const start = lines.findIndex((line) => line.startsWith("QDR.StaticItemsByName = {")) + 1;
if (start === 0) throw new Error("Could not find QDR.StaticItemsByName table");
const end = lines.findIndex((line, i) => i >= start && line === "}");
if (end < 0) throw new Error("Could not find end of QDR.StaticItemsByName table");

const itemPattern = /^\s*(\[(?:\\.|[^\]])+\])\s*=\s*\{(.*)\},\s*$/;
const sourcePattern = /\{\s*mob\s*=\s*("(?:\\.|[^"\\])*")([^{}]*)\}/g;
const items = [];
let sourceCount = 0;
for (const line of lines.slice(start, end)) {
  const item = line.match(itemPattern);
  if (!item) throw new Error(`Could not parse item row: ${line.slice(0, 100)}`);
  const [, name, body] = item;
  if (/\bisWorldDrop\s*=\s*true\b/.test(body)) continue;
  const sourcesAt = body.indexOf("sources = {");
  if (sourcesAt < 0) continue;
  const tail = body.slice(sourcesAt + "sources = {".length);
  const sources = [];
  for (const match of tail.matchAll(sourcePattern)) {
    const fields = match[2];
    if (/\bisObject\s*=\s*true\b/.test(fields)) continue;
    const rate = fields.match(/\brate\s*=\s*([\d.]+)/);
    if (!rate || Number(rate[1]) <= 0) continue;
    const kills = fields.match(/\bkills\s*=\s*(\d+)/);
    sources.push(`{ mob = ${match[1]}, rate = ${rate[1]}${kills ? `, kills = ${kills[1]}` : ""} }`);
  }
  if (sources.length === 0) continue;
  sourceCount += sources.length;
  const rate = body.match(/\brate\s*=\s*([\d.]+)/);
  const bestMob = body.match(/\bbestMob\s*=\s*("(?:\\.|[^"\\])*")/);
  const chosen = bestMob ? bestMob[1] : sourcePattern.exec(tail)?.[1];
  sourcePattern.lastIndex = 0;
  if (!chosen) throw new Error(`No best mob for ${name}`);
  items.push(`    ${name} = { ${rate ? `rate = ${rate[1]}, ` : ""}bestMob = ${chosen}, sources = { ${sources.join(", ")} } },`);
}

const output = [
  `-- Adapted numeric creature drop rates from QuestDropRates v${sourceVersion} (generated ${releaseDate}).`,
  `-- Data source: ForeverDB.net build ${build}; public Forever measurements; game-object sources excluded.`,
  `-- ${items.length} quest items with numeric creature rates; ${sourceCount} creature/item rate records.`,
  "-- ForeverDB drop data is GPL-3.0; see ForeverDB-DropData-NOTICE.txt and QuestDropData/LICENSE.txt.",
  "local _, addonNS = ...",
  "local ns = addonNS.WildDropsCore or {}",
  "addonNS.WildDropsCore = ns",
  "ns.ForeverDropRatesByName = {",
  ...items,
  "}",
  "",
].join("\n");
fs.writeFileSync(outputPath, output, "utf8");
console.log(`Wrote ${items.length} items and ${sourceCount} numeric creature/item rates.`);
