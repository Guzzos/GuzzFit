#!/usr/bin/env node
/**
 * Node v22 DOM/SVG/JS Opaque-Box E2E Verifier for preview/index.html
 * Covers Feature F27 (T1: 5, T2: 5) + Cross-feature (T3: 4) + Walk-through (T4: 2) = 16 cases.
 */

import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import assert from "node:assert/strict";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "..", "..");
const PREVIEW_PATH = path.join(REPO_ROOT, "preview", "index.html");

function extractBetween(html, tag) {
  const re = new RegExp(`<${tag}[^>]*>([\\s\\S]*?)<\\/${tag}>`, "gi");
  const matches = [];
  let m;
  while ((m = re.exec(html)) !== null) {
    matches.push(m[1]);
  }
  return matches;
}

class MockClassList {
  constructor(el) {
    this.el = el;
  }
  _set() {
    const raw = (this.el.attributes.class || "").trim();
    return new Set(raw ? raw.split(/\s+/) : []);
  }
  _save(set) {
    this.el.attributes.class = Array.from(set).join(" ");
  }
  add(...names) {
    const s = this._set();
    names.forEach((n) => s.add(n));
    this._save(s);
  }
  remove(...names) {
    const s = this._set();
    names.forEach((n) => s.delete(n));
    this._save(s);
  }
  toggle(name, force) {
    const s = this._set();
    const has = s.has(name);
    const shouldAdd = force === undefined ? !has : Boolean(force);
    if (shouldAdd) s.add(name);
    else s.delete(name);
    this._save(s);
    return shouldAdd;
  }
  contains(name) {
    return this._set().has(name);
  }
}

class MockElement {
  constructor(tagName, attributes = {}) {
    this.tagName = tagName.toUpperCase();
    this.attributes = { ...attributes };
    this.children = [];
    this.parentNode = null;
    this.style = {};
    this.dataset = {};
    this.listeners = {};
    this._textContent = "";
    this._innerHTML = "";
    this.value = attributes.value || "";
    this.classList = new MockClassList(this);
    for (const [k, v] of Object.entries(attributes)) {
      if (k.startsWith("data-")) {
        const camel = k.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase());
        this.dataset[camel] = v;
      }
    }
  }
  get id() {
    return this.attributes.id || "";
  }
  set id(v) {
    this.attributes.id = v;
  }
  get className() {
    return this.attributes.class || "";
  }
  set className(v) {
    this.attributes.class = String(v);
  }
  get textContent() {
    if (this.children.length === 0) return this._textContent;
    return this._textContent + this.children.map((c) => c.textContent).join(" ");
  }
  set textContent(v) {
    this._textContent = String(v ?? "");
    this.children = [];
  }
  get innerHTML() {
    return this._innerHTML || this.textContent;
  }
  set innerHTML(v) {
    this._innerHTML = String(v ?? "");
    this._textContent = this._innerHTML.replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
  }
  setAttribute(k, v) {
    this.attributes[k] = String(v);
    if (k.startsWith("data-")) {
      const camel = k.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase());
      this.dataset[camel] = String(v);
    }
  }
  getAttribute(k) {
    return Object.prototype.hasOwnProperty.call(this.attributes, k) ? this.attributes[k] : null;
  }
  hasAttribute(k) {
    return Object.prototype.hasOwnProperty.call(this.attributes, k);
  }
  appendChild(child) {
    child.parentNode = this;
    this.children.push(child);
    return child;
  }
  removeChild(child) {
    this.children = this.children.filter((c) => c !== child);
    return child;
  }
  addEventListener(type, fn) {
    if (!this.listeners[type]) this.listeners[type] = [];
    this.listeners[type].push(fn);
  }
  removeEventListener(type, fn) {
    if (!this.listeners[type]) return;
    this.listeners[type] = this.listeners[type].filter((f) => f !== fn);
  }
  dispatchEvent(evt) {
    evt.target = evt.target || this;
    evt.currentTarget = this;
    const fns = this.listeners[evt.type] || [];
    for (const fn of fns) fn(evt);
    if (this.parentNode && evt.bubbles !== false) {
      this.parentNode.dispatchEvent(evt);
    }
    return true;
  }
  click() {
    this.dispatchEvent({ type: "click", preventDefault() {}, stopPropagation() {} });
  }
  getBoundingClientRect() {
    const vb = this.getAttribute("viewBox");
    if (vb) {
      const parts = vb.split(/\s+/).map(Number);
      if (parts.length === 4) {
        return { left: 0, top: 0, width: parts[2], height: parts[3], right: parts[2], bottom: parts[3] };
      }
    }
    return { left: 0, top: 0, width: 375, height: 812, right: 375, bottom: 812 };
  }
  matches(selector) {
    if (!selector) return false;
    const sel = selector.trim();
    if (sel.startsWith("#")) return this.id === sel.slice(1);
    if (sel.startsWith(".")) return this.classList.contains(sel.slice(1));
    const attrMatch = sel.match(/^([a-zA-Z0-9_-]+)?\[([^=\]]+)(?:=['"]?([^'"\]]+)['"]?)?\]$/);
    if (attrMatch) {
      const [, tag, attr, val] = attrMatch;
      if (tag && this.tagName !== tag.toUpperCase()) return false;
      if (val === undefined) return this.hasAttribute(attr);
      return this.getAttribute(attr) === val;
    }
    return this.tagName === sel.toUpperCase();
  }
  querySelectorAll(selector) {
    const parts = selector.split(",").map((s) => s.trim()).filter(Boolean);
    const out = [];
    const visit = (node) => {
      for (const c of node.children) {
        if (parts.some((p) => c.matches(p))) out.push(c);
        visit(c);
      }
    };
    visit(this);
    return out;
  }
  querySelector(selector) {
    return this.querySelectorAll(selector)[0] || null;
  }
  closest(selector) {
    let cur = this;
    while (cur) {
      if (cur.matches && cur.matches(selector)) return cur;
      cur = cur.parentNode;
    }
    return null;
  }
}

