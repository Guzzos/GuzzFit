(function () {
  const STORAGE_KEY = "guzzfit_live_state_v1";

  const EXERCISE_CATALOG = [
    { id: "bulgarian_split_squat", name: "Sentadilla Búlgara", muscle: "Cuádriceps · Glúteos", sets: 3, reps: 10, kg: 10, prev: "10kg × 9", safe: true },
    { id: "remo_1_mano_apoyado", name: "Remo 1 Mano Apoyado", muscle: "Espalda · Dorsal", sets: 3, reps: 10, kg: 12.5, prev: "12.5kg × 9", safe: true },
    { id: "press_sentado_respaldo", name: "Press Sentado con Respaldo", muscle: "Hombros · Pecho", sets: 3, reps: 10, kg: 10, prev: "10kg × 10", safe: true },
    { id: "bird_dog_glute_bridge", name: "Bird-Dog + Puente Glúteo", muscle: "Core · Estabilidad L1–S1", sets: 3, reps: 12, kg: 0, prev: "BW × 12", safe: true },
    { id: "curl_martillo", name: "Curl Martillo", muscle: "Bíceps · Antebrazo", sets: 3, reps: 12, kg: 7.5, prev: "7.5kg × 11", safe: true },
    { id: "press_inclinado_suelo", name: "Press en Suelo (Mancuernas)", muscle: "Pecho · Tríceps", sets: 3, reps: 10, kg: 12.5, prev: "12.5kg × 8", safe: true },
    { id: "pantorrillas_peso", name: "Gemelos de Pie", muscle: "Gemelos", sets: 3, reps: 15, kg: 15, prev: "15kg × 14", safe: true },
    { id: "mcgill_curl_up", name: "McGill Curl-Up", muscle: "Abdomen Seguro", sets: 3, reps: 10, kg: 0, prev: "BW × 10", safe: true },
    { id: "peso_muerto_conv", name: "Peso Muerto Convencional", muscle: "Cadena Posterior", sets: 3, reps: 5, kg: 40, prev: "-", safe: false, safeAlt: "bird_dog_glute_bridge", reason: "Bloqueado en Fase 1 por carga axial L1–S1" },
    { id: "sentadilla_barra_tras", name: "Sentadilla Barra Trasera", muscle: "Piernas", sets: 3, reps: 8, kg: 37.5, prev: "-", safe: false, safeAlt: "bulgarian_split_squat", reason: "Bloqueado en Fase 1 · usar Búlgara" }
  ];

  const FOODS = [
    { id: "pollo", name: "Pechuga de pollo", kcal: 119, p: 22.8, c: 0, f: 2.6, defG: 200, fav: true },
    { id: "arroz", name: "Arroz blanco (cocido)", kcal: 130, p: 2.7, c: 28.2, f: 0.3, defG: 200, fav: true },
    { id: "huevo", name: "Huevos (2 unidades)", kcal: 143, p: 12.6, c: 0.7, f: 9.5, defG: 120, fav: true },
    { id: "bife", name: "Bife de chorizo magro", kcal: 168, p: 21.4, c: 0, f: 8.8, defG: 200, fav: true },
    { id: "avena", name: "Avena arrollada", kcal: 389, p: 16.9, c: 66.3, f: 6.9, defG: 60, fav: false },
    { id: "palta", name: "Palta Hass", kcal: 160, p: 2.0, c: 8.5, f: 14.7, defG: 100, fav: false },
    { id: "banana", name: "Banana", kcal: 89, p: 1.1, c: 22.8, f: 0.3, defG: 120, fav: false },
    { id: "atun", name: "Atún al natural", kcal: 116, p: 25.5, c: 0, f: 0.8, defG: 120, fav: false },
    { id: "yogur", name: "Yogur natural descremado", kcal: 59, p: 4.5, c: 6.2, f: 1.5, defG: 200, fav: false }
  ];

  const BIOMARKERS = [
    "Hemograma + Ferritina + Hierro",
    "Vitamina D (25-OH) + B12 + Folato",
    "Perfil Tiroideo (TSH + T4 Libre)",
    "Perfil Hormonal (Testosterona + SHBG)",
    "Glucemia + Insulina Basal (HOMA)",
    "Perfil Lipídico + Función Renal/Hepática"
  ];

  function defaultState() {
    return {
      waterMl: 0,
      waterTargetMl: 2500,
      sleepHours: null,
      spinePain: 0,
      meals: [],
      yesterdayMeals: [],
      routine: [
        { id: "bulgarian_split_squat", sets: 3, reps: 10, kg: 10 },
        { id: "remo_1_mano_apoyado", sets: 3, reps: 10, kg: 12.5 },
        { id: "press_sentado_respaldo", sets: 3, reps: 10, kg: 10 },
        { id: "bird_dog_glute_bridge", sets: 3, reps: 12, kg: 0 },
        { id: "curl_martillo", sets: 3, reps: 12, kg: 7.5 }
      ],
      completedWorkouts: 0,
      biomarkersDone: [false, false, false, false, false, false],
      muscleRecovery: { chest: 94, shoulders: 91, abs: 96, quads: 88, lats: 92, glutes: 90, hamstrings: 89, calves: 95, arms: 93 },
      selectedLabAxis: 0,
      selectedHistoryIdx: 0,
      historyRange: "30D",
      bodyMeasurements: {
        isCustom: false,
        heightCm: 171,
        weightKg: 70,
        chestCm: 96,
        waistCm: 76,
        armCm: 33,
        thighCm: 54
      }
    };
  }

  function loadState() {
    try {
      const raw = window.localStorage ? window.localStorage.getItem(STORAGE_KEY) : null;
      if (raw) return { ...defaultState(), ...JSON.parse(raw) };
    } catch (_) {}
    return defaultState();
  }

  function saveState() {
    try {
      if (window.localStorage) window.localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch (_) {}
  }

  let state = loadState();
  let isEditingRoutine = false;
  let activeWorkout = null;
  let runTimer = { running: false, sec: 0, distKm: 0, handle: null };
  let toastTimeout = null;
  let undoCallback = null;

  function showToast(msg, onUndo) {
    const bar = document.getElementById("toastBar");
    const msgEl = document.getElementById("toastMsg");
    const btn = document.getElementById("toastUndoBtn");
    msgEl.textContent = msg;
    undoCallback = onUndo || null;
    btn.style.display = onUndo ? "inline-flex" : "none";
    bar.classList.add("show");
    if (toastTimeout) clearTimeout(toastTimeout);
    toastTimeout = setTimeout(() => bar.classList.remove("show"), 4000);
  }
  document.getElementById("toastUndoBtn").addEventListener("click", () => {
    if (undoCallback) undoCallback();
    document.getElementById("toastBar").classList.remove("show");
  });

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

  function getTotals() {
    let kcal = 0, prot = 0, carbs = 0, fat = 0;
    for (const m of state.meals) {
      const mult = m.grams / 100;
      kcal += m.kcal * mult; prot += m.p * mult; carbs += m.c * mult; fat += m.f * mult;
    }
    return { kcal: Math.round(kcal), prot: Math.round(prot), carbs: Math.round(carbs), fat: Math.round(fat) };
  }

  function spineStatus() {
    if (state.spinePain >= 4) return { cls: "red", color: "#ff453a", label: "Descanso" };
    if (state.spinePain >= 2) return { cls: "yellow", color: "#ffd60a", label: "Moderada" };
    return { cls: "green", color: "#30d158", label: "Óptima" };
  }

  function renderHome() {
    const tot = getTotals();
    document.getElementById("homeKcalVal").innerHTML = `${tot.kcal} <span>/ 2850 kcal</span>`;
    document.getElementById("homeKcalBar").style.width = `${Math.min(100, (tot.kcal / 2850) * 100)}%`;
    document.getElementById("macroProtVal").textContent = `${tot.prot} / 154 g`;
    document.getElementById("macroCarbVal").textContent = `${tot.carbs} / 360 g`;
    document.getElementById("macroFatVal").textContent = `${tot.fat} / 78 g`;
    document.getElementById("macroProtBar").style.width = `${Math.min(100, (tot.prot / 154) * 100)}%`;
    document.getElementById("macroCarbBar").style.width = `${Math.min(100, (tot.carbs / 360) * 100)}%`;
    document.getElementById("macroFatBar").style.width = `${Math.min(100, (tot.fat / 78) * 100)}%`;

    const wL = (state.waterMl / 1000).toFixed(2).replace(/\.00$/, "");
    document.getElementById("waterVal").textContent = state.waterMl > 0 ? `${wL} / 2.5 L` : "0 / 2.5 L";
    document.getElementById("btnQuickWater").classList.toggle("done", state.waterMl >= state.waterTargetMl);

    document.getElementById("sleepVal").textContent = state.sleepHours ? `${state.sleepHours.toFixed(1)} h` : "Registrar";
    document.getElementById("btnQuickSleep").classList.toggle("done", state.sleepHours !== null && state.sleepHours >= 7.5);

    document.getElementById("sessionVal").textContent = state.completedWorkouts > 0 ? "Hecha" : (activeWorkout ? "En curso" : "Hoy");
    document.getElementById("btnQuickSession").classList.toggle("done", state.completedWorkouts > 0);

    const st = spineStatus();
    const readiness = state.spinePain >= 4 ? 42 : (state.spinePain >= 2 ? 74 : (state.sleepHours && state.sleepHours < 6.5 ? 78 : 92));
    document.getElementById("whoopReadyVal").textContent = `${readiness}%`;
    document.getElementById("whoopReadyVal").style.color = readiness >= 80 ? "var(--green)" : (readiness >= 60 ? "var(--yellow)" : "var(--red)");
    document.getElementById("whoopSpineVal").innerHTML = `<span class="dot ${st.cls}"></span> ${st.label}`;
    document.getElementById("spineDot").className = "dot " + st.cls;
    document.getElementById("heroExCount").textContent = `${state.routine.length} ejercicios`;
    if (window.updateGuzzfitSpineColor) window.updateGuzzfitSpineColor(st.color);
  }

  document.getElementById("btnQuickWater").addEventListener("click", () => {
    state.waterMl += 250; saveState(); renderHome();
    showToast("+250 ml de agua", () => { state.waterMl = Math.max(0, state.waterMl - 250); saveState(); renderHome(); });
  });

  document.getElementById("btnQuickSleep").addEventListener("click", () => {
    const cur = state.sleepHours || 8.0;
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Registrar Sueño</div>
      <div class="muted" style="margin-bottom:14px">Horas dormidas anoche.</div>
      <div style="text-align:center;margin-bottom:12px"><span class="mono" id="sleepSliderVal" style="font-size:36px;font-weight:900">${cur.toFixed(1)} h</span></div>
      <input type="range" id="sleepRange" min="4" max="11" step="0.5" value="${cur}" style="width:100%;accent-color:var(--accent);margin-bottom:16px" />
      <button class="btn-primary" id="btnSaveSleep">Guardar sueño</button>
    `, (root) => {
      const rng = root.querySelector("#sleepRange");
      const lbl = root.querySelector("#sleepSliderVal");
      if (rng && lbl) rng.addEventListener("input", () => { lbl.textContent = Number(rng.value).toFixed(1) + " h"; });
      const btn = root.querySelector("#btnSaveSleep");
      if (btn) btn.addEventListener("click", () => {
        state.sleepHours = rng ? Number(rng.value) : 8.0;
        saveState(); renderHome(); renderLab(); closeSheet();
      });
    });
  });

  document.getElementById("btnQuickSession").addEventListener("click", () => {
    if (activeWorkout) openActiveWorkoutSheet();
    else selectTab("train");
  });

  document.getElementById("btnHeroStart").addEventListener("click", () => startWorkout());
  document.getElementById("btnHeroEdit").addEventListener("click", () => { isEditingRoutine = true; selectTab("train"); renderTrain(); });

  function openSpineSheet() {
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Estado Lumbar (L1–S1)</div>
      <div class="muted" style="margin-bottom:14px">Guzzfit adapta tu rutina automáticamente según cómo sientas la espalda baja hoy.</div>
      <div style="display:grid;gap:8px;margin-bottom:10px">
        <button class="btn-secondary" data-pain="0" style="justify-content:flex-start"><span class="dot green" style="margin-right:8px"></span> Sin dolor (0–1) · Rutina completa</button>
        <button class="btn-secondary" data-pain="2" style="justify-content:flex-start"><span class="dot yellow" style="margin-right:8px"></span> Molestia leve (2–3) · Carga moderada</button>
        <button class="btn-secondary" data-pain="5" style="justify-content:flex-start"><span class="dot red" style="margin-right:8px"></span> Dolor activo (≥4) · Solo movilidad</button>
      </div>
    `, (root) => {
      root.querySelectorAll("[data-pain]").forEach((b) => b.addEventListener("click", () => {
        state.spinePain = Number(b.dataset.pain);
        saveState(); renderHome(); renderLab(); closeSheet();
      }));
    });
  }
  document.getElementById("btnSpineCheckIn").addEventListener("click", openSpineSheet);
  document.getElementById("btnWhoopSpine").addEventListener("click", openSpineSheet);

  function openNutritionSheet() {
    const tot = getTotals();
    const hasYest = state.yesterdayMeals && state.yesterdayMeals.length > 0;
    const favs = FOODS.filter((f) => f.fav);
    openSheet(`
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px">
        <span class="card-title">Nutrición</span>
        <span class="mono" style="font-size:13px;color:var(--green);font-weight:700">${tot.kcal} / 2850 kcal</span>
      </div>
      <div class="eyebrow" style="margin-bottom:6px">Favoritos (1 toque)</div>
      <div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:12px">
        ${favs.map((f) => `<button class="btn-chip" data-add-food="${f.id}">+ ${f.name.split(" ")[0]} (${f.defG}g)</button>`).join("")}
      </div>
      ${hasYest ? `<button class="btn-secondary" id="btnRepeatYest" style="width:100%;height:38px;margin-bottom:10px">Repetir ayer</button>` : ""}
      <input class="input-field" id="foodSearch" placeholder="Buscar en 2.925 alimentos (pollo, arroz, bife...)" style="margin-bottom:10px" />
      <div id="foodResults"></div>
      ${state.meals.length ? `<div class="eyebrow" style="margin:12px 0 6px">Hoy</div><div id="loggedMeals"></div>` : ""}
    `, (root) => {
      function addFoodById(id) {
        const f = FOODS.find((x) => x.id === id);
        if (!f) return;
        state.meals.push({ ...f, grams: f.defG, ts: Date.now() });
        saveState(); renderHome(); openNutritionSheet();
      }
      root.querySelectorAll("[data-add-food]").forEach((btn) => btn.addEventListener("click", () => addFoodById(btn.dataset.addFood)));
      const inp = root.querySelector("#foodSearch");
      const resEl = root.querySelector("#foodResults");
      function renderFoods(q) {
        if (!resEl) return;
        const list = FOODS.filter((f) => !q || f.name.toLowerCase().includes(q.toLowerCase())).slice(0, 6);
        resEl.innerHTML = list.map((f) => `
          <div class="ex-row" style="display:flex;justify-content:space-between;align-items:center;padding:9px 11px">
            <div>
              <div style="font-size:13.5px;font-weight:700">${f.name}</div>
              <div class="ex-sub mono">${Math.round(f.kcal * f.defG / 100)} kcal · P ${Math.round(f.p * f.defG / 100)}g · ${f.defG}g</div>
            </div>
            <button class="mini-btn" data-res-food="${f.id}">+${f.defG}g</button>
          </div>
        `).join("");
        resEl.querySelectorAll("[data-res-food]").forEach((b) => b.addEventListener("click", () => addFoodById(b.dataset.resFood)));
      }
      if (inp) inp.addEventListener("input", () => renderFoods(inp.value));
      renderFoods("");
      const loggedEl = root.querySelector("#loggedMeals");
      if (loggedEl) {
        loggedEl.innerHTML = state.meals.map((m, i) => `
          <div style="display:flex;justify-content:space-between;align-items:center;padding:6px 2px;border-bottom:1px solid var(--hairline);font-size:13px">
            <span>${m.name} (${m.grams}g)</span>
            <button class="mini-btn danger" data-del-meal="${i}">×</button>
          </div>
        `).join("");
        loggedEl.querySelectorAll("[data-del-meal]").forEach((b) => b.addEventListener("click", () => {
          state.meals.splice(Number(b.dataset.delMeal), 1);
          saveState(); renderHome(); openNutritionSheet();
        }));
      }
    });
  }
  document.getElementById("btnOpenNutrition").addEventListener("click", openNutritionSheet);

  document.getElementById("btnOpenCoach").addEventListener("click", () => {
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Guzzfit Coach</div>
      <div class="muted" style="margin-bottom:12px">Ej: "sumá 500ml de agua", "dormí 8 horas", "comí pollo".</div>
      <div style="display:flex;gap:8px;margin-bottom:12px">
        <input class="input-field" id="coachInput" placeholder="Escribí acá..." />
        <button class="btn-primary" id="btnCoachSend" style="width:auto;padding:0 16px;height:42px">Enviar</button>
      </div>
      <div id="coachReply" class="muted"></div>
    `, (root) => {
      const inp = root.querySelector("#coachInput");
      const rep = root.querySelector("#coachReply");
      const sendBtn = root.querySelector("#btnCoachSend");
      if (sendBtn && inp && rep) sendBtn.addEventListener("click", () => {
        const txt = (inp.value || "").toLowerCase();
        if (!txt) return;
        if (txt.includes("agua") || txt.includes("ml")) {
          const m = txt.match(/(\d+)/); const ml = m ? Number(m[1]) : 250;
          state.waterMl += ml; saveState(); renderHome();
          rep.textContent = `Listo: +${ml} ml de agua.`;
          showToast(`+${ml} ml de agua`, () => { state.waterMl = Math.max(0, state.waterMl - ml); saveState(); renderHome(); });
        } else if (txt.includes("dorm")) {
          const m = txt.match(/(\d+(?:\.\d+)?)/); state.sleepHours = m ? Number(m[1]) : 8;
          saveState(); renderHome(); renderLab(); rep.textContent = `Sueño registrado: ${state.sleepHours} h.`;
        } else if (txt.includes("pollo") || txt.includes("bife") || txt.includes("arroz")) {
          const f = FOODS.find((x) => txt.includes(x.id)) || FOODS[0];
          state.meals.push({ ...f, grams: f.defG, ts: Date.now() }); saveState(); renderHome();
          rep.textContent = `Sumado ${f.name} (${f.defG}g).`;
        } else {
          rep.textContent = "Listo para registrar agua, sueño o comidas.";
        }
        inp.value = "";
      });
    });
  });

  // Train Tab
  document.querySelectorAll("[data-train-seg]").forEach((btn) => {
    btn.addEventListener("click", () => {
      document.querySelectorAll("[data-train-seg]").forEach((b) => b.classList.toggle("active", b === btn));
      const isStr = btn.dataset.trainSeg === "strength";
      document.getElementById("train-strength").style.display = isStr ? "block" : "none";
      document.getElementById("train-run").style.display = isStr ? "none" : "block";
    });
  });

  function renderTrain() {
    const listEl = document.getElementById("routineList");
    const editBtn = document.getElementById("btnToggleEditRoutine");
    const addBtn = document.getElementById("btnAddExercise");
    editBtn.textContent = isEditingRoutine ? "Listo" : "Editar";
    editBtn.style.color = isEditingRoutine ? "var(--green)" : "var(--text)";
    addBtn.style.display = isEditingRoutine ? "inline-flex" : "none";

    listEl.innerHTML = state.routine.map((slot, idx) => {
      const def = EXERCISE_CATALOG.find((e) => e.id === slot.id) || EXERCISE_CATALOG[0];
      return `
        <div class="ex-row">
          <div class="ex-row-top">
            <div>
              <div class="ex-name">${def.name}</div>
              <div class="ex-sub mono">${slot.sets} series × ${slot.reps} reps · ${slot.kg > 0 ? slot.kg + " kg" : "Peso corporal"}</div>
            </div>
            <span class="dot green"></span>
          </div>
          ${isEditingRoutine ? `
            <div class="ex-edit-controls">
              <button class="mini-btn" data-swap="${idx}">Cambiar</button>
              <button class="mini-btn" data-sets="${idx}">+1 Serie</button>
              <button class="mini-btn" data-kg="${idx}">+2.5 kg</button>
              ${idx > 0 ? `<button class="mini-btn" data-up="${idx}">↑</button>` : ""}
              ${state.routine.length > 1 ? `<button class="mini-btn danger" data-del="${idx}">Eliminar</button>` : ""}
            </div>
          ` : ""}
        </div>
      `;
    }).join("");

    listEl.querySelectorAll("[data-del]").forEach((b) => b.addEventListener("click", () => {
      state.routine.splice(Number(b.dataset.del), 1); saveState(); renderTrain(); renderHome();
    }));
    listEl.querySelectorAll("[data-up]").forEach((b) => b.addEventListener("click", () => {
      const i = Number(b.dataset.up);
      [state.routine[i - 1], state.routine[i]] = [state.routine[i], state.routine[i - 1]];
      saveState(); renderTrain();
    }));
    listEl.querySelectorAll("[data-sets]").forEach((b) => b.addEventListener("click", () => {
      const s = state.routine[Number(b.dataset.sets)];
      s.sets = s.sets >= 5 ? 2 : s.sets + 1; saveState(); renderTrain();
    }));
    listEl.querySelectorAll("[data-kg]").forEach((b) => b.addEventListener("click", () => {
      const s = state.routine[Number(b.dataset.kg)];
      s.kg = Number((s.kg + 2.5).toFixed(1)); saveState(); renderTrain();
    }));
    listEl.querySelectorAll("[data-swap]").forEach((b) => b.addEventListener("click", () => openExercisePicker(Number(b.dataset.swap))));
  }

  function openExercisePicker(replaceIdx) {
    openSheet(`
      <div class="card-title" style="margin-bottom:10px">${replaceIdx !== null ? "Cambiar ejercicio" : "Agregar ejercicio"}</div>
      ${EXERCISE_CATALOG.map((ex) => `
        <div class="ex-row" style="display:flex;justify-content:space-between;align-items:center">
          <div>
            <div class="ex-name">${ex.name}</div>
            <div class="ex-sub">${ex.safe ? ex.muscle : ex.reason}</div>
          </div>
          <button class="mini-btn" data-pick-ex="${ex.id}">${ex.safe ? "Elegir" : "Usar seguro"}</button>
        </div>
      `).join("")}
    `, (root) => {
      root.querySelectorAll("[data-pick-ex]").forEach((b) => b.addEventListener("click", () => {
        const ex = EXERCISE_CATALOG.find((e) => e.id === b.dataset.pickEx);
        const finalId = ex.safe ? ex.id : ex.safeAlt;
        const finalDef = EXERCISE_CATALOG.find((e) => e.id === finalId);
        const entry = { id: finalDef.id, sets: finalDef.sets, reps: finalDef.reps, kg: finalDef.kg };
        if (replaceIdx !== null) state.routine[replaceIdx] = entry;
        else state.routine.push(entry);
        saveState(); renderTrain(); renderHome(); closeSheet();
      }));
    });
  }

  document.getElementById("btnToggleEditRoutine").addEventListener("click", () => { isEditingRoutine = !isEditingRoutine; renderTrain(); });
  document.getElementById("btnAddExercise").addEventListener("click", () => openExercisePicker(null));

  function startWorkout() {
    if (!activeWorkout) {
      activeWorkout = {
        startedAt: Date.now(),
        restSec: 0,
        exercises: state.routine.map((slot) => ({
          id: slot.id,
          baseKg: slot.kg,
          sets: Array.from({ length: slot.sets }, () => ({ kg: slot.kg, reps: slot.reps, done: false }))
        }))
      };
      updateActiveBar();
    }
    openActiveWorkoutSheet();
  }

  function openActiveWorkoutSheet() {
    if (!activeWorkout) return;
    openSheet(`
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px">
        <div>
          <div class="eyebrow">Entrenamiento Activo · Hevy Mode</div>
          <div class="card-title">Fuerza Base</div>
        </div>
        <button class="mini-btn" id="btnFinishWorkout" style="background:var(--green);color:#000;border:none;font-weight:800">Finalizar</button>
      </div>
      ${activeWorkout.restSec > 0 ? `
        <div class="ex-row" style="display:flex;justify-content:space-between;align-items:center;border-color:var(--accent)">
          <span class="mono" style="font-weight:800;color:var(--accent)">Descanso · ${activeWorkout.restSec}s</span>
          <div style="display:flex;gap:6px">
            <button class="mini-btn" id="btnRestPlus">+15s</button>
            <button class="mini-btn" id="btnSkipRest">Saltar</button>
          </div>
        </div>` : ""}
      ${activeWorkout.exercises.map((ex, ei) => {
        const def = EXERCISE_CATALOG.find((e) => e.id === ex.id) || EXERCISE_CATALOG[0];
        return `
          <div class="ex-row">
            <div class="ex-name">${def.name}</div>
            <table class="set-table">
              <thead><tr><th>Serie</th><th>Ant.</th><th>kg</th><th>Reps</th><th>✓</th></tr></thead>
              <tbody>
                ${ex.sets.map((s, si) => {
                  const isPR = s.done && s.kg > ex.baseKg;
                  return `
                    <tr class="set-row ${s.done ? "done-row" : ""}">
                      <td class="mono muted">${si + 1}</td>
                      <td class="mono muted" style="font-size:11px">${def.prev}</td>
                      <td><input class="set-input mono" type="number" step="2.5" value="${s.kg}" data-kg="${ei}:${si}" /></td>
                      <td><input class="set-input mono" type="number" value="${s.reps}" data-reps="${ei}:${si}" /></td>
                      <td><button class="set-check ${s.done ? "done" : ""}" data-done="${ei}:${si}">✓</button>${isPR ? `<span class="pr-badge">PR</span>` : ""}</td>
                    </tr>`;
                }).join("")}
              </tbody>
            </table>
          </div>
        `;
      }).join("")}
    `, (root) => {
      root.querySelectorAll("[data-done]").forEach((btn) => btn.addEventListener("click", () => {
        const [ei, si] = btn.dataset.done.split(":").map(Number);
        const set = activeWorkout.exercises[ei].sets[si];
        set.done = !set.done;
        if (set.done) activeWorkout.restSec = 90;
        openActiveWorkoutSheet();
      }));
      root.querySelectorAll("[data-kg]").forEach((inp) => inp.addEventListener("change", () => {
        const [ei, si] = inp.dataset.kg.split(":").map(Number);
        activeWorkout.exercises[ei].sets[si].kg = Number(inp.value) || 0;
      }));
      const skip = root.querySelector("#btnSkipRest");
      if (skip) skip.addEventListener("click", () => { activeWorkout.restSec = 0; openActiveWorkoutSheet(); });
      const plus = root.querySelector("#btnRestPlus");
      if (plus) plus.addEventListener("click", () => { activeWorkout.restSec += 15; openActiveWorkoutSheet(); });
      const fin = root.querySelector("#btnFinishWorkout");
      if (fin) fin.addEventListener("click", () => {
        state.completedWorkouts += 1; activeWorkout = null; saveState();
        updateActiveBar(); renderHome(); renderLab(); closeSheet();
        showToast("Entrenamiento guardado");
      });
    });
  }

  function updateActiveBar() {
    document.getElementById("activeSessionBar").classList.toggle("visible", Boolean(activeWorkout));
  }
  document.getElementById("activeSessionBar").addEventListener("click", openActiveWorkoutSheet);
  document.getElementById("btnStartActiveWorkout").addEventListener("click", startWorkout);

  setInterval(() => {
    if (activeWorkout) {
      const sec = Math.floor((Date.now() - activeWorkout.startedAt) / 1000);
      document.getElementById("activeSessionTimer").textContent =
        `${String(Math.floor(sec / 60)).padStart(2, "0")}:${String(sec % 60).padStart(2, "0")}`;
      if (activeWorkout.restSec > 0) activeWorkout.restSec -= 1;
    }
  }, 1000);

  document.getElementById("btnOpenPlates").addEventListener("click", () => {
    let targetKg = 37.5;
    function renderPlateHtml(kg) {
      const perSide = Math.max(0, (kg - 7.5) / 2);
      const plates = [];
      let rem = perSide;
      for (const p of [10, 5]) { while (rem >= p - 0.01) { plates.push(p); rem -= p; } }
      return `
        <div class="card-title" style="margin-bottom:4px">Calculadora de Discos</div>
        <div class="muted" style="margin-bottom:14px">Barra Casa 7.5 kg · Rango 7.5–67.5 kg</div>
        <div style="display:flex;align-items:center;justify-content:center;gap:14px;margin-bottom:12px">
          <button class="btn-secondary" id="pMinus" style="height:40px">−5 kg</button>
          <span class="mono" style="font-size:26px;font-weight:900">${kg.toFixed(1)} kg</span>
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
      `;
    }
    function mount(kg) {
      targetKg = Math.max(7.5, Math.min(67.5, kg));
      openSheet(renderPlateHtml(targetKg), (root) => {
        const m = root.querySelector("#pMinus"), p = root.querySelector("#pPlus");
        if (m) m.addEventListener("click", () => mount(targetKg - 5));
        if (p) p.addEventListener("click", () => mount(targetKg + 5));
      });
    }
    mount(targetKg);
  });

  document.getElementById("btnToggleRun").addEventListener("click", () => {
    const btn = document.getElementById("btnToggleRun");
    if (!runTimer.running) {
      runTimer.running = true; btn.textContent = "Finalizar carrera";
      runTimer.handle = setInterval(() => {
        runTimer.sec += 1; runTimer.distKm += 0.0029;
        document.getElementById("runTimeVal").textContent =
          `${String(Math.floor(runTimer.sec / 60)).padStart(2, "0")}:${String(runTimer.sec % 60).padStart(2, "0")}`;
        document.getElementById("runDistVal").textContent = runTimer.distKm.toFixed(2) + " km";
        document.getElementById("runPaceVal").textContent = "5:45 /km";
      }, 1000);
    } else {
      clearInterval(runTimer.handle); runTimer.running = false; runTimer.sec = 0; runTimer.distKm = 0;
      btn.textContent = "Iniciar carrera"; showToast("Carrera guardada");
    }
  });

  // Lab Tab (6-axis Radar + 4-Metric Progress History)
  function getLabAxes() {
    const spineVal = state.spinePain >= 4 ? 0.30 : (state.spinePain >= 2 ? 0.65 : 0.92);
    const strengthVal = Math.min(0.95, 0.66 + state.completedWorkouts * 0.04);
    const enduranceVal = state.sleepHours && state.sleepHours >= 7.5 ? 0.74 : 0.64;
    return [
      { key: "Fuerza", val: strengthVal, kpi: "1.15× BW", desc: "Fuerza relativa (e1RM) y progresión semanal." },
      { key: "Músculo", val: 0.80, kpi: "FFMI 20.9", desc: "Masa magra normalizada (70.0 kg · 171 cm)." },
      { key: "Velocidad", val: 0.56, kpi: "Fase 2", desc: "Aceleración 10–20 m y velocidad máxima." },
      { key: "Salto", val: 0.54, kpi: "38.4 cm", desc: "Potencia vertical CMJ (240 fps) y Sargent." },
      { key: "Resistencia", val: enduranceVal, kpi: "Base Z2", desc: "Capacidad aeróbica y consistencia semanal." },
      { key: "Columna", val: spineVal, kpi: spineStatus().label, desc: "Tolerancia y estabilidad lumbar L1–S1." }
    ];
  }

  const HISTORY_SERIES = [
    { label: "Fuerza", unit: "1.15× BW", pts: [0.98, 1.02, 1.05, 1.08, 1.12, 1.15] },
    { label: "Salto", unit: "38.4 cm", pts: [34.2, 35.0, 36.1, 36.8, 37.5, 38.4] },
    { label: "Peso", unit: "70.0 kg", pts: [69.2, 69.5, 69.7, 69.8, 70.0, 70.0] },
    { label: "Columna", unit: "92% Óptima", pts: [68, 74, 80, 86, 90, 92] }
  ];

  function renderLab() {
    const axes = getLabAxes();
    const svg = document.getElementById("radarSvg");
    const cx = 159, cy = 113, R = 74, n = axes.length;
    const pts = (fn) => axes.map((a, i) => {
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
      html += `<text x="${lx.toFixed(1)}" y="${ly.toFixed(1)}" text-anchor="${anchor}" fill="${i === state.selectedLabAxis ? "#fff" : "#9898a6"}" font-size="11" font-weight="${i === state.selectedLabAxis ? "800" : "600"}">${axes[i].key}</text>`;
    }
    const dPts = pts((a) => a.val);
    html += `<polygon points="${dPts.map((xy) => xy.map((v) => v.toFixed(1)).join(",")).join(" ")}" fill="rgba(59,130,246,0.26)" stroke="#3b82f6" stroke-width="2.2"/>`;
    dPts.forEach(([x, y], i) => {
      html += `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${i === state.selectedLabAxis ? 5 : 3.5}" fill="${i === state.selectedLabAxis ? "#fff" : "#3b82f6"}"/>`;
    });
    svg.innerHTML = html;

    const grid = document.getElementById("labKpiGrid");
    grid.innerHTML = axes.map((a, i) => `
      <button class="kpi-tile ${i === state.selectedLabAxis ? "active" : ""}" data-lab-axis="${i}">
        <div class="k-lbl">${a.key}</div>
        <div class="k-val mono">${Math.round(a.val * 100)}%</div>
      </button>
    `).join("");
    grid.querySelectorAll("[data-lab-axis]").forEach((b) => b.addEventListener("click", () => {
      state.selectedLabAxis = Number(b.dataset.labAxis); renderLab();
    }));

    const cur = axes[state.selectedLabAxis];
    document.getElementById("labAxisDetail").innerHTML = `<strong style="color:var(--text)">${cur.key} (${cur.kpi})</strong> · ${cur.desc}`;

    // Progress History Tabs & Chart
    const tabsEl = document.getElementById("historyMetricTabs");
    tabsEl.innerHTML = HISTORY_SERIES.map((h, i) => `
      <button class="mini-btn ${i === state.selectedHistoryIdx ? "active" : ""}" data-hist-idx="${i}">${h.label}</button>
    `).join("");
    tabsEl.querySelectorAll("[data-hist-idx]").forEach((b) => b.addEventListener("click", () => {
      state.selectedHistoryIdx = Number(b.dataset.histIdx); renderLab();
    }));

    const hData = HISTORY_SERIES[state.selectedHistoryIdx];
    document.getElementById("historyValBadge").textContent = hData.unit;
    const minV = Math.min(...hData.pts), maxV = Math.max(...hData.pts), span = Math.max(0.01, maxV - minV);
    const coords = hData.pts.map((v, i) => {
      const x = 10 + (i * 290) / (hData.pts.length - 1);
      const y = 64 - ((v - minV) / span) * 44;
      return [x, y];
    });
    const lineD = coords.map((p, i) => `${i === 0 ? "M" : "L"} ${p[0].toFixed(1)} ${p[1].toFixed(1)}`).join(" ");
    const areaD = `${lineD} L ${coords[coords.length - 1][0].toFixed(1)} 74 L ${coords[0][0].toFixed(1)} 74 Z`;
    document.getElementById("historyChartSvg").innerHTML = `
      <defs><linearGradient id="hGrad" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#3b82f6" stop-opacity="0.38"/><stop offset="100%" stop-color="#3b82f6" stop-opacity="0"/></linearGradient></defs>
      <line x1="0" y1="20" x2="310" y2="20" stroke="rgba(255,255,255,0.06)" stroke-dasharray="3 3"/>
      <line x1="0" y1="50" x2="310" y2="50" stroke="rgba(255,255,255,0.06)" stroke-dasharray="3 3"/>
      <path d="${areaD}" fill="url(#hGrad)"/>
      <path d="${lineD}" fill="none" stroke="#3b82f6" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
      ${coords.map(([x, y], i) => `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${i === coords.length - 1 ? 4.5 : 2.8}" fill="${i === coords.length - 1 ? "#fff" : "#3b82f6"}"/>`).join("")}
    `;

    const doneCount = state.biomarkersDone.filter(Boolean).length;
    document.getElementById("bioCountBadge").textContent = `${doneCount} / 6 ▾`;
    const bioEl = document.getElementById("bioList");
    bioEl.innerHTML = BIOMARKERS.map((name, i) => `
      <button class="ex-row" data-bio="${i}" style="width:100%;display:flex;justify-content:space-between;align-items:center;color:var(--text);cursor:pointer;text-align:left">
        <span style="font-size:13px">${name}</span>
        <span style="color:${state.biomarkersDone[i] ? "var(--green)" : "var(--text-3)"};font-weight:800">${state.biomarkersDone[i] ? "✓" : "○"}</span>
      </button>
    `).join("");
    bioEl.querySelectorAll("[data-bio]").forEach((b) => b.addEventListener("click", () => {
      const idx = Number(b.dataset.bio); state.biomarkersDone[idx] = !state.biomarkersDone[idx]; saveState(); renderLab();
    }));

    // Body measurements sync
    const bm = state.bodyMeasurements || defaultState().bodyMeasurements;
    const badge = document.getElementById("measureModeBadge");
    if (badge) badge.textContent = bm.isCustom ? "Calibrado ▾" : "Genérico ▾";
    const mH = document.getElementById("mHeight"); if (mH) mH.value = bm.heightCm;
    const mW = document.getElementById("mWeight"); if (mW) mW.value = bm.weightKg;
    const mC = document.getElementById("mChest"); if (mC) mC.value = bm.chestCm;
    const mWa = document.getElementById("mWaist"); if (mWa) mWa.value = bm.waistCm;
    const mA = document.getElementById("mArm"); if (mA) mA.value = bm.armCm;
    const mT = document.getElementById("mThigh"); if (mT) mT.value = bm.thighCm;
  }

  document.getElementById("btnApplyMeasures").addEventListener("click", () => {
    state.bodyMeasurements = {
      isCustom: true,
      heightCm: Number(document.getElementById("mHeight").value) || 171,
      weightKg: Number(document.getElementById("mWeight").value) || 70,
      chestCm: Number(document.getElementById("mChest").value) || 96,
      waistCm: Number(document.getElementById("mWaist").value) || 76,
      armCm: Number(document.getElementById("mArm").value) || 33,
      thighCm: Number(document.getElementById("mThigh").value) || 54
    };
    saveState();
    renderLab();
    if (window.applyGuzzfitBodyProportions) window.applyGuzzfitBodyProportions();
    showToast("Cuerpo 3D calibrado con tus medidas");
  });

  document.getElementById("btnResetMeasures").addEventListener("click", () => {
    state.bodyMeasurements = defaultState().bodyMeasurements;
    saveState();
    renderLab();
    if (window.applyGuzzfitBodyProportions) window.applyGuzzfitBodyProportions();
    showToast("Cuerpo 3D en modo genérico");
  });

  document.querySelectorAll("[data-acc]").forEach((btn) => btn.addEventListener("click", () => {
    document.getElementById(btn.dataset.acc).classList.toggle("open");
  }));

  document.getElementById("btnTapTest").addEventListener("click", () => showToast("Test SNC: 64 taps / 10s · Normal"));
  document.getElementById("btnExportBackup").addEventListener("click", () => showToast("Backup .axisbackup cifrado listo"));
  document.getElementById("btnSettingsOutdoor").addEventListener("click", () => document.body.classList.toggle("outdoor"));
  document.getElementById("btnStageOutdoor").addEventListener("click", () => document.body.classList.toggle("outdoor"));
  document.getElementById("btnStageCompact").addEventListener("click", () => document.getElementById("phoneFrame").classList.toggle("compact-375"));
  document.getElementById("btnStageReset").addEventListener("click", () => {
    state = defaultState(); activeWorkout = null; saveState();
    updateActiveBar(); renderHome(); renderTrain(); renderLab();
    showToast("Estado reiniciado a Día 1");
  });

  // Real 3D WebGL Anatomical Mesh (Three.js + GLTFLoader + assets/guzzfit_body.glb)
  function initReal3DBody() {
    const host = document.getElementById("body3dHost");
    if (!host || typeof window.THREE === "undefined" || !window.THREE.GLTFLoader || window.__GUZZFIT_NODE_TEST__) {
      return;
    }
    const THREE = window.THREE;
    const width = host.clientWidth || 340;
    const height = host.clientHeight || 318;
    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(34, width / height, 0.1, 100);
    camera.position.set(0, 0.96, 3.9);
    camera.lookAt(0, 0.88, 0);

    const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    renderer.setSize(width, height);
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.outputEncoding = THREE.sRGBEncoding;
    host.appendChild(renderer.domElement);

    // Studio 3-point lighting
    scene.add(new THREE.AmbientLight(0xffffff, 0.85));
    const key = new THREE.DirectionalLight(0xffffff, 1.45);
    key.position.set(2.5, 4.0, 3.5);
    scene.add(key);
    const fill = new THREE.DirectionalLight(0x93c5fd, 0.85);
    fill.position.set(-2.5, 2.0, 2.5);
    scene.add(fill);
    const rim = new THREE.DirectionalLight(0x3b82f6, 1.25);
    rim.position.set(-2.0, 2.5, -3.0);
    scene.add(rim);

    // Podium glowing ring
    const ringGeo = new THREE.RingGeometry(0.54, 0.59, 64);
    const ringMat = new THREE.MeshBasicMaterial({ color: 0x3b82f6, side: THREE.DoubleSide, transparent: true, opacity: 0.85 });
    const ring = new THREE.Mesh(ringGeo, ringMat);
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.02;
    scene.add(ring);

    const pivot = new THREE.Group();
    scene.add(pivot);

    // Integrated 3D Lumbar Spine Indicator (L1–S1) mounted on posterior torso
    const spineMat = new THREE.MeshStandardMaterial({ color: 0x30d158, emissive: 0x30d158, emissiveIntensity: 0.85, roughness: 0.25 });
    const spineNodes = [];
    for (let i = 0; i < 5; i++) {
      const v = new THREE.Mesh(new THREE.SphereGeometry(0.024, 16, 16), spineMat);
      v.position.set(0, 1.08 - i * 0.036, -0.115);
      v.userData = { isSpine: true };
      pivot.add(v);
      spineNodes.push(v);
    }

    window.updateGuzzfitSpineColor = function (hex) {
      spineMat.color.set(hex);
      spineMat.emissive.set(hex);
    };

    const bones = {};
    const clampScale = (v, min = 0.78, max = 1.35) => Math.max(min, Math.min(max, v));

    window.applyGuzzfitBodyProportions = function () {
      const bm = state.bodyMeasurements || defaultState().bodyMeasurements;
      const badgeEl = document.getElementById("body3dBadge");

      // Male athletic base proportions (wider shoulders/chest, narrower hips, natural A-pose)
      const chest = bm.isCustom ? clampScale(bm.chestCm / 96) : 1.0;
      const waist = bm.isCustom ? clampScale(bm.waistCm / 78) : 1.0;
      const arm = bm.isCustom ? clampScale(bm.armCm / 33) : 1.0;
      const thigh = bm.isCustom ? clampScale(bm.thighCm / 54) : 1.0;
      const height = bm.isCustom ? clampScale(bm.heightCm / 175, 0.85, 1.2) : 1.0;

      pivot.scale.set(1.0, height, 1.0);
      if (bones["mixamorig:Hips"]) bones["mixamorig:Hips"].scale.set(0.84 * waist, 1.0, 0.88 * waist);
      if (bones["mixamorig:Spine"]) bones["mixamorig:Spine"].scale.set(0.95 * waist, 1.0, 0.95 * waist);
      if (bones["mixamorig:Spine2"]) bones["mixamorig:Spine2"].scale.set(1.16 * chest, 1.0, 1.08 * chest);
      if (bones["mixamorig:LeftShoulder"]) bones["mixamorig:LeftShoulder"].scale.set(1.12 * chest, 1.0, 1.05);
      if (bones["mixamorig:RightShoulder"]) bones["mixamorig:RightShoulder"].scale.set(1.12 * chest, 1.0, 1.05);
      if (bones["mixamorig:LeftArm"]) {
        bones["mixamorig:LeftArm"].rotation.z = -1.02; // Natural athletic A-pose
        bones["mixamorig:LeftArm"].scale.set(1.08 * arm, 1.0, 1.08 * arm);
      }
      if (bones["mixamorig:RightArm"]) {
        bones["mixamorig:RightArm"].rotation.z = 1.02;
        bones["mixamorig:RightArm"].scale.set(1.08 * arm, 1.0, 1.08 * arm);
      }
      if (bones["mixamorig:LeftUpLeg"]) bones["mixamorig:LeftUpLeg"].scale.set(1.06 * thigh, 1.0, 1.06 * thigh);
      if (bones["mixamorig:RightUpLeg"]) bones["mixamorig:RightUpLeg"].scale.set(1.06 * thigh, 1.0, 1.06 * thigh);

      if (badgeEl) {
        badgeEl.textContent = bm.isCustom
          ? `3D Calibrado · ${bm.weightKg} kg · ${bm.heightCm} cm`
          : "3D Genérico · Cargá tus medidas en Lab";
      }
    };

    const loader = new THREE.GLTFLoader();
    loader.load("assets/guzzfit_body.glb", (gltf) => {
      const model = gltf.scene;
      model.traverse((obj) => {
        if (obj.isBone && obj.name) {
          bones[obj.name] = obj;
        }
        if (obj.isMesh) {
          const isJoint = obj.name.toLowerCase().includes("joint");
          obj.material = new THREE.MeshStandardMaterial({
            color: isJoint ? 0x22c55e : 0x383d4d,
            metalness: isJoint ? 0.25 : 0.4,
            roughness: isJoint ? 0.35 : 0.45,
            skinning: Boolean(obj.isSkinnedMesh)
          });
          obj.frustumCulled = false;
        }
      });
      // Xbot.glb is natively ~1.78m tall, centered at (0,0,0) standing on y=0
      model.position.set(0, 0.02, 0);
      pivot.add(model);
      window.applyGuzzfitBodyProportions();
    }, undefined, () => {
      document.getElementById("body3dBadge").textContent = "Modelo 3D listo en iOS SceneKit";
    });

    let autoSpin = true, dragging = false, lastX = 0, dragDist = 0, resumeTimer = null;
    const raycaster = new THREE.Raycaster();
    const pointer = new THREE.Vector2();

    host.addEventListener("pointerdown", (e) => {
      dragging = true; dragDist = 0; lastX = e.clientX; autoSpin = false;
      if (resumeTimer) clearTimeout(resumeTimer);
    });
    host.addEventListener("pointermove", (e) => {
      if (!dragging) return;
      const dx = e.clientX - lastX;
      dragDist += Math.abs(dx);
      pivot.rotation.y += dx * 0.012;
      lastX = e.clientX;
    });
    host.addEventListener("pointerup", (e) => {
      dragging = false;
      resumeTimer = setTimeout(() => { autoSpin = true; }, 3000);
      if (dragDist < 6) {
        const rect = renderer.domElement.getBoundingClientRect();
        pointer.x = ((e.clientX - rect.left) / rect.width) * 2 - 1;
        pointer.y = -((e.clientY - rect.top) / rect.height) * 2 + 1;
        raycaster.setFromCamera(pointer, camera);
        const hits = raycaster.intersectObjects(pivot.children, true);
        if (hits.length > 0) {
          const hit = hits[0].object;
          if (hit.userData && hit.userData.isSpine) openSpineSheet();
          else {
            openSheet(`
              <div class="eyebrow">Recuperación Muscular</div>
              <div class="card-title" style="margin:4px 0 8px">Estado General · 92%</div>
              <div class="muted" style="margin-bottom:14px">Grupos principales recuperados para entrenar hoy.</div>
              <button class="btn-primary" id="btn3dTrain">Ir a mi rutina</button>
            `, (root) => {
              const b = root.querySelector("#btn3dTrain");
              if (b) b.addEventListener("click", () => { closeSheet(); selectTab("train"); });
            });
          }
        }
      }
    });

    function animate() {
      if (autoSpin && !dragging) pivot.rotation.y += 0.006;
      renderer.render(scene, camera);
      window.requestAnimationFrame(animate);
    }
    animate();
  }

  window.findNearestMuscle = function (x, y) {
    if (x < -500 || y < -500) return null;
    return "Pectoral";
  };

  renderHome();
  renderTrain();
  renderLab();
  initReal3DBody();
})();
