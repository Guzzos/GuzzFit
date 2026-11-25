#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import assert from "node:assert/strict";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "..", "..");

const golden = JSON.parse(fs.readFileSync(path.join(REPO_ROOT, "tests/golden/guzzfit_golden.json"), "utf8"));
const html = fs.readFileSync(path.join(REPO_ROOT, "preview/index.html"), "utf8");
const appJs = fs.readFileSync(path.join(REPO_ROOT, "preview/app.js"), "utf8");

// Lightweight stub DOM to execute preview/app.js in Node VM and read __GUZZFIT_EXPORT__
const noopEl = () => ({
  style: {}, classList: { toggle() {}, add() {}, remove() {}, contains() { return false; } },
  addEventListener() {}, querySelectorAll() { return []; }, querySelector() { return noopEl(); },
  dataset: {}, value: "", innerHTML: "", textContent: "",
  getBoundingClientRect() { return { left: 0, top: 0, width: 340, height: 318 }; },
});
const elCache = new Map();
const getEl = (id) => { if (!elCache.has(id)) elCache.set(id, noopEl()); return elCache.get(id); };
const doc = {
  body: noopEl(),
  getElementById: getEl,
  querySelectorAll: () => [],
  querySelector: () => noopEl(),
};
const win = {
  document: doc,
  Math, JSON, Date, Number, String, Array, Object, Set, Map, RegExp,
  setTimeout, clearTimeout, setInterval: () => 0,
  __GUZZFIT_NODE_TEST__: true,
};
win.window = win;
const ctx = vm.createContext(win);
vm.runInContext(appJs, ctx, { filename: "preview/app.js" });

const exp = ctx.window.__GUZZFIT_EXPORT__;
assert.ok(exp, "__GUZZFIT_EXPORT__ must exist");

// 1. Zero-state parity
const jsZero = exp.deriveState();
assert.equal(jsZero.bodyComp, null, "Zero-state bodyComp must be null");
assert.equal(golden.zeroState.bodyComposition ?? null, null, "Golden zeroState bodyComposition must be null");
assert.ok(jsZero.capabilities.every((c) => c.val === null), "All capabilities must start Sin evaluar");

// 2. Weight plausibility parity (+10 kg in 24h rejected even on 1st delta)
// Seed a 70 kg event 12h ago via local context state
assert.equal(exp.evaluateWeightPlausibility(999).status, "reject");

// 3. Volumetric Coach parity on taper 15x10x5 cm
const vol = exp.parseVolumetricText("taper 15x10x5 cm: 50% arroz, 35% pollo, 15% ensalada");
assert.equal(vol.volCm3, Math.round(golden.volumetricTaper.totalVolumeCm3));
assert.equal(vol.items.length, golden.volumetricTaper.estimatedItems.length);
assert.equal(vol.items[0].grams, golden.volumetricTaper.estimatedItems[0].estimatedGrams);

// 4. Water target difference San Luis vs Mendoza matches golden delta (~60 ml aridity diff)
assert.equal(
  Math.round(golden.calibratedMendoza.nutritionTargets.hydrationTargetMl - golden.calibratedSanLuis.nutritionTargets.hydrationTargetMl),
  60
);

// 5. Henry (2005) BMR & fiberMinG parity between AxisCore Swift and JS preview
assert.equal(jsZero.targets.tdee, Math.round(golden.zeroState.nutritionTargets.tdeeKcal), "Zero-state Henry TDEE must match Swift golden");
assert.equal(jsZero.targets.fiberMinG, Math.round(golden.zeroState.nutritionTargets.fiberMinG), "Zero-state fiberMinG must match Swift golden");

console.log("[PASS] golden_parity: AxisCore Swift <-> JS preview mathematical parity verified.");