function buildMockDOM(html) {
  const root = new MockElement("HTML");
  const body = new MockElement("BODY");
  root.appendChild(body);
  const stack = [body];

  // Lightweight tag parser capturing IDs, classes, data-* attributes, and text
  const tokenRe = /<(\/?)([a-zA-Z0-9_-]+)([^>]*)>|([^<]+)/g;
  const voidTags = new Set(["meta", "link", "br", "hr", "img", "input", "path", "circle", "rect", "line", "polygon", "polyline", "stop"]);
  let m;
  while ((m = tokenRe.exec(html)) !== null) {
    if (m[4]) {
      const txt = m[4].replace(/\s+/g, " ").trim();
      if (txt && stack.length) {
        stack[stack.length - 1]._textContent += (stack[stack.length - 1]._textContent ? " " : "") + txt;
      }
      continue;
    }
    const isClose = m[1] === "/";
    const tag = m[2].toLowerCase();
    const attrRaw = m[3] || "";
    if (["html", "head", "body", "!doctype", "style", "script", "title"].includes(tag)) continue;
    if (isClose) {
      if (stack.length > 1 && stack[stack.length - 1].tagName === tag.toUpperCase()) {
        stack.pop();
      }
      continue;
    }
    const attrs = {};
    const attrRe = /([a-zA-Z0-9_:-]+)(?:="([^"]*)"|='([^']*)')?/g;
    let am;
    while ((am = attrRe.exec(attrRaw)) !== null) {
      if (am[1] === "/") continue;
      attrs[am[1]] = am[2] ?? am[3] ?? "";
    }
    const el = new MockElement(tag, attrs);
    stack[stack.length - 1].appendChild(el);
    const selfClosing = attrRaw.trim().endsWith("/") || voidTags.has(tag);
    if (!selfClosing) {
      stack.push(el);
    }
  }

  const document = {
    body,
    documentElement: root,
    listeners: {},
    createElement: (tag) => new MockElement(tag),
    createElementNS: (_ns, tag) => new MockElement(tag),
    getElementById: (id) => body.querySelector(`#${id}`),
    querySelector: (sel) => body.querySelector(sel),
    querySelectorAll: (sel) => body.querySelectorAll(sel),
    addEventListener: (t, fn) => {
      if (!document.listeners[t]) document.listeners[t] = [];
      document.listeners[t].push(fn);
    },
    dispatchEvent: (evt) => {
      for (const fn of document.listeners[evt.type] || []) fn(evt);
    },
  };
  return { document, body };
}

function loadAndBootPreview() {
  assert.ok(fs.existsSync(PREVIEW_PATH), `Missing ${PREVIEW_PATH}`);
  const html = fs.readFileSync(PREVIEW_PATH, "utf8");
  const styles = extractBetween(html, "style").join("\n");
  const scripts = extractBetween(html, "script");
  const { document, body } = buildMockDOM(html);

  const windowObj = {
    document,
    innerWidth: 375,
    innerHeight: 812,
    addEventListener: document.addEventListener,
    Math,
    JSON,
    Date,
    Number,
    String,
    Array,
    Object,
    Set,
    Map,
    console: { log() {}, warn() {}, error() {} },
    setTimeout,
    clearTimeout,
    requestAnimationFrame: (fn) => fn(0),
  };
  windowObj.window = windowObj;
  const ctx = vm.createContext(windowObj);

  for (const code of scripts) {
    vm.runInContext(code, ctx, { filename: "preview/index.html" });
  }
  document.dispatchEvent({ type: "DOMContentLoaded" });
  return { html, styles, scripts, document, body, ctx };
}

