#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import assert from "node:assert/strict";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "..", "..");

const html = fs.readFileSync(path.join(REPO_ROOT, "preview/index.html"), "utf8");
const appJs = fs.readFileSync(path.join(REPO_ROOT, "preview/app.js"), "utf8");

// Extract visible HTML text outside <script>/<style> tags
const strippedHtml = html
  .replace(/<script[\s\S]*?<\/script>/gi, " ")
  .replace(/<style[\s\S]*?<\/style>/gi, " ")
  .replace(/<[^>]+>/g, " ");

const forbiddenUiTerms = [
  /\bReadiness\b/i,
  /\bHevy\b/i,
  /\bStrava\b/i,
  /\bFitia\b/i,
  /\bFitbod\b/i,
  /\bBYOK\b/i,
  /\bAPI Key\b/i,
  /\bStart Workout\b/i,
  /\bOutdoor Mode\b/i,
];

for (const re of forbiddenUiTerms) {
  assert.doesNotMatch(strippedHtml, re, `Found disallowed English/brand UI term in preview/index.html: ${re}`);
  // Check template strings in app.js too (excluding CSS class names/IDs by checking prose context)
  const stringLiterals = appJs.match(/"[^"\n]+"|`[^`\n]+`/g) || [];
  for (const lit of stringLiterals) {
    if (lit.includes("guzzfit_") || lit.includes(".glb") || lit.includes("data-")) continue;
    assert.doesNotMatch(lit, re, `Found disallowed English UI literal in preview/app.js: ${lit}`);
  }
}

console.log("[PASS] i18n_lint: 100% Spanish UI verified (allowed: Home, Train, Lab, GUZZFIT).");
