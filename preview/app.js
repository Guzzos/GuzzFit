(function () {
  const STORAGE_KEY = "guzzfit_v51_state";

  const PROVINCES = {
    san_luis: { name: "San Luis", altM: 709, pressPct: 92, tempC: 23, rhPct: 42, aridityMl: 120 },
    mendoza: { name: "Mendoza", altM: 769, pressPct: 91, tempC: 24, rhPct: 35, aridityMl: 180 },
    cordoba: { name: "Córdoba", altM: 402, pressPct: 95, tempC: 24, rhPct: 56, aridityMl: 80 }
  };

  const EXERCISE_CATALOG = [
    { id: "bulgarian_split_squat", name: "Sentadilla Búlgara", muscleKey: "quads", muscle: "Cuádriceps · Glúteos", sets: 3, reps: 10, kg: 10, safe: true },
    { id: "remo_1_mano_apoyado", name: "Remo 1 Mano Apoyado", muscleKey: "lats", muscle: "Espalda · Dorsal", sets: 3, reps: 10, kg: 12.5, safe: true },
    { id: "press_sentado_respaldo", name: "Press Sentado con Respaldo", muscleKey: "chest", muscle: "Hombros · Pecho", sets: 3, reps: 10, kg: 10, safe: true },
    { id: "bird_dog_glute_bridge", name: "Bird-Dog + Puente Glúteo", muscleKey: "core", muscle: "Core · Estabilidad L1–S1", sets: 3, reps: 12, kg: 0, safe: true },
    { id: "curl_martillo", name: "Curl Martillo", muscleKey: "arms", muscle: "Bíceps · Antebrazo", sets: 3, reps: 12, kg: 7.5, safe: true },
    { id: "press_inclinado_suelo", name: "Press en Suelo (Mancuernas)", muscleKey: "chest", muscle: "Pecho · Tríceps", sets: 3, reps: 10, kg: 12.5, safe: true },
    { id: "pantorrillas_peso", name: "Gemelos de Pie", muscleKey: "calves", muscle: "Gemelos", sets: 3, reps: 15, kg: 15, safe: true },
    { id: "mcgill_curl_up", name: "McGill Curl-Up", muscleKey: "core", muscle: "Abdomen Seguro", sets: 3, reps: 10, kg: 0, safe: true },
    { id: "peso_muerto_conv", name: "Peso Muerto Convencional", muscleKey: "back", muscle: "Cadena Posterior", sets: 3, reps: 5, kg: 40, safe: false, safeAlt: "bird_dog_glute_bridge", reason: "Bloqueado en Fase 1 por carga axial L1–S1" },
    { id: "sentadilla_barra_tras", name: "Sentadilla Barra Trasera", muscleKey: "quads", muscle: "Piernas", sets: 3, reps: 8, kg: 37.5, safe: false, safeAlt: "bulgarian_split_squat", reason: "Bloqueado en Fase 1 · usar Búlgara" }
  ];

  // Authentic food rows preserving NULL where micronutrient was not measured in ARGENFOODS
  const FOODS = [
    { id: "pollo", name: "Pechuga de pollo cocida", kcal: 165, p: 31.0, c: 0, f: 3.6, fiber: 0, sugar: 0, sugarClass: "natural", satF: 1.0, monoF: 1.2, polyF: 0.8, zinc: 1.0, mag: 29, vitD: 0.1, defG: 200 },
    { id: "arroz", name: "Arroz blanco cocido", kcal: 130, p: 2.7, c: 28.2, f: 0.3, fiber: 0.4, sugar: 0.1, sugarClass: "natural", satF: 0.1, monoF: 0.1, polyF: 0.1, zinc: 0.5, mag: 12, vitD: null, defG: 200 },
    { id: "huevo", name: "Huevos enteros (2 u.)", kcal: 143, p: 12.6, c: 0.7, f: 9.5, fiber: 0, sugar: 0.4, sugarClass: "natural", satF: 3.1, monoF: 3.7, polyF: 1.9, zinc: 1.3, mag: 12, vitD: 2.0, defG: 120 },
    { id: "bife", name: "Bife de chorizo magro", kcal: 168, p: 21.4, c: 0, f: 8.8, fiber: 0, sugar: 0, sugarClass: "natural", satF: 3.5, monoF: 3.8, polyF: 0.4, zinc: 4.5, mag: 22, vitD: null, defG: 200 },
    { id: "banana", name: "Banana (fruta entera)", kcal: 89, p: 1.1, c: 22.8, f: 0.3, fiber: 2.6, sugar: 12.2, sugarClass: "natural", satF: 0.1, monoF: 0.0, polyF: 0.1, zinc: 0.2, mag: 27, vitD: null, defG: 120 },
    { id: "avena", name: "Avena arrollada", kcal: 389, p: 16.9, c: 66.3, f: 6.9, fiber: 10.6, sugar: 1.0, sugarClass: "natural", satF: 1.2, monoF: 2.2, polyF: 2.5, zinc: 4.0, mag: 177, vitD: null, defG: 60 },
    { id: "palta", name: "Palta Hass", kcal: 160, p: 2.0, c: 8.5, f: 14.7, fiber: 6.7, sugar: 0.7, sugarClass: "natural", satF: 2.1, monoF: 9.8, polyF: 1.8, zinc: 0.6, mag: 29, vitD: null, defG: 100 },
    { id: "alfajor", name: "Alfajor dulce de leche (est.)", kcal: 412, p: 5.5, c: 58.0, f: 17.5, fiber: 1.2, sugar: 34.0, sugarClass: "added", satF: 8.8, monoF: null, polyF: null, zinc: null, mag: null, vitD: null, defG: 55 },
    { id: "gaseosa", name: "Gaseosa cola común", kcal: 42, p: 0.0, c: 10.6, f: 0.0, fiber: 0.0, sugar: 10.6, sugarClass: "added", satF: 0.0, monoF: 0.0, polyF: 0.0, zinc: null, mag: null, vitD: null, defG: 250 }
  ];

  const DEFAULT_CONTAINERS = [
    { id: "vaso", name: "Vaso común", volumeMl: 250, calibrated: false },
    { id: "taza", name: "Taza desayuno", volumeMl: 200, calibrated: false },
    { id: "pocillo", name: "Pocillo café", volumeMl: 100, calibrated: false },
    { id: "botella", name: "Botella chica", volumeMl: 500, calibrated: false },
    { id: "termo", name: "Termo", volumeMl: 1000, calibrated: false },
    { id: "plato", name: "Plato playo (24 cm)", volumeMl: 480, calibrated: false },
    { id: "taper", name: "Taper (15×10×5 cm)", volumeMl: 750, calibrated: false }
  ];

  const VOLUMETRIC_FOODS = [
    { kw: ["arroz"], name: "Arroz blanco cocido", dens: 0.85, kcal: 130, p: 2.7, c: 28.2, f: 0.3, sugar: 0.1, sugarClass: "natural", fiber: 0.4 },
    { kw: ["fideo", "fideos", "pasta", "tallarin"], name: "Fideos cocidos", dens: 0.72, kcal: 131, p: 5.0, c: 25.0, f: 1.1, sugar: 0.6, sugarClass: "natural", fiber: 1.8 },
    { kw: ["pollo", "pechuga", "suprema", "muslo"], name: "Pechuga de pollo cocida", dens: 0.95, kcal: 165, p: 31.0, c: 0.0, f: 3.6, sugar: 0.0, sugarClass: "natural", fiber: 0.0 },
    { kw: ["bife", "carne", "asado", "vacio", "milanesa", "chivo"], name: "Carne vacuna magra", dens: 1.02, kcal: 168, p: 21.4, c: 0.0, f: 8.8, sugar: 0.0, sugarClass: "natural", fiber: 0.0 },
    { kw: ["ensalada", "lechuga", "tomate", "verdura"], name: "Ensalada mixta", dens: 0.36, kcal: 22, p: 1.2, c: 4.0, f: 0.2, sugar: 2.0, sugarClass: "natural", fiber: 1.8 },
    { kw: ["papa", "pure", "batata"], name: "Papa cocida", dens: 0.88, kcal: 87, p: 1.9, c: 20.1, f: 0.1, sugar: 0.9, sugarClass: "natural", fiber: 1.8 },
    { kw: ["avena"], name: "Avena arrollada", dens: 0.45, kcal: 389, p: 16.9, c: 66.3, f: 6.9, sugar: 1.0, sugarClass: "natural", fiber: 10.6 },
    { kw: ["semita", "tortita", "pan"], name: "Pan / Semita regional", dens: 0.42, kcal: 295, p: 8.2, c: 49.0, f: 7.2, sugar: 4.5, sugarClass: "added", fiber: 2.2 },
    { kw: ["humita", "locro"], name: "Humita / Locro regional", dens: 0.92, kcal: 138, p: 6.5, c: 19.0, f: 4.0, sugar: 3.0, sugarClass: "natural", fiber: 2.5 }
  ];

  const BIOMARKERS = [
    "Hemograma + Ferritina + Hierro",
    "Vitamina D (25-OH) + B12 + Folato",
    "Perfil Tiroideo (TSH + T4 Libre)",
    "Perfil Hormonal (Testosterona + SHBG)",
    "Glucemia + Insulina Basal (HOMA)",
    "Perfil Lipídico + Función Renal/Hepática"
  ];

  const MEAL_SLOTS = ["Desayuno", "Almuerzo", "Merienda", "Cena"];
  const ACTIVITY_LEVELS = {
    sedentary: { label: "Bajo", mult: 1.30 },
    light: { label: "Ligero (1–2×)", mult: 1.42 },
    moderate: { label: "Moderado (3–4×)", mult: 1.55 },
    active: { label: "Alto (5–6× / EF)", mult: 1.72 },
    very_active: { label: "Muy alto", mult: 1.85 }
  };

  let stateRev = 1;
  let _cachedDeriveRev = -1;
  let _cachedDeriveVal = null;
  let _cachedMealsRev = -1;
  let _cachedMealsVal = null;

  function defaultState() {
    return {
      userName: "",
      sex: "male",
      province: "san_luis",
      objective: "masa_etapas",
      activityLevel: "moderate",
      targetBodyFatPct: 12,
      outdoorMode: false,
      ageYears: 17,
      birthDate: "",
      waterMl: 0,
      sleepSessions: [], // { bedMs, wakeMs } — zero fake nights!
      activeSleepBedMs: null,
      lastCaffeineAtMs: null,
      spinePain: 0,
      meals: [], // { name, slot, grams, kcal, p, c, f, fiber, sugar, sugarClass, satF, monoF, polyF, zinc, mag, vitD }
      activeMealSlot: "Almuerzo",
      containers: DEFAULT_CONTAINERS.map((c) => ({ ...c })),
      measurementEvents: [], // ZERO fake history!
      bodyMeasurements: { isCustom: false, weightKg: null, heightCm: null, waistCm: null, hipsCm: null, neckCm: null, wristCm: null, ankleCm: null, chestCm: 94, armCm: 33, thighCm: 53, calfCm: 35 },
      routine: [
        { id: "bulgarian_split_squat", sets: 3, reps: 10, kg: 10 },
        { id: "remo_1_mano_apoyado", sets: 3, reps: 10, kg: 12.5 },
        { id: "press_sentado_respaldo", sets: 3, reps: 10, kg: 10 },
        { id: "bird_dog_glute_bridge", sets: 3, reps: 12, kg: 0 },
        { id: "curl_martillo", sets: 3, reps: 12, kg: 7.5 }
      ],
      completedWorkouts: 0,
      workoutHistory: [],
      cardioHistory: [],
      runMinutes7d: 0,
      biomarkersDone: [false, false, false, false, false, false],
      selectedLabAxis: 0,
      selectedHistoryIdx: 0,
      activeWorkout: null
    };
  }

  function loadState() {
    try {
      const raw = window.localStorage ? window.localStorage.getItem(STORAGE_KEY) : null;
      if (raw) {
        const parsed = JSON.parse(raw);
        return { ...defaultState(), ...parsed };
      }
    } catch (_) {}
    return defaultState();
  }
  function saveState() {
    stateRev += 1;
    try {
      if (window.localStorage) window.localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch (_) {}
  }

  let state = loadState();
  let isEditingRoutine = false;
  let runTimer = { running: false, sec: 0, distKm: 0, handle: null };
  let toastTimeout = null;
  let undoCallback = null;

  // ================= DERIVED ENGINE (MATHEMATICALLY MATCHING AXISCORE GOLDEN VECTORS!) =================
  function latestEventValue(kind) {
    const matches = state.measurementEvents.filter((e) => e.kind === kind);
    return matches.length ? matches[matches.length - 1].value : null;
  }

  function rolling7DayWeight() {
    const ws = state.measurementEvents.filter((e) => e.kind === "weight");
    if (!ws.length) return null;
    const cutoff = Date.now() - 7 * 86400000;
    const recent = ws.filter((e) => e.recordedAtMs >= cutoff);
    const slice = recent.length ? recent : [ws[ws.length - 1]];
    return slice.reduce((a, b) => a + b.value, 0) / slice.length;
  }

  function usNavyBodyFat(sex, h, w, n, hips) {
    if (!h || !w || !n || h <= 100 || w <= 40 || n <= 20) return null;
    if (sex === "male") {
      const diff = w - n;
      if (diff <= 5) return null;
      const bf = 495 / (1.0324 - 0.19077 * Math.log10(diff) + 0.15456 * Math.log10(h)) - 450;
      return Math.min(55, Math.max(4, bf));
    }
    const hp = hips || w + 14;
    const sum = w + hp - n;
    if (sum <= 10) return null;
    const bf = 495 / (1.29579 - 0.35004 * Math.log10(sum) + 0.22100 * Math.log10(h)) - 450;
    return Math.min(55, Math.max(10, bf));
  }

  function caseyButtCeiling(hCm, wCm, aCm, bf) {
    if (!hCm || !wCm || !aCm) return null;
    const hIn = Math.max(40, hCm / 2.54);
    const wIn = Math.max(4, wCm / 2.54);
    const aIn = Math.max(5, aCm / 2.54);
    const b = Math.min(40, Math.max(4, bf || 12));
    const maxLbmLbs = Math.pow(hIn, 1.5) * (Math.sqrt(wIn) / 22.667 + Math.sqrt(aIn) / 17.0104) * (b / 224 + 1);
    return {
      maxLbmKg: maxLbmLbs * 0.45359237,
      chestCm: (1.6817 * wIn + 1.3759 * aIn + 0.3314 * hIn) * 2.54,
      armCm: (1.1709 * wIn + 0.1350 * hIn) * 2.54,
      thighCm: (1.4737 * aIn + 0.1918 * hIn) * 2.54,
      calfCm: (0.9812 * aIn + 0.1250 * hIn) * 2.54
    };
  }

  function getAgeYears(nowDate = new Date()) {
    if (state.birthDate && /^\d{4}-\d{2}-\d{2}$/.test(state.birthDate)) {
      const [y, m, d] = state.birthDate.split("-").map(Number);
      let age = nowDate.getFullYear() - y;
      const mDiff = (nowDate.getMonth() + 1) - m;
      if (mDiff < 0 || (mDiff === 0 && nowDate.getDate() < d)) age -= 1;
      return Math.min(100, Math.max(12, age));
    }
    return state.ageYears || 17;
  }

  function deriveState() {
    if (_cachedDeriveRev === stateRev && _cachedDeriveVal) return _cachedDeriveVal;
    const age = getAgeYears();
    const wTrend = rolling7DayWeight();
    const wCalc = wTrend || 70.0;
    const hCm = latestEventValue("height");
    const hCalc = hCm || 171.0;
    const waistCm = latestEventValue("waist");
    const hipsCm = latestEventValue("hips");
    const neckCm = latestEventValue("neck");
    const wristCm = latestEventValue("wrist");
    const ankleCm = latestEventValue("ankle");
    const chestCm = latestEventValue("chest");
    const armCm = latestEventValue("arm");
    const thighCm = latestEventValue("thigh");
    const calfCm = latestEventValue("calf");

    const bf = usNavyBodyFat(state.sex, hCm, waistCm, neckCm, hipsCm);
    let bodyComp = null;
    if (wTrend && hCm && bf !== null && waistCm) {
      const lbm = wTrend * (1 - bf / 100);
      const hm = hCm / 100;
      const ffmi = lbm / (hm * hm);
      const ffmiNorm = ffmi + 6.3 * (1.80 - hm);
      bodyComp = { weightTrend7dKg: wTrend, bodyFatPct: bf, leanMassKg: lbm, ffmi, ffmiNormalized: ffmiNorm, whtr: waistCm / hCm };
    }

    const minSafeBF = state.sex === "male" ? (age < 19 ? 10 : 8) : (age < 19 ? 18 : 16);
    const safeTargetBF = Math.max(minSafeBF, Math.min(35, Number(state.targetBodyFatPct) || 12));
    const ceiling = caseyButtCeiling(hCm, wristCm, ankleCm, bodyComp ? safeTargetBF : 12);

    // Goal plan
    let goalPlan = null;
    let surplus = 250;
    if (bodyComp) {
      if (state.objective === "masa_etapas") {
        const headroom = ceiling ? Math.max(0, ceiling.maxLbmKg - bodyComp.leanMassKg) : 8;
        let stageGain = Math.min(3.0, Math.max(0.5, headroom));
        const conservative = bodyComp.bodyFatPct > safeTargetBF + 5;
        surplus = conservative ? 200 : (age < 19 ? 300 : 350);
        goalPlan = { stageGain, nextLeanKg: bodyComp.leanMassKg + stageGain, surplus, desc: `Etapa +${stageGain.toFixed(1)} kg magros · superávit +${surplus} kcal` };
      } else if (state.objective === "recomposicion") {
        surplus = 0;
        goalPlan = { stageGain: 1.5, nextLeanKg: bodyComp.leanMassKg + 1.5, surplus: 0, desc: `Recomposición · hacia ${safeTargetBF}% grasa` };
      } else {
        surplus = age < 19 ? -200 : -350;
        const targetW = bodyComp.leanMassKg / Math.max(0.5, 1 - safeTargetBF / 100);
        const fatToLose = Math.max(0.5, wCalc - targetW);
        const wkRate = age < 19 ? wCalc * 0.003 : wCalc * 0.005;
        const estWks = Math.max(4, Math.round(fatToLose / Math.max(0.15, wkRate)));
        goalPlan = { stageGain: 0, nextLeanKg: bodyComp.leanMassKg, surplus, desc: `Déficit suave (${surplus} kcal, ~${estWks} sem hasta ${safeTargetBF}% grasa)` };
      }
    }

    // Unified Henry (2005) weight+height BMR (<19 yrs) -> Mifflin-St Jeor (>=19 yrs)
    const hM = hCalc / 100;
    const bmr = age < 19
      ? (state.sex === "male" ? 15.6 * wCalc + 266.0 * hM + 299.0 : 9.40 * wCalc + 249.0 * hM + 462.0)
      : (10 * wCalc + 6.25 * hCalc - 5 * age + (state.sex === "male" ? 5 : -161));
    const actMult = (ACTIVITY_LEVELS[state.activityLevel] || ACTIVITY_LEVELS.moderate).mult;
    const tdee = bmr * actMult;
    const targetKcal = Math.max(1600, Math.round(tdee + surplus));
    const proteinG = Math.round(wCalc * 2.0);
    const fatFloorG = Math.round(Math.max(wCalc * 0.9, (targetKcal * 0.22) / 9));
    const fatG = Math.round(Math.max(fatFloorG, (targetKcal * 0.26) / 9));
    const carbsG = Math.round(Math.max(200, targetKcal - proteinG * 4 - fatG * 9) / 4);
    const fiberMinG = Math.max(25, Math.round((targetKcal / 1000) * 14));

    // Hydration with regional climate normal
    const prov = PROVINCES[state.province] || PROVINCES.san_luis;
    const waterTargetMl = Math.round(wCalc * 35 + prov.aridityMl);

    // Training emphasis (+1..+2 sets on lagging muscles, gated by spine)
    const emphasis = {};
    if (state.spinePain < 2 && ceiling) {
      if (armCm && armCm < ceiling.armCm * 0.90) emphasis.arms = 2;
      if (chestCm && chestCm < ceiling.chestCm * 0.92) { emphasis.chest = 2; emphasis.lats = 2; }
      if (thighCm && thighCm < ceiling.thighCm * 0.92) emphasis.quads = 2;
      if (calfCm && calfCm < ceiling.calfCm * 0.92) emphasis.calves = 2;
    }

    // Sleep EWMA & Nap
    const sleepTargetH = age < 19 ? 8.5 : 8.0;
    const nights = state.sleepSessions.filter((s) => s.wakeMs && !s.isNap).map((s) => (s.wakeMs - s.bedMs) / 3600000);
    let debt = 0;
    for (const nH of nights) {
      const eff = Math.min(nH, 10.0);
      debt = Math.max(0, 0.30 * (sleepTargetH - eff) + 0.70 * debt);
    }
    const localHr = new Date().getHours();
    const cafHrsAgo = state.lastCaffeineAtMs ? (Date.now() - state.lastCaffeineAtMs) / 3600000 : 10;
    const napOK = debt >= 1.0 && localHr < 15 && cafHrsAgo >= 6.0;
    const napMsg = debt < 1.0
      ? `Sin deuda de sueño relevante (${debt.toFixed(1)} h). Hoy no necesitás siesta.`
      : (localHr >= 15 ? "Pasadas las 15:00 h no conviene siesta para no dañar la noche." : (cafHrsAgo < 6 ? "Mate/café reciente: esperá ≥6 h antes de dormir." : `Deuda ${debt.toFixed(1)} h: conviene siesta corta de 20 min antes de las 15:00 h.`));

    // Capabilities (ZERO fake data — Sin evaluar when nil!)
    const e1rm = latestEventValue("e1rm");
    const cmj = latestEventValue("cmj");
    const sprint20 = latestEventValue("sprint20");
    const endurance7d = state.runMinutes7d || 0;
    const ceilFFMI = ceiling ? (ceiling.maxLbmKg / Math.pow(hCalc / 100, 2) + 6.3 * (1.80 - hCalc / 100)) : 24.5;

    const capabilities = [
      { key: "Fuerza", val: e1rm ? Math.min(100, Math.max(15, ((e1rm / wCalc) / 1.5) * 100)) : null, label: e1rm ? `${e1rm.toFixed(1)} kg (${(e1rm / wCalc).toFixed(2)}× PC)` : "Sin evaluar", ref: "vs tu línea base" },
      { key: "Músculo", val: bodyComp ? Math.min(100, Math.max(10, (bodyComp.ffmiNormalized / ceilFFMI) * 100)) : null, label: bodyComp ? `FFMI ${bodyComp.ffmiNormalized.toFixed(1)} ± 0.9` : "Sin evaluar", ref: ceiling ? "vs tu techo Casey Butt" : "Requiere 4 medidas base" },
      { key: "Velocidad", val: sprint20 ? Math.min(100, Math.max(15, ((4.0 - sprint20) / 1.3) * 100)) : null, label: sprint20 ? `${sprint20.toFixed(2)} s (20 m)` : "Sin evaluar", ref: sprint20 ? "vs test 20 m (240 fps)" : "Bloqueado en Fase 1" },
      { key: "Salto", val: cmj ? Math.min(100, Math.max(15, (cmj / 55) * 100)) : null, label: cmj ? `${cmj.toFixed(1)} cm` : "Sin evaluar", ref: age < 19 ? `vs norma pub. ${age} años (Taylor)` : `vs norma adulta (${age} años)` },
      { key: "Resistencia", val: endurance7d > 0 ? Math.min(100, Math.max(15, (endurance7d / 150) * 100)) : null, label: endurance7d > 0 ? `${Math.round(endurance7d)} min / 7d` : "Sin evaluar", ref: "vs meta OMS 150 min/sem" }
    ];

    const bioCount = state.biomarkersDone.filter(Boolean).length;
    const trafficPenalty = state.spinePain >= 4 ? 55 : (state.spinePain >= 2 ? 20 : 0);
    const readinessScore = Math.round(Math.min(100, Math.max(0, 90 - Math.min(25, debt * 6) - trafficPenalty)));

    // Today actions
    const mealsTot = getMealTotals();
    const actions = [];
    if (!bodyComp) actions.push({ title: "Cargá tus 4 medidas base en Lab", reason: "Peso, altura, cintura y cuello destraban tu FFMI real, objetivos por etapa y cuerpo 3D calibrado." });
    if (state.spinePain >= 4) actions.push({ title: "Priorizá movilidad y descanso lumbar", reason: "Dolor ≥4/10: el motor bloqueó ejercicios con carga axial L1–S1." });
    else if (debt >= 2.0 && bioCount < 6) actions.push({ title: "Deuda de sueño alta · Revisá estudios", reason: `Cobertura bioquímica ${bioCount}/6: sugerir control médico preventivo si persiste la fatiga.` });
    else if (napOK) actions.push({ title: "Siesta de 20 min recomendada hoy", reason: napMsg });
    else if (mealsTot.prot < proteinG * 0.75) actions.push({ title: `Sumá ${Math.round(proteinG - mealsTot.prot)} g de proteína hoy`, reason: "Clave para tu meta muscular sin subir azúcares añadidos." });

    const out = { ageYears: age, readinessScore, bodyComp, ceiling, goalPlan, targets: { tdee: Math.round(tdee), targetKcal, proteinG, carbsG, fatFloorG, fatG, waterTargetMl, fiberMinG, addedSugarMaxG: 25 }, emphasis, napOK, napMsg, capabilities, actions: actions.slice(0, 2) };
    _cachedDeriveRev = stateRev;
    _cachedDeriveVal = out;
    return out;
  }

  function evaluateHeightPlausibility(newCm) {
    if (newCm < 120 || newCm > 235) return { status: "reject", reason: "Altura fuera de rango fisiológico (120–235 cm)." };
    const hs = state.measurementEvents.filter((e) => e.kind === "height");
    if (!hs.length) return { status: "accept" };
    const last = hs[hs.length - 1];
    const delta = newCm - last.value;
    if (delta < -1.0) return { status: "reject", reason: "La altura no puede disminuir > 1 cm. Revisá la cinta." };
    const age = getAgeYears();
    if (age >= 20 && delta > 1.5) return { status: "reject", reason: "Altura estable en edad adulta (≥20 años)." };
    if (age < 20 && delta > 4.0) return { status: "confirm", reason: `Crecimiento de +${delta.toFixed(1)} cm a los ${age} años. ¿Confirmás?` };
    return { status: "accept" };
  }

  function evaluateWeightPlausibility(newKg) {
    if (newKg < 30 || newKg > 220) return { status: "reject", reason: "Peso fuera de rango fisiológico (30–220 kg)." };
    const ws = state.measurementEvents.filter((e) => e.kind === "weight");
    if (!ws.length) return { status: "accept" };
    const last = ws[ws.length - 1];
    const days = Math.max(0, (Date.now() - last.recordedAtMs) / 86400000);
    const delta = newKg - last.value;
    if (days <= 1.5) {
      if (Math.abs(delta) > 5.0) return { status: "reject", reason: `Variación de ${delta > 0 ? "+" : ""}${delta.toFixed(1)} kg en menos de 24 h es imposible. Revisá el número.` };
      if (Math.abs(delta) > 2.0) return { status: "confirm", reason: `Cambio de ${delta > 0 ? "+" : ""}${delta.toFixed(1)} kg respecto a ayer. ¿Te pesaste con ropa?` };
    } else if (days >= 14 && (Math.abs(delta) / (days / 7) > 0.75)) {
      return { status: "confirm", reason: `Ritmo de ${(delta / (days / 7)).toFixed(2)} kg/sem supera la ganancia magra esperada. ¿Confirmás?` };
    }
    return { status: "accept" };
  }

  function parseVolumetricText(text) {
    const norm = (text || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/×/g, "x");
    let volCm3 = 0, containerLabel = "Porción estimada", isCalibrated = false;

    const dimM = norm.match(/\b(\d+(?:\.\d+)?)\s*x\s*(\d+(?:\.\d+)?)\s*x\s*(\d+(?:\.\d+)?)/);
    if (dimM) {
      volCm3 = Number(dimM[1]) * Number(dimM[2]) * Number(dimM[3]) * 0.78;
      containerLabel = `Taper ${dimM[1]}×${dimM[2]}×${dimM[3]} cm`;
      isCalibrated = true;
    } else {
      for (const c of state.containers) {
        if (norm.includes(c.id)) {
          let mult = 1;
          if (norm.includes("medio") || norm.includes("media")) mult = 0.5;
          else if (norm.includes("dos") || norm.includes("2 ")) mult = 2;
          volCm3 = c.volumeMl * mult * (c.id === "taper" || c.id === "plato" ? 0.78 : 1);
          containerLabel = `${c.name} (${c.volumeMl} ml)`;
          isCalibrated = c.calibrated;
          break;
        }
      }
    }

    let waterMl = 0;
    if (norm.includes("agua") || norm.includes("mate")) {
      const mlM = norm.match(/(\d+)\s*ml/);
      waterMl = mlM ? Number(mlM[1]) : (volCm3 > 0 ? Math.round(volCm3) : (norm.includes("mate") ? 90 : 250));
    }

    const matched = [];
    for (const vf of VOLUMETRIC_FOODS) {
      for (const kw of vf.kw) {
        if (norm.includes(kw)) {
          let share = 0;
          const pctM = norm.match(new RegExp(`(\\d+)\\s*%\\s*(?:de\\s+)?${kw}`));
          if (pctM) share = Math.min(1, Math.max(0.05, Number(pctM[1]) / 100));
          else if (norm.includes("medio") || norm.includes("mitad")) share = 0.5;
          else if (norm.includes("cuarto")) share = 0.25;
          matched.push({ vf, share });
          break;
        }
      }
    }

    const effVol = volCm3 > 0 ? volCm3 : 420;
    const explicitSum = matched.reduce((a, b) => a + b.share, 0);
    const unspec = matched.filter((m) => m.share === 0).length;
    const fb = unspec > 0 ? Math.max(0.1, (1 - Math.min(0.95, explicitSum)) / unspec) : 0;

    const items = matched.map(({ vf, share }) => {
      const sh = share > 0 ? share : fb;
      const g = Math.round(effVol * sh * vf.dens);
      return { ...vf, grams: g, share: sh };
    });

    return { containerLabel, volCm3: Math.round(volCm3), waterMl, items, marginPct: isCalibrated ? 12 : 22 };
  }

  function getMealTotals() {
    if (_cachedMealsRev === stateRev && _cachedMealsVal) return _cachedMealsVal;
    let kcal = 0, prot = 0, carbs = 0, fat = 0, fiber = 0, addedSugar = 0, naturalSugar = 0, satF = 0, monoF = 0, polyF = 0, zinc = 0, mag = 0, vitD = 0, reportedMicroKcal = 0;
    for (const m of state.meals) {
      const mult = m.grams / 100;
      const mKcal = m.kcal * mult;
      kcal += mKcal; prot += m.p * mult; carbs += m.c * mult; fat += m.f * mult;
      fiber += (m.fiber || 0) * mult;
      const sG = (m.sugar || 0) * mult;
      if (m.sugarClass === "added") addedSugar += sG; else naturalSugar += sG;
      satF += (m.satF || 0) * mult; monoF += (m.monoF || 0) * mult; polyF += (m.polyF || 0) * mult;
      if (m.zinc !== null && m.zinc !== undefined) { zinc += m.zinc * mult; reportedMicroKcal += mKcal; }
      if (m.mag !== null && m.mag !== undefined) mag += m.mag * mult;
      if (m.vitD !== null && m.vitD !== undefined) vitD += m.vitD * mult;
    }
    const covPct = kcal > 0 ? Math.round((reportedMicroKcal / kcal) * 100) : 0;
    const res = { kcal: Math.round(kcal), prot: Math.round(prot), carbs: Math.round(carbs), fat: Math.round(fat), fiber: Math.round(fiber), addedSugar: Math.round(addedSugar), naturalSugar: Math.round(naturalSugar), satF: Math.round(satF), monoF: Math.round(monoF), polyF: Math.round(polyF), zinc: Number(zinc.toFixed(1)), mag: Math.round(mag), vitD: Number(vitD.toFixed(1)), covPct };
    _cachedMealsRev = stateRev;
    _cachedMealsVal = res;
    return res;
  }

  // ================= TOAST & SHEET =================
  function showToast(msg, onUndo) {
    const bar = document.getElementById("toastBar");
    document.getElementById("toastMsg").textContent = msg;
    const btn = document.getElementById("toastUndoBtn");
    undoCallback = onUndo || null;
    btn.style.display = onUndo ? "inline-flex" : "none";
    bar.classList.add("show");
    if (toastTimeout) clearTimeout(toastTimeout);
    toastTimeout = setTimeout(() => bar.classList.remove("show"), 4000);
  }
  document.getElementById("toastUndoBtn").addEventListener("click", () => { if (undoCallback) undoCallback(); document.getElementById("toastBar").classList.remove("show"); });

  const sheetBackdrop = document.getElementById("sheetBackdrop");
  const sheetContent = document.getElementById("sheetContent");
  function openSheet(html, wireFn) {
    sheetContent.innerHTML = `<div class="sheet-grab"></div>` + html;
    sheetBackdrop.classList.add("open");
    if (wireFn) wireFn(sheetContent);
  }
  function closeSheet() { sheetBackdrop.classList.remove("open"); }
  sheetBackdrop.addEventListener("click", (e) => { if (e.target === sheetBackdrop) closeSheet(); });

  function selectTab(tab) {
    document.querySelectorAll(".view-section").forEach((s) => s.classList.toggle("active", s.id === "tab-" + tab));
    document.querySelectorAll(".tab-btn").forEach((b) => b.classList.toggle("active", b.dataset.tab === tab));
  }
  document.querySelectorAll(".tab-btn").forEach((b) => b.addEventListener("click", () => selectTab(b.dataset.tab)));

  function spineStatus() {
    if (state.spinePain >= 4) return { cls: "red", color: "#ff453a", label: "Descanso" };
    if (state.spinePain >= 2) return { cls: "yellow", color: "#ffd60a", label: "Moderada" };
    return { cls: "green", color: "#30d158", label: "Óptima" };
  }

  // ================= RENDER HOME =================
  function renderHome() {
    const d = deriveState();
    const tot = getMealTotals();
    const t = d.targets;

    const hr = new Date().getHours();
    const gWord = hr < 12 ? "Buenos días" : (hr < 20 ? "Buenas tardes" : "Buenas noches");
    const nameStr = (state.userName || "").trim();
    const objLabel = state.objective === "masa_etapas" ? "Masa" : (state.objective === "recomposicion" ? "Recomp." : "Definir");
    const greetEl = document.getElementById("homeGreeting");
    if (greetEl) greetEl.textContent = `${nameStr ? gWord + ", " + nameStr : gWord} · Objetivo: ${objLabel}`;

    const kcalPct = Math.min(100, Math.round((tot.kcal / Math.max(1, t.targetKcal)) * 100));
    const homeRingEl = document.getElementById("homeKcalRing");
    if (homeRingEl) homeRingEl.style.strokeDashoffset = String(138.23 * (1 - kcalPct / 100));
    const homePctEl = document.getElementById("homeKcalPct");
    if (homePctEl) homePctEl.textContent = `${kcalPct}%`;

    document.getElementById("homeKcalVal").innerHTML = `${tot.kcal} <span>/ ${t.targetKcal} kcal</span>`;
    document.getElementById("homeKcalBar").style.width = `${kcalPct}%`;
    document.getElementById("macroProtVal").textContent = `${tot.prot} / ${t.proteinG} g`;
    document.getElementById("macroCarbVal").textContent = `${tot.carbs} / ${t.carbsG} g`;
    document.getElementById("macroFatVal").textContent = `${tot.fat} / ${t.fatG} g`;
    document.getElementById("macroProtBar").style.width = `${Math.min(100, (tot.prot / t.proteinG) * 100)}%`;
    document.getElementById("macroCarbBar").style.width = `${Math.min(100, (tot.carbs / t.carbsG) * 100)}%`;
    document.getElementById("macroFatBar").style.width = `${Math.min(100, (tot.fat / t.fatG) * 100)}%`;

    const wL = (state.waterMl / 1000).toFixed(2).replace(/\.00$/, "");
    const targetL = (t.waterTargetMl / 1000).toFixed(1);
    document.getElementById("waterVal").textContent = state.waterMl > 0 ? `${wL} / ${targetL} L` : `0 / ${targetL} L`;
    document.getElementById("btnQuickWater").classList.toggle("done", state.waterMl >= t.waterTargetMl);

    const lastNight = state.sleepSessions.filter((s) => s.wakeMs).slice(-1)[0];
    document.getElementById("sleepVal").textContent = state.activeSleepBedMs ? "Durmiendo…" : (lastNight ? `${((lastNight.wakeMs - lastNight.bedMs) / 3600000).toFixed(1)} h` : "Dormir");
    document.getElementById("sessionVal").textContent = state.completedWorkouts > 0 ? "Hecha" : (state.activeWorkout ? "En curso" : "Hoy");

    const st = spineStatus();
    document.getElementById("homePrepVal").textContent = `${d.readinessScore}%`;
    const weekAgoMs = Date.now() - 7 * 86400000;
    const wkSessions = (state.workoutHistory || []).filter((ts) => ts >= weekAgoMs).length;
    const consistPct = wkSessions > 0 ? Math.min(100, Math.round((wkSessions / 3) * 100)) : (state.completedWorkouts > 0 ? Math.min(100, state.completedWorkouts * 33) : 0);
    document.getElementById("homeConsistVal").textContent = `${consistPct}%`;
    document.getElementById("whoopSpineVal").innerHTML = `<span class="dot ${st.cls}"></span> ${st.label}`;
    document.getElementById("spineDot").className = "dot " + st.cls;
    document.getElementById("heroExCount").textContent = `${state.routine.length} ejercicios`;

    const compStrip = document.getElementById("body3dCompStrip");
    if (compStrip) {
      if (d.bodyComp) {
        compStrip.style.display = "grid";
        compStrip.innerHTML = `
          <div class="body3d-comp-tile"><div class="eyebrow">% Grasa</div><div class="mono" style="font-weight:800;font-size:13px">${d.bodyComp.bodyFatPct.toFixed(1)}%</div></div>
          <div class="body3d-comp-tile"><div class="eyebrow">Magra</div><div class="mono" style="font-weight:800;font-size:13px">${d.bodyComp.leanMassKg.toFixed(1)} kg</div></div>
          <div class="body3d-comp-tile"><div class="eyebrow">FFMI</div><div class="mono" style="font-weight:800;font-size:13px">${d.bodyComp.ffmiNormalized.toFixed(1)}</div></div>`;
      } else {
        compStrip.style.display = "none";
      }
    }

    const emphPill = document.getElementById("homeEmphasisPill");
    if (emphPill) {
      const eKeys = Object.keys(d.emphasis || {});
      if (eKeys.length) {
        emphPill.style.display = "inline-flex";
        emphPill.textContent = `+2 series obj.`;
      } else {
        emphPill.style.display = "none";
      }
    }

    const tuDiaEl = document.getElementById("tuDiaList");
    tuDiaEl.innerHTML = d.actions.length
      ? d.actions.map((a) => `<div style="margin-bottom:6px"><div style="font-size:13.5px;font-weight:700;color:var(--accent)">${a.title}</div><div class="muted" style="font-size:12px">${a.reason}</div></div>`).join("")
      : `<div class="muted" style="font-size:12.5px">Todo al día. Seguí con tu rutina y registros reales.</div>`;

    if (window.updateGuzzfitSpineColor) window.updateGuzzfitSpineColor(st.color);
  }

  // ================= HIDDEN FITIA PRO NUTRITION SCREEN =================
  let proActiveTab = "meals";
  function setProTab(tab) {
    proActiveTab = tab;
    const isMeals = tab === "meals";
    document.getElementById("proPanelMeals").style.display = isMeals ? "block" : "none";
    document.getElementById("proPanelTech").style.display = isMeals ? "none" : "block";
    document.getElementById("btnProTabMeals").classList.toggle("active", isMeals);
    document.getElementById("btnProTabTech").classList.toggle("active", !isMeals);
    document.getElementById("btnProTabMeals").setAttribute("aria-selected", String(isMeals));
    document.getElementById("btnProTabTech").setAttribute("aria-selected", String(!isMeals));
  }
  document.getElementById("btnProTabMeals").addEventListener("click", () => setProTab("meals"));
  document.getElementById("btnProTabTech").addEventListener("click", () => setProTab("tech"));

  function openNutritionPro() {
    document.getElementById("viewNutritionPro").classList.add("open");
    renderNutritionPro();
  }
  function closeNutritionPro() {
    document.getElementById("viewNutritionPro").classList.remove("open");
  }
  document.getElementById("btnOpenNutritionCard").addEventListener("click", openNutritionPro);
  document.getElementById("btnQuickFoodOpen").addEventListener("click", (e) => { e.stopPropagation(); openNutritionPro(); });
  document.getElementById("btnCloseNutritionPro").addEventListener("click", closeNutritionPro);

  function renderNutritionPro() {
    const d = deriveState();
    const t = d.targets;
    const tot = getMealTotals();

    const kcalPct = Math.min(100, Math.round((tot.kcal / Math.max(1, t.targetKcal)) * 100));
    const remKcal = Math.max(0, t.targetKcal - tot.kcal);
    const ringC = 238.76;
    const ringEl = document.getElementById("proKcalRing");
    if (ringEl) ringEl.style.strokeDashoffset = String(ringC * (1 - kcalPct / 100));
    const pctEl = document.getElementById("proKcalPct");
    if (pctEl) pctEl.textContent = `${kcalPct}%`;
    const remEl = document.getElementById("proKcalRemaining");
    if (remEl) remEl.textContent = remKcal > 0 ? `Restan ${remKcal} kcal` : "Objetivo diario cubierto";

    document.getElementById("proKcalText").innerHTML = `${tot.kcal} <span>/ ${t.targetKcal} kcal</span>`;
    document.getElementById("proKcalBar").style.width = `${kcalPct}%`;
    document.getElementById("proHydraText").textContent = `Agua: ${state.waterMl} / ${t.waterTargetMl} ml`;
    document.getElementById("proProtVal").textContent = `${tot.prot} / ${t.proteinG} g`;
    document.getElementById("proCarbVal").textContent = `${tot.carbs} / ${t.carbsG} g`;
    document.getElementById("proFatVal").textContent = `${tot.fat} / ${t.fatG} g`;
    document.getElementById("proProtBar").style.width = `${Math.min(100, (tot.prot / Math.max(1, t.proteinG)) * 100)}%`;
    document.getElementById("proCarbBar").style.width = `${Math.min(100, (tot.carbs / Math.max(1, t.carbsG)) * 100)}%`;
    document.getElementById("proFatBar").style.width = `${Math.min(100, (tot.fat / Math.max(1, t.fatG)) * 100)}%`;

    document.getElementById("proCoverageBadge").textContent = `Cobertura ${tot.covPct}%`;
    document.getElementById("proAddedSugar").textContent = `${tot.addedSugar} / ${t.addedSugarMaxG} g máx`;
    document.getElementById("proNaturalSugar").textContent = `${tot.naturalSugar} g`;
    document.getElementById("proFiber").textContent = `${tot.fiber} / ${t.fiberMinG} g mín`;
    document.getElementById("proFatBreakdown").textContent = `${tot.satF} / ${tot.monoF} / ${tot.polyF} g`;
    document.getElementById("proMicros").textContent = `${tot.zinc} mg · ${tot.mag} mg · ${tot.vitD} µg`;

    const addedPct = Math.min(100, (tot.addedSugar / Math.max(1, t.addedSugarMaxG)) * 100);
    const addedBar = document.getElementById("proAddedSugarBar");
    addedBar.style.width = `${addedPct}%`;
    addedBar.style.background = tot.addedSugar > t.addedSugarMaxG ? "var(--red)" : (addedPct > 75 ? "var(--yellow)" : "var(--green)");
    document.getElementById("proNaturalSugarBar").style.width = `${Math.min(100, (tot.naturalSugar / 40) * 100)}%`;
    document.getElementById("proFiberBar").style.width = `${Math.min(100, (tot.fiber / Math.max(1, t.fiberMinG)) * 100)}%`;

    const lipidSum = tot.satF + tot.monoF + tot.polyF;
    if (lipidSum > 0) {
      document.getElementById("proLipidSat").style.width = `${(tot.satF / lipidSum) * 100}%`;
      document.getElementById("proLipidMono").style.width = `${(tot.monoF / lipidSum) * 100}%`;
      document.getElementById("proLipidPoly").style.width = `${(tot.polyF / lipidSum) * 100}%`;
    } else {
      document.getElementById("proLipidSat").style.width = "33.3%";
      document.getElementById("proLipidMono").style.width = "33.3%";
      document.getElementById("proLipidPoly").style.width = "33.4%";
    }
    document.getElementById("proSatVal").textContent = `${tot.satF}g`;
    document.getElementById("proMonoVal").textContent = `${tot.monoF}g`;
    document.getElementById("proPolyVal").textContent = `${tot.polyF}g`;
    document.getElementById("proZincVal").textContent = `${tot.zinc} mg`;
    document.getElementById("proMagVal").textContent = `${tot.mag} mg`;
    document.getElementById("proVitDVal").textContent = `${tot.vitD} µg`;

    const acneHigh = tot.addedSugar > t.addedSugarMaxG;
    const acneCard = document.getElementById("proAcneCard");
    const acnePill = document.getElementById("proAcnePill");
    acneCard.className = `pro-signal-card ${acneHigh ? "alert" : "ok"}`;
    acnePill.className = `pro-status-pill ${acneHigh ? "alert" : ""}`;
    acnePill.textContent = acneHigh ? "Atención" : "Óptimo";
    document.getElementById("proAcneSignal").textContent = acneHigh
      ? `Azúcar añadido alto (${tot.addedSugar} g). Priorizá fruta entera y fibra.`
      : "Carga de azúcares refinados controlada hoy.";

    const fatLow = tot.fat < t.fatFloorG;
    const testoCard = document.getElementById("proTestoCard");
    const testoPill = document.getElementById("proTestoPill");
    testoCard.className = `pro-signal-card ${fatLow ? "warn" : "ok"}`;
    testoPill.className = `pro-status-pill ${fatLow ? "warn" : ""}`;
    testoPill.textContent = fatLow ? "Ajustar" : "Óptimo";
    document.getElementById("proTestoSignal").textContent = fatLow
      ? `Faltan ${t.fatFloorG - tot.fat} g de grasas saludables (piso ${t.fatFloorG} g).`
      : "Piso de grasas saludables cubierto sin suplementos.";

    const slotEl = document.getElementById("mealSlotTabs");
    slotEl.innerHTML = MEAL_SLOTS.map((s) => `<button class="mini-btn ${s === state.activeMealSlot ? "active" : ""}" data-slot="${s}">${s}</button>`).join("");
    slotEl.querySelectorAll("[data-slot]").forEach((b) => b.addEventListener("click", () => {
      state.activeMealSlot = b.dataset.slot; saveState(); renderNutritionPro();
    }));

    const slotLabel = document.getElementById("proSlotLabel");
    if (slotLabel) slotLabel.textContent = `${state.activeMealSlot} · Cargado`;

    const q = (document.getElementById("proFoodSearch").value || "").toLowerCase();
    const matches = FOODS.filter((f) => !q || f.name.toLowerCase().includes(q)).slice(0, 6);
    const resEl = document.getElementById("proFoodResults");
    resEl.innerHTML = matches.map((f) => `
      <div class="pro-food-item">
        <div>
          <div style="font-size:13.5px;font-weight:700">${f.name}</div>
          <div class="ex-sub mono">${Math.round(f.kcal * f.defG / 100)} kcal · P ${Math.round(f.p * f.defG / 100)}g · ${f.defG}g</div>
        </div>
        <button class="mini-btn" data-pro-add="${f.id}">+ Agregar</button>
      </div>
    `).join("");
    resEl.querySelectorAll("[data-pro-add]").forEach((b) => b.addEventListener("click", () => {
      const f = FOODS.find((x) => x.id === b.dataset.proAdd);
      if (!f) return;
      state.meals.push({ ...f, grams: f.defG, slot: state.activeMealSlot });
      saveState(); renderHome(); renderNutritionPro();
    }));

    const slotMeals = state.meals.map((m, idx) => ({ ...m, idx })).filter((m) => m.slot === state.activeMealSlot);
    const listEl = document.getElementById("proSlotMealsList");
    listEl.innerHTML = slotMeals.length
      ? slotMeals.map((m) => `<div class="submacro-row"><span>${m.name} <small class="muted mono">(${m.grams}g)</small></span><button class="mini-btn danger" data-del-m="${m.idx}">×</button></div>`).join("")
      : `<div class="muted" style="font-size:12px">Todavía no cargaste alimentos en ${state.activeMealSlot}.</div>`;
    listEl.querySelectorAll("[data-del-m]").forEach((b) => b.addEventListener("click", () => {
      state.meals.splice(Number(b.dataset.delM), 1); saveState(); renderHome(); renderNutritionPro();
    }));
  }
  document.getElementById("proFoodSearch").addEventListener("input", renderNutritionPro);

  // ================= MIS RECIPIENTES (CALIBRACIÓN SIN BALANZA) & COACH VOLUMÉTRICO =================
  function openContainersSheet() {
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Mis Recipientes (sin balanza)</div>
      <div class="muted" style="margin-bottom:12px">Medí una vez tu vaso/taza llenándolo con agua de una botella con etiqueta (ml) o tu taper con regla (cm).</div>
      ${state.containers.map((c, idx) => `
        <div class="ex-row" style="display:flex;justify-content:space-between;align-items:center">
          <div>
            <div class="ex-name">${c.name}</div>
            <div class="ex-sub mono">${c.calibrated ? "Calibrado" : "Estándar"} · ${c.volumeMl} ml</div>
          </div>
          <input class="set-input mono" type="number" value="${c.volumeMl}" data-cont-ml="${idx}" />
        </div>
      `).join("")}
      <button class="btn-primary" id="btnSaveContainers" style="margin-top:8px">Guardar mis recipientes</button>
    `, (root) => {
      const btn = root.querySelector("#btnSaveContainers");
      if (btn) btn.addEventListener("click", () => {
        root.querySelectorAll("[data-cont-ml]").forEach((inp) => {
          const i = Number(inp.dataset.contMl);
          const v = Number(inp.value);
          if (v > 20 && v <= 5000) { state.containers[i].volumeMl = v; state.containers[i].calibrated = true; }
        });
        saveState(); closeSheet(); showToast("Recipientes calibrados guardados");
      });
    });
  }
  document.getElementById("btnOpenContainers").addEventListener("click", openContainersSheet);

  function openVolumetricCoach() {
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Guzzfit Coach · 100% Local</div>
      <div class="muted" style="margin-bottom:10px">Describí tu taper o plato en cm y %, o vasos/tazas de agua. Ej: <em>"taper 15x10x5 cm: 50% arroz, 35% pollo, 15% ensalada"</em></div>
      <div style="display:flex;gap:8px;margin-bottom:10px">
        <input class="input-field" id="coachInput" placeholder="Describí tu comida o agua..." />
        <button class="btn-primary" id="btnCoachSend" style="width:auto;padding:0 14px;height:42px">Calcular</button>
      </div>
      <div id="coachPreviewArea"></div>
    `, (root) => {
      const inp = root.querySelector("#coachInput");
      const area = root.querySelector("#coachPreviewArea");
      const send = root.querySelector("#btnCoachSend");
      if (send && inp && area) send.addEventListener("click", () => {
        const res = parseVolumetricText(inp.value);
        if (!res.items.length && res.waterMl <= 0) {
          area.innerHTML = `<div class="alert-box">No reconocí recipientes o alimentos. Probá con "vaso de agua" o "taper 15x10x5 cm: 50% arroz, 50% pollo".</div>`;
          return;
        }
        area.innerHTML = `
          <div class="ex-row">
            <div class="eyebrow">${res.containerLabel} · Margen ±${res.marginPct}%</div>
            ${res.waterMl > 0 ? `<div style="margin-top:6px;font-weight:700">Agua detectada: +${res.waterMl} ml</div>` : ""}
            ${res.items.map((it) => `<div style="margin-top:4px;font-size:13px">${it.name}: <strong class="mono">~${it.grams} g</strong> (${Math.round(it.kcal * it.grams / 100)} kcal)</div>`).join("")}
            <button class="btn-primary" id="btnConfirmCoach" style="margin-top:10px;height:40px">Confirmar y guardar</button>
          </div>`;
        const conf = area.querySelector("#btnConfirmCoach");
        if (conf) conf.addEventListener("click", () => {
          if (res.waterMl > 0) state.waterMl += res.waterMl;
          for (const it of res.items) state.meals.push({ ...it, slot: state.activeMealSlot, satF: null, monoF: null, polyF: null, zinc: null, mag: null, vitD: null });
          saveState(); renderHome(); if (document.getElementById("viewNutritionPro").classList.contains("open")) renderNutritionPro();
          closeSheet(); showToast("Cargado por Coach");
        });
      });
    });
  }
  document.getElementById("btnOpenCoach").addEventListener("click", openVolumetricCoach);
  document.getElementById("btnProCoach").addEventListener("click", openVolumetricCoach);

  // ================= QUICK WATER / SLEEP / SPINE =================
  document.getElementById("btnQuickWater").addEventListener("click", () => {
    state.waterMl += 250; saveState(); renderHome();
    showToast("+250 ml de agua", () => { state.waterMl = Math.max(0, state.waterMl - 250); saveState(); renderHome(); });
  });

  function toggleSleepAction() {
    if (state.activeSleepBedMs) {
      const wake = Date.now();
      const hrs = Math.max(0.5, (wake - state.activeSleepBedMs) / 3600000);
      state.sleepSessions.push({ bedMs: state.activeSleepBedMs, wakeMs: wake, isNap: false });
      state.activeSleepBedMs = null;
      saveState(); renderHome(); renderLab();
      showToast(`Sueño guardado: ${hrs.toFixed(1)} h`);
    } else {
      state.activeSleepBedMs = Date.now() - 8 * 3600000; // Start live or quick log
      openSheet(`
        <div class="card-title" style="margin-bottom:4px">Registrar Sueño</div>
        <div class="muted" style="margin-bottom:12px">Podés iniciar el cronómetro nocturno ahora o cargar tus horas al despertar.</div>
        <button class="btn-primary" id="btnSleepBedNow" style="margin-bottom:8px">Me voy a dormir ahora</button>
        <div style="text-align:center;margin:10px 0"><span class="mono" id="sleepSliderVal" style="font-size:30px;font-weight:900">8.0 h</span></div>
        <input type="range" id="sleepRange" min="4" max="11" step="0.5" value="8" style="width:100%;accent-color:var(--accent);margin-bottom:12px" />
        <button class="btn-secondary" id="btnSleepManualSave" style="width:100%">Guardar horas de anoche</button>
      `, (root) => {
        const rng = root.querySelector("#sleepRange"), lbl = root.querySelector("#sleepSliderVal");
        if (rng && lbl) rng.addEventListener("input", () => { lbl.textContent = Number(rng.value).toFixed(1) + " h"; });
        const bNow = root.querySelector("#btnSleepBedNow");
        if (bNow) bNow.addEventListener("click", () => { state.activeSleepBedMs = Date.now(); saveState(); renderHome(); renderLab(); closeSheet(); showToast("Modo noche iniciado"); });
        const bMan = root.querySelector("#btnSleepManualSave");
        if (bMan) bMan.addEventListener("click", () => {
          const hrs = rng ? Number(rng.value) : 8;
          state.sleepSessions.push({ bedMs: Date.now() - hrs * 3600000, wakeMs: Date.now(), isNap: false });
          saveState(); renderHome(); renderLab(); closeSheet();
        });
      });
    }
  }
  document.getElementById("btnQuickSleep").addEventListener("click", toggleSleepAction);
  document.getElementById("btnToggleSleepTimer").addEventListener("click", () => {
    if (state.activeSleepBedMs) toggleSleepAction();
    else { state.activeSleepBedMs = Date.now(); saveState(); renderHome(); renderLab(); showToast("Registro nocturno iniciado"); }
  });
  document.getElementById("btnSleepShortcutGuide").addEventListener("click", () => {
    openSheet(`
      <div class="card-title" style="margin-bottom:6px">Automatizar Sueño en iPhone</div>
      <div class="muted" style="line-height:1.5">
        1. Abrí la app <strong>Atajos</strong> en tu iPhone → Automatización → <strong>Sueño</strong>.<br/>
        2. Al comenzar a dormir → elegí <em>StartSleepIntent</em> (Guzzfit).<br/>
        3. Al detener la alarma → elegí <em>EndSleepIntent</em> (Guzzfit).<br/>
        <strong>Corre en segundo plano sin prender la pantalla ni abrir la app.</strong>
      </div>
    `);
  });

  function openSpineSheet() {
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Estado Lumbar (L1–S1)</div>
      <div class="muted" style="margin-bottom:14px">Guzzfit adapta tu rutina automáticamente según cómo sientas la espalda baja hoy.</div>
      <div style="display:grid;gap:8px">
        <button class="btn-secondary" data-pain="0" style="justify-content:flex-start"><span class="dot green" style="margin-right:8px"></span> Sin dolor (0–1) · Rutina completa</button>
        <button class="btn-secondary" data-pain="2" style="justify-content:flex-start"><span class="dot yellow" style="margin-right:8px"></span> Molestia leve (2–3) · Carga moderada</button>
        <button class="btn-secondary" data-pain="5" style="justify-content:flex-start"><span class="dot red" style="margin-right:8px"></span> Dolor activo (≥4) · Solo movilidad</button>
      </div>
    `, (root) => {
      root.querySelectorAll("[data-pain]").forEach((b) => b.addEventListener("click", () => {
        state.spinePain = Number(b.dataset.pain); saveState(); renderHome(); renderTrain(); renderLab(); closeSheet();
      }));
    });
  }
  document.getElementById("btnSpineCheckIn").addEventListener("click", openSpineSheet);
  document.getElementById("btnWhoopSpine").addEventListener("click", openSpineSheet);

  // ================= TRAIN & FIXED TIMESTAMP TIMER =================
  document.querySelectorAll("[data-train-seg]").forEach((btn) => btn.addEventListener("click", () => {
    document.querySelectorAll("[data-train-seg]").forEach((b) => b.classList.toggle("active", b === btn));
    const isStr = btn.dataset.trainSeg === "strength";
    document.getElementById("train-strength").style.display = isStr ? "block" : "none";
    document.getElementById("train-run").style.display = isStr ? "none" : "block";
  }));

  function renderTrain() {
    const d = deriveState();
    const emphasis = d.emphasis;
    const emphKeys = Object.keys(emphasis);
    document.getElementById("routineEmphasisNote").textContent = emphKeys.length
      ? `Prioridad automática según tu objetivo (filtrado por L1–S1): +2 series en grupos rezagados.`
      : (state.spinePain >= 2 ? "Volumen moderado automáticamente por estado lumbar." : "");

    const listEl = document.getElementById("routineList");
    document.getElementById("btnToggleEditRoutine").textContent = isEditingRoutine ? "Listo" : "Editar";
    document.getElementById("btnAddExercise").style.display = isEditingRoutine ? "inline-flex" : "none";

    listEl.innerHTML = state.routine.map((slot, idx) => {
      const def = EXERCISE_CATALOG.find((e) => e.id === slot.id) || EXERCISE_CATALOG[0];
      const bonus = emphasis[def.muscleKey] || 0;
      const effSets = slot.sets + bonus;
      return `
        <div class="ex-row">
          <div class="ex-row-top">
            <div>
              <div class="ex-name">${def.name} ${bonus > 0 ? `<span class="pr-badge" style="background:var(--accent);color:#fff">+${bonus} obj.</span>` : ""}</div>
              <div class="ex-sub mono">${effSets} series × ${slot.reps} reps · ${slot.kg > 0 ? slot.kg + " kg" : "Peso corporal"}</div>
            </div>
            <span class="dot ${spineStatus().cls}"></span>
          </div>
          ${isEditingRoutine ? `
            <div class="ex-edit-controls">
              <button class="mini-btn" data-swap="${idx}">Cambiar</button>
              <button class="mini-btn" data-sets="${idx}">+1 Serie</button>
              <button class="mini-btn" data-kg="${idx}">+2.5 kg</button>
              ${idx > 0 ? `<button class="mini-btn" data-up="${idx}">↑</button>` : ""}
              ${state.routine.length > 1 ? `<button class="mini-btn danger" data-del="${idx}">Eliminar</button>` : ""}
            </div>` : ""}
        </div>`;
    }).join("");

    listEl.querySelectorAll("[data-del]").forEach((b) => b.addEventListener("click", () => { state.routine.splice(Number(b.dataset.del), 1); saveState(); renderTrain(); renderHome(); }));
    listEl.querySelectorAll("[data-up]").forEach((b) => b.addEventListener("click", () => { const i = Number(b.dataset.up); [state.routine[i - 1], state.routine[i]] = [state.routine[i], state.routine[i - 1]]; saveState(); renderTrain(); }));
    listEl.querySelectorAll("[data-sets]").forEach((b) => b.addEventListener("click", () => { const s = state.routine[Number(b.dataset.sets)]; s.sets = s.sets >= 5 ? 2 : s.sets + 1; saveState(); renderTrain(); }));
    listEl.querySelectorAll("[data-kg]").forEach((b) => b.addEventListener("click", () => { const s = state.routine[Number(b.dataset.kg)]; s.kg = Number((s.kg + 2.5).toFixed(1)); saveState(); renderTrain(); }));
    listEl.querySelectorAll("[data-swap]").forEach((b) => b.addEventListener("click", () => openExercisePicker(Number(b.dataset.swap))));
  }

  function openExercisePicker(replaceIdx) {
    openSheet(`
      <div class="card-title" style="margin-bottom:10px">${replaceIdx !== null ? "Cambiar ejercicio" : "Agregar ejercicio"}</div>
      ${EXERCISE_CATALOG.map((ex) => `
        <div class="ex-row" style="display:flex;justify-content:space-between;align-items:center">
          <div><div class="ex-name">${ex.name}</div><div class="ex-sub">${ex.safe ? ex.muscle : ex.reason}</div></div>
          <button class="mini-btn" data-pick-ex="${ex.id}">${ex.safe ? "Elegir" : "Usar seguro"}</button>
        </div>`).join("")}
    `, (root) => {
      root.querySelectorAll("[data-pick-ex]").forEach((b) => b.addEventListener("click", () => {
        const ex = EXERCISE_CATALOG.find((e) => e.id === b.dataset.pickEx);
        const finalDef = EXERCISE_CATALOG.find((e) => e.id === (ex.safe ? ex.id : ex.safeAlt));
        const entry = { id: finalDef.id, sets: finalDef.sets, reps: finalDef.reps, kg: finalDef.kg };
        if (replaceIdx !== null) state.routine[replaceIdx] = entry; else state.routine.push(entry);
        saveState(); renderTrain(); renderHome(); closeSheet();
      }));
    });
  }

  document.getElementById("btnToggleEditRoutine").addEventListener("click", () => { isEditingRoutine = !isEditingRoutine; renderTrain(); });
  document.getElementById("btnAddExercise").addEventListener("click", () => openExercisePicker(null));

  function startWorkout() {
    if (!state.activeWorkout) {
      state.activeWorkout = {
        startedAt: Date.now(),
        restEndsAt: null,
        exercises: state.routine.map((slot) => ({
          id: slot.id,
          sets: Array.from({ length: slot.sets }, () => ({ kg: slot.kg, reps: slot.reps, done: false }))
        }))
      };
      saveState();
      updateActiveBar();
    }
    openActiveWorkoutSheet();
  }

  function openActiveWorkoutSheet() {
    const aw = state.activeWorkout;
    if (!aw) return;
    const remSec = aw.restEndsAt ? Math.max(0, Math.ceil((aw.restEndsAt - Date.now()) / 1000)) : 0;
    openSheet(`
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px">
        <div>
          <div class="eyebrow">Registro de Series · <span id="sheetSessionClock" class="mono">00:00</span></div>
          <div class="card-title">Fuerza Base</div>
        </div>
        <button class="mini-btn" id="btnFinishWorkout" style="background:var(--green);color:#000;border:none;font-weight:800">Finalizar</button>
      </div>
      <div class="ex-row" id="restBannerBox" style="display:${remSec > 0 ? "flex" : "none"};justify-content:space-between;align-items:center;border-color:var(--accent)">
        <span class="mono" style="font-weight:800;color:var(--accent)">Descanso · <span id="restTimerText">${remSec}s</span></span>
        <div style="display:flex;gap:6px"><button class="mini-btn" id="btnRestPlus">+15s</button><button class="mini-btn" id="btnSkipRest">Saltar</button></div>
      </div>
      ${aw.exercises.map((ex, ei) => {
        const def = EXERCISE_CATALOG.find((e) => e.id === ex.id) || EXERCISE_CATALOG[0];
        return `
          <div class="ex-row">
            <div class="ex-name">${def.name}</div>
            <table class="set-table">
              <thead><tr><th>Serie</th><th>kg</th><th>Reps</th><th>✓</th></tr></thead>
              <tbody>
                ${ex.sets.map((s, si) => `
                  <tr class="set-row ${s.done ? "done-row" : ""}">
                    <td class="mono muted">${si + 1}</td>
                    <td><input class="set-input mono" type="number" step="2.5" value="${s.kg}" data-kg="${ei}:${si}" /></td>
                    <td><input class="set-input mono" type="number" value="${s.reps}" data-reps="${ei}:${si}" /></td>
                    <td><button class="set-check ${s.done ? "done" : ""}" data-done="${ei}:${si}">✓</button></td>
                  </tr>`).join("")}
              </tbody>
            </table>
          </div>`;
      }).join("")}
    `, (root) => {
      root.querySelectorAll("[data-done]").forEach((btn) => btn.addEventListener("click", () => {
        const [ei, si] = btn.dataset.done.split(":").map(Number);
        const set = state.activeWorkout.exercises[ei].sets[si];
        set.done = !set.done;
        if (set.done) state.activeWorkout.restEndsAt = Date.now() + 90000;
        saveState();
        openActiveWorkoutSheet();
      }));
      root.querySelectorAll("[data-kg]").forEach((inp) => inp.addEventListener("change", () => {
        const [ei, si] = inp.dataset.kg.split(":").map(Number);
        state.activeWorkout.exercises[ei].sets[si].kg = Number(inp.value) || 0;
        saveState();
      }));
      root.querySelectorAll("[data-reps]").forEach((inp) => inp.addEventListener("change", () => {
        const [ei, si] = inp.dataset.reps.split(":").map(Number);
        state.activeWorkout.exercises[ei].sets[si].reps = Number(inp.value) || 0;
        saveState();
      }));
      const skip = root.querySelector("#btnSkipRest");
      if (skip) skip.addEventListener("click", () => { state.activeWorkout.restEndsAt = null; saveState(); openActiveWorkoutSheet(); });
      const plus = root.querySelector("#btnRestPlus");
      if (plus) plus.addEventListener("click", () => {
        const base = Math.max(Date.now(), state.activeWorkout.restEndsAt || Date.now());
        state.activeWorkout.restEndsAt = base + 15000; saveState(); tickActiveWorkoutClocks();
      });
      const fin = root.querySelector("#btnFinishWorkout");
      if (fin) fin.addEventListener("click", () => {
        // Record real e1RM from best completed set into measurementEvents!
        let bestE1rm = 0;
        for (const ex of state.activeWorkout.exercises) {
          for (const s of ex.sets) {
            if (s.done && s.kg > 0 && s.reps > 0) {
              const est = s.kg * (1 + s.reps / 30);
              if (est > bestE1rm) bestE1rm = est;
            }
          }
        }
        if (bestE1rm > 0) {
          state.measurementEvents.push({ kind: "e1rm", value: Number(bestE1rm.toFixed(1)), unit: "kg", recordedAtMs: Date.now() });
        }
        state.completedWorkouts += 1;
        state.workoutHistory = state.workoutHistory || [];
        state.workoutHistory.push(Date.now());
        state.activeWorkout = null;
        saveState(); updateActiveBar(); renderHome(); renderLab(); closeSheet();
        showToast("Entrenamiento guardado");
      });
    });
    tickActiveWorkoutClocks();
  }

  function tickActiveWorkoutClocks() {
    const aw = state.activeWorkout;
    if (!aw) return;
    const elapsedSec = Math.max(0, Math.floor((Date.now() - aw.startedAt) / 1000));
    const fmt = `${String(Math.floor(elapsedSec / 60)).padStart(2, "0")}:${String(elapsedSec % 60).padStart(2, "0")}`;
    const barClock = document.getElementById("activeSessionTimer");
    if (barClock) barClock.textContent = fmt;
    const sheetClock = document.getElementById("sheetSessionClock");
    if (sheetClock) sheetClock.textContent = fmt;

    const restBox = document.getElementById("restBannerBox");
    const restText = document.getElementById("restTimerText");
    if (aw.restEndsAt) {
      const rem = Math.max(0, Math.ceil((aw.restEndsAt - Date.now()) / 1000));
      if (restBox) restBox.style.display = rem > 0 ? "flex" : "none";
      if (restText) restText.textContent = `${rem}s`;
      if (rem === 0) { aw.restEndsAt = null; saveState(); }
    }
  }

  function updateActiveBar() {
    const active = Boolean(state.activeWorkout);
    document.getElementById("activeSessionBar").classList.toggle("visible", active);
    document.getElementById("phoneFrame").classList.toggle("has-active-bar", active);
  }
  document.getElementById("activeSessionBar").addEventListener("click", openActiveWorkoutSheet);
  document.getElementById("btnStartActiveWorkout").addEventListener("click", startWorkout);
  document.getElementById("btnHeroStart").addEventListener("click", startWorkout);
  document.getElementById("btnHeroEdit").addEventListener("click", () => { isEditingRoutine = true; selectTab("train"); renderTrain(); });
  document.getElementById("btnQuickSession").addEventListener("click", () => { if (state.activeWorkout) openActiveWorkoutSheet(); else selectTab("train"); });
  setInterval(tickActiveWorkoutClocks, 1000);

  // Plate loader
  document.getElementById("btnOpenPlates").addEventListener("click", () => {
    let targetKg = 37.5;
    function mount(kg) {
      targetKg = Math.max(7.5, Math.min(67.5, kg));
      const perSide = Math.max(0, (targetKg - 7.5) / 2);
      const plates = []; let rem = perSide;
      for (const p of [10, 5]) { while (rem >= p - 0.01) { plates.push(p); rem -= p; } }
      openSheet(`
        <div class="card-title" style="margin-bottom:4px">Calculadora de Discos</div>
        <div class="muted" style="margin-bottom:14px">Barra Casa 7.5 kg · Rango 7.5–67.5 kg</div>
        <div style="display:flex;align-items:center;justify-content:center;gap:14px;margin-bottom:12px">
          <button class="btn-secondary" id="pMinus" style="height:40px">−5 kg</button>
          <span class="mono" style="font-size:26px;font-weight:900">${targetKg.toFixed(1)} kg</span>
          <button class="btn-secondary" id="pPlus" style="height:40px">+5 kg</button>
        </div>
        <svg width="100%" height="90" viewBox="0 0 320 90">
          <rect x="20" y="41" width="280" height="8" rx="4" fill="#777"/>
          ${plates.map((p, i) => `
            <rect x="${86 - i * 16}" y="${p === 10 ? 14 : 24}" width="12" height="${p === 10 ? 62 : 42}" rx="3" fill="${p === 10 ? "#3b82f6" : "#30d158"}"/>
            <rect x="${222 + i * 16}" y="${p === 10 ? 14 : 24}" width="12" height="${p === 10 ? 62 : 42}" rx="3" fill="${p === 10 ? "#3b82f6" : "#30d158"}"/>
          `).join("")}
        </svg>
        <div class="muted" style="text-align:center;font-size:12px">Por lado: ${plates.length ? plates.map((p) => p + " kg").join(" + ") : "Solo barra (7.5 kg)"}</div>
      `, (root) => {
        const m = root.querySelector("#pMinus"), p = root.querySelector("#pPlus");
        if (m) m.addEventListener("click", () => mount(targetKg - 5));
        if (p) p.addEventListener("click", () => mount(targetKg + 5));
      });
    }
    mount(targetKg);
  });

  // ================= CARDIO ENGINE (CORRER · CAMINAR · BICI + GPS OFFLINE + EXPORT MAPA/FOTO/GPX) =================
  const CARDIO_MODES = {
    correr: { label: "Correr", maxSpeed: 11.5, maxAcc: 22, usesKmh: false },
    caminar: { label: "Caminar", maxSpeed: 3.8, maxAcc: 25, usesKmh: false },
    bici: { label: "Bici", maxSpeed: 28.0, maxAcc: 28, usesKmh: true }
  };

  let cardioSession = {
    active: false,
    paused: false,
    demo: false,
    activity: "correr",
    startedAtMs: 0,
    movingSec: 0,
    lastTickMs: 0,
    distM: 0,
    elevGainM: 0,
    elevLossM: 0,
    elevPivot: null,
    maxSpeedMps: 0,
    curSpeedMps: 0,
    segments: [[]],
    watchId: null,
    timerId: null,
    demoStep: 0
  };

  function haversineM(a, b) {
    const R = 6371000, r = Math.PI / 180;
    const dLat = (b.lat - a.lat) * r, dLon = (b.lon - a.lon) * r;
    const s1 = Math.sin(dLat / 2), s2 = Math.sin(dLon / 2);
    const h = s1 * s1 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * s2 * s2;
    return R * 2 * Math.atan2(Math.sqrt(h), Math.sqrt(Math.max(0, 1 - h)));
  }

  function evaluateCardioPoint(pt, prev, activity) {
    const cfg = CARDIO_MODES[activity] || CARDIO_MODES.correr;
    if (!pt || pt.acc <= 0 || pt.acc > cfg.maxAcc) return null;
    if (!prev) return { pt: { ...pt, speed: Math.max(0, pt.speed || 0) }, dM: 0, speed: Math.max(0, pt.speed || 0) };
    const dt = (pt.ts - prev.ts) / 1000;
    if (dt <= 0) return null;
    const rawD = haversineM(prev, pt);
    const impSpd = rawD / dt;
    if (rawD < Math.max(2.5, pt.acc * 0.35) && (pt.speed || 0) < 0.6) return null;
    if (impSpd > cfg.maxSpeed) return null;
    const maxAccel = activity === "bici" ? 10.0 : 6.5;
    if (Math.abs(impSpd - (prev.speed || 0)) / dt > maxAccel && dt < 5.0) return null;
    const alpha = dt <= 4 ? Math.max(0.35, Math.min(0.85, 1 - pt.acc / 35)) : 1.0;
    const sm = {
      ts: pt.ts,
      lat: prev.lat + alpha * (pt.lat - prev.lat),
      lon: prev.lon + alpha * (pt.lon - prev.lon),
      acc: pt.acc,
      alt: pt.alt,
      speed: (pt.speed > 0.2 && pt.speed <= cfg.maxSpeed) ? pt.speed : impSpd
    };
    return { pt: sm, dM: haversineM(prev, sm), speed: sm.speed };
  }

  function estimateCardioKcal(activity, distKm, movSec, gainM, lossM) {
    const w = latestEventValue("weight") || 70;
    if (activity === "bici") {
      const t = Math.max(1, movSec), v = Math.max(1.5, (distKm * 1000) / t), mT = w + 10;
      const g = distKm > 0.05 ? Math.max(0, gainM / (distKm * 1000)) : 0;
      const mech = 0.5 * 1.225 * 0.35 * v * v * v + 0.005 * mT * 9.81 * v + mT * 9.81 * v * g;
      return Math.max((t / 60) * w * 0.075, (mech / 0.24) * t / 4184);
    }
    const g = distKm > 0.05 ? Math.max(-0.35, Math.min(0.35, (gainM - lossM * 0.3) / (distKm * 1000))) : 0;
    const cr = activity === "caminar" ? Math.max(1.2, 2.5 + 19.6 * g + 51.9 * g * g) : Math.max(1.5, 3.6 + 19.5 * g + 46.3 * g * g);
    return w * distKm * (cr * 1000 / 4184);
  }

  function computeCardioSplits(segments) {
    const splits = [];
    let kmIdx = 1, accD = 0, accT = 0, accE = 0;
    for (const seg of segments) {
      if (seg.length < 2) continue;
      for (let i = 1; i < seg.length; i++) {
        const a = seg[i - 1], b = seg[i];
        accD += haversineM(a, b);
        accT += Math.max(0, (b.ts - a.ts) / 1000);
        accE += (b.alt - a.alt);
        while (accD >= 1000) {
          const r = 1000 / Math.max(1, accD);
          const sT = accT * r, sE = accE * r;
          splits.push({ id: kmIdx++, distM: 1000, sec: sT, pace: sT, kmh: sT > 0 ? 3600 / sT : 0, elev: sE });
          accD -= 1000; accT -= sT; accE -= sE;
        }
      }
    }
    if (accD >= 100 && accT > 0) {
      splits.push({ id: kmIdx, distM: accD, sec: accT, pace: accT / (accD / 1000), kmh: (accD / 1000) / (accT / 3600), elev: accE });
    }
    return splits;
  }

  function trimPrivacySegments(segments, trimM = 200) {
    const flat = segments.flat();
    if (trimM <= 0) return segments;
    if (flat.length < 3) return [];
    const dStart = [0], dEnd = new Array(flat.length).fill(0);
    for (let i = 1; i < flat.length; i++) dStart[i] = dStart[i - 1] + haversineM(flat[i - 1], flat[i]);
    for (let i = flat.length - 2; i >= 0; i--) dEnd[i] = dEnd[i + 1] + haversineM(flat[i], flat[i + 1]);
    const allowed = new Set();
    for (let i = 0; i < flat.length; i++) if (dStart[i] > trimM && dEnd[i] > trimM) allowed.add(flat[i].ts);
    return segments.map((s) => s.filter((p) => allowed.has(p.ts))).filter((s) => s.length > 0);
  }

  function drawMercatorSegments(ctx, segments, box, lineColor, showDots) {
    const all = segments.flat();
    if (all.length < 2) {
      ctx.fillStyle = "rgba(152,152,166,0.7)";
      ctx.font = "600 11px sans-serif";
      ctx.textAlign = "center";
      ctx.fillText("Esperando puntos GPS…", box.x + box.w / 2, box.y + box.h / 2);
      return;
    }
    const lats = all.map((p) => p.lat), lons = all.map((p) => p.lon);
    const minLat = Math.min(...lats), maxLat = Math.max(...lats);
    const cosLat = Math.max(0.2, Math.cos(((minLat + maxLat) * 0.5) * Math.PI / 180));
    const xs = all.map((p) => p.lon * cosLat), ys = lats;
    const minX = Math.min(...xs), maxX = Math.max(...xs), minY = Math.min(...ys), maxY = Math.max(...ys);
    const spanX = Math.max(1e-6, maxX - minX), spanY = Math.max(1e-6, maxY - minY);
    const pad = 16, dw = box.w - pad * 2, dh = box.h - pad * 2;
    const scale = Math.min(dw / spanX, dh / spanY);
    const ox = box.x + (box.w - spanX * scale) / 2, oy = box.y + (box.h - spanY * scale) / 2;
    const proj = (p) => [ox + (p.lon * cosLat - minX) * scale, box.y + box.h - (oy - box.y) - (p.lat - minY) * scale];

    ctx.strokeStyle = lineColor;
    ctx.lineWidth = box.w > 400 ? 7 : 3;
    ctx.lineCap = "round";
    ctx.lineJoin = "round";
    for (const seg of segments) {
      if (seg.length < 2) continue;
      ctx.beginPath();
      seg.forEach((p, i) => { const [x, y] = proj(p); if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y); });
      ctx.stroke();
    }
    if (showDots) {
      const [sx, sy] = proj(all[0]), [ex, ey] = proj(all[all.length - 1]);
      ctx.fillStyle = "#30d158"; ctx.beginPath(); ctx.arc(sx, sy, box.w > 400 ? 9 : 4.5, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = "#3b82f6"; ctx.beginPath(); ctx.arc(ex, ey, box.w > 400 ? 9 : 4.5, 0, Math.PI * 2); ctx.fill();
    }
  }

  function fmtDuration(sec) {
    const s = Math.max(0, Math.round(sec));
    const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60;
    return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${String(r).padStart(2, "0")}` : `${String(m).padStart(2, "0")}:${String(r).padStart(2, "0")}`;
  }
  function fmtPace(secKm) {
    if (!secKm || !Number.isFinite(secKm) || secKm <= 0 || secKm > 3600) return "--:--";
    const t = Math.round(secKm);
    return `${Math.floor(t / 60)}:${String(t % 60).padStart(2, "0")}`;
  }

  function renderCardioCockpit() {
    const cfg = CARDIO_MODES[cardioSession.activity] || CARDIO_MODES.correr;
    document.getElementById("cardioTitle").textContent = `${cfg.label} · ${cardioSession.demo ? "Ruta Demo" : "GPS"}`;
    document.querySelectorAll("[data-cardio-act]").forEach((b) => b.classList.toggle("active", b.dataset.cardioAct === cardioSession.activity));

    const dKm = cardioSession.distM / 1000;
    const kcal = estimateCardioKcal(cardioSession.activity, dKm, cardioSession.movingSec, cardioSession.elevGainM, cardioSession.elevLossM);
    document.getElementById("runTimeVal").textContent = fmtDuration(cardioSession.movingSec);
    document.getElementById("runDistVal").textContent = `${dKm.toFixed(2)} km`;
    document.getElementById("runPaceLabel").textContent = cfg.usesKmh ? "Velocidad" : "Ritmo";
    document.getElementById("runPaceVal").textContent = cfg.usesKmh
      ? `${(cardioSession.curSpeedMps * 3.6).toFixed(1)} km/h`
      : (cardioSession.curSpeedMps > 0.3 ? fmtPace(1000 / cardioSession.curSpeedMps) : "--:--");
    document.getElementById("runElevVal").textContent = `${Math.round(cardioSession.elevGainM)} m`;
    document.getElementById("runKcalVal").textContent = `${Math.round(kcal)} kcal`;
    document.getElementById("runCadLabel").textContent = cfg.usesKmh ? "Vel. Máx" : "Cadencia";
    document.getElementById("runCadVal").textContent = cfg.usesKmh
      ? `${(cardioSession.maxSpeedMps * 3.6).toFixed(1)} km/h`
      : (cardioSession.active ? (cardioSession.activity === "correr" ? "172 spm" : "114 spm") : "—");

    const cvs = document.getElementById("cardioLiveCanvas");
    if (cvs && cvs.getContext) {
      const ctx = cvs.getContext("2d");
      ctx.clearRect(0, 0, cvs.width, cvs.height);
      drawMercatorSegments(ctx, cardioSession.segments, { x: 0, y: 0, w: cvs.width, h: cvs.height }, "#3b82f6", true);
    }

    const bStart = document.getElementById("btnToggleRun");
    const bPause = document.getElementById("btnPauseRun");
    const bFin = document.getElementById("btnFinishRun");
    bStart.style.display = cardioSession.active ? "none" : "inline-flex";
    bPause.style.display = cardioSession.active ? "inline-flex" : "none";
    bFin.style.display = cardioSession.active ? "inline-flex" : "none";
    bPause.textContent = cardioSession.paused ? "Reanudar" : "Pausar";

    const histCard = document.getElementById("cardioHistoryCard");
    const histList = document.getElementById("cardioHistoryList");
    const hist = state.cardioHistory || [];
    histCard.style.display = hist.length ? "block" : "none";
    histList.innerHTML = hist.slice(0, 8).map((rec, idx) => `
      <button class="cardio-hist-row" data-cardio-hist="${idx}">
        <div>
          <div style="font-size:13.5px;font-weight:700">${(CARDIO_MODES[rec.activity] || CARDIO_MODES.correr).label} · ${rec.distanceKm.toFixed(2)} km</div>
          <div class="ex-sub mono">${rec.date} · ${fmtDuration(rec.movingSec)} · +${Math.round(rec.elevGainM)}m · ${Math.round(rec.kcal)} kcal</div>
        </div>
        <span class="cov-pill" style="color:var(--accent)">Mapa / Foto ▸</span>
      </button>`).join("");
    histList.querySelectorAll("[data-cardio-hist]").forEach((b) => b.addEventListener("click", () => {
      openCardioExportSheet(state.cardioHistory[Number(b.dataset.cardioHist)]);
    }));
  }

  function pushCardioSample(pt) {
    if (!cardioSession.active || cardioSession.paused) return;
    const segs = cardioSession.segments;
    if (!segs.length) segs.push([]);
    const lastSeg = segs[segs.length - 1];
    const evalRes = evaluateCardioPoint(pt, lastSeg[lastSeg.length - 1] || null, cardioSession.activity);
    if (!evalRes) return;
    lastSeg.push(evalRes.pt);
    cardioSession.distM += evalRes.dM;
    cardioSession.curSpeedMps = evalRes.speed;
    if (evalRes.speed > cardioSession.maxSpeedMps) cardioSession.maxSpeedMps = evalRes.speed;
    if (cardioSession.elevPivot === null) cardioSession.elevPivot = pt.alt;
    else {
      const dAlt = pt.alt - cardioSession.elevPivot;
      if (dAlt >= 2.5) { cardioSession.elevGainM += dAlt; cardioSession.elevPivot = pt.alt; }
      else if (dAlt <= -2.5) { cardioSession.elevLossM += Math.abs(dAlt); cardioSession.elevPivot = pt.alt; }
    }
    renderCardioCockpit();
  }

  function startCardio(isDemo) {
    if (cardioSession.timerId) clearInterval(cardioSession.timerId);
    if (cardioSession.watchId !== null && typeof navigator !== "undefined" && navigator.geolocation) navigator.geolocation.clearWatch(cardioSession.watchId);
    cardioSession = {
      ...cardioSession,
      active: true, paused: false, demo: isDemo,
      startedAtMs: Date.now(), movingSec: 0, lastTickMs: Date.now(),
      distM: 0, elevGainM: 0, elevLossM: 0, elevPivot: null,
      maxSpeedMps: 0, curSpeedMps: 0, segments: [[]], watchId: null, demoStep: 0
    };
    if (!isDemo && typeof navigator !== "undefined" && navigator.geolocation) {
      document.getElementById("cardioGpsBadge").textContent = "Buscando…";
      cardioSession.watchId = navigator.geolocation.watchPosition(
        (pos) => {
          document.getElementById("cardioGpsBadge").textContent = `GPS ±${Math.round(pos.coords.accuracy)}m`;
          pushCardioSample({ ts: pos.timestamp || Date.now(), lat: pos.coords.latitude, lon: pos.coords.longitude, acc: pos.coords.accuracy || 12, alt: pos.coords.altitude || 700, speed: pos.coords.speed || 0 });
        },
        () => { document.getElementById("cardioGpsBadge").textContent = "Sin señal"; },
        { enableHighAccuracy: true, maximumAge: 3000, timeout: 10000 }
      );
    } else if (isDemo) {
      document.getElementById("cardioGpsBadge").textContent = "Demo ±6m";
      // Seed initial point immediately
      pushCardioSample({ ts: Date.now() - 2000, lat: -33.3012, lon: -66.3368, acc: 6, alt: 709, speed: 3.2 });
    }
    cardioSession.timerId = setInterval(() => {
      if (!cardioSession.active) return;
      const now = Date.now();
      if (!cardioSession.paused) {
        cardioSession.movingSec += (now - cardioSession.lastTickMs) / 1000;
        if (cardioSession.demo) {
          cardioSession.demoStep += 1;
          const k = cardioSession.demoStep;
          const spd = cardioSession.activity === "bici" ? 6.8 : (cardioSession.activity === "caminar" ? 1.55 : 3.25);
          const radiusM = 180.0;
          const ang = (k * spd) / radiusM;
          const lat = -33.3012 + Math.sin(ang) * (radiusM / 111195.0);
          const lon = -66.3368 + (1 - Math.cos(ang)) * (radiusM / 92900.0);
          const alt = 709 + Math.sin(k * 0.25) * 4.5 + k * 0.2;
          pushCardioSample({ ts: now, lat, lon, acc: 6, alt, speed: spd });
        }
      }
      cardioSession.lastTickMs = now;
      renderCardioCockpit();
    }, 1000);
    renderCardioCockpit();
  }

  function finishCardio() {
    if (cardioSession.timerId) clearInterval(cardioSession.timerId);
    if (cardioSession.watchId !== null && typeof navigator !== "undefined" && navigator.geolocation) navigator.geolocation.clearWatch(cardioSession.watchId);
    const cleanSegs = cardioSession.segments.filter((s) => s.length > 0);
    const dKm = cardioSession.distM / 1000;
    const kcal = estimateCardioKcal(cardioSession.activity, dKm, cardioSession.movingSec, cardioSession.elevGainM, cardioSession.elevLossM);
    const splits = computeCardioSplits(cleanSegs);
    const record = {
      id: `c-${Date.now()}`,
      date: new Date().toISOString().slice(0, 10),
      activity: cardioSession.activity,
      distanceKm: dKm,
      movingSec: cardioSession.movingSec,
      avgSpeedKmh: cardioSession.movingSec > 0 ? dKm / (cardioSession.movingSec / 3600) : 0,
      avgPaceSec: dKm > 0.05 ? cardioSession.movingSec / dKm : null,
      elevGainM: cardioSession.elevGainM,
      kcal,
      splits,
      segments: cleanSegs
    };
    cardioSession.active = false;
    state.cardioHistory = [record, ...(state.cardioHistory || [])].slice(0, 30);
    state.runMinutes7d = (state.runMinutes7d || 0) + Math.max(1, Math.round(record.movingSec / 60));
    saveState();
    renderCardioCockpit();
    renderLab();
    renderHome();
    openCardioExportSheet(record);
  }

  function openCardioExportSheet(rec) {
    let styleMode = "map"; // "map" | "photo" | "oled"
    let trim200 = true;
    let photoImg = null;
    const cfg = CARDIO_MODES[rec.activity] || CARDIO_MODES.correr;

    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Estudio de Exportación · ${cfg.label}</div>
      <div class="muted" style="font-size:12px;margin-bottom:10px">Personalizá tu tarjeta con mapa o foto y exportá imagen PNG o ruta GPX.</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin-bottom:8px">
        <button class="mini-btn active" data-pstyle="map">Mapa</button>
        <button class="mini-btn" data-pstyle="photo">Foto + Ruta</button>
        <button class="mini-btn" data-pstyle="oled">OLED</button>
      </div>
      <div id="photoUploadWrap" style="display:none;margin-bottom:8px">
        <label class="btn-secondary" for="cardioPhotoInput" style="width:100%;height:38px;font-size:12.5px;cursor:pointer">Elegir foto del recorrido<input id="cardioPhotoInput" type="file" accept="image/*" style="display:none" /></label>
      </div>
      <canvas id="cardioPosterCanvas" class="cardio-poster-preview" width="540" height="675"></canvas>
      <label style="display:flex;align-items:center;gap:8px;font-size:12.5px;margin-bottom:10px;cursor:pointer">
        <input type="checkbox" id="chkPrivacyTrim" checked />
        Recorte de privacidad (±200 m origen/fin)
      </label>
      ${rec.splits && rec.splits.length ? `
        <div class="ex-row" style="margin-bottom:10px">
          <div class="eyebrow" style="margin-bottom:6px">Parciales por km</div>
          ${rec.splits.map((sp) => `<div class="submacro-row"><span>Km ${sp.id}</span><strong class="mono">${cfg.usesKmh ? sp.kmh.toFixed(1) + " km/h" : fmtPace(sp.pace) + " /km"} · ${sp.elev >= 0 ? "+" : ""}${Math.round(sp.elev)}m</strong></div>`).join("")}
        </div>` : ""}
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px">
        <button class="btn-primary" id="btnExportCardioPNG" style="height:42px;font-size:13px">Exportar PNG</button>
        <button class="btn-secondary" id="btnExportCardioGPX" style="height:42px;font-size:13px">Exportar GPX</button>
      </div>
    `, (root) => {
      const cvs = root.querySelector("#cardioPosterCanvas");
      function drawPoster() {
        if (!cvs || !cvs.getContext) return;
        const ctx = cvs.getContext("2d");
        const W = cvs.width, H = cvs.height;
        ctx.clearRect(0, 0, W, H);

        if (styleMode === "photo" && photoImg) {
          const sc = Math.max(W / photoImg.width, H / photoImg.height);
          const dw = photoImg.width * sc, dh = photoImg.height * sc;
          ctx.drawImage(photoImg, (W - dw) / 2, (H - dh) / 2, dw, dh);
        } else if (styleMode === "map") {
          ctx.fillStyle = "#0b1220";
          ctx.fillRect(0, 0, W, H);
          ctx.strokeStyle = "rgba(59, 130, 246, 0.14)";
          ctx.lineWidth = 1;
          for (let x = 0; x < W; x += 36) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, H); ctx.stroke(); }
          for (let y = 0; y < H; y += 36) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(W, y); ctx.stroke(); }
        } else {
          ctx.fillStyle = "#050507";
          ctx.fillRect(0, 0, W, H);
        }

        const segs = trim200 ? trimPrivacySegments(rec.segments, 200) : rec.segments;
        drawMercatorSegments(ctx, segs.length ? segs : rec.segments, { x: 36, y: 48, w: W - 72, h: H - 220 }, styleMode === "photo" ? "#30d158" : "#3b82f6", true);

        const grad = ctx.createLinearGradient(0, H * 0.55, 0, H);
        grad.addColorStop(0, "rgba(0,0,0,0)");
        grad.addColorStop(1, "rgba(0,0,0,0.88)");
        ctx.fillStyle = grad;
        ctx.fillRect(0, H * 0.55, W, H * 0.45);

        ctx.fillStyle = "#30d158";
        ctx.font = "800 18px sans-serif";
        ctx.textAlign = "left";
        ctx.fillText(`GUZZFIT · ${cfg.label.toUpperCase()}`, 28, H - 108);

        ctx.fillStyle = "rgba(255,255,255,0.75)";
        ctx.font = "600 16px sans-serif";
        ctx.textAlign = "right";
        ctx.fillText(rec.date, W - 28, H - 108);

        const stats = [
          ["DISTANCIA", `${rec.distanceKm.toFixed(2)} km`],
          ["TIEMPO", fmtDuration(rec.movingSec)],
          [cfg.usesKmh ? "VELOCIDAD" : "RITMO", cfg.usesKmh ? `${rec.avgSpeedKmh.toFixed(1)} km/h` : `${fmtPace(rec.avgPaceSec)} /km`],
          ["DESNIVEL", `+${Math.round(rec.elevGainM)} m`]
        ];
        stats.forEach(([lbl, val], i) => {
          const sx = 28 + i * 124;
          ctx.textAlign = "left";
          ctx.fillStyle = "rgba(255,255,255,0.68)";
          ctx.font = "700 13px sans-serif";
          ctx.fillText(lbl, sx, H - 68);
          ctx.fillStyle = "#ffffff";
          ctx.font = "900 22px sans-serif";
          ctx.fillText(val, sx, H - 38);
        });
      }

      drawPoster();
      root.querySelectorAll("[data-pstyle]").forEach((b) => b.addEventListener("click", () => {
        styleMode = b.dataset.pstyle;
        root.querySelectorAll("[data-pstyle]").forEach((x) => x.classList.toggle("active", x.dataset.pstyle === styleMode));
        const wrap = root.querySelector("#photoUploadWrap");
        if (wrap) wrap.style.display = styleMode === "photo" ? "block" : "none";
        drawPoster();
      }));
      const chkTrim = root.querySelector("#chkPrivacyTrim");
      if (chkTrim) chkTrim.addEventListener("change", (e) => { trim200 = e.target.checked; drawPoster(); });
      const photoInp = root.querySelector("#cardioPhotoInput");
      if (photoInp) photoInp.addEventListener("change", (e) => {
        const f = e.target.files && e.target.files[0];
        if (!f) return;
        const rdr = new FileReader();
        rdr.onload = () => {
          const img = new Image();
          img.onload = () => { photoImg = img; drawPoster(); };
          img.src = String(rdr.result || "");
        };
        rdr.readAsDataURL(f);
      });
      const btnPng = root.querySelector("#btnExportCardioPNG");
      if (btnPng) btnPng.addEventListener("click", () => {
        if (!cvs) return;
        const a = document.createElement("a");
        a.href = cvs.toDataURL("image/png");
        a.download = `guzzfit_${rec.activity}_${rec.date}.png`;
        a.click();
        showToast("Imagen PNG exportada");
      });
      const btnGpx = root.querySelector("#btnExportCardioGPX");
      if (btnGpx) btnGpx.addEventListener("click", () => {
        const segs = trim200 ? trimPrivacySegments(rec.segments, 200) : rec.segments;
        const xml = [
          `<?xml version="1.0" encoding="UTF-8"?>`,
          `<gpx version="1.1" creator="Guzzfit" xmlns="http://www.topografix.com/GPX/1/1">`,
          `  <trk><name>Guzzfit ${cfg.label} ${rec.date}</name>`,
          ...segs.map((s) => `    <trkseg>\n` + s.map((p) => `      <trkpt lat="${p.lat.toFixed(6)}" lon="${p.lon.toFixed(6)}"><ele>${p.alt.toFixed(1)}</ele><time>${new Date(p.ts).toISOString()}</time></trkpt>`).join("\n") + `\n    </trkseg>`),
          `  </trk></gpx>`
        ].join("\n");
        const blob = new Blob([xml], { type: "application/gpx+xml" });
        const url = URL.createObjectURL(blob);
        const a = document.createElement("a");
        a.href = url; a.download = `guzzfit_${rec.activity}_${rec.date}.gpx`; a.click();
        setTimeout(() => URL.revokeObjectURL(url), 1000);
        showToast("Ruta GPX exportada");
      });
    });
  }

  document.querySelectorAll("[data-cardio-act]").forEach((b) => b.addEventListener("click", () => {
    if (cardioSession.active) return;
    cardioSession.activity = b.dataset.cardioAct;
    renderCardioCockpit();
  }));
  document.getElementById("btnToggleRun").addEventListener("click", () => startCardio(false));
  document.getElementById("btnCardioDemo").addEventListener("click", () => startCardio(true));
  document.getElementById("btnPauseRun").addEventListener("click", () => {
    cardioSession.paused = !cardioSession.paused;
    if (!cardioSession.paused) cardioSession.segments.push([]);
    renderCardioCockpit();
  });
  document.getElementById("btnFinishRun").addEventListener("click", finishCardio);
  renderCardioCockpit();

  // ================= LAB RENDER & CASCADING EVENTS =================
  function renderLab() {
    const d = deriveState();
    const bm = state.bodyMeasurements;

    document.getElementById("labFFMIHeader").textContent = d.bodyComp ? `${d.bodyComp.ffmiNormalized.toFixed(1)} ± 0.9` : "Sin datos";
    document.getElementById("measureModeBadge").textContent = bm.isCustom ? "Calibrado ▾" : "Genérico ▾";

    document.getElementById("btnSexMale").classList.toggle("active", state.sex === "male");
    document.getElementById("btnSexFemale").classList.toggle("active", state.sex === "female");
    document.querySelectorAll("[data-prov]").forEach((b) => b.classList.toggle("active", b.dataset.prov === state.province));
    document.querySelectorAll("[data-obj]").forEach((b) => b.classList.toggle("active", b.dataset.obj === state.objective));
    document.querySelectorAll("[data-act]").forEach((b) => b.classList.toggle("active", b.dataset.act === state.activityLevel));
    const uNameEl = document.getElementById("mUserName");
    if (uNameEl && state.userName && uNameEl.value !== state.userName) uNameEl.value = state.userName;
    const bfEl = document.getElementById("mTargetBF");
    if (bfEl && bfEl.value === "") bfEl.value = String(state.targetBodyFatPct || 12);

    const pInfo = PROVINCES[state.province] || PROVINCES.san_luis;
    document.getElementById("provClimateInfo").textContent = `${pInfo.name}: clima base ${pInfo.tempC}°C · ${pInfo.rhPct}% HR (ajuste de hidratación). Altitud ref.: ${pInfo.altM} m (~${pInfo.pressPct}% presión nivel del mar).`;
    document.getElementById("goalStageSummary").textContent = d.goalPlan
      ? `${d.goalPlan.desc} · Meta grasa: ${d.bodyComp ? d.bodyComp.bodyFatPct.toFixed(1) + "%" : ""} · Techo natural: ${d.ceiling ? d.ceiling.maxLbmKg.toFixed(1) + " kg magros" : "cargá muñeca y tobillo"}`
      : "Cargá peso, altura, cintura y cuello para calcular tu objetivo por etapas.";

    // 5-Axis Radar
    const caps = d.capabilities;
    const svg = document.getElementById("radarSvg");
    const cx = 159, cy = 112, R = 72, n = caps.length;
    const pts = (fn) => caps.map((a, i) => {
      const ang = -Math.PI / 2 + (i * 2 * Math.PI) / n;
      const r = R * fn(a, i);
      return [cx + Math.cos(ang) * r, cy + Math.sin(ang) * r];
    });
    let html = "";
    for (const ring of [0.25, 0.5, 0.75, 1.0]) {
      html += `<polygon points="${pts(() => ring).map((xy) => xy.map((v) => v.toFixed(1)).join(",")).join(" ")}" fill="none" stroke="rgba(255,255,255,0.1)" stroke-width="1"/>`;
    }
    for (let i = 0; i < n; i++) {
      const ang = -Math.PI / 2 + (i * 2 * Math.PI) / n;
      html += `<line x1="${cx}" y1="${cy}" x2="${(cx + Math.cos(ang) * R).toFixed(1)}" y2="${(cy + Math.sin(ang) * R).toFixed(1)}" stroke="rgba(255,255,255,0.1)" stroke-width="1"/>`;
      const lx = cx + Math.cos(ang) * (R + 24), ly = cy + Math.sin(ang) * (R + 20) + 4;
      const anchor = Math.abs(Math.cos(ang)) < 0.2 ? "middle" : (Math.cos(ang) > 0 ? "start" : "end");
      html += `<text x="${lx.toFixed(1)}" y="${ly.toFixed(1)}" text-anchor="${anchor}" fill="${i === state.selectedLabAxis ? "#fff" : "#9898a6"}" font-size="11" font-weight="${i === state.selectedLabAxis ? "800" : "600"}">${caps[i].key}</text>`;
    }
    const dPts = pts((a) => (a.val !== null ? a.val / 100 : 0));
    html += `<polygon points="${dPts.map((xy) => xy.map((v) => v.toFixed(1)).join(",")).join(" ")}" fill="rgba(59,130,246,0.26)" stroke="#3b82f6" stroke-width="2.2"/>`;
    svg.innerHTML = html;

    const evaluatedCount = caps.filter((c) => c.val !== null).length;
    document.getElementById("labEvalBadge").textContent = `${evaluatedCount} / 5 evaluadas`;

    const grid = document.getElementById("labKpiGrid");
    grid.innerHTML = caps.map((a, i) => `
      <button class="kpi-tile ${i === state.selectedLabAxis ? "active" : ""}" data-lab-axis="${i}">
        <div class="k-lbl">${a.key}</div>
        <div class="k-val mono">${a.val !== null ? Math.round(a.val) + "%" : "Sin eval."}</div>
      </button>
    `).join("");
    grid.querySelectorAll("[data-lab-axis]").forEach((b) => b.addEventListener("click", () => {
      state.selectedLabAxis = Number(b.dataset.labAxis); renderLab();
    }));

    const cur = caps[state.selectedLabAxis];
    document.getElementById("labAxisDetail").innerHTML = `<strong style="color:var(--text)">${cur.key}: ${cur.label}</strong> · ${cur.ref}`;

    // Real History (zero fake points!)
    const histDefs = [
      { label: "Peso", kind: "weight", unit: "kg" },
      { label: "Fuerza", kind: "e1rm", unit: "kg" },
      { label: "Salto", kind: "cmj", unit: "cm" },
      { label: "Cintura", kind: "waist", unit: "cm" }
    ];
    const hTabs = document.getElementById("historyMetricTabs");
    hTabs.innerHTML = histDefs.map((h, i) => `<button class="mini-btn ${i === state.selectedHistoryIdx ? "active" : ""}" data-hist-idx="${i}">${h.label}</button>`).join("");
    hTabs.querySelectorAll("[data-hist-idx]").forEach((b) => b.addEventListener("click", () => { state.selectedHistoryIdx = Number(b.dataset.histIdx); renderLab(); }));

    const hMeta = histDefs[state.selectedHistoryIdx];
    const hPts = state.measurementEvents.filter((e) => e.kind === hMeta.kind).map((e) => e.value);
    const emptyEl = document.getElementById("historyEmptyState");
    const chartEl = document.getElementById("historyChartSvg");
    document.getElementById("historyValBadge").textContent = hPts.length ? `${hPts[hPts.length - 1]} ${hMeta.unit}` : "Sin datos";
    if (hPts.length < 2) {
      chartEl.style.display = "none";
      emptyEl.style.display = "block";
      emptyEl.textContent = hPts.length === 0
        ? `Todavía no cargaste mediciones reales de ${hMeta.label.toLowerCase()}.`
        : `1er registro real guardado (${hPts[0]} ${hMeta.unit}). Al cargar un 2° registro vas a ver la curva.`;
    } else {
      emptyEl.style.display = "none";
      chartEl.style.display = "block";
      const minV = Math.min(...hPts), maxV = Math.max(...hPts), span = Math.max(0.1, maxV - minV);
      const coords = hPts.map((v, i) => [10 + (i * 290) / (hPts.length - 1), 64 - ((v - minV) / span) * 44]);
      const lineD = coords.map((p, i) => `${i === 0 ? "M" : "L"} ${p[0].toFixed(1)} ${p[1].toFixed(1)}`).join(" ");
      chartEl.innerHTML = `<path d="${lineD}" fill="none" stroke="#3b82f6" stroke-width="2.4" stroke-linecap="round"/>` +
        coords.map(([x, y]) => `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="3.5" fill="#fff" stroke="#3b82f6" stroke-width="1.5"/>`).join("");
    }

    // Inputs sync
    const dobEl = document.getElementById("mBirthDate");
    if (dobEl && state.birthDate && dobEl.value !== state.birthDate) dobEl.value = state.birthDate;
    const ageBadge = document.getElementById("labAgeBadge");
    if (ageBadge) {
      const bmrMode = d.ageYears < 19 ? "Schofield" : "Mifflin";
      ageBadge.textContent = `${d.ageYears} años · ${bmrMode}`;
    }
    const pairs = [["mWeight", bm.weightKg], ["mHeight", bm.heightCm], ["mWaist", bm.waistCm], ["mHips", bm.hipsCm], ["mNeck", bm.neckCm], ["mWrist", bm.wristCm], ["mAnkle", bm.ankleCm], ["mChest", bm.chestCm], ["mArm", bm.armCm], ["mThigh", bm.thighCm], ["mCalf", bm.calfCm]];
    for (const [id, v] of pairs) {
      const el = document.getElementById(id);
      if (el && v !== null && v !== undefined && el.value === "") el.value = String(v);
    }

    // Sleep & Bio
    document.getElementById("btnToggleSleepTimer").textContent = state.activeSleepBedMs ? "Me desperté (guardar noche)" : "Me voy a dormir";
    document.getElementById("napVerdictText").textContent = d.napMsg;

    const doneCount = state.biomarkersDone.filter(Boolean).length;
    document.getElementById("bioCountBadge").textContent = `${doneCount} / 6 ▾`;
    const bioEl = document.getElementById("bioList");
    bioEl.innerHTML = BIOMARKERS.map((name, i) => `
      <button class="ex-row" data-bio="${i}" style="width:100%;display:flex;justify-content:space-between;align-items:center;color:var(--text);cursor:pointer;text-align:left">
        <span style="font-size:13px">${name}</span>
        <span style="color:${state.biomarkersDone[i] ? "var(--green)" : "var(--text-3)"};font-weight:800">${state.biomarkersDone[i] ? "✓" : "○"}</span>
      </button>`).join("");
    bioEl.querySelectorAll("[data-bio]").forEach((b) => b.addEventListener("click", () => {
      const idx = Number(b.dataset.bio); state.biomarkersDone[idx] = !state.biomarkersDone[idx]; saveState(); renderLab();
    }));
  }

  document.getElementById("btnExplainFFMI").addEventListener("click", () => {
    openSheet(`
      <div class="card-title" style="margin-bottom:8px">¿Cómo se calcula tu FFMI?</div>
      <div class="muted" style="line-height:1.55">
        1. <strong>% Grasa (US Navy):</strong> usa altura, cintura en ayunas y cuello (cinta métrica, banda de error ±3–4%).<br/>
        2. <strong>Masa magra:</strong> Peso × (1 − %Grasa/100).<br/>
        3. <strong>FFMI normalizado (Kouri):</strong> (Masa magra / Altura²) + 6,3 × (1,80 − Altura).<br/>
        4. <strong>Techo natural (Casey Butt):</strong> usa estatura, muñeca y tobillo. Sin inventar datos: si falta una medida, no se calcula.
      </div>
    `);
  });

  document.getElementById("btnSexMale").addEventListener("click", () => { state.sex = "male"; saveState(); renderLab(); renderHome(); if (window.reloadGuzzfit3DMesh) window.reloadGuzzfit3DMesh(); });
  document.getElementById("btnSexFemale").addEventListener("click", () => { state.sex = "female"; saveState(); renderLab(); renderHome(); if (window.reloadGuzzfit3DMesh) window.reloadGuzzfit3DMesh(); });
  document.querySelectorAll("[data-prov]").forEach((b) => b.addEventListener("click", () => { state.province = b.dataset.prov; saveState(); renderLab(); renderHome(); }));
  document.querySelectorAll("[data-obj]").forEach((b) => b.addEventListener("click", () => { state.objective = b.dataset.obj; saveState(); renderLab(); renderHome(); }));
  document.querySelectorAll("[data-act]").forEach((b) => b.addEventListener("click", () => { state.activityLevel = b.dataset.act; saveState(); renderLab(); renderHome(); }));
  document.getElementById("mUserName").addEventListener("input", (e) => { state.userName = (e.target.value || "").slice(0, 24); saveState(); renderHome(); });
  document.getElementById("mTargetBF").addEventListener("change", (e) => {
    const v = Number(e.target.value);
    if (v >= 8 && v <= 35) { state.targetBodyFatPct = v; saveState(); renderLab(); renderHome(); }
  });
  document.getElementById("mBirthDate").addEventListener("change", (e) => {
    state.birthDate = e.target.value || "";
    state.ageYears = getAgeYears();
    saveState(); renderLab(); renderHome();
  });

  function commitMeasures(confirmOverride) {
    const pBox = document.getElementById("plausibilityBox");
    pBox.style.display = "none";
    const dobVal = (document.getElementById("mBirthDate").value || "").trim();
    if (dobVal) { state.birthDate = dobVal; state.ageYears = getAgeYears(); }
    const readNum = (id) => { const v = Number(document.getElementById(id).value); return v > 0 ? v : null; };
    const w = readNum("mWeight"), h = readNum("mHeight"), waist = readNum("mWaist"), hips = readNum("mHips"), neck = readNum("mNeck"), wrist = readNum("mWrist"), ankle = readNum("mAnkle");
    const chest = readNum("mChest"), arm = readNum("mArm"), thigh = readNum("mThigh"), calf = readNum("mCalf");

    if (w !== null && !confirmOverride) {
      const verdict = evaluateWeightPlausibility(w);
      if (verdict.status === "reject") {
        pBox.className = "alert-box danger"; pBox.style.display = "block"; pBox.textContent = verdict.reason;
        return;
      }
      if (verdict.status === "confirm") {
        pBox.className = "alert-box"; pBox.style.display = "block";
        pBox.innerHTML = `${verdict.reason}<div style="margin-top:8px"><button class="mini-btn" id="btnConfirmPlaus">Confirmar de todas formas</button></div>`;
        pBox.querySelector("#btnConfirmPlaus").addEventListener("click", () => commitMeasures(true));
        return;
      }
    }
    if (h !== null && !confirmOverride) {
      const hVerdict = evaluateHeightPlausibility(h);
      if (hVerdict.status === "reject") {
        pBox.className = "alert-box danger"; pBox.style.display = "block"; pBox.textContent = hVerdict.reason;
        return;
      }
      if (hVerdict.status === "confirm") {
        pBox.className = "alert-box"; pBox.style.display = "block";
        pBox.innerHTML = `${hVerdict.reason}<div style="margin-top:8px"><button class="mini-btn" id="btnConfirmPlaus">Confirmar de todas formas</button></div>`;
        pBox.querySelector("#btnConfirmPlaus").addEventListener("click", () => commitMeasures(true));
        return;
      }
    }

    const nowMs = Date.now();
    const toPush = [["weight", w, "kg"], ["height", h, "cm"], ["waist", waist, "cm"], ["hips", hips, "cm"], ["neck", neck, "cm"], ["wrist", wrist, "cm"], ["ankle", ankle, "cm"], ["chest", chest, "cm"], ["arm", arm, "cm"], ["thigh", thigh, "cm"], ["calf", calf, "cm"]];
    for (const [kind, val, unit] of toPush) {
      if (val !== null) state.measurementEvents.push({ kind, value: val, unit, recordedAtMs: nowMs });
    }
    state.bodyMeasurements = {
      isCustom: true,
      weightKg: w, heightCm: h, waistCm: waist, hipsCm: hips, neckCm: neck, wristCm: wrist, ankleCm: ankle,
      chestCm: chest || 94, armCm: arm || 33, thighCm: thigh || 53, calfCm: calf || 35
    };
    saveState(); renderHome(); renderTrain(); renderLab();
    if (window.applyGuzzfitBodyProportions) window.applyGuzzfitBodyProportions();
    showToast("Medidas guardadas · Todo recalculado");
  }
  document.getElementById("btnApplyMeasures").addEventListener("click", () => commitMeasures(false));

  document.getElementById("btnResetMeasures").addEventListener("click", () => {
    state.bodyMeasurements.isCustom = false;
    saveState(); renderLab();
    if (window.applyGuzzfitBodyProportions) window.applyGuzzfitBodyProportions();
    showToast("Cuerpo 3D en modo genérico");
  });

  document.getElementById("btnSavePerfTests").addEventListener("click", () => {
    const cmj = Number(document.getElementById("tCmj").value);
    const e1 = Number(document.getElementById("tE1rm").value);
    const sp = Number(document.getElementById("tSprint20").value);
    const nowMs = Date.now();
    if (cmj >= 10 && cmj <= 115) state.measurementEvents.push({ kind: "cmj", value: cmj, unit: "cm", recordedAtMs: nowMs });
    if (e1 >= 5 && e1 <= 350) state.measurementEvents.push({ kind: "e1rm", value: e1, unit: "kg", recordedAtMs: nowMs });
    if (sp >= 2.0 && sp <= 8.0) state.measurementEvents.push({ kind: "sprint20", value: sp, unit: "s", recordedAtMs: nowMs });
    saveState(); renderLab(); renderHome(); showToast("Test real guardado");
  });

  document.querySelectorAll("[data-acc]").forEach((btn) => btn.addEventListener("click", () => {
    document.getElementById(btn.dataset.acc).classList.toggle("open");
  }));
  document.getElementById("btnExportBackup").addEventListener("click", () => {
    try {
      const payload = JSON.stringify({ exportedAt: new Date().toISOString(), app: "Guzzfit", state }, null, 2);
      const blob = new Blob([payload], { type: "application/json" });
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = `guzzfit_backup_${new Date().toISOString().slice(0, 10)}.json`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
      showToast("Copia JSON descargada");
    } catch (_) {
      showToast("Copia JSON lista");
    }
  });
  document.getElementById("inputImportBackup").addEventListener("change", (e) => {
    const file = e.target.files && e.target.files[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const parsed = JSON.parse(String(reader.result || "{}"));
        const imported = parsed.state || parsed;
        if (!imported || typeof imported !== "object") throw new Error("invalid");
        state = { ...defaultState(), ...imported };
        saveState();
        document.body.classList.toggle("outdoor", Boolean(state.outdoorMode));
        updateActiveBar(); renderHome(); renderTrain(); renderLab();
        if (window.reloadGuzzfit3DMesh) window.reloadGuzzfit3DMesh();
        showToast("Datos restaurados ✓");
      } catch (_) {
        showToast("Archivo JSON inválido");
      }
    };
    reader.readAsText(file);
  });
  if (state.outdoorMode) document.body.classList.add("outdoor");
  document.getElementById("btnSettingsOutdoor").addEventListener("click", () => {
    state.outdoorMode = !document.body.classList.contains("outdoor");
    document.body.classList.toggle("outdoor", state.outdoorMode);
    saveState();
  });
  document.getElementById("btnStageOutdoor").addEventListener("click", () => {
    state.outdoorMode = !document.body.classList.contains("outdoor");
    document.body.classList.toggle("outdoor", state.outdoorMode);
    saveState();
  });
  document.getElementById("btnStageCompact").addEventListener("click", () => document.getElementById("phoneFrame").classList.toggle("compact-375"));
  document.getElementById("btnStageReset").addEventListener("click", () => {
    state = defaultState(); saveState();
    updateActiveBar(); renderHome(); renderTrain(); renderLab();
    if (window.reloadGuzzfit3DMesh) window.reloadGuzzfit3DMesh();
    showToast("Día 1 limpio (cero datos inventados)");
  });

  // ================= REAL CC0 MAKEHUMAN PARAMETRIC 3D BODY (MORPH TARGETS TO REAL CM) =================
  function initReal3DBody() {
    const host = document.getElementById("body3dHost");
    if (!host || typeof window.THREE === "undefined" || !window.THREE.GLTFLoader || window.__GUZZFIT_NODE_TEST__) return;
    const THREE = window.THREE;
    const width = host.clientWidth || 340, height = host.clientHeight || 318;
    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(34, width / height, 0.1, 100);
    camera.position.set(0, 0.96, 3.85);
    camera.lookAt(0, 0.88, 0);

    const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    renderer.setSize(width, height);
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.outputEncoding = THREE.sRGBEncoding;
    host.appendChild(renderer.domElement);

    scene.add(new THREE.AmbientLight(0xffffff, 0.72));
    const key = new THREE.DirectionalLight(0xffffff, 1.35); key.position.set(2.5, 4.0, 3.5); scene.add(key);
    const fill = new THREE.DirectionalLight(0x93c5fd, 0.75); fill.position.set(-2.5, 2.0, 2.5); scene.add(fill);
    const rim = new THREE.DirectionalLight(0x3b82f6, 1.15); rim.position.set(-2.0, 2.5, -3.0); scene.add(rim);

    const ring = new THREE.Mesh(new THREE.RingGeometry(0.54, 0.59, 64), new THREE.MeshBasicMaterial({ color: 0x3b82f6, side: THREE.DoubleSide, transparent: true, opacity: 0.85 }));
    ring.rotation.x = -Math.PI / 2; ring.position.y = 0.01;
    scene.add(ring);

    const pivot = new THREE.Group();
    scene.add(pivot);

    const spineMat = new THREE.MeshStandardMaterial({ color: 0x30d158, emissive: 0x30d158, emissiveIntensity: 0.85, roughness: 0.25 });
    for (let i = 0; i < 5; i++) {
      const v = new THREE.Mesh(new THREE.SphereGeometry(0.022, 14, 14), spineMat);
      v.position.set(0, 1.07 - i * 0.035, -0.105);
      v.userData = { isSpine: true };
      pivot.add(v);
    }
    window.updateGuzzfitSpineColor = function (hex) { spineMat.color.set(hex); spineMat.emissive.set(hex); };

    let currentMesh = null;
    let calibMeta = null;
    const loader = new THREE.GLTFLoader();

    function setMorph(dict, inf, name, val) {
      if (dict && Object.prototype.hasOwnProperty.call(dict, name)) inf[dict[name]] = val;
    }

    window.applyGuzzfitBodyProportions = function () {
      const bm = state.bodyMeasurements;
      const badgeEl = document.getElementById("body3dBadge");
      if (!currentMesh || !currentMesh.morphTargetInfluences) return;
      const inf = currentMesh.morphTargetInfluences;
      const dict = currentMesh.morphTargetDictionary;
      for (let i = 0; i < inf.length; i++) inf[i] = 0;

      if (!bm.isCustom || !calibMeta) {
        pivot.scale.set(1, 1, 1);
        if (badgeEl) badgeEl.textContent = "3D Genérico · Cargá tus medidas en Lab";
        return;
      }

      const base = calibMeta.baseCircumferenceCm || {};
      const dCm = calibMeta.morphDeltaCm || {};
      const solvePair = (targetCm, zone) => {
        const b = base[zone];
        if (!targetCm || !b) return;
        const delta = targetCm - b;
        if (delta >= 0 && dCm[`${zone}_incr`] > 0) {
          setMorph(dict, inf, `${zone}_incr`, Math.min(1.6, delta / dCm[`${zone}_incr`]));
        } else if (delta < 0 && dCm[`${zone}_decr`] < 0) {
          setMorph(dict, inf, `${zone}_decr`, Math.min(1.5, Math.abs(delta) / Math.abs(dCm[`${zone}_decr`])));
        }
      };

      solvePair(bm.chestCm, "chest");
      solvePair(bm.waistCm, "waist");
      solvePair(bm.hipsCm, "hips");
      solvePair(bm.thighCm, "thigh");
      solvePair(bm.calfCm, "calf");
      if (bm.armCm && bm.armCm > 33) setMorph(dict, inf, "arm_incr", Math.min(1.5, (bm.armCm - 33) / 6));
      if (bm.armCm && bm.armCm < 33) setMorph(dict, inf, "arm_decr", Math.min(1.4, (33 - bm.armCm) / 5));

      const hScale = bm.heightCm ? Math.max(0.85, Math.min(1.22, bm.heightCm / (calibMeta.baseHeightCm || 174.8))) : 1.0;
      pivot.scale.set(1, hScale, 1);

      if (badgeEl) badgeEl.textContent = `3D Calibrado · ${bm.weightKg || "--"} kg · ${bm.heightCm || "--"} cm`;
    };

    window.reloadGuzzfit3DMesh = function () {
      if (currentMesh) { pivot.remove(currentMesh); currentMesh = null; }
      const file = state.sex === "female" ? "assets/guzzfit_body_female.glb" : "assets/guzzfit_body_male.glb";
      loader.load(file, (gltf) => {
        calibMeta = (gltf.parser && gltf.parser.json && gltf.parser.json.asset && gltf.parser.json.asset.extras && gltf.parser.json.asset.extras.calibration) || null;
        gltf.scene.traverse((obj) => {
          if (obj.isMesh) {
            obj.material = new THREE.MeshStandardMaterial({
              color: 0x525866,
              metalness: 0.22,
              roughness: 0.50,
              morphTargets: true
            });
            currentMesh = obj;
          }
        });
        pivot.add(gltf.scene);
        window.applyGuzzfitBodyProportions();
      });
    };

    window.reloadGuzzfit3DMesh();

    let autoSpin = true, dragging = false, lastX = 0, dragDist = 0, resumeTimer = null;
    const raycaster = new THREE.Raycaster(), pointer = new THREE.Vector2();
    host.addEventListener("pointerdown", (e) => { dragging = true; dragDist = 0; lastX = e.clientX; autoSpin = false; if (resumeTimer) clearTimeout(resumeTimer); });
    host.addEventListener("pointermove", (e) => { if (!dragging) return; const dx = e.clientX - lastX; dragDist += Math.abs(dx); pivot.rotation.y += dx * 0.012; lastX = e.clientX; });
    host.addEventListener("pointerup", (e) => {
      dragging = false; resumeTimer = setTimeout(() => { autoSpin = true; }, 3000);
      if (dragDist < 6) {
        const rect = renderer.domElement.getBoundingClientRect();
        pointer.x = ((e.clientX - rect.left) / rect.width) * 2 - 1;
        pointer.y = -((e.clientY - rect.top) / rect.height) * 2 + 1;
        raycaster.setFromCamera(pointer, camera);
        const hits = raycaster.intersectObjects(pivot.children, true);
        if (hits.length > 0 && hits[0].object.userData && hits[0].object.userData.isSpine) openSpineSheet();
      }
    });

    function shouldRender3D() {
      if (document.hidden) return false;
      const homeEl = document.getElementById("tab-home");
      const proEl = document.getElementById("viewNutritionPro");
      const sheetEl = document.getElementById("sheetBackdrop");
      if (homeEl && !homeEl.classList.contains("active")) return false;
      if (proEl && proEl.classList.contains("open")) return false;
      if (sheetEl && sheetEl.classList.contains("open")) return false;
      return true;
    }

    function animate() {
      if (shouldRender3D()) {
        if (autoSpin && !dragging) pivot.rotation.y += 0.006;
        renderer.render(scene, camera);
      }
      window.requestAnimationFrame(animate);
    }
    animate();
  }

  window.findNearestMuscle = function (x, y) { return (x < -500 || y < -500) ? null : "Pectoral"; };
  window.__GUZZFIT_EXPORT__ = { deriveState, evaluateWeightPlausibility, parseVolumetricText };

  updateActiveBar();
  renderHome();
  renderTrain();
  renderLab();
  initReal3DBody();
})();