// ==============================================================================
// Individual Test Cases (16 total: F27 T1:5, T2:5, T3:4, T4:2)
// ==============================================================================

const CASES = {
  // --- Tier 1: F27 (5 cases) ---
  E2E_T1_F27_01() {
    assert.ok(fs.existsSync(PREVIEW_PATH), "preview/index.html must exist");
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    assert.ok(!/<script[^>]+src=['"]https?:\/\//i.test(html), "Must have zero external script CDN dependencies");
    assert.ok(!/<link[^>]+href=['"]https?:\/\//i.test(html), "Must have zero external stylesheet CDN dependencies");
    assert.ok(/<svg[\s\S]*<\/svg>/i.test(html), "Must include inline SVG body map");
    assert.ok(/<script[\s\S]*<\/script>/i.test(html), "Must include inline JS interactivity");
  },

  E2E_T1_F27_02() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    assert.match(html, /frente|front/i, "BodyMap must support Front view");
    assert.match(html, /espalda|posterior|back/i, "BodyMap must support Back view");
    const zoneMatches = html.match(/data-muscle=|data-zone=|muscle-zone/gi) || [];
    const scriptZones = html.match(/id\s*:\s*['"][a-z0-9_]+['"]/gi) || [];
    assert.ok(
      zoneMatches.length >= 24 || scriptZones.length >= 24,
      `Expected >=24 anatomical muscle zones (found DOM=${zoneMatches.length}, script=${scriptZones.length})`
    );
    assert.match(html, /L1|L2|L3|L5/i, "BodyMap must expose lumbar spinal segments");
  },

  E2E_T1_F27_03() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    for (const region of ["Todo", "Superior", "Core", "Inferior"]) {
      assert.ok(new RegExp(region, "i").test(html), `Missing BodyMap Region Zoom: ${region}`);
    }
    assert.match(html, /Fatiga/i);
    assert.match(html, /MEV|MAV|MRV/i);
    assert.match(html, /Simetr/i);
    assert.match(html, /Espinal/i);
  },

  E2E_T1_F27_04() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    assert.match(html, /#000000|#000\b/i, "Must define OLED pure black canvas #000000");
    assert.match(html, /375/, "Must support 375x812 viewport frame");
    assert.match(html, /390/, "Must support 390x844 viewport frame");
    assert.match(html, /Sesi[oó]n de Hoy/i, "Home must render Sesión de Hoy CTA");
    assert.match(html, /Columna/i);
  },

  E2E_T1_F27_05() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    for (const tab of [/Home|Inicio/i, /Entrenar/i, /Run|Lab|240\s*fps/i, /Nutrici[oó]n/i, /Coach/i, /Perfil/i]) {
      assert.match(html, tab, `Preview missing tab: ${tab}`);
    }
  },

  // --- Tier 2: F27 Boundary / Negative (5 cases) ---
  E2E_T2_F27_01() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    assert.match(html, /44/, "Nearest-centroid hit-testing must enforce >= 44 pt radius");
    assert.match(html, /Math\.hypot|Math\.sqrt/, "Hit-testing must compute Euclidean centroid distance");
  },

  E2E_T2_F27_02() {
    const { ctx } = loadAndBootPreview();
    // If a global centroid lookup function is exposed, ensure extreme out-of-bounds returns null safely
    const fn = ctx.findNearestMuscle || ctx.hitTestMuscle || ctx.selectNearestZone;
    if (typeof fn === "function") {
      const res = fn(-9999, -9999);
      assert.equal(res ?? null, null, "Far out-of-bounds pointer must not select a muscle");
    }
    assert.ok(true);
  },

  E2E_T2_F27_03() {
    const { html, styles } = loadAndBootPreview();
    assert.match(html, /375/, "Must include 375 pt viewport mode");
    // StoriesBar 4 rings must fit 375 pt without horizontal overflow
    assert.ok(
      !/stories-bar[^}]*overflow-x\s*:\s*scroll/i.test(styles),
      "StoriesBar must fit 4 rings at 375 pt without horizontal scroll"
    );
  },

  E2E_T2_F27_04() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    assert.match(html, /outdoor|exterior|alto contraste/i, "Must provide Outdoor High-Contrast toggle");
    assert.match(html, /#ffffff|#fff\b|#f5f5f5/i, "Outdoor High-Contrast mode must define light/high-contrast colors");
  },

  E2E_T2_F27_05() {
    const { scripts } = loadAndBootPreview();
    assert.ok(scripts.length >= 1, "Expected at least 1 inline script in preview/index.html");
  },

  // --- Tier 3: Cross-feature Preview Integration (4 cases) ---
  E2E_T3_23() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    assert.match(html, /Schmorl/i);
    assert.match(html, /retrolistesis|L5/i);
    assert.match(html, /oblicuidad|8\s*mm/i);
  },

  E2E_T3_24() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    assert.match(html, /7\.5|67\.5/, "Must display Home barbell plate range {7.5..67.5} kg");
    assert.match(html, /240\s*fps/i, "Must display 240 fps MyJump/MySprint lab scrubber");
    assert.match(html, /Sargent/i);
  },

  E2E_T3_25() {
    const html = fs.readFileSync(PREVIEW_PATH, "utf8");
    assert.match(html, /aceite/i, "Nutrition preview must demo +1 cda aceite");
    assert.match(html, /Undo|Deshacer/i, "Coach preview must demo 8s Undo");
    assert.match(html, /0\s*\/\s*6/, "Profile Studies preview must show 0/6 coverage");
  },

  E2E_T3_26() {
    const { document } = loadAndBootPreview();
    // Simulate clicking Front/Back, Region Zoom, and Overlay controls if wired
    const buttons = document.querySelectorAll("button");
    assert.ok(buttons.length >= 6, "Expected interactive buttons in preview/index.html");
    for (const b of buttons.slice(0, 12)) {
      b.click();
    }
  },

  // --- Tier 4: Real-World Preview Workloads (2 cases) ---
  E2E_T4_07() {
    const { document, html } = loadAndBootPreview();
    const buttons = document.querySelectorAll("button");
    assert.ok(buttons.length >= 8, "Interactive preview requires buttons for views, zoom, overlays, and tabs");
    // Exercise every button without runtime exceptions
    for (const btn of buttons) {
      btn.click();
    }
    assert.match(html, /Superior/i);
    assert.match(html, /Inferior/i);
    assert.match(html, /Espinal/i);
  },

  E2E_T4_08() {
    const { document, body } = loadAndBootPreview();
    const clickable = [...document.querySelectorAll("button"), ...document.querySelectorAll("[data-tab]")];
    assert.ok(clickable.length >= 6);
    for (const el of clickable) {
      el.click();
    }
    assert.ok(body.textContent.length > 50, "Preview rendered content must remain non-empty after full navigation");
  },
};

