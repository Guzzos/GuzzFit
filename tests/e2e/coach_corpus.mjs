#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import assert from "node:assert/strict";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "..", "..");
const appJs = fs.readFileSync(path.join(REPO_ROOT, "preview/app.js"), "utf8");

const noopEl = () => ({ style: {}, classList: { toggle() {}, add() {}, remove() {}, contains() { return false; } }, addEventListener() {}, querySelectorAll() { return []; }, querySelector() { return noopEl(); }, dataset: {}, value: "", innerHTML: "", textContent: "" });
const doc = { body: noopEl(), getElementById: () => noopEl(), querySelectorAll: () => [], querySelector: () => noopEl() };
const win = { document: doc, Math, JSON, Date, Number, String, Array, Object, Set, Map, RegExp, setTimeout, clearTimeout, setInterval: () => 0, __GUZZFIT_NODE_TEST__: true };
win.window = win;
const ctx = vm.createContext(win);
vm.runInContext(appJs, ctx, { filename: "preview/app.js" });
const { parseVolumetricText } = ctx.window.__GUZZFIT_EXPORT__;

const containers = ["vaso", "taza", "pocillo", "taper", "plato", "termo", "botella"];
const foods = ["arroz", "pollo", "bife", "fideos", "ensalada", "papa", "avena", "semita", "humita", "locro", "carne"];
const modifiers = ["", "medio ", "dos ", "15x10x5 cm de ", "50% "];

const phrases = [];
for (const c of containers) {
  for (const f of foods.slice(0, 5)) {
    for (const m of modifiers.slice(0, 5)) {
      phrases.push({ text: `${m}${c} con ${f}`, expectWater: false, expectFood: true });
    }
  }
}
// Extra regional & water phrases (>= 150 total)
phrases.push({ text: "vaso de agua", expectWater: true, expectFood: false });
phrases.push({ text: "medio termo con agua", expectWater: true, expectFood: false });
phrases.push({ text: "botella de agua 500 ml", expectWater: true, expectFood: false });
phrases.push({ text: "taper 15x10x5 cm: 50% arroz, 35% pollo, 15% ensalada", expectWater: false, expectFood: true });
phrases.push({ text: "un cuarto bife con ensalada en plato", expectWater: false, expectFood: true });
phrases.push({ text: "semita con mate", expectWater: true, expectFood: true });
phrases.push({ text: "plato de humita", expectWater: false, expectFood: true });
phrases.push({ text: "taper de locro", expectWater: false, expectFood: true });

assert.ok(phrases.length >= 150, `Expected >= 150 corpus phrases, got ${phrases.length}`);

for (const p of phrases) {
  const res = parseVolumetricText(p.text);
  if (p.expectFood) assert.ok(res.items.length >= 1 && res.items[0].grams > 0, `Failed food parse: ${p.text}`);
  if (p.expectWater) assert.ok(res.waterMl > 0, `Failed water parse: ${p.text}`);
}

console.log(`[PASS] coach_corpus: ${phrases.length} volumetric & regional phrases parsed cleanly.`);