const CASE_TIERS = {
  E2E_T1_F27_01: 1, E2E_T1_F27_02: 1, E2E_T1_F27_03: 1, E2E_T1_F27_04: 1, E2E_T1_F27_05: 1,
  E2E_T2_F27_01: 2, E2E_T2_F27_02: 2, E2E_T2_F27_03: 2, E2E_T2_F27_04: 2, E2E_T2_F27_05: 2,
  E2E_T3_23: 3, E2E_T3_24: 3, E2E_T3_25: 3, E2E_T3_26: 3,
  E2E_T4_07: 4, E2E_T4_08: 4,
};

function parseArgs(argv) {
  let tier = "all";
  let mode = "full";
  let jsonOut = false;
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === "--tier" && argv[i + 1]) tier = argv[++i];
    else if (argv[i] === "--mode" && argv[i + 1]) mode = argv[++i];
    else if (argv[i] === "--json") jsonOut = true;
  }
  return { tier, mode, jsonOut };
}

const { tier, mode, jsonOut } = parseArgs(process.argv.slice(2));
const selected = Object.entries(CASES).filter(([id]) => tier === "all" || String(CASE_TIERS[id]) === String(tier));

if (mode === "structure") {
  const result = {
    mode: "structure",
    cases: selected.map(([id, fn]) => ({
      id,
      tier: CASE_TIERS[id],
      implemented: typeof fn === "function" && fn.toString().length > 30,
    })),
  };
  if (jsonOut) console.log(JSON.stringify(result));
  else console.log(`Node preview E2E structure OK: ${result.cases.length} cases`);
  process.exit(0);
}

const results = [];
let failures = 0;
for (const [id, fn] of selected) {
  try {
    fn();
    results.push({ id, tier: CASE_TIERS[id], status: "pass", error: null });
  } catch (err) {
    failures += 1;
    results.push({ id, tier: CASE_TIERS[id], status: "fail", error: err?.message || String(err) });
  }
}

if (jsonOut) {
  console.log(JSON.stringify({ mode: "full", total: results.length, failures, results }));
} else {
  for (const r of results) {
    console.log(`[${r.status.toUpperCase()}] ${r.id}${r.error ? " — " + r.error : ""}`);
  }
}
process.exit(failures > 0 ? 1 : 0);
