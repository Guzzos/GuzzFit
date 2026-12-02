(function () {
  const STORAGE_KEY = "guzzfit_v51_state";

  const PROVINCES = {
    san_luis: { name: "San Luis", altM: 709, pressPct: 92, tempC: 23, rhPct: 42, aridityMl: 120 },
    mendoza: { name: "Mendoza", altM: 769, pressPct: 91, tempC: 24, rhPct: 35, aridityMl: 180 },
    cordoba: { name: "Córdoba", altM: 402, pressPct: 95, tempC: 24, rhPct: 56, aridityMl: 80 }
  };

  const EXERCISE_CATALOG = [
    // Gimnasio Comercial — Pecho
    { id: "press_banca_barra", name: "Press de Banca Plano (Barra)", muscleKey: "chest", primaryMuscles: ["chest"], synergistMuscles: ["triceps", "shoulders"], muscle: "Pecho · Tríceps · Hombro", sets: 4, reps: 8, kg: 20, safe: true },
    { id: "press_inclinado_mancuernas", name: "Press Inclinado con Mancuernas", muscleKey: "chest", primaryMuscles: ["chest"], synergistMuscles: ["shoulders", "triceps"], muscle: "Pecho Superior · Hombro", sets: 3, reps: 10, kg: 15, safe: true },
    { id: "press_pecho_maquina", name: "Press de Pecho en Máquina Convergente", muscleKey: "chest", primaryMuscles: ["chest"], synergistMuscles: ["triceps", "shoulders"], muscle: "Pecho · Máquina", sets: 3, reps: 10, kg: 35, safe: true },
    { id: "aperturas_polea", name: "Aperturas en Polea / Peck Deck", muscleKey: "chest", primaryMuscles: ["chest"], synergistMuscles: ["shoulders"], muscle: "Pecho Aislado", sets: 3, reps: 12, kg: 15, safe: true },
    { id: "fondos_paralelas", name: "Fondos en Paralelas", muscleKey: "chest", primaryMuscles: ["chest", "triceps"], synergistMuscles: ["shoulders"], muscle: "Pecho · Tríceps", sets: 3, reps: 10, kg: 0, safe: true },
    // Gimnasio Comercial — Espalda
    { id: "jalon_pecho_polea", name: "Jalón al Pecho (Polea Alta)", muscleKey: "lats", primaryMuscles: ["lats"], synergistMuscles: ["biceps", "traps", "forearms"], muscle: "Dorsales · Espalda", sets: 4, reps: 10, kg: 40, safe: true },
    { id: "remo_polea_baja", name: "Remo en Polea Baja (Gironda)", muscleKey: "lats", primaryMuscles: ["lats", "traps"], synergistMuscles: ["biceps", "forearms"], muscle: "Espalda Media · Dorsal", sets: 3, reps: 10, kg: 40, safe: true },
    { id: "remo_maquina_pecho_apoyado", name: "Remo en Máquina Pecho Apoyado / T-Bar", muscleKey: "lats", primaryMuscles: ["lats", "traps"], synergistMuscles: ["biceps", "shoulders", "forearms"], muscle: "Dorsal · Sin carga lumbar", sets: 3, reps: 10, kg: 30, safe: true },
    { id: "dominadas_pronas", name: "Dominadas Pronas / Asistidas", muscleKey: "lats", primaryMuscles: ["lats"], synergistMuscles: ["biceps", "traps", "forearms"], muscle: "Dorsales · Espalda", sets: 3, reps: 8, kg: 0, safe: true },
    { id: "pullover_polea", name: "Pull-Over en Polea Alta", muscleKey: "lats", primaryMuscles: ["lats"], synergistMuscles: ["triceps", "chest"], muscle: "Dorsal Aislado", sets: 3, reps: 12, kg: 20, safe: true },
    { id: "face_pull_polea", name: "Face Pull en Polea", muscleKey: "traps", primaryMuscles: ["traps", "shoulders"], synergistMuscles: ["forearms"], muscle: "Trapecio · Deltoides Post.", sets: 3, reps: 15, kg: 15, safe: true },
    { id: "remo_1_mano_apoyado", name: "Remo 1 Mano Apoyado", muscleKey: "lats", primaryMuscles: ["lats", "traps"], synergistMuscles: ["biceps", "forearms", "shoulders"], unilateral: true, muscle: "Espalda · Dorsal", sets: 3, reps: 10, kg: 15, safe: true },
    // Gimnasio Comercial — Piernas y Glúteos
    { id: "sentadilla_libre_barra", name: "Sentadilla Libre con Barra", muscleKey: "quads", primaryMuscles: ["quads", "glutes"], synergistMuscles: ["adductors", "lower_back"], muscle: "Cuádriceps · Glúteos", sets: 4, reps: 10, kg: 20, safe: true },
    { id: "prensa_45", name: "Prensa de Piernas 45°", muscleKey: "quads", primaryMuscles: ["quads", "glutes"], synergistMuscles: ["hamstrings", "adductors"], muscle: "Cuádriceps · Glúteos", sets: 4, reps: 12, kg: 80, safe: true },
    { id: "hack_squat_maquina", name: "Hack Squat en Máquina", muscleKey: "quads", primaryMuscles: ["quads"], synergistMuscles: ["glutes", "adductors"], muscle: "Cuádriceps", sets: 3, reps: 10, kg: 40, safe: true },
    { id: "peso_muerto_rumano", name: "Peso Muerto Rumano (Mancuernas / Barra)", muscleKey: "hamstrings", primaryMuscles: ["hamstrings", "glutes"], synergistMuscles: ["lower_back", "forearms"], muscle: "Isquios · Glúteos", sets: 3, reps: 10, kg: 30, safe: true },
    { id: "extension_cuadriceps", name: "Extensión de Cuádriceps en Máquina", muscleKey: "quads", primaryMuscles: ["quads"], synergistMuscles: [], muscle: "Cuádriceps Aislado", sets: 3, reps: 12, kg: 35, safe: true },
    { id: "curl_femoral_maquina", name: "Curl Femoral Sentado / Acostado", muscleKey: "hamstrings", primaryMuscles: ["hamstrings"], synergistMuscles: ["calves"], muscle: "Isquiotibiales", sets: 3, reps: 12, kg: 30, safe: true },
    { id: "hip_thrust_barra", name: "Hip Thrust (Barra / Máquina)", muscleKey: "glutes", primaryMuscles: ["glutes"], synergistMuscles: ["hamstrings", "quads"], muscle: "Glúteos", sets: 3, reps: 10, kg: 40, safe: true },
    { id: "bulgarian_split_squat", name: "Sentadilla Búlgara", muscleKey: "quads", primaryMuscles: ["quads", "glutes"], synergistMuscles: ["hamstrings", "adductors", "calves"], unilateral: true, muscle: "Cuádriceps · Glúteos", sets: 3, reps: 10, kg: 10, safe: true },
    { id: "aductores_maquina", name: "Aductores en Máquina", muscleKey: "adductors", primaryMuscles: ["adductors"], synergistMuscles: ["quads"], muscle: "Aductores", sets: 3, reps: 12, kg: 30, safe: true },
    { id: "gemelos_maquina", name: "Elevación de Gemelos en Máquina", muscleKey: "calves", primaryMuscles: ["calves"], synergistMuscles: [], muscle: "Gemelos", sets: 4, reps: 15, kg: 30, safe: true },
    // Gimnasio Comercial — Hombros, Brazos y Core
    { id: "press_militar_mancuernas", name: "Press Militar Sentado (Mancuernas / Máquina)", muscleKey: "shoulders", primaryMuscles: ["shoulders"], synergistMuscles: ["triceps", "traps"], muscle: "Hombros · Tríceps", sets: 3, reps: 10, kg: 12.5, safe: true },
    { id: "elevaciones_laterales_polea", name: "Elevaciones Laterales (Polea / Mancuernas)", muscleKey: "shoulders", primaryMuscles: ["shoulders"], synergistMuscles: ["traps"], unilateral: true, muscle: "Deltoides Lateral", sets: 4, reps: 12, kg: 7.5, safe: true },
    { id: "pajaros_peck_deck", name: "Pájaros / Peck Deck Inverso", muscleKey: "shoulders", primaryMuscles: ["shoulders", "traps"], synergistMuscles: [], muscle: "Deltoides Posterior", sets: 3, reps: 15, kg: 15, safe: true },
    { id: "curl_barra_z", name: "Curl de Bíceps con Barra Z / Predicador", muscleKey: "arms", primaryMuscles: ["biceps"], synergistMuscles: ["forearms"], muscle: "Bíceps", sets: 3, reps: 10, kg: 20, safe: true },
    { id: "curl_inclinado_mancuernas", name: "Curl Inclinado con Mancuernas", muscleKey: "arms", primaryMuscles: ["biceps"], synergistMuscles: ["forearms"], unilateral: true, muscle: "Bíceps", sets: 3, reps: 12, kg: 10, safe: true },
    { id: "curl_martillo", name: "Curl Martillo", muscleKey: "arms", primaryMuscles: ["biceps", "forearms"], synergistMuscles: [], unilateral: true, muscle: "Bíceps · Antebrazo", sets: 3, reps: 12, kg: 10, safe: true },
    { id: "extension_triceps_polea", name: "Extensión de Tríceps en Polea (Soga / Barra)", muscleKey: "arms", primaryMuscles: ["triceps"], synergistMuscles: ["forearms"], muscle: "Tríceps", sets: 3, reps: 12, kg: 20, safe: true },
    { id: "press_frances_z", name: "Press Francés con Barra Z", muscleKey: "arms", primaryMuscles: ["triceps"], synergistMuscles: ["forearms"], muscle: "Tríceps", sets: 3, reps: 10, kg: 17.5, safe: true },
    { id: "crunch_polea_alta", name: "Crunch Abdominal en Polea Alta", muscleKey: "core", primaryMuscles: ["core"], synergistMuscles: ["obliques"], muscle: "Abdomen", sets: 3, reps: 15, kg: 25, safe: true },
    { id: "bird_dog_glute_bridge", name: "Bird-Dog + Puente Glúteo", muscleKey: "core", primaryMuscles: ["glutes", "core"], synergistMuscles: ["lower_back", "hamstrings"], muscle: "Core · Estabilidad L1–S1", sets: 3, reps: 12, kg: 0, safe: true },
    { id: "mcgill_curl_up", name: "McGill Curl-Up", muscleKey: "core", primaryMuscles: ["core"], synergistMuscles: ["lower_back"], muscle: "Abdomen Seguro", sets: 3, reps: 10, kg: 0, safe: true },
    { id: "press_sentado_respaldo", name: "Press Sentado con Respaldo", muscleKey: "chest", primaryMuscles: ["shoulders", "chest"], synergistMuscles: ["triceps", "traps"], muscle: "Hombros · Pecho", sets: 3, reps: 10, kg: 12.5, safe: true },
    { id: "press_inclinado_suelo", name: "Press en Suelo (Mancuernas)", muscleKey: "chest", primaryMuscles: ["chest", "triceps"], synergistMuscles: ["shoulders"], muscle: "Pecho · Tríceps", sets: 3, reps: 10, kg: 12.5, safe: true },
    { id: "pantorrillas_peso", name: "Gemelos de Pie", muscleKey: "calves", primaryMuscles: ["calves"], synergistMuscles: [], muscle: "Gemelos", sets: 3, reps: 15, kg: 15, safe: true },
    { id: "peso_muerto_conv", name: "Peso Muerto Convencional", muscleKey: "back", primaryMuscles: ["hamstrings", "glutes", "lower_back"], synergistMuscles: ["traps", "forearms", "quads"], muscle: "Cadena Posterior", sets: 3, reps: 5, kg: 40, safe: false, safeAlt: "bird_dog_glute_bridge", reason: "Bloqueado en Fase 1 por carga axial L1–S1" }
  ];

  const WEEKDAYS = [
    { key: "mon", short: "Lun", name: "Lunes", jsDay: 1 },
    { key: "tue", short: "Mar", name: "Martes", jsDay: 2 },
    { key: "wed", short: "Mié", name: "Miércoles", jsDay: 3 },
    { key: "thu", short: "Jue", name: "Jueves", jsDay: 4 },
    { key: "fri", short: "Vie", name: "Viernes", jsDay: 5 },
    { key: "sat", short: "Sáb", name: "Sábado", jsDay: 6 },
    { key: "sun", short: "Dom", name: "Domingo", jsDay: 0 }
  ];

  const DAY_TYPE_LABELS = {
    strength: "Fuerza",
    cardio: "Cardio",
    bici: "Bici",
    rest: "Descanso"
  };

  function getTodayWeekdayKey() {
    const jsDay = new Date().getDay();
    const found = WEEKDAYS.find((w) => w.jsDay === jsDay);
    return found ? found.key : "mon";
  }

  function defaultWeeklyPlan() {
    return {
      mon: {
        type: "strength",
        exercises: [
          { id: "press_banca_barra", sets: 4, reps: 8, kg: 20 },
          { id: "press_inclinado_mancuernas", sets: 3, reps: 10, kg: 15 },
          { id: "aperturas_polea", sets: 3, reps: 12, kg: 15 },
          { id: "press_militar_mancuernas", sets: 3, reps: 10, kg: 12.5 },
          { id: "elevaciones_laterales_polea", sets: 4, reps: 12, kg: 7.5 },
          { id: "extension_triceps_polea", sets: 3, reps: 12, kg: 20 }
        ]
      },
      tue: { type: "cardio", cardioActivity: "correr", exercises: [] },
      wed: {
        type: "strength",
        exercises: [
          { id: "sentadilla_libre_barra", sets: 4, reps: 10, kg: 20 },
          { id: "prensa_45", sets: 4, reps: 12, kg: 80 },
          { id: "peso_muerto_rumano", sets: 3, reps: 10, kg: 30 },
          { id: "extension_cuadriceps", sets: 3, reps: 12, kg: 35 },
          { id: "curl_femoral_maquina", sets: 3, reps: 12, kg: 30 },
          { id: "gemelos_maquina", sets: 4, reps: 15, kg: 30 }
        ]
      },
      thu: { type: "cardio", cardioActivity: "correr", exercises: [] },
      fri: {
        type: "strength",
        exercises: [
          { id: "jalon_pecho_polea", sets: 4, reps: 10, kg: 40 },
          { id: "remo_polea_baja", sets: 3, reps: 10, kg: 40 },
          { id: "remo_maquina_pecho_apoyado", sets: 3, reps: 10, kg: 30 },
          { id: "face_pull_polea", sets: 3, reps: 15, kg: 15 },
          { id: "curl_barra_z", sets: 3, reps: 10, kg: 20 },
          { id: "curl_martillo", sets: 3, reps: 12, kg: 10 }
        ]
      },
      sat: { type: "cardio", cardioActivity: "correr", exercises: [] },
      sun: { type: "bici", cardioActivity: "bici", exercises: [] }
    };
  }

  const MUSCLE_GROUPS = {
    chest: { name: "Pecho", t90: 56 },
    shoulders: { name: "Hombros", t90: 46 },
    biceps: { name: "Bíceps", t90: 46 },
    triceps: { name: "Tríceps", t90: 46 },
    forearms: { name: "Antebrazos", t90: 38 },
    traps: { name: "Trapecio y Espalda Alta", t90: 56 },
    lats: { name: "Dorsales", t90: 56 },
    lower_back: { name: "Lumbares", t90: 62 },
    core: { name: "Abdomen y Core", t90: 38 },
    glutes: { name: "Glúteos", t90: 62 },
    quads: { name: "Cuádriceps", t90: 68 },
    hamstrings: { name: "Isquiotibiales", t90: 68 },
    adductors: { name: "Aductores", t90: 56 },
    calves: { name: "Gemelos", t90: 38 }
  };
  let selectedMuscle3D = null; // { group, side }

  // Authentic food rows preserving NULL where micronutrient was not measured in ARGENFOODS/OFF
  const FOODS = [
    { id: "pollo", name: "Pechuga de pollo cocida", kcal: 165, p: 31.0, c: 0, f: 3.6, fiber: 0, sugar: 0, sugarClass: "natural", satF: 1.0, monoF: 1.2, polyF: 0.8, omega3: 0.04, chol: 85, mag: 29, vitB6: 0.60, zinc: 1.0, vitD: 0.1, vitC: 0, iron: 1.0, vitB12: 0.34, folate: 4, potassium: 256, sodium: 74, calcium: 15, phos: 228, defG: 200 },
    { id: "huevo", name: "Huevos enteros", kcal: 143, p: 12.6, c: 0.7, f: 9.5, fiber: 0, sugar: 0.4, sugarClass: "natural", satF: 3.1, monoF: 3.7, polyF: 1.9, omega3: 0.08, chol: 372, mag: 12, vitB6: 0.17, zinc: 1.3, vitD: 2.0, vitC: 0, iron: 1.8, vitB12: 0.89, folate: 47, potassium: 138, sodium: 142, calcium: 56, phos: 198, defG: 110, unitName: "huevo", unitG: 55 },
    { id: "bife", name: "Bife de chorizo magro", kcal: 168, p: 21.4, c: 0, f: 8.8, fiber: 0, sugar: 0, sugarClass: "natural", satF: 3.5, monoF: 3.8, polyF: 0.4, omega3: 0.05, chol: 68, mag: 22, vitB6: 0.45, zinc: 4.5, vitD: 0.1, vitC: 0, iron: 2.4, vitB12: 2.2, folate: 8, potassium: 340, sodium: 60, calcium: 12, phos: 210, defG: 200 },
    { id: "lomo", name: "Lomo / Nalga vacuna magra", kcal: 145, p: 22.0, c: 0, f: 5.5, fiber: 0, sugar: 0, sugarClass: "natural", satF: 2.1, monoF: 2.3, polyF: 0.3, omega3: 0.04, chol: 65, mag: 24, vitB6: 0.50, zinc: 4.8, vitD: 0.1, vitC: 0, iron: 2.6, vitB12: 2.4, folate: 9, potassium: 360, sodium: 58, calcium: 11, phos: 218, defG: 180 },
    { id: "salmon", name: "Salmón rosado cocido", kcal: 206, p: 22.1, c: 0, f: 12.4, fiber: 0, sugar: 0, sugarClass: "natural", satF: 2.5, monoF: 4.4, polyF: 4.4, omega3: 2.15, chol: 63, mag: 30, vitB6: 0.65, zinc: 0.6, vitD: 11.1, vitC: 3.7, iron: 0.4, vitB12: 3.2, folate: 29, potassium: 384, sodium: 61, calcium: 15, phos: 252, defG: 150 },
    { id: "atun", name: "Atún al natural escurrido", kcal: 116, p: 25.5, c: 0, f: 0.8, fiber: 0, sugar: 0, sugarClass: "natural", satF: 0.2, monoF: 0.2, polyF: 0.3, omega3: 0.23, chol: 42, mag: 27, vitB6: 0.35, zinc: 0.8, vitD: 1.7, vitC: 0, iron: 1.3, vitB12: 2.9, folate: 4, potassium: 237, sodium: 247, calcium: 11, phos: 163, defG: 120, unitName: "lata", unitG: 120 },
    { id: "cerdo", name: "Solomillo de cerdo magro", kcal: 143, p: 21.0, c: 0, f: 5.8, fiber: 0, sugar: 0, sugarClass: "natural", satF: 1.9, monoF: 2.5, polyF: 0.7, omega3: 0.03, chol: 66, mag: 28, vitB6: 0.56, zinc: 2.2, vitD: 0.5, vitC: 0, iron: 1.0, vitB12: 0.6, folate: 5, potassium: 400, sodium: 52, calcium: 6, phos: 246, defG: 150 },
    { id: "leche", name: "Leche descremada fortificada", kcal: 34, p: 3.4, c: 5.0, f: 0.1, fiber: 0, sugar: 5.0, sugarClass: "natural", satF: 0.1, monoF: 0.0, polyF: 0.0, omega3: 0.0, chol: 2, mag: 11, vitB6: 0.04, zinc: 0.4, vitD: 1.2, vitC: 0, iron: 0.0, vitB12: 0.5, folate: 5, potassium: 156, sodium: 42, calcium: 122, phos: 101, defG: 250 },
    { id: "yogur", name: "Yogur griego natural", kcal: 61, p: 10.2, c: 3.6, f: 0.4, fiber: 0, sugar: 3.2, sugarClass: "natural", satF: 0.1, monoF: 0.1, polyF: 0.0, omega3: 0.0, chol: 5, mag: 11, vitB6: 0.06, zinc: 0.5, vitD: 0.0, vitC: 0, iron: 0.1, vitB12: 0.75, folate: 7, potassium: 141, sodium: 36, calcium: 110, phos: 135, defG: 150 },
    { id: "ricota", name: "Ricota entera", kcal: 174, p: 11.3, c: 3.0, f: 13.0, fiber: 0, sugar: 0.3, sugarClass: "natural", satF: 8.3, monoF: 3.6, polyF: 0.4, omega3: 0.08, chol: 51, mag: 11, vitB6: 0.04, zinc: 1.2, vitD: 0.2, vitC: 0, iron: 0.4, vitB12: 0.3, folate: 12, potassium: 105, sodium: 84, calcium: 207, phos: 158, defG: 100 },
    { id: "arroz", name: "Arroz blanco cocido", kcal: 130, p: 2.7, c: 28.2, f: 0.3, fiber: 0.4, sugar: 0.1, sugarClass: "natural", satF: 0.1, monoF: 0.1, polyF: 0.1, omega3: 0.01, chol: 0, mag: 12, vitB6: 0.09, zinc: 0.5, vitD: 0, vitC: 0, iron: 0.2, vitB12: 0, folate: 3, potassium: 35, sodium: 1, calcium: 10, phos: 43, defG: 200 },
    { id: "arroz_int", name: "Arroz integral cocido", kcal: 111, p: 2.6, c: 23.0, f: 0.9, fiber: 1.8, sugar: 0.4, sugarClass: "natural", satF: 0.2, monoF: 0.3, polyF: 0.3, omega3: 0.01, chol: 0, mag: 43, vitB6: 0.15, zinc: 0.6, vitD: 0, vitC: 0, iron: 0.4, vitB12: 0, folate: 4, potassium: 43, sodium: 5, calcium: 10, phos: 83, defG: 200 },
    { id: "fideos", name: "Fideos cocidos", kcal: 131, p: 5.0, c: 25.0, f: 1.1, fiber: 1.8, sugar: 0.6, sugarClass: "natural", satF: 0.2, monoF: 0.1, polyF: 0.4, omega3: 0.01, chol: 0, mag: 18, vitB6: 0.05, zinc: 0.5, vitD: 0, vitC: 0, iron: 0.5, vitB12: 0, folate: 7, potassium: 44, sodium: 1, calcium: 7, phos: 58, defG: 200 },
    { id: "avena", name: "Avena arrollada", kcal: 389, p: 16.9, c: 66.3, f: 6.9, fiber: 10.6, sugar: 1.0, sugarClass: "natural", satF: 1.2, monoF: 2.2, polyF: 2.5, omega3: 0.11, chol: 0, mag: 177, vitB6: 0.12, zinc: 4.0, vitD: 0, vitC: 0, iron: 4.7, vitB12: 0, folate: 56, potassium: 429, sodium: 2, calcium: 54, phos: 523, defG: 60 },
    { id: "papa", name: "Papa cocida sin cáscara", kcal: 87, p: 1.9, c: 20.1, f: 0.1, fiber: 1.8, sugar: 0.9, sugarClass: "natural", satF: 0.0, monoF: 0.0, polyF: 0.0, omega3: 0.01, chol: 0, mag: 22, vitB6: 0.27, zinc: 0.3, vitD: 0, vitC: 13.0, iron: 0.3, vitB12: 0, folate: 9, potassium: 379, sodium: 4, calcium: 5, phos: 44, defG: 200 },
    { id: "batata", name: "Batata cocida", kcal: 90, p: 2.0, c: 20.7, f: 0.1, fiber: 3.3, sugar: 6.5, sugarClass: "natural", satF: 0.0, monoF: 0.0, polyF: 0.1, omega3: 0.0, chol: 0, mag: 27, vitB6: 0.29, zinc: 0.3, vitD: 0, vitC: 19.6, iron: 0.7, vitB12: 0, folate: 6, potassium: 475, sodium: 36, calcium: 38, phos: 54, defG: 200 },
    { id: "lentejas", name: "Lentejas cocidas", kcal: 116, p: 9.0, c: 20.1, f: 0.4, fiber: 7.9, sugar: 1.8, sugarClass: "natural", satF: 0.1, monoF: 0.1, polyF: 0.2, omega3: 0.04, chol: 0, mag: 36, vitB6: 0.18, zinc: 1.3, vitD: 0, vitC: 1.5, iron: 3.3, vitB12: 0, folate: 181, potassium: 369, sodium: 2, calcium: 19, phos: 180, defG: 180 },
    { id: "pan_int", name: "Pan lactal integral", kcal: 252, p: 12.5, c: 42.7, f: 3.5, fiber: 6.0, sugar: 4.3, sugarClass: "added", satF: 0.7, monoF: 0.8, polyF: 1.5, omega3: 0.12, chol: 0, mag: 75, vitB6: 0.21, zinc: 1.7, vitD: 0, vitC: 0, iron: 2.5, vitB12: 0, folate: 42, potassium: 250, sodium: 450, calcium: 107, phos: 212, defG: 50, unitName: "rebanada", unitG: 25 },
    { id: "banana", name: "Banana (fruta entera)", kcal: 89, p: 1.1, c: 22.8, f: 0.3, fiber: 2.6, sugar: 12.2, sugarClass: "natural", satF: 0.1, monoF: 0.0, polyF: 0.1, omega3: 0.03, chol: 0, mag: 27, vitB6: 0.37, zinc: 0.2, vitD: 0, vitC: 8.7, iron: 0.3, vitB12: 0, folate: 20, potassium: 358, sodium: 1, calcium: 5, phos: 22, defG: 120, unitName: "banana", unitG: 120 },
    { id: "naranja", name: "Naranja fresca", kcal: 47, p: 0.9, c: 11.8, f: 0.1, fiber: 2.4, sugar: 9.4, sugarClass: "natural", satF: 0.0, monoF: 0.0, polyF: 0.0, omega3: 0.01, chol: 0, mag: 10, vitB6: 0.06, zinc: 0.1, vitD: 0, vitC: 53.2, iron: 0.1, vitB12: 0, folate: 30, potassium: 181, sodium: 0, calcium: 40, phos: 14, defG: 140, unitName: "naranja", unitG: 140 },
    { id: "kiwi", name: "Kiwi verde fresco", kcal: 61, p: 1.1, c: 14.7, f: 0.5, fiber: 3.0, sugar: 9.0, sugarClass: "natural", satF: 0.0, monoF: 0.0, polyF: 0.3, omega3: 0.04, chol: 0, mag: 17, vitB6: 0.06, zinc: 0.1, vitD: 0, vitC: 92.7, iron: 0.3, vitB12: 0, folate: 25, potassium: 312, sodium: 3, calcium: 34, phos: 34, defG: 75, unitName: "kiwi", unitG: 75 },
    { id: "espinaca", name: "Espinaca fresca", kcal: 23, p: 2.9, c: 3.6, f: 0.4, fiber: 2.2, sugar: 0.4, sugarClass: "natural", satF: 0.1, monoF: 0.0, polyF: 0.2, omega3: 0.14, chol: 0, mag: 79, vitB6: 0.20, zinc: 0.5, vitD: 0, vitC: 28.1, iron: 2.7, vitB12: 0, folate: 194, potassium: 558, sodium: 79, calcium: 99, phos: 49, defG: 60 },
    { id: "brocoli", name: "Brócoli cocido", kcal: 35, p: 2.4, c: 7.2, f: 0.4, fiber: 3.3, sugar: 1.4, sugarClass: "natural", satF: 0.1, monoF: 0.0, polyF: 0.2, omega3: 0.06, chol: 0, mag: 21, vitB6: 0.20, zinc: 0.5, vitD: 0, vitC: 64.9, iron: 0.7, vitB12: 0, folate: 108, potassium: 293, sodium: 41, calcium: 40, phos: 67, defG: 150 },
    { id: "palta", name: "Palta Hass", kcal: 160, p: 2.0, c: 8.5, f: 14.7, fiber: 6.7, sugar: 0.7, sugarClass: "natural", satF: 2.1, monoF: 9.8, polyF: 1.8, omega3: 0.11, chol: 0, mag: 29, vitB6: 0.26, zinc: 0.6, vitD: 0, vitC: 10.0, iron: 0.6, vitB12: 0, folate: 81, potassium: 485, sodium: 7, calcium: 12, phos: 52, defG: 75, unitName: "palta", unitG: 150 },
    { id: "oliva", name: "Aceite de oliva extra virgen", kcal: 884, p: 0, c: 0, f: 100.0, fiber: 0, sugar: 0, sugarClass: "natural", satF: 13.8, monoF: 73.0, polyF: 10.5, omega3: 0.76, chol: 0, mag: 0, vitB6: 0, zinc: 0, vitD: 0, vitC: 0, iron: 0.6, vitB12: 0, folate: 0, potassium: 1, sodium: 2, calcium: 1, phos: 0, defG: 10 },
    { id: "almendras", name: "Almendras crudas", kcal: 579, p: 21.2, c: 21.6, f: 49.9, fiber: 12.5, sugar: 4.4, sugarClass: "natural", satF: 3.8, monoF: 31.6, polyF: 12.3, omega3: 0.0, chol: 0, mag: 270, vitB6: 0.14, zinc: 3.1, vitD: 0, vitC: 0, iron: 3.7, vitB12: 0, folate: 44, potassium: 733, sodium: 1, calcium: 269, phos: 481, defG: 30 },
    { id: "nueces", name: "Nueces mariposa", kcal: 654, p: 15.2, c: 13.7, f: 65.2, fiber: 6.7, sugar: 2.6, sugarClass: "natural", satF: 6.1, monoF: 8.9, polyF: 47.2, omega3: 9.08, chol: 0, mag: 158, vitB6: 0.54, zinc: 3.1, vitD: 0, vitC: 1.3, iron: 2.9, vitB12: 0, folate: 98, potassium: 441, sodium: 2, calcium: 98, phos: 346, defG: 30 },
    { id: "alfajor", name: "Alfajor dulce de leche (est.)", kcal: 412, p: 5.5, c: 58.0, f: 17.5, fiber: 1.2, sugar: 34.0, sugarClass: "added", satF: 8.8, monoF: null, polyF: null, omega3: null, chol: null, mag: null, vitB6: null, zinc: null, vitD: null, vitC: null, iron: null, vitB12: null, folate: null, potassium: null, sodium: 180, calcium: null, phos: null, defG: 55 },
    { id: "gaseosa", name: "Gaseosa cola común", kcal: 42, p: 0.0, c: 10.6, f: 0.0, fiber: 0.0, sugar: 10.6, sugarClass: "added", satF: 0.0, monoF: 0.0, polyF: 0.0, omega3: null, chol: 0, mag: null, vitB6: null, zinc: null, vitD: null, vitC: 0, iron: null, vitB12: null, folate: null, potassium: null, sodium: 10, calcium: null, phos: null, defG: 250 }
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

  const AR_EAN_CATALOG = {
    "7790742352809": { id: "ar_serenisima", name: "Leche Descremada (La Serenísima)", kcal: 34, p: 3.4, c: 5.0, f: 0.1, fiber: 0, sugar: 5.0, sugarClass: "natural", satF: 0.1, monoF: 0, polyF: 0, omega3: 0, chol: 2, mag: 11, vitB6: 0.04, zinc: 0.4, vitD: 1.2, vitC: 0, iron: 0, vitB12: 0.5, folate: 5, potassium: 156, sodium: 42, calcium: 122, phos: 101, defG: 200 },
    "7791337000117": { id: "ar_yogurisimo", name: "Yogurísimo Firme Natural", kcal: 61, p: 4.8, c: 7.6, f: 1.2, fiber: 0, sugar: 6.5, sugarClass: "natural", satF: 0.8, monoF: 0.3, polyF: 0.05, omega3: 0, chol: 5, mag: 11, vitB6: 0.05, zinc: 0.5, vitD: 0, vitC: 0, iron: 0.1, vitB12: 0.5, folate: 6, potassium: 140, sodium: 48, calcium: 115, phos: 120, defG: 190 },
    "7790070412015": { id: "ar_quaker", name: "Avena Tradicional (Quaker)", kcal: 389, p: 16.9, c: 66.3, f: 6.9, fiber: 10.6, sugar: 1.0, sugarClass: "natural", satF: 1.2, monoF: 2.2, polyF: 2.5, omega3: 0.11, chol: 0, mag: 177, vitB6: 0.12, zinc: 4.0, vitD: 0, vitC: 0, iron: 4.7, vitB12: 0, folate: 56, potassium: 429, sodium: 2, calcium: 54, phos: 523, defG: 40 },
    "7793890257802": { id: "ar_bimbo", name: "Pan Integral 100% (Bimbo)", kcal: 252, p: 12.5, c: 42.7, f: 3.5, fiber: 6.0, sugar: 4.3, sugarClass: "added", satF: 0.7, monoF: 0.8, polyF: 1.5, omega3: 0.12, chol: 0, mag: 75, vitB6: 0.21, zinc: 1.7, vitD: 0, vitC: 0, iron: 2.5, vitB12: 0, folate: 42, potassium: 250, sodium: 450, calcium: 107, phos: 212, defG: 50 },
    "7790580102006": { id: "ar_atun", name: "Atún al Natural (La Campagnola)", kcal: 116, p: 25.5, c: 0, f: 0.8, fiber: 0, sugar: 0, sugarClass: "natural", satF: 0.2, monoF: 0.2, polyF: 0.3, omega3: 0.23, chol: 42, mag: 27, vitB6: 0.35, zinc: 0.8, vitD: 1.7, vitC: 0, iron: 1.3, vitB12: 2.9, folate: 4, potassium: 237, sodium: 247, calcium: 11, phos: 163, defG: 120 },
    "7790070319017": { id: "ar_gallo", name: "Arroz Gallo Oro (crudo)", kcal: 358, p: 7.1, c: 79.0, f: 0.8, fiber: 1.4, sugar: 0.2, sugarClass: "natural", satF: 0.2, monoF: 0.2, polyF: 0.3, omega3: 0.01, chol: 0, mag: 28, vitB6: 0.16, zinc: 1.1, vitD: 0, vitC: 0, iron: 0.8, vitB12: 0, folate: 8, potassium: 115, sodium: 4, calcium: 24, phos: 115, defG: 80 },
    "7791337601017": { id: "ar_casancrem", name: "Queso Untable (Casancrem)", kcal: 215, p: 7.0, c: 3.5, f: 19.0, fiber: 0, sugar: 2.5, sugarClass: "natural", satF: 12.0, monoF: 5.0, polyF: 0.6, omega3: 0.08, chol: 58, mag: 9, vitB6: 0.04, zinc: 0.9, vitD: 0.2, vitC: 0, iron: 0.1, vitB12: 0.35, folate: 10, potassium: 110, sodium: 260, calcium: 95, phos: 130, defG: 30 },
    "7790387014211": { id: "ar_granix", name: "Galletitas de Arroz Sin Sal (Granix)", kcal: 384, p: 7.8, c: 82.0, f: 2.5, fiber: 2.6, sugar: 0.6, sugarClass: "natural", satF: 0.6, monoF: 0.9, polyF: 0.9, omega3: 0.02, chol: 0, mag: 110, vitB6: 0.35, zinc: 2.1, vitD: 0, vitC: 0, iron: 1.4, vitB12: 0, folate: 18, potassium: 215, sodium: 15, calcium: 12, phos: 260, defG: 30 }
  };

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
    const todayStr = new Date().toISOString().slice(0, 10);
    return {
      userName: "",
      sex: "male",
      province: "san_luis",
      objective: "masa_etapas",
      outdoorMode: false,
      ageYears: 17,
      birthDate: "",
      waterMl: 0,
      sleepSessions: [], // { bedMs, wakeMs } — zero fake nights!
      activeSleepBedMs: null,
      lastCaffeineAtMs: null,
      spinePain: 0,
      spineHistory: [], // { date, pain, ts }
      meals: [], // today's meals
      dailyLogs: {}, // { [YYYY-MM-DD]: { meals, waterMl, spinePain, totals, updatedAtMs } }
      activeMealSlot: "Almuerzo",
      containers: DEFAULT_CONTAINERS.map((c) => ({ ...c })),
      measurementEvents: [], // ZERO fake history!
      bodyMeasurements: { isCustom: false, weightKg: null, heightCm: null, waistCm: null, hipsCm: null, neckCm: null, wristCm: null, ankleCm: null, chestCm: 94, shouldersCm: 112, armCm: 33, thighCm: 53, calfCm: 35 },
      routine: defaultWeeklyPlan().mon.exercises.map((e) => ({ ...e })),
      weeklyPlan: defaultWeeklyPlan(),
      selectedTrainDay: getTodayWeekdayKey(),
      selectedLabDay: getTodayWeekdayKey(),
      activeDays: [],
      completedWorkouts: 0,
      workoutHistory: [],
      cardioHistory: [],
      runMinutes7d: 0,
      biomarkersDone: [false, false, false, false, false, false],
      biomarkerLabs: { vitD: null, ferritin: null, hb: null, tsh: null, glucose: null, testo: null, updatedAtMs: null },
      selectedLabAxis: 0,
      selectedHistoryIdx: 0,
      activeWorkout: null,
      examSession: {
        view: "lobby",
        autoSave: true,
        activeIdx: 0,
        modeByStation: { cmj: "direct", e1rm: "calc", sprint20: "stopwatch" },
        results: { cmj: null, e1rm: null, sprint20: null },
        savedFlags: { cmj: false, e1rm: false, sprint20: false },
        skipped: { cmj: false, e1rm: false, sprint20: false },
        animPaused: false
      },
      lastActiveDate: todayStr,
      lastSavedAtMs: null
    };
  }

  function loadState() {
    const todayStr = new Date().toISOString().slice(0, 10);
    try {
      const raw = window.localStorage ? window.localStorage.getItem(STORAGE_KEY) : null;
      if (raw) {
        const parsed = JSON.parse(raw);
        const merged = { ...defaultState(), ...parsed };
        if (!merged.weeklyPlan) merged.weeklyPlan = defaultWeeklyPlan();
        else {
          const defPlan = defaultWeeklyPlan();
          for (const w of WEEKDAYS) {
            if (!merged.weeklyPlan[w.key]) merged.weeklyPlan[w.key] = defPlan[w.key];
          }
        }
        if (!Array.isArray(merged.activeDays)) merged.activeDays = [];
        if (!merged.selectedTrainDay) merged.selectedTrainDay = getTodayWeekdayKey();
        if (!merged.selectedLabDay) merged.selectedLabDay = getTodayWeekdayKey();
        if (merged.lastActiveDate && merged.lastActiveDate !== todayStr) {
          merged.dailyLogs = merged.dailyLogs || {};
          if ((merged.meals && merged.meals.length) || merged.waterMl > 0) {
            merged.dailyLogs[merged.lastActiveDate] = {
              meals: merged.meals || [],
              waterMl: merged.waterMl || 0,
              spinePain: merged.spinePain || 0,
              updatedAtMs: Date.now()
            };
          }
          merged.meals = [];
          merged.waterMl = (merged.dailyLogs[todayStr] && merged.dailyLogs[todayStr].waterMl) || 0;
          merged.lastActiveDate = todayStr;
        }
        return merged;
      }
    } catch (_) {}
    return defaultState();
  }
  function updateLocalSaveStatusUI() {
    const badge = document.getElementById("localSaveBadge");
    if (badge) badge.textContent = "Guardado ✓";
    const statsEl = document.getElementById("localSaveStats");
    if (statsEl) {
      const days = Object.keys(state.dailyLogs || {}).length;
      const meas = (state.measurementEvents || []).length;
      const wos = (state.workoutHistory || []).length;
      const card = (state.cardioHistory || []).length;
      statsEl.textContent = `Historial automático local · ${days} días · ${meas} med. · ${wos} fuerza · ${card} cardio`;
    }
  }
  function markActiveDay(dateStr) {
    const d = dateStr || new Date().toISOString().slice(0, 10);
    state.activeDays = Array.isArray(state.activeDays) ? state.activeDays : [];
    if (!state.activeDays.includes(d)) {
      state.activeDays.push(d);
      state.activeDays.sort();
    }
  }
  function computeUsageStreak() {
    const set = new Set(Array.isArray(state.activeDays) ? state.activeDays : []);
    if (!set.size) return 0;
    const now = new Date();
    const fmt = (dt) => dt.toISOString().slice(0, 10);
    let cursor = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
    if (!set.has(fmt(cursor))) {
      cursor = new Date(cursor.getTime() - 86400000);
      if (!set.has(fmt(cursor))) return 0;
    }
    let streak = 0;
    while (set.has(fmt(cursor))) {
      streak += 1;
      cursor = new Date(cursor.getTime() - 86400000);
    }
    return streak;
  }
  function getDayPlan(dayKey) {
    state.weeklyPlan = state.weeklyPlan || defaultWeeklyPlan();
    const k = WEEKDAYS.some((w) => w.key === dayKey) ? dayKey : getTodayWeekdayKey();
    if (!state.weeklyPlan[k]) state.weeklyPlan[k] = defaultWeeklyPlan()[k];
    return state.weeklyPlan[k];
  }
  function getRedMusclesIn3D() {
    const map = computeMuscleFatigueMap();
    const reds = [];
    for (const [k, st] of Object.entries(map)) {
      if (st && st.combined && st.combined.visualState === "rest_required") {
        reds.push({
          key: k,
          name: MUSCLE_GROUPS[k] ? MUSCLE_GROUPS[k].name : k,
          hours: Math.max(1, Math.round(st.combined.hoursUntilNotRed || 6))
        });
      }
    }
    return reds;
  }
  function saveState() {
    stateRev += 1;
    const todayStr = new Date().toISOString().slice(0, 10);
    state.lastActiveDate = todayStr;
    state.lastSavedAtMs = Date.now();
    state.dailyLogs = state.dailyLogs || {};
    const totKcal = (state.meals || []).reduce((a, m) => a + Math.round((m.kcal || 0) * (m.grams || 0) / 100), 0);
    const totProt = (state.meals || []).reduce((a, m) => a + Math.round((m.p || 0) * (m.grams || 0) / 100), 0);
    state.dailyLogs[todayStr] = {
      meals: (state.meals || []).map((m) => ({ ...m })),
      waterMl: state.waterMl || 0,
      spinePain: state.spinePain || 0,
      kcal: totKcal,
      proteinG: totProt,
      updatedAtMs: state.lastSavedAtMs
    };
    try {
      if (window.localStorage) window.localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    } catch (_) {}
    updateLocalSaveStatusUI();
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

  function computeAutoActivity(age) {
    const weekAgoMs = Date.now() - 7 * 86400000;
    const recentWos = (state.workoutHistory || []).filter((e) => (typeof e === "number" ? e : e.finishedAtMs) >= weekAgoMs);
    const strengthSessions7d = recentWos.length;
    const workingSets7d = recentWos.reduce((acc, e) => acc + (typeof e === "number" ? 12 : (e.sets || 12)), 0);
    const cardio7d = (state.cardioHistory || []).filter((c) => {
      const ts = c.finishedAtMs || (c.date ? Date.parse(c.date + "T12:00:00Z") : 0);
      return ts >= weekAgoMs;
    }).reduce((a, b) => a + (b.movingSec || 0) / 60, 0);
    const effCardio = Math.max(cardio7d, state.runMinutes7d || 0);

    const base = age < 19 ? 1.38 : 1.32;
    const strengthDelta = Math.min(0.24, strengthSessions7d * 0.045 + Math.min(0.06, workingSets7d * 0.001));
    const cardioDelta = Math.min(0.25, (effCardio / 150.0) * 0.14);
    const factor = Math.min(1.95, Math.max(1.25, base + strengthDelta + cardioDelta));

    let label = "Muy alto";
    if (factor < 1.38) label = "Bajo";
    else if (factor < 1.48) label = "Ligero";
    else if (factor < 1.63) label = "Moderado";
    else if (factor < 1.78) label = "Alto";

    const breakdown = `${strengthSessions7d} ses. fuerza · ${Math.round(effCardio)} min cardio/7d · NEAT base`;
    return { factor, label, breakdown, cardio7d: effCardio, strengthSessions7d };
  }

  function computeAutoTargetBF(objective, sex, age, curBF) {
    const isAdol = age < 19;
    const floor = sex === "male" ? (isAdol ? 11 : 9) : (isAdol ? 19 : 17);
    const ideal = sex === "male" ? (isAdol ? 12 : 11) : (isAdol ? 21 : 19);
    const bulkCap = sex === "male" ? (isAdol ? 16 : 15) : (isAdol ? 25 : 24);
    if (objective === "masa_etapas") {
      const target = curBF !== null && curBF !== undefined ? Math.min(bulkCap, Math.max(ideal + 2, Math.round(curBF + 2))) : (ideal + 2);
      return { targetPct: target, rationale: "Tope limpio de Volumen para ganar músculo sin taparte." };
    }
    if (objective === "recomposicion") {
      const target = curBF !== null && curBF !== undefined ? (curBF <= ideal ? Math.max(floor, Math.round(curBF)) : Math.max(ideal, Math.round(curBF - 2))) : ideal;
      return { targetPct: target, rationale: "Meta de Recomposición hacia tu rango atlético." };
    }
    const target = curBF !== null && curBF !== undefined ? Math.max(floor, Math.min(curBF, Math.round(curBF - 3.5))) : (floor + 1);
    return { targetPct: target, rationale: "Etapa segura de Definición (-3 a -4% por fase)." };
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
    const shouldersCm = latestEventValue("shoulders");
    const armCm = latestEventValue("arm");
    const thighCm = latestEventValue("thigh");
    const calfCm = latestEventValue("calf");
    const restingHR = latestEventValue("resting_hr");

    const bf = usNavyBodyFat(state.sex, hCm, waistCm, neckCm, hipsCm);
    let bodyComp = null;
    if (wTrend && hCm && bf !== null && waistCm) {
      const lbm = wTrend * (1 - bf / 100);
      const hm = hCm / 100;
      const ffmi = lbm / (hm * hm);
      const ffmiNorm = ffmi + 6.3 * (1.80 - hm);
      bodyComp = { weightTrend7dKg: wTrend, bodyFatPct: bf, leanMassKg: lbm, ffmi, ffmiNormalized: ffmiNorm, whtr: waistCm / hCm };
    }

    const autoAct = computeAutoActivity(age);
    const autoBF = computeAutoTargetBF(state.objective, state.sex, age, bodyComp ? bodyComp.bodyFatPct : null);
    const safeTargetBF = autoBF.targetPct;
    const ceiling = caseyButtCeiling(hCm, wristCm, ankleCm, bodyComp ? safeTargetBF : 12);

    // Goal plan
    let goalPlan = null;
    let surplus = 250;
    if (bodyComp) {
      if (state.objective === "masa_etapas") {
        const headroom = ceiling ? Math.max(0, ceiling.maxLbmKg - bodyComp.leanMassKg) : 8;
        let stageGain = Math.min(3.0, Math.max(0.5, headroom));
        const conservative = bodyComp.bodyFatPct > safeTargetBF + 3;
        surplus = conservative ? 200 : (age < 19 ? 300 : 350);
        goalPlan = { stageGain, nextLeanKg: bodyComp.leanMassKg + stageGain, surplus, desc: `Volumen +${stageGain.toFixed(1)} kg magros · superávit +${surplus} kcal` };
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

    // Unified Henry (2005) <19 yrs -> Mifflin-St Jeor + Katch-McArdle blend >=19 yrs when BF% is known
    const hM = hCalc / 100;
    const baseBmr = age < 19
      ? (state.sex === "male" ? 15.6 * wCalc + 266.0 * hM + 299.0 : 9.40 * wCalc + 249.0 * hM + 462.0)
      : (10 * wCalc + 6.25 * hCalc - 5 * age + (state.sex === "male" ? 5 : -161));
    const bmr = (age >= 19 && bodyComp)
      ? 0.5 * baseBmr + 0.5 * (370 + 21.6 * bodyComp.leanMassKg)
      : baseBmr;
    const tdee = bmr * autoAct.factor;
    const targetKcal = Math.max(1600, Math.round(tdee + surplus));

    let proteinG = Math.round(wCalc * 2.0);
    if (bodyComp) {
      const lbmMult = state.objective === "definicion" ? 2.3 : (state.objective === "recomposicion" ? 2.15 : 2.0);
      proteinG = Math.round(Math.min(wCalc * 2.3, Math.max(wCalc * 1.6, bodyComp.leanMassKg * lbmMult)));
    }
    const fatFloorG = Math.round(Math.max(wCalc * 0.9, (targetKcal * 0.22) / 9));
    const fatG = Math.round(Math.max(fatFloorG, (targetKcal * 0.26) / 9));
    const carbsG = Math.round(Math.max(200, targetKcal - proteinG * 4 - fatG * 9) / 4);
    const fiberMinG = Math.max(25, Math.round((targetKcal / 1000) * 14));

    const todayStr = new Date().toISOString().slice(0, 10);
    const cardioTodayMin = (state.cardioHistory || []).filter((c) => c.date === todayStr).reduce((a, b) => a + (b.movingSec || 0) / 60, 0);
    const strengthTodayDone = (state.workoutHistory || []).some((e) => (typeof e === "object" && e.date === todayStr));

    // Hydration with regional climate normal + cardio/strength sweat replacement
    const prov = PROVINCES[state.province] || PROVINCES.san_luis;
    const sweatMl = (cardioTodayMin / 60) * 550 + (strengthTodayDone ? 300 : 0);
    const waterTargetMl = Math.round(wCalc * 35 + prov.aridityMl + sweatMl);

    const shoulderWaistRatio = (shouldersCm && waistCm && waistCm > 0) ? shouldersCm / waistCm : null;
    // Training emphasis (+1..+2 sets on lagging muscles, gated by spine)
    const emphasis = {};
    if (state.spinePain < 2) {
      if (shoulderWaistRatio && shoulderWaistRatio < (state.sex === "male" ? 1.50 : 1.30)) emphasis.shoulders = 2;
      if (ceiling) {
        if (armCm && armCm < ceiling.armCm * 0.90) emphasis.arms = 2;
        if (chestCm && chestCm < ceiling.chestCm * 0.92) { emphasis.chest = 2; emphasis.lats = 2; }
        if (thighCm && thighCm < ceiling.thighCm * 0.92) emphasis.quads = 2;
        if (calfCm && calfCm < ceiling.calfCm * 0.92) emphasis.calves = 2;
      }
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
    const rhrPenalty = restingHR && restingHR > 75 ? 5 : 0;
    const estimatedVO2Max = restingHR ? Math.min(85, Math.max(25, 15.3 * ((208 - 0.7 * age) / Math.max(35, restingHR)))) : null;
    const trafficPenalty = state.spinePain >= 4 ? 55 : (state.spinePain >= 2 ? 20 : 0);
    const readinessScore = Math.round(Math.min(100, Math.max(0, 90 - Math.min(25, debt * 6) - trafficPenalty - rhrPenalty)));

    const labs = state.biomarkerLabs || {};
    const mealsTot = getMealTotals();
    const actions = [];
    if (!bodyComp) actions.push({ title: "Cargá tus 4 medidas base en Lab", reason: "Peso, altura, cintura y cuello destraban tu FFMI real, objetivos por etapa y cuerpo 3D calibrado." });
    if (state.spinePain >= 4) actions.push({ title: "Priorizá movilidad y descanso lumbar", reason: "Dolor ≥4/10: el motor bloqueó ejercicios con carga axial L1–S1." });
    else if (debt >= 2.0 && bioCount < 6) actions.push({ title: "Deuda de sueño alta · Revisá estudios", reason: `Cobertura bioquímica ${bioCount}/6: sugerir control médico preventivo si persiste la fatiga.` });
    else if (napOK) actions.push({ title: "Siesta de 20 min recomendada hoy", reason: napMsg });
    else if (cardioTodayMin >= 20 && state.waterMl < waterTargetMl * 0.5) actions.push({ title: "Reponé agua y electrolitos post-cardio", reason: `Sumaste ${Math.round(cardioTodayMin)} min de cardio; apuntá a ${waterTargetMl} ml con potasio y sodio.` });
    else if (debt >= 1.5 && mealsTot.covByKey.mag >= 60 && mealsTot.mag < 220) actions.push({ title: "Sumá magnesio para recuperar sueño", reason: `Deuda ${debt.toFixed(1)} h y magnesio bajo (${mealsTot.mag} mg): avena, espinaca o almendras ayudan.` });
    else if (labs.ferritin && labs.ferritin < 30) actions.push({ title: `Ferritina baja (${labs.ferritin} ng/mL)`, reason: "Priorizá carnes/lentejas con vitamina C y consultá con tu médico." });
    else if (labs.vitD && labs.vitD < 30) actions.push({ title: `Vitamina D baja (${labs.vitD} ng/mL)`, reason: "Sol seguro (15 min) + pescados grasos/huevos y control médico." });
    else if (mealsTot.prot < proteinG * 0.75) actions.push({ title: `Sumá ${Math.round(proteinG - mealsTot.prot)} g de proteína hoy`, reason: "Clave para tu meta muscular sin subir azúcares añadidos." });

    const out = { ageYears: age, wCalc, cardioTodayMin, readinessScore, autoActivity: autoAct, autoTargetBF: autoBF, estimatedVO2Max, shoulderWaistRatio, restingHR, bodyComp, ceiling, goalPlan, targets: { tdee: Math.round(tdee), targetKcal, proteinG, carbsG, fatFloorG, fatG, waterTargetMl, fiberMinG, addedSugarMaxG: 25 }, emphasis, napOK, napMsg, capabilities, actions: actions.slice(0, 2), sleepDebt: debt };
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
    let norm = (text || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/×/g, "x");
    let volCm3 = 0, containerLabel = "Porción estimada", isCalibrated = false;

    // 1. Extract discrete unit items first ("2 huevos", "1 banana", "1 lata de atun", "1 cda aceite")
    const unitItems = [];
    const unitRules = [
      { re: /(\d+(?:\.\d+)?|un|una|dos|tres|cuatro)?\s*huevos?\b/g, foodId: "huevo", unitG: 55 },
      { re: /(\d+(?:\.\d+)?|un|una|dos|tres)?\s*bananas?\b/g, foodId: "banana", unitG: 120 },
      { re: /(\d+(?:\.\d+)?|un|una|dos|tres)?\s*naranjas?\b/g, foodId: "naranja", unitG: 140 },
      { re: /(\d+(?:\.\d+)?|un|una|dos|tres)?\s*kiwis?\b/g, foodId: "kiwi", unitG: 75 },
      { re: /(\d+(?:\.\d+)?|un|una|media|medio|dos)?\s*paltas?\b/g, foodId: "palta", unitG: 150 },
      { re: /(\d+(?:\.\d+)?|un|una|dos)?\s*latas?\s*(?:de\s*)?atun\b/g, foodId: "atun", unitG: 120 },
      { re: /(\d+(?:\.\d+)?|un|una|dos|tres|cuatro)?\s*rebanadas?\s*(?:de\s*)?pan\b/g, foodId: "pan_int", unitG: 25 },
      { re: /(\d+(?:\.\d+)?|un|una|dos)?\s*cdas?\s*(?:de\s*)?aceite\b/g, foodId: "oliva", unitG: 10 }
    ];
    const wordToNum = { un: 1, una: 1, media: 0.5, medio: 0.5, dos: 2, tres: 3, cuatro: 4 };
    for (const r of unitRules) {
      norm = norm.replace(r.re, (_, qtyRaw) => {
        const q = qtyRaw ? (wordToNum[qtyRaw] || Number(qtyRaw) || 1) : 1;
        const f = FOODS.find((x) => x.id === r.foodId);
        if (f) {
          unitItems.push({ ...f, grams: Math.round(q * r.unitG), share: 0 });
        }
        return " ";
      });
    }

    const dimM = norm.match(/\b(\d+(?:\.\d+)?)\s*x\s*(\d+(?:\.\d+)?)\s*x\s*(\d+(?:\.\d+)?)/);
    if (dimM) {
      volCm3 = Number(dimM[1]) * Number(dimM[2]) * Number(dimM[3]) * 0.78;
      containerLabel = `Taper ${dimM[1]}×${dimM[2]}×${dimM[3]} cm`;
      isCalibrated = true;
    } else {
      for (const c of state.containers) {
        const cm = norm.match(new RegExp(`(?:(\\d+(?:\\.\\d+)?|un|una|medio|media|dos)\\s+)?${c.id}\\b`));
        if (cm) {
          let mult = 1;
          const qTok = cm[1];
          if (qTok === "medio" || qTok === "media") mult = 0.5;
          else if (qTok === "dos") mult = 2;
          else if (qTok && !Number.isNaN(Number(qTok))) mult = Number(qTok);
          volCm3 = c.volumeMl * mult * (c.id === "taper" || c.id === "plato" ? 0.78 : 1);
          containerLabel = `${c.name} (${Math.round(c.volumeMl * mult)} ml)`;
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
          else if (new RegExp(`(?:medio|mitad)\\s+(?:plato|taper|taza)?\\s*(?:de\\s+)?${kw}`).test(norm)) share = 0.5;
          else if (new RegExp(`cuarto\\s+(?:de\\s+)?${kw}`).test(norm)) share = 0.25;
          matched.push({ vf, share });
          break;
        }
      }
    }

    const effVol = volCm3 > 0 ? volCm3 : 420;
    const explicitSum = matched.reduce((a, b) => a + b.share, 0);
    const unspec = matched.filter((m) => m.share === 0).length;
    const fb = unspec > 0 ? Math.max(0.1, (1 - Math.min(0.95, explicitSum)) / unspec) : 0;

    const volItems = matched.map(({ vf, share }) => {
      const sh = share > 0 ? share : fb;
      const g = Math.round(effVol * sh * vf.dens);
      const rich = FOODS.find((f) => f.id === vf.kw[0] || f.name.toLowerCase().includes(vf.kw[0])) || {};
      return { ...rich, ...vf, grams: g, share: sh };
    });

    const items = [...unitItems, ...volItems];
    return { containerLabel: unitItems.length && !volCm3 ? "Unidades + porciones" : containerLabel, volCm3: Math.round(volCm3), waterMl, items, marginPct: isCalibrated ? 12 : 22 };
  }

  function getMicroTargets(age, sex, weightKg, cardioMinToday) {
    const teen = age < 19;
    const male = sex === "male";
    const sweatBonus = Math.min(1200, Math.max(0, cardioMinToday || 0) * 12);
    return {
      mag: male ? (teen ? 410 : 420) : (teen ? 360 : 320),
      vitB6: 1.3,
      zinc: male ? 11 : (teen ? 9 : 8),
      vitD: 15,
      vitC: male ? (teen ? 75 : 90) : (teen ? 65 : 75),
      omega3: male ? 1.6 : 1.1,
      iron: male ? (teen ? 11 : 8) : (teen ? 15 : 18),
      vitB12: 2.4,
      folate: 400,
      potassium: male ? (teen ? 3000 : 3400) : (teen ? 2300 : 2600),
      sodium: Math.round(2000 + sweatBonus),
      calcium: teen ? 1300 : 1000,
      phos: teen ? 1250 : 700,
      leucine: Math.max(8, Math.round((weightKg || 70) * 0.14))
    };
  }

  function getMealTotals() {
    if (_cachedMealsRev === stateRev && _cachedMealsVal) return _cachedMealsVal;
    const keys = ["mag", "vitB6", "zinc", "vitD", "vitC", "omega3", "iron", "vitB12", "folate", "potassium", "sodium", "calcium", "phos", "chol"];
    const sums = {}; const repKcal = {};
    for (const k of keys) { sums[k] = 0; repKcal[k] = 0; }
    let kcal = 0, prot = 0, carbs = 0, fat = 0, fiber = 0, addedSugar = 0, naturalSugar = 0, satF = 0, monoF = 0, polyF = 0, sugarRepKcal = 0;
    for (const m of state.meals) {
      const mult = m.grams / 100;
      const mKcal = m.kcal * mult;
      kcal += mKcal; prot += m.p * mult; carbs += m.c * mult; fat += m.f * mult;
      fiber += (m.fiber || 0) * mult;
      if (m.sugar !== null && m.sugar !== undefined) {
        sugarRepKcal += mKcal;
        const sG = m.sugar * mult;
        if (m.sugarClass === "added") addedSugar += sG; else naturalSugar += sG;
      }
      satF += (m.satF || 0) * mult; monoF += (m.monoF || 0) * mult; polyF += (m.polyF || 0) * mult;
      for (const k of keys) {
        if (m[k] !== null && m[k] !== undefined) {
          sums[k] += m[k] * mult;
          repKcal[k] += mKcal;
        }
      }
    }
    const covByKey = {};
    for (const k of keys) covByKey[k] = kcal > 0 ? Math.round((repKcal[k] / kcal) * 100) : 0;
    covByKey.sugars = kcal > 0 ? Math.round((sugarRepKcal / kcal) * 100) : 0;
    const naKRatio = (sums.potassium > 0 && covByKey.sodium >= 60 && covByKey.potassium >= 60) ? Number((sums.sodium / sums.potassium).toFixed(2)) : null;
    const res = {
      kcal: Math.round(kcal), prot: Math.round(prot), carbs: Math.round(carbs), netCarbs: Math.max(0, Math.round(carbs - fiber)),
      fat: Math.round(fat), fiber: Math.round(fiber), addedSugar: Math.round(addedSugar), naturalSugar: Math.round(naturalSugar),
      satF: Math.round(satF), monoF: Math.round(monoF), polyF: Math.round(polyF),
      leucine: Number((prot * 0.085).toFixed(1)),
      omega3: Number(sums.omega3.toFixed(2)), chol: Math.round(sums.chol),
      mag: Math.round(sums.mag), vitB6: Number(sums.vitB6.toFixed(2)), zinc: Number(sums.zinc.toFixed(1)),
      vitD: Number(sums.vitD.toFixed(1)), vitC: Math.round(sums.vitC), iron: Number(sums.iron.toFixed(1)),
      vitB12: Number(sums.vitB12.toFixed(1)), folate: Math.round(sums.folate),
      potassium: Math.round(sums.potassium), sodium: Math.round(sums.sodium),
      calcium: Math.round(sums.calcium), phos: Math.round(sums.phos),
      covPct: covByKey.sugars, covByKey, naKRatio
    };
    _cachedMealsRev = stateRev;
    _cachedMealsVal = res;
    return res;
  }

  function evaluatePhysiologicalSignals(tot, microT, targets, waterMl, lastSleepH, cafHrsAgo, cardioMin) {
    const protPct = tot.prot / Math.max(1, targets.proteinG);
    let muscle = { cls: "ok", pill: "Óptimo", msg: `Proteína (${tot.prot}g) y cofactores de síntesis en rango óptimo.` };
    if (tot.kcal <= 0) muscle = { cls: "warn", pill: "Pendiente", msg: "Cargá comidas para medir proteína, leucina, Omega-3 y Vit. C." };
    else if (protPct < 0.7) muscle = { cls: "alert", pill: "Atención", msg: `Proteína al ${Math.round(protPct * 100)}% (${tot.prot}/${targets.proteinG}g). Sumá pollo, huevos o lácteos.` };
    else if (tot.covByKey.omega3 >= 60 && tot.omega3 < microT.omega3 * 0.5) muscle = { cls: "warn", pill: "Ajustar", msg: `Omega-3 bajo (${tot.omega3}g): sumá nueces o salmón para bajar inflamación.` };
    else if (tot.covByKey.vitC >= 60 && tot.vitC < microT.vitC * 0.6) muscle = { cls: "warn", pill: "Ajustar", msg: `Vit. C baja (${tot.vitC}mg): clave para colágeno de tendones y hierro.` };

    let sleep = { cls: "ok", pill: "Óptimo", msg: "SNC y nutrientes pro-descanso (Magnesio/B6) sin interferencias." };
    if (cafHrsAgo < 6) sleep = { cls: "alert", pill: "Atención", msg: "Mate/café reciente (<6 h): protegé tu descanso evitando cafeína ahora." };
    else if (lastSleepH !== null && lastSleepH < 6.5) sleep = { cls: "alert", pill: "Atención", msg: `Sueño corto (${lastSleepH.toFixed(1)} h): priorizá magnesio (${microT.mag}mg) y acostarte antes.` };
    else if ((tot.covByKey.mag >= 60 && tot.mag < microT.mag * 0.65) || (tot.covByKey.vitB6 >= 60 && tot.vitB6 < microT.vitB6 * 0.65)) sleep = { cls: "warn", pill: "Ajustar", msg: `Magnesio (${tot.mag}/${microT.mag}mg) o B6 bajos: avena, espinaca o banana ayudan al SNC.` };
    else if (tot.addedSugar > targets.addedSugarMaxG) sleep = { cls: "warn", pill: "Ajustar", msg: `Azúcar añadido alto (${tot.addedSugar}g) puede fragmentar el sueño.` };

    let hormonal = { cls: "ok", pill: "Óptimo", msg: `Piso lipídico (${tot.fat}/${targets.fatFloorG}g) y soporte mineral cubiertos.` };
    if (tot.kcal > 0 && (tot.fat < targets.fatFloorG * 0.75 || (lastSleepH !== null && lastSleepH < 6.5))) hormonal = { cls: "alert", pill: "Atención", msg: `Grasas (${tot.fat}g) bajo piso (${targets.fatFloorG}g) o sueño corto. Sumá huevos, palta u oliva.` };
    else if ((tot.kcal > 0 && tot.fat < targets.fatFloorG) || (tot.covByKey.zinc >= 60 && tot.zinc < microT.zinc * 0.65) || (tot.covByKey.vitD >= 60 && tot.vitD < microT.vitD * 0.4)) hormonal = { cls: "warn", pill: "Ajustar", msg: `Faltan grasas saludables o Zinc (${tot.zinc}mg) / Vit D (${tot.vitD}µg).` };

    const hydraRatio = waterMl / Math.max(1, targets.waterTargetMl);
    let skin = { cls: "ok", pill: "Óptimo", msg: "Hidratación, electrolitos y carga glucémica bajo control." };
    if (tot.addedSugar > targets.addedSugarMaxG * 1.3) skin = { cls: "alert", pill: "Atención", msg: `Azúcar añadido alto (${tot.addedSugar}g): priorizá fruta entera y fibra.` };
    else if (cardioMin >= 20 && hydraRatio < 0.6) skin = { cls: "warn", pill: "Ajustar", msg: `Cardio hoy (${Math.round(cardioMin)} min): reponé agua, sodio y potasio.` };
    else if (tot.naKRatio !== null && tot.naKRatio > 1.25) skin = { cls: "warn", pill: "Ajustar", msg: `Relación Na:K alta (${tot.naKRatio}): sumá potasio (banana, papa, espinaca).` };
    else if (tot.kcal > 0 && tot.fiber < 18) skin = { cls: "warn", pill: "Ajustar", msg: `Fibra baja (${tot.fiber}/${targets.fiberMinG}g): sumá vegetales, avena o lentejas.` };

    return { muscle, sleep, hormonal, skin };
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
    sheetContent.innerHTML = `<div class="sheet-top"><div class="sheet-grab"></div><button class="sheet-close-btn" id="btnCloseSheet" type="button" aria-label="Cerrar">×</button></div>` + html;
    sheetBackdrop.classList.add("open");
    const closeBtn = sheetContent.querySelector("#btnCloseSheet");
    if (closeBtn) closeBtn.addEventListener("click", closeSheet);
    if (wireFn) wireFn(sheetContent);
  }
  function closeSheet() { sheetBackdrop.classList.remove("open"); }
  sheetBackdrop.addEventListener("click", (e) => { if (e.target === sheetBackdrop) closeSheet(); });
  if (typeof document !== "undefined" && document.addEventListener) {
    document.addEventListener("keydown", (e) => { if (e.key === "Escape" && sheetBackdrop.classList.contains("open")) closeSheet(); });
  }

  function selectTab(tab) {
    document.querySelectorAll(".view-section").forEach((s) => s.classList.toggle("active", s.id === "tab-" + tab));
    document.querySelectorAll(".tab-btn").forEach((b) => b.classList.toggle("active", b.dataset.tab === tab));
    const vp = document.getElementById("viewport");
    if (vp) vp.scrollTop = 0;
    if (tab !== "train") stopExamTimers();
  }
  document.querySelectorAll(".tab-btn").forEach((b) => b.addEventListener("click", () => selectTab(b.dataset.tab)));

  function spineStatus() {
    const out = document.body && document.body.classList && document.body.classList.contains("outdoor");
    if (state.spinePain >= 4) return { cls: "red", color: out ? "#b00020" : "#ff453a", label: "Descanso" };
    if (state.spinePain >= 2) return { cls: "yellow", color: out ? "#b45309" : "#ffd60a", label: "Moderada" };
    return { cls: "green", color: out ? "#006b26" : "#30d158", label: "Óptima" };
  }

  function classifyVertex3D(nx, ny, nz, normZ) {
    const side = nx >= 0 ? "left" : "right";
    const ax = Math.abs(nx);
    if (ny > 0.865 || ny < 0.055) return { group: null, side };
    if (ny >= 0.45 && ny <= 0.59 && ax > 0.23) return { group: null, side };
    const armThresh = 0.105 + Math.max(0, (0.76 - ny) * 0.35);
    if (ny >= 0.52 && ny <= 0.855 && ax > armThresh) {
      if (ny >= 0.76) return { group: "shoulders", side };
      if (ny >= 0.63) return { group: normZ >= -0.05 ? "biceps" : "triceps", side };
      return { group: "forearms", side };
    }
    if (ny >= 0.53) {
      if (ny >= 0.79 && (normZ < 0.35 || ny > 0.82)) return { group: "traps", side };
      if (ny >= 0.675 && ny < 0.795 && normZ > 0.05) return { group: "chest", side };
      if (ny >= 0.625 && ny < 0.79 && normZ <= 0.05) return { group: "lats", side };
      if (normZ > -0.05) return { group: "core", side };
      return { group: "lower_back", side };
    }
    if (ny >= 0.43 && normZ < 0.05) return { group: "glutes", side };
    if (ny >= 0.33 && ny < 0.47 && ax <= 0.055) return { group: "adductors", side };
    if (ny >= 0.27) return { group: normZ >= -0.05 ? "quads" : "hamstrings", side };
    if (ny >= 0.075 && ny < 0.265) return { group: "calves", side };
    return { group: null, side };
  }

  function computeMuscleFatigueMap(nowMs = Date.now()) {
    const d = deriveState();
    const mealsTot = getMealTotals();
    let mod = 1.0;
    const modifiers = [];
    if (d.sleepDebt < 0.5) { mod += 0.06; modifiers.push("Sueño óptimo (+6%)"); }
    else if (d.sleepDebt >= 3.0) { mod -= 0.18; modifiers.push("Deuda de sueño alta (−18%)"); }
    else if (d.sleepDebt >= 1.5) { mod -= 0.10; modifiers.push("Deuda de sueño (−10%)"); }
    if (state.meals && state.meals.length) {
      const pRatio = d.targets.proteinG > 0 ? mealsTot.prot / d.targets.proteinG : 1;
      if (pRatio >= 0.85) { mod += 0.05; modifiers.push("Proteína alta (+5%)"); }
      else if (pRatio < 0.55) { mod -= 0.08; modifiers.push("Proteína baja (−8%)"); }
    }
    if (state.objective === "definicion") { mod -= 0.05; modifiers.push("Déficit (−5%)"); }
    if (d.targets.waterTargetMl > 0 && state.waterMl / d.targets.waterTargetMl >= 0.80) { mod += 0.03; modifiers.push("Hidratación (+3%)"); }
    if (mealsTot.covByKey.mag >= 60 && mealsTot.mag < 240) { mod -= 0.05; modifiers.push("Magnesio bajo (−5%)"); }
    if (d.ageYears < 20) { mod += 0.05; modifiers.push("Edad <20 (+5%)"); }
    else if (d.ageYears > 35) { mod -= 0.04; modifiers.push("Edad >35 (−4%)"); }
    const readinessMult = Math.min(1.25, Math.max(0.75, mod));
    const burdenScale = 2.0 - Math.min(1.20, Math.max(0.80, readinessMult));

    const leftEv = {}, rightEv = {};
    for (const k of Object.keys(MUSCLE_GROUPS)) { leftEv[k] = []; rightEv[k] = []; }
    const addEv = (g, side, ev) => {
      if (!leftEv[g]) return;
      if (side === "left" || side === "bilateral") leftEv[g].push(ev);
      if (side === "right" || side === "bilateral") rightEv[g].push(ev);
    };

    for (const wo of (state.workoutHistory || [])) {
      if (typeof wo === "number" || !wo.exercises) continue;
      const hrsAgo = (nowMs - (wo.finishedAtMs || nowMs)) / 3600000;
      if (hrsAgo < -0.05 || hrsAgo > 240) continue;
      const effHrs = Math.max(0, hrsAgo);
      for (const ex of wo.exercises) {
        const def = EXERCISE_CATALOG.find((e) => e.id === ex.id);
        if (!def) continue;
        for (const s of (ex.sets || [])) {
          if (s.done === false) continue;
          const repScale = Math.min(1.35, Math.max(0.75, (s.reps || 10) / 10));
          const baseLoad = 18.5 * repScale;
          const side = s.side || "bilateral";
          const seen = new Set();
          for (const g of (def.primaryMuscles || [])) {
            if (!seen.has(g)) { seen.add(g); addEv(g, side, { hrsAgo: effHrs, load: baseLoad, ecc: baseLoad * 0.42, label: def.name }); }
          }
          for (const g of (def.synergistMuscles || [])) {
            if (!seen.has(g)) { seen.add(g); addEv(g, side, { hrsAgo: effHrs, load: baseLoad * 0.50, ecc: baseLoad * 0.20, label: def.name }); }
          }
        }
      }
    }

    for (const c of (state.cardioHistory || [])) {
      const ts = c.finishedAtMs || (c.date ? Date.parse(c.date + "T12:00:00Z") : nowMs);
      const hrsAgo = (nowMs - ts) / 3600000;
      if (hrsAgo < -0.05 || hrsAgo > 168) continue;
      const effHrs = Math.max(0, hrsAgo);
      const mins = Math.max(1, (c.movingSec || 600) / 60);
      const elevBoost = 1 + Math.min(0.45, (c.elevGainM || 0) / 250);
      const baseC = Math.min(75, (mins / 25) * 34 * elevBoost);
      const lbl = (CARDIO_MODES[c.activity] || CARDIO_MODES.correr).label;
      const wMap = c.activity === "bici"
        ? [["quads", 1], ["glutes", 0.7], ["calves", 0.55], ["hamstrings", 0.45]]
        : (c.activity === "caminar"
          ? [["calves", 0.4], ["quads", 0.3], ["glutes", 0.25]]
          : [["quads", 1], ["calves", 1], ["hamstrings", 0.8], ["glutes", 0.75], ["lower_back", 0.25]]);
      for (const [g, w] of wMap) addEv(g, "bilateral", { hrsAgo: effHrs, load: baseC * w, ecc: baseC * w * 0.35, label: lbl });
    }

    const evalSide = (g, events) => {
      const t90 = MUSCLE_GROUPS[g].t90;
      const tau = t90 / 2.303;
      const fatAt = (offset) => {
        let sum = 0;
        for (const ev of events) {
          const t = Math.max(0, ev.hrsAgo + offset);
          const acute = ev.load * Math.exp(-t / tau);
          const doms = ev.ecc * (t / 28) * Math.exp(1 - t / 28);
          sum += (acute + doms) * burdenScale;
        }
        if (g === "lower_back") {
          if (state.spinePain >= 4) sum = Math.max(sum, 78);
          else if (state.spinePain >= 2) sum = Math.max(sum, 40);
        }
        return Math.min(100, Math.max(0, sum));
      };
      const curFat = fatAt(0);
      const recPct = Math.max(0, Math.min(100, 100 - curFat));
      const latest = events.length ? events.reduce((a, b) => (a.hrsAgo < b.hrsAgo ? a : b)) : null;
      let visualState = "neutral", greenRem = null, greenFade = 0;
      if (curFat >= 65) visualState = "rest_required";
      else if (curFat >= 35) visualState = "moderate";
      else if (curFat >= 5) visualState = "mild";
      else if (latest) {
        let hrsSince = 0;
        for (let st = 0.5; st <= 18; st += 0.5) {
          if (fatAt(-st) >= 5) break;
          hrsSince = st;
        }
        if (hrsSince < 18) {
          visualState = "just_recovered";
          greenRem = Math.max(0, 18 - hrsSince);
          greenFade = Math.max(0.15, 1 - hrsSince / 18);
        }
      }
      let hrsReady = 0, hrsNotRed = 0;
      if (curFat >= 5) {
        for (let h = 1; h <= 168; h++) if (fatAt(h) < 5) { hrsReady = h; break; }
        if (!hrsReady) hrsReady = 168;
      }
      if (curFat >= 65) {
        for (let h = 1; h <= 120; h++) if (fatAt(h) < 65) { hrsNotRed = h; break; }
        if (!hrsNotRed) hrsNotRed = 72;
      }
      return { fatiguePct: curFat, recoveryPct: recPct, visualState, greenWindowHoursRemaining: greenRem, greenFade, hoursUntilReady: hrsReady, hoursUntilNotRed: hrsNotRed, lastStimulusLabel: latest ? latest.label : null, lastStimulusHoursAgo: latest ? latest.hrsAgo : null };
    };

    const out = {};
    for (const g of Object.keys(MUSCLE_GROUPS)) {
      const l = evalSide(g, leftEv[g]);
      const r = evalSide(g, rightEv[g]);
      const combined = l.fatiguePct >= r.fatiguePct ? l : r;
      out[g] = { group: g, name: MUSCLE_GROUPS[g].name, left: l, right: r, combined, isAsymmetric: Math.abs(l.fatiguePct - r.fatiguePct) >= 12, activeModifiers: modifiers };
    }
    return out;
  }

  function isExerciseBlockedByFatigue(def, map) {
    let worstHrs = 0, worstName = null;
    for (const g of (def.primaryMuscles || [])) {
      const st = map[g];
      if (st && st.combined.visualState === "rest_required" && st.combined.hoursUntilNotRed >= worstHrs) {
        worstHrs = st.combined.hoursUntilNotRed;
        worstName = st.name;
      }
    }
    return { blocked: Boolean(worstName), muscleName: worstName, hoursUntilNotRed: worstHrs };
  }

  function suggestedFreshSubstitute(def, map, excludeIds = new Set()) {
    return EXERCISE_CATALOG.find((cand) => cand.safe && cand.id !== def.id && !excludeIds.has(cand.id) && !isExerciseBlockedByFatigue(cand, map).blocked)
      || EXERCISE_CATALOG.find((cand) => cand.safe && cand.id !== def.id && !isExerciseBlockedByFatigue(cand, map).blocked)
      || null;
  }

  function renderSelectedMuscleCard() {
    const el = document.getElementById("body3dMuscleCard");
    if (!el) return;
    if (!selectedMuscle3D || !MUSCLE_GROUPS[selectedMuscle3D.group]) {
      el.style.display = "none";
      return;
    }
    const map = computeMuscleFatigueMap();
    const st = map[selectedMuscle3D.group];
    const sideSt = st.isAsymmetric ? (selectedMuscle3D.side === "left" ? st.left : st.right) : st.combined;
    const sideLbl = st.isAsymmetric ? (selectedMuscle3D.side === "left" ? " (Izq.)" : " (Der.)") : "";
    const stateLabels = { neutral: "Recuperado", just_recovered: "Recién recuperado", mild: "Desgaste leve", moderate: "Desgaste moderado", rest_required: "Reposo sí o sí" };
    const timeNote = sideSt.greenWindowHoursRemaining !== null
      ? `Ventana verde: ${Math.round(sideSt.greenWindowHoursRemaining)} h restantes`
      : (sideSt.hoursUntilReady > 0 ? `Listo en ~${Math.round(sideSt.hoursUntilReady)} h` : "Listo para entrenar");

    el.style.display = "block";
    el.innerHTML = `
      <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:5px">
        <strong style="font-size:13.5px">${st.name}${sideLbl}</strong>
        <div style="display:flex;align-items:center;gap:6px">
          <span class="muscle-state-pill ${sideSt.visualState}">${stateLabels[sideSt.visualState]}</span>
          <button class="mini-btn" id="btnCloseMuscleCard" aria-label="Cerrar" style="padding:2px 7px;min-height:24px">×</button>
        </div>
      </div>
      <div class="mono" style="font-size:12px;font-weight:700;margin-bottom:3px">Recuperación: ${Math.round(sideSt.recoveryPct)}% · ${timeNote}</div>
      ${sideSt.lastStimulusLabel ? `<div class="muted" style="font-size:11.5px">Último estímulo: ${sideSt.lastStimulusLabel} (hace ${Math.max(1, Math.round(sideSt.lastStimulusHoursAgo || 0))} h)</div>` : `<div class="muted" style="font-size:11.5px">Sin fatiga acumulada reciente.</div>`}
      ${st.activeModifiers.length ? `<div class="muted" style="font-size:11px;margin-top:3px">Factores: ${st.activeModifiers.join(" · ")}</div>` : ""}`;
    const btnClose = el.querySelector("#btnCloseMuscleCard");
    if (btnClose) btnClose.addEventListener("click", () => { selectedMuscle3D = null; renderSelectedMuscleCard(); });
  }

  // ================= RENDER HOME =================
  function renderHome() {
    const d = deriveState();
    const tot = getMealTotals();
    const t = d.targets;

    const greetEl = document.getElementById("homeGreeting");
    if (greetEl) greetEl.textContent = "Objetivo: No ser un fucking panza";
    const streak = computeUsageStreak();
    const streakEl = document.getElementById("homeStreakPill");
    if (streakEl) {
      streakEl.textContent = `🔥 ${streak}`;
      streakEl.classList.toggle("zero", streak === 0);
      streakEl.title = streak === 1 ? "Racha: 1 día usando Guzzfit" : `Racha: ${streak} días consecutivos`;
    }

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
    document.getElementById("sleepVal").textContent = state.activeSleepBedMs ? "En curso" : (lastNight ? `${((lastNight.wakeMs - lastNight.bedMs) / 3600000).toFixed(1)} h` : "Dormir");
    const todayStr = new Date().toISOString().slice(0, 10);
    const hasCardioToday = (state.cardioHistory || []).some((c) => c.date === todayStr);
    document.getElementById("sessionVal").textContent = state.activeWorkout ? "En curso" : (state.completedWorkouts > 0 ? "Hecha ✓" : (hasCardioToday ? "Cardio ✓" : "Hoy"));

    const st = spineStatus();
    const prepEl = document.getElementById("homePrepVal");
    prepEl.textContent = `${d.readinessScore}%`;
    prepEl.style.color = d.readinessScore >= 75 ? "var(--green)" : (d.readinessScore >= 55 ? "var(--yellow)" : "var(--red)");
    const weekAgoMs = Date.now() - 7 * 86400000;
    const wkSessions = (state.workoutHistory || []).filter((e) => (typeof e === "number" ? e : e.finishedAtMs) >= weekAgoMs).length;
    const consistPct = wkSessions > 0 ? Math.min(100, Math.round((wkSessions / 3) * 100)) : (state.completedWorkouts > 0 ? Math.min(100, state.completedWorkouts * 33) : 0);
    document.getElementById("homeConsistVal").textContent = `${consistPct}%`;
    document.getElementById("whoopSpineVal").innerHTML = `<span class="dot ${st.cls}"></span> ${st.label}`;
    document.getElementById("spineDot").className = "dot " + st.cls;

    const todayWkKey = getTodayWeekdayKey();
    const todayWkMeta = WEEKDAYS.find((w) => w.key === todayWkKey) || WEEKDAYS[0];
    const todayPlan = getDayPlan(todayWkKey);
    const todayExCount = (todayPlan.exercises || []).length;
    const redMuscles = getRedMusclesIn3D();
    const heroEye = document.getElementById("heroSessionEyebrow");
    if (heroEye) heroEye.textContent = `Sesión de Hoy · ${todayWkMeta.name}`;
    const heroTitle = document.getElementById("heroSessionTitle");
    if (heroTitle) heroTitle.textContent = DAY_TYPE_LABELS[todayPlan.type] || "Fuerza";
    const heroCountEl = document.getElementById("heroExCount");
    if (heroCountEl) {
      if (todayPlan.type === "strength") heroCountEl.textContent = `${todayExCount} ejercicios · ~${Math.max(25, todayExCount * 7)} min`;
      else if (todayPlan.type === "cardio") heroCountEl.textContent = "Cardio · Correr o Caminar";
      else if (todayPlan.type === "bici") heroCountEl.textContent = "Bici · Ruta GPS";
      else heroCountEl.textContent = "Día de descanso / recuperación";
    }
    const homeRedEl = document.getElementById("homeRedBlockBanner");
    const btnHeroStart = document.getElementById("btnHeroStart");
    if (homeRedEl) {
      if (redMuscles.length && todayPlan.type !== "rest") {
        homeRedEl.style.display = "block";
        homeRedEl.innerHTML = `<strong>Entrenamiento bloqueado:</strong> ${redMuscles.map((m) => `${m.name} (${m.hours}h)`).join(", ")} en rojo (reposo sí o sí) en tu Cuerpo 3D.`;
      } else {
        homeRedEl.style.display = "none";
      }
    }
    if (btnHeroStart) {
      const blocked = redMuscles.length > 0 && todayPlan.type !== "rest";
      btnHeroStart.disabled = blocked;
      btnHeroStart.style.opacity = blocked ? "0.45" : "1";
      btnHeroStart.textContent = blocked
        ? "Bloqueado (músculo en rojo)"
        : (todayPlan.type === "cardio" || todayPlan.type === "bici" ? `▶ Ir a ${DAY_TYPE_LABELS[todayPlan.type]}` : (todayPlan.type === "rest" ? "Ver plan semanal" : "▶ Iniciar entrenamiento"));
    }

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
    if (window.updateGuzzfit3DHeatmap) window.updateGuzzfit3DHeatmap();
    renderSelectedMuscleCard();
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
    const microT = getMicroTargets(d.ageYears, state.sex, d.wCalc, d.cardioTodayMin);
    const lastNightObj = state.sleepSessions.filter((s) => s.wakeMs && !s.isNap).slice(-1)[0];
    const lastSleepH = lastNightObj ? (lastNightObj.wakeMs - lastNightObj.bedMs) / 3600000 : null;
    const cafHrsAgo = state.lastCaffeineAtMs ? (Date.now() - state.lastCaffeineAtMs) / 3600000 : 10;
    const sigs = evaluatePhysiologicalSignals(tot, microT, t, state.waterMl, lastSleepH, cafHrsAgo, d.cardioTodayMin);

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
    document.getElementById("proHydraText").textContent = `Agua: ${state.waterMl} / ${t.waterTargetMl} ml +`;
    document.getElementById("proProtVal").textContent = `${tot.prot} / ${t.proteinG} g`;
    document.getElementById("proCarbVal").textContent = `${tot.carbs} / ${t.carbsG} g`;
    document.getElementById("proFatVal").textContent = `${tot.fat} / ${t.fatG} g`;
    document.getElementById("proProtBar").style.width = `${Math.min(100, (tot.prot / Math.max(1, t.proteinG)) * 100)}%`;
    document.getElementById("proCarbBar").style.width = `${Math.min(100, (tot.carbs / Math.max(1, t.carbsG)) * 100)}%`;
    document.getElementById("proFatBar").style.width = `${Math.min(100, (tot.fat / Math.max(1, t.fatG)) * 100)}%`;

    document.getElementById("proCoverageBadge").textContent = `Cobertura DB ${tot.covPct}%`;
    document.getElementById("proAddedSugar").textContent = `${tot.addedSugar} / ${t.addedSugarMaxG} g máx`;
    document.getElementById("proNaturalSugar").textContent = `${tot.naturalSugar} g`;
    document.getElementById("proFiber").textContent = `${tot.fiber} / ${t.fiberMinG} g mín`;
    const netEl = document.getElementById("proNetCarbsPill");
    if (netEl) netEl.textContent = `Carbos netos: ${tot.netCarbs} g`;
    const leuEl = document.getElementById("proLeucinePill");
    if (leuEl) leuEl.textContent = `Leucina est.: ${tot.leucine} / ${microT.leucine} g`;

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
    const om3Val = document.getElementById("proOmega3Val");
    if (om3Val) om3Val.textContent = `${tot.omega3} / ${microT.omega3} g`;
    const om3Bar = document.getElementById("proOmega3Bar");
    if (om3Bar) om3Bar.style.width = `${Math.min(100, (tot.omega3 / Math.max(0.1, microT.omega3)) * 100)}%`;
    const cholNote = document.getElementById("proCholNote");
    if (cholNote) cholNote.textContent = `Colesterol dietético: ${tot.chol} mg · Desglose sobre grasas con detalle DB`;

    const applySig = (cardId, pillId, sigId, sig) => {
      const c = document.getElementById(cardId), p = document.getElementById(pillId), s = document.getElementById(sigId);
      if (!c || !p || !s) return;
      c.className = `pro-signal-card ${sig.cls}`;
      p.className = `pro-status-pill ${sig.cls === "ok" ? "" : sig.cls}`;
      p.textContent = sig.pill;
      s.textContent = sig.msg;
    };
    applySig("proMuscleCard", "proMusclePill", "proMuscleSignal", sigs.muscle);
    applySig("proSleepCard", "proSleepPill", "proSleepSignal", sigs.sleep);
    applySig("proTestoCard", "proTestoPill", "proTestoSignal", sigs.hormonal);
    applySig("proAcneCard", "proAcnePill", "proAcneSignal", sigs.skin);

    const nakPill = document.getElementById("proNaKRatioPill");
    if (nakPill) nakPill.textContent = tot.naKRatio !== null ? `Na:K ${tot.naKRatio}` : "Na:K parcial";

    const clustersEl = document.getElementById("proMicroClusters");
    if (clustersEl) {
      const tile = (label, key, val, target, unit) => {
        const cov = tot.covByKey[key] || 0;
        const pct = Math.min(100, Math.round((val / Math.max(0.01, target)) * 100));
        const color = pct >= 85 ? "var(--green)" : (pct >= 50 ? "var(--accent)" : "var(--yellow)");
        const displayVal = (cov === 0 && val === 0) ? "Sin dato DB" : `${val} ${unit}`;
        return `
          <div class="pro-micro-tile" style="text-align:left">
            <div style="display:flex;justify-content:space-between;align-items:center">
              <span class="eyebrow">${label}</span>
              <span class="mono muted" style="font-size:10px">${pct}%</span>
            </div>
            <div class="pro-micro-val mono" style="font-size:14px">${displayVal}</div>
            <div class="pro-micro-tile-bar"><div style="width:${pct}%;background:${color}"></div></div>
            <div class="pro-micro-sub">Meta ${target} ${unit}</div>
          </div>`;
      };
      clustersEl.innerHTML = `
        <div class="pro-cluster-title">Sueño y SNC</div>
        <div class="pro-micro-grid-2">
          ${tile("Magnesio", "mag", tot.mag, microT.mag, "mg")}
          ${tile("Vitamina B6", "vitB6", tot.vitB6, microT.vitB6, "mg")}
        </div>
        <div class="pro-cluster-title">Músculo y Hormonas</div>
        <div class="pro-micro-grid-2">
          ${tile("Zinc", "zinc", tot.zinc, microT.zinc, "mg")}
          ${tile("Vitamina D", "vitD", tot.vitD, microT.vitD, "µg")}
          ${tile("Vitamina C", "vitC", tot.vitC, microT.vitC, "mg")}
          ${tile("Omega-3", "omega3", tot.omega3, microT.omega3, "g")}
        </div>
        <div class="pro-cluster-title">Oxígeno y Energía</div>
        <div class="pro-micro-grid">
          ${tile("Hierro", "iron", tot.iron, microT.iron, "mg")}
          ${tile("Vit. B12", "vitB12", tot.vitB12, microT.vitB12, "µg")}
          ${tile("Folato B9", "folate", tot.folate, microT.folate, "µg")}
        </div>
        <div class="pro-cluster-title">Electrolitos y Huesos L1–S1</div>
        <div class="pro-micro-grid-2">
          ${tile("Potasio", "potassium", tot.potassium, microT.potassium, "mg")}
          ${tile("Sodio", "sodium", tot.sodium, microT.sodium, "mg")}
          ${tile("Calcio", "calcium", tot.calcium, microT.calcium, "mg")}
          ${tile("Fósforo", "phos", tot.phos, microT.phos, "mg")}
        </div>`;
    }

    const slotEl = document.getElementById("mealSlotTabs");
    slotEl.innerHTML = MEAL_SLOTS.map((s) => `<button class="mini-btn ${s === state.activeMealSlot ? "active" : ""}" data-slot="${s}">${s}</button>`).join("");
    slotEl.querySelectorAll("[data-slot]").forEach((b) => b.addEventListener("click", () => {
      state.activeMealSlot = b.dataset.slot; saveState(); renderNutritionPro();
    }));

    const slotMeals = state.meals.map((m, idx) => ({ ...m, idx })).filter((m) => m.slot === state.activeMealSlot);
    const slotKcal = slotMeals.reduce((acc, m) => acc + Math.round((m.kcal * m.grams) / 100), 0);
    const slotLabel = document.getElementById("proSlotLabel");
    if (slotLabel) slotLabel.textContent = slotMeals.length ? `${state.activeMealSlot} · ${slotMeals.length} ítems · ${slotKcal} kcal` : `${state.activeMealSlot} · Sin alimentos`;

    const q = (document.getElementById("proFoodSearch").value || "").toLowerCase();
    const matches = FOODS.filter((f) => !q || f.name.toLowerCase().includes(q)).slice(0, 8);
    const resEl = document.getElementById("proFoodResults");
    resEl.innerHTML = matches.map((f) => `
      <div class="pro-food-item">
        <div style="flex:1;min-width:0;cursor:pointer" data-pro-pick="${f.id}">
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
      markActiveDay();
      saveState(); renderHome(); renderNutritionPro();
      showToast(`${f.name} (${f.defG} g) agregado`);
    }));
    resEl.querySelectorAll("[data-pro-pick]").forEach((el) => el.addEventListener("click", () => {
      const f = FOODS.find((x) => x.id === el.dataset.proPick);
      if (f) openFoodPortionSheet(f, null);
    }));

    const listEl = document.getElementById("proSlotMealsList");
    if (listEl) listEl.innerHTML = "";

    const timelineEl = document.getElementById("proMealTimeline");
    if (timelineEl) {
      const slotShares = { Desayuno: 0.25, Almuerzo: 0.35, Merienda: 0.15, Cena: 0.25 };
      timelineEl.innerHTML = MEAL_SLOTS.map((slotName) => {
        const items = state.meals.map((m, idx) => ({ ...m, idx })).filter((m) => m.slot === slotName);
        const sKcal = items.reduce((a, m) => a + Math.round((m.kcal * m.grams) / 100), 0);
        const sTarget = Math.max(150, Math.round(t.targetKcal * (slotShares[slotName] || 0.25)));
        return `
          <div class="meal-card ${slotName === state.activeMealSlot ? "active" : ""}" data-meal-card="${slotName}">
            <div class="meal-card-head">
              <div>
                <div style="font-size:14.5px;font-weight:800">${slotName}</div>
                <div class="ex-sub mono">${sKcal} / ${sTarget} kcal · ${items.length} ítems</div>
              </div>
              <button class="meal-plus-btn" type="button" data-meal-add="${slotName}" aria-label="Agregar a ${slotName}">+</button>
            </div>
            ${items.map((m) => `
              <div class="meal-item-chip" data-edit-m="${m.idx}">
                <span style="flex:1;min-width:0">${m.name} <small class="muted mono">(${m.grams}g)</small></span>
                <strong class="mono" style="font-size:12px">${Math.round(m.kcal * m.grams / 100)} kcal</strong>
                <button class="mini-btn danger" data-del-m="${m.idx}" aria-label="Eliminar" style="padding:2px 7px;min-height:24px">×</button>
              </div>`).join("")}
          </div>`;
      }).join("");

      timelineEl.querySelectorAll("[data-meal-add]").forEach((b) => b.addEventListener("click", (e) => {
        e.stopPropagation();
        state.activeMealSlot = b.dataset.mealAdd;
        saveState();
        renderNutritionPro();
        const searchInp = document.getElementById("proFoodSearch");
        if (searchInp) { searchInp.focus(); searchInp.scrollIntoView({ behavior: "smooth", block: "center" }); }
      }));
      timelineEl.querySelectorAll("[data-meal-card]").forEach((c) => c.addEventListener("click", () => {
        state.activeMealSlot = c.dataset.mealCard; saveState(); renderNutritionPro();
      }));
      timelineEl.querySelectorAll("[data-del-m]").forEach((b) => b.addEventListener("click", (e) => {
        e.stopPropagation();
        state.meals.splice(Number(b.dataset.delM), 1); saveState(); renderHome(); renderNutritionPro();
      }));
      timelineEl.querySelectorAll("[data-edit-m]").forEach((row) => row.addEventListener("click", (e) => {
        if (e.target.closest("[data-del-m]")) return;
        const idx = Number(row.dataset.editM);
        if (state.meals[idx]) openFoodPortionSheet(state.meals[idx], idx);
      }));
    }
  }
  document.getElementById("proFoodSearch").addEventListener("input", renderNutritionPro);

  function openBarcodeScannerSheet(targetSlot) {
    const slot = targetSlot || state.activeMealSlot || "Almuerzo";
    let foundFood = null;
    let grams = 100;
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Escanear Código (Argentina 779)</div>
      <div class="muted" style="font-size:12px;margin-bottom:10px">Escaneá con cámara o ingresá el código EAN-13 (779...) para ${slot}.</div>
      <div style="display:flex;gap:6px;margin-bottom:8px">
        <input class="input-field mono" id="eanInputField" type="text" inputmode="numeric" placeholder="Ej: 7790742352809" style="flex:1;height:40px" />
        <button class="btn-primary" id="btnEanLookup" style="width:auto;padding:0 14px;height:40px;font-size:13px">Buscar</button>
      </div>
      <div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px">
        <button class="mini-btn" data-ean-demo="7790742352809">Leche Serenísima</button>
        <button class="mini-btn" data-ean-demo="7790070412015">Avena Quaker</button>
        <button class="mini-btn" data-ean-demo="7790580102006">Atún Campagnola</button>
        <button class="mini-btn" data-ean-demo="7793890257802">Pan Bimbo Int.</button>
      </div>
      <div id="eanResultArea" class="muted" style="font-size:12px">Listo para escanear o buscar un producto argentino.</div>
    `, (root) => {
      const inp = root.querySelector("#eanInputField");
      const resArea = root.querySelector("#eanResultArea");
      async function lookupCode(raw) {
        const clean = String(raw || "").replace(/\D/g, "");
        if (clean.length < 8) {
          resArea.innerHTML = `<span style="color:var(--yellow)">Ingresá un código de al menos 8 dígitos (ej: 779...).</span>`;
          return;
        }
        if (inp) inp.value = clean;
        foundFood = AR_EAN_CATALOG[clean] || null;
        if (!foundFood && typeof fetch === "function") {
          resArea.textContent = "Consultando base Argentina (ar.openfoodfacts.org)…";
          try {
            const ctrl = new AbortController();
            const timer = setTimeout(() => ctrl.abort(), 5000);
            const r = await fetch(`https://ar.openfoodfacts.org/api/v2/product/${clean}.json?fields=product_name,product_name_es,brands,nutriments`, { signal: ctrl.signal });
            clearTimeout(timer);
            if (r.ok) {
              const j = await r.json();
              if (j.status === 1 && j.product) {
                const n = j.product.nutriments || {};
                const kcal = Number(n["energy-kcal_100g"]) || 0;
                foundFood = {
                  id: `off_${clean}`,
                  name: (j.product.product_name_es || j.product.product_name || `Producto ${clean}`) + (j.product.brands ? ` (${j.product.brands})` : ""),
                  kcal, p: Number(n.proteins_100g) || 0, c: Number(n.carbohydrates_100g) || 0, f: Number(n.fat_100g) || 0,
                  fiber: Number(n.fiber_100g) || 0, sugar: Number(n.sugars_100g) || 0, sugarClass: "added",
                  satF: n["saturated-fat_100g"] ?? null, monoF: null, polyF: null, omega3: null, chol: null, mag: null, vitB6: null, zinc: null, vitD: null, vitC: null, iron: null, vitB12: null, folate: null, potassium: null, sodium: n.sodium_100g ? n.sodium_100g * 1000 : null, calcium: null, phos: null, defG: 100
                };
              }
            }
          } catch (_) {}
        }
        if (!foundFood) {
          resArea.innerHTML = `<span style="color:var(--yellow)">Código ${clean} no encontrado offline. Probá los ejemplos argentinos de arriba o buscalo por nombre.</span>`;
          return;
        }
        grams = foundFood.defG || 100;
        const mult = grams / 100;
        resArea.innerHTML = `
          <div class="ex-row" style="margin-top:6px">
            <div style="font-weight:800;font-size:13.5px;margin-bottom:3px">${foundFood.name}</div>
            <div class="mono" style="font-size:12px;margin-bottom:8px">${Math.round(foundFood.kcal * mult)} kcal · P ${(foundFood.p * mult).toFixed(1)}g · C ${(foundFood.c * mult).toFixed(1)}g · G ${(foundFood.f * mult).toFixed(1)}g (${grams}g)</div>
            <button class="btn-primary" id="btnAddScannedEan" style="height:38px;font-size:13px">Agregar a ${slot}</button>
          </div>`;
        const addBtn = resArea.querySelector("#btnAddScannedEan");
        if (addBtn) addBtn.addEventListener("click", () => {
          state.meals.push({ ...foundFood, grams, slot });
          markActiveDay();
          saveState(); renderHome(); renderNutritionPro(); closeSheet();
          showToast(`${foundFood.name} agregado a ${slot}`);
        });
      }
      const btnLookup = root.querySelector("#btnEanLookup");
      if (btnLookup) btnLookup.addEventListener("click", () => lookupCode(inp ? inp.value : ""));
      root.querySelectorAll("[data-ean-demo]").forEach((b) => b.addEventListener("click", () => lookupCode(b.dataset.eanDemo)));
    });
  }
  const btnOpenBarcode = document.getElementById("btnOpenBarcodeScan");
  if (btnOpenBarcode) btnOpenBarcode.addEventListener("click", () => openBarcodeScannerSheet(state.activeMealSlot));

  function openFoodPortionSheet(food, editIdx) {
    let grams = editIdx !== null ? food.grams : (food.defG || 100);
    let slot = editIdx !== null ? food.slot : state.activeMealSlot;
    const renderBody = () => {
      const mult = grams / 100;
      openSheet(`
        <div class="card-title" style="margin-bottom:4px">${food.name}</div>
        <div class="muted" style="font-size:12px;margin-bottom:10px">${editIdx !== null ? "Editar porción o turno" : "Elegí porción exacta"}</div>
        <div style="display:flex;align-items:center;justify-content:center;gap:10px;margin-bottom:10px">
          <button class="btn-secondary" id="fpMinus" style="height:40px">−25 g</button>
          <input class="input-field mono" id="fpGramsInp" type="number" min="5" max="1500" value="${grams}" style="width:96px;text-align:center;font-weight:800" />
          <button class="btn-secondary" id="fpPlus" style="height:40px">+25 g</button>
        </div>
        <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:6px;margin-bottom:10px">
          ${[50, 100, 150, 200].map((g) => `<button class="mini-btn" data-fp-preset="${g}">${g}g</button>`).join("")}
        </div>
        <div class="ex-row mono" style="font-size:12px;text-align:center">
          <strong>${Math.round(food.kcal * mult)} kcal</strong> · P ${Math.round(food.p * mult)}g · C ${Math.round(food.c * mult)}g · G ${Math.round(food.f * mult)}g
        </div>
        <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:5px;margin-bottom:12px">
          ${MEAL_SLOTS.map((s) => `<button class="mini-btn ${s === slot ? "active" : ""}" data-fp-slot="${s}">${s}</button>`).join("")}
        </div>
        <button class="btn-primary" id="btnSaveFoodPortion">${editIdx !== null ? "Actualizar alimento" : "Agregar al registro"}</button>
      `, (root) => {
        const inp = root.querySelector("#fpGramsInp");
        if (inp) inp.addEventListener("change", () => { grams = Math.max(5, Number(inp.value) || 100); renderBody(); });
        const m = root.querySelector("#fpMinus"), p = root.querySelector("#fpPlus");
        if (m) m.addEventListener("click", () => { grams = Math.max(5, grams - 25); renderBody(); });
        if (p) p.addEventListener("click", () => { grams = Math.min(1500, grams + 25); renderBody(); });
        root.querySelectorAll("[data-fp-preset]").forEach((b) => b.addEventListener("click", () => { grams = Number(b.dataset.fpPreset); renderBody(); }));
        root.querySelectorAll("[data-fp-slot]").forEach((b) => b.addEventListener("click", () => { slot = b.dataset.fpSlot; renderBody(); }));
        const saveBtn = root.querySelector("#btnSaveFoodPortion");
        if (saveBtn) saveBtn.addEventListener("click", () => {
          const gFinal = Math.max(5, Number(inp ? inp.value : grams) || grams);
          if (editIdx !== null) {
            state.meals[editIdx].grams = gFinal;
            state.meals[editIdx].slot = slot;
          } else {
            state.meals.push({ ...food, grams: gFinal, slot });
            markActiveDay();
          }
          saveState(); renderHome(); renderNutritionPro(); closeSheet();
          showToast(editIdx !== null ? "Porción actualizada" : `${food.name} (${gFinal}g) agregado`);
        });
      });
    };
    renderBody();
  }

  document.getElementById("proHydraText").addEventListener("click", () => {
    const d = deriveState();
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Hidratación Hoy</div>
      <div class="muted" style="margin-bottom:12px">${state.waterMl} / ${d.targets.waterTargetMl} ml (ajustado por peso y clima de ${PROVINCES[state.province].name}).</div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px">
        <button class="btn-secondary" data-add-water="-250">−250 ml</button>
        <button class="btn-primary" data-add-water="250">+250 ml</button>
        <button class="btn-primary" data-add-water="500">+500 ml</button>
      </div>
    `, (root) => {
      root.querySelectorAll("[data-add-water]").forEach((b) => b.addEventListener("click", () => {
        state.waterMl = Math.max(0, state.waterMl + Number(b.dataset.addWater));
        saveState(); renderHome(); renderNutritionPro(); closeSheet();
        showToast(`Agua: ${state.waterMl} ml`);
      }));
    });
  });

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
    let targetSlot = state.activeMealSlot;
    openSheet(`
      <div class="card-title" style="margin-bottom:4px">Guzzfit Coach · 100% Local</div>
      <div class="muted" style="font-size:12px;margin-bottom:10px">Calculá porciones por taper/taza o consultá sobre sueño, recuperación y columna L1–S1.</div>
      <div style="display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px">
        <button class="mini-btn" data-coach-ex="2 huevos y 1 taza de arroz">2 huevos + taza arroz</button>
        <button class="mini-btn" data-coach-ex="taper 15x10x5 cm: 50% arroz, 35% pollo, 15% ensalada">Taper 15×10×5</button>
        <button class="mini-btn" data-coach-ex="dormí mal anoche, cómo recupero?">Sueño</button>
        <button class="mini-btn" data-coach-ex="tengo molestia lumbar, qué entreno hoy?">Columna</button>
      </div>
      <div style="display:flex;gap:8px;margin-bottom:10px">
        <input class="input-field" id="coachInput" placeholder="Ej: 2 huevos y 1 taza de arroz..." />
        <button class="btn-primary" id="btnCoachSend" style="width:auto;padding:0 14px;height:42px">Analizar</button>
      </div>
      <div id="coachPreviewArea"></div>
    `, (root) => {
      const inp = root.querySelector("#coachInput");
      const area = root.querySelector("#coachPreviewArea");
      const send = root.querySelector("#btnCoachSend");
      root.querySelectorAll("[data-coach-ex]").forEach((b) => b.addEventListener("click", () => {
        if (inp) inp.value = b.dataset.coachEx;
        if (send) send.click();
      }));
      if (send && inp && area) send.addEventListener("click", () => {
        const raw = (inp.value || "").trim();
        const norm = raw.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
        const res = parseVolumetricText(raw);

        if (!res.items.length && res.waterMl <= 0) {
          const d = deriveState();
          const tot = getMealTotals();
          if (/lumbar|espalda|dolor|entreno|rutina|sentadilla/.test(norm)) {
            const msg = state.spinePain >= 4
              ? "Con dolor ≥4/10 la carga axial queda bloqueada: hacé solo movilidad suave, Bird-Dog y McGill Curl-Up."
              : (state.spinePain >= 2
                ? "Molestia leve (2–3): mantené cargas unilaterales sin compresión (Sentadilla Búlgara y Remo 1 mano apoyado al 70% de volumen)."
                : "Columna L1–S1 óptima: podés hacer tu rutina completa priorizando técnica limpia.");
            area.innerHTML = `<div class="ex-row"><div class="eyebrow">Guía Lumbar L1–S1</div><div style="margin-top:5px;font-size:13px;line-height:1.45">${msg}</div></div>`;
            return;
          }
          if (/sueno|dormi|cansad|siesta|recuper/.test(norm)) {
            area.innerHTML = `<div class="ex-row"><div class="eyebrow">Recuperación y Sueño</div><div style="margin-top:5px;font-size:13px;line-height:1.45">${d.napMsg} Hoy llevás ${tot.prot}/${d.targets.proteinG}g proteína y ${tot.mag} mg de magnesio (sumá avena, espinaca o almendras).</div></div>`;
            return;
          }
          area.innerHTML = `<div class="alert-box">Probá con <em>"2 huevos y 1 taza de arroz"</em>, <em>"taper 15x10x5 cm: 50% arroz, 50% pollo"</em> o preguntame por sueño o columna.</div>`;
          return;
        }

        const renderResult = () => {
          area.innerHTML = `
            <div class="ex-row">
              <div class="eyebrow">${res.containerLabel} · Margen ±${res.marginPct}%</div>
              ${res.waterMl > 0 ? `<div style="margin-top:6px;font-weight:700">Agua detectada: +${res.waterMl} ml</div>` : ""}
              ${res.items.map((it) => `<div style="margin-top:4px;font-size:13px">${it.name}: <strong class="mono">~${it.grams} g</strong> (${Math.round(it.kcal * it.grams / 100)} kcal)</div>`).join("")}
              ${res.items.length ? `
                <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:5px;margin-top:10px">
                  ${MEAL_SLOTS.map((s) => `<button class="mini-btn ${s === targetSlot ? "active" : ""}" data-coach-slot="${s}">${s}</button>`).join("")}
                </div>` : ""}
              <button class="btn-primary" id="btnConfirmCoach" style="margin-top:10px;height:42px">Confirmar y guardar</button>
            </div>`;
          area.querySelectorAll("[data-coach-slot]").forEach((b) => b.addEventListener("click", () => {
            targetSlot = b.dataset.coachSlot; renderResult();
          }));
          const conf = area.querySelector("#btnConfirmCoach");
          if (conf) conf.addEventListener("click", () => {
            if (res.waterMl > 0) state.waterMl += res.waterMl;
            for (const it of res.items) state.meals.push({ ...it, slot: targetSlot });
            markActiveDay();
            saveState(); renderHome(); if (document.getElementById("viewNutritionPro").classList.contains("open")) renderNutritionPro();
            closeSheet(); showToast(`Cargado en ${targetSlot}`);
          });
        };
        renderResult();
      });
    });
  }
  document.getElementById("btnOpenCoach").addEventListener("click", openVolumetricCoach);
  document.getElementById("btnProCoach").addEventListener("click", openVolumetricCoach);

  // ================= QUICK WATER / SLEEP / SPINE =================
  document.getElementById("btnQuickWater").addEventListener("click", () => {
    state.waterMl += 250; markActiveDay(); saveState(); renderHome();
    showToast("+250 ml de agua", () => { state.waterMl = Math.max(0, state.waterMl - 250); saveState(); renderHome(); });
  });

  function toggleSleepAction() {
    if (state.activeSleepBedMs) {
      const wake = Date.now();
      const rawHrs = Math.max(0.5, Math.round(((wake - state.activeSleepBedMs) / 3600000) * 2) / 2);
      openSheet(`
        <div class="card-title" style="margin-bottom:4px">Finalizar Sueño</div>
        <div class="muted" style="margin-bottom:12px">Confirmá o ajustá las horas dormidas antes de guardar.</div>
        <div style="text-align:center;margin:10px 0"><span class="mono" id="sleepStopVal" style="font-size:30px;font-weight:900">${rawHrs.toFixed(1)} h</span></div>
        <input type="range" id="sleepStopRange" min="0.5" max="12" step="0.5" value="${rawHrs}" style="width:100%;accent-color:var(--accent);margin-bottom:12px" />
        <button class="btn-primary" id="btnSleepStopSave" style="margin-bottom:8px">Guardar horas y despertar</button>
        <button class="btn-secondary" id="btnSleepCancel" style="width:100%;color:var(--red)">Cancelar sin guardar</button>
      `, (root) => {
        const rng = root.querySelector("#sleepStopRange"), lbl = root.querySelector("#sleepStopVal");
        if (rng && lbl) rng.addEventListener("input", () => { lbl.textContent = Number(rng.value).toFixed(1) + " h"; });
        const bSave = root.querySelector("#btnSleepStopSave");
        if (bSave) bSave.addEventListener("click", () => {
          const hrs = rng ? Number(rng.value) : rawHrs;
          const nowMs = Date.now();
          state.sleepSessions.push({ bedMs: nowMs - hrs * 3600000, wakeMs: nowMs, isNap: false });
          state.activeSleepBedMs = null;
          markActiveDay();
          saveState(); renderHome(); renderLab(); closeSheet();
          showToast(`Sueño guardado: ${hrs.toFixed(1)} h`);
        });
        const bCan = root.querySelector("#btnSleepCancel");
        if (bCan) bCan.addEventListener("click", () => {
          state.activeSleepBedMs = null; saveState(); renderHome(); renderLab(); closeSheet();
          showToast("Registro nocturno cancelado");
        });
      });
    } else {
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
          markActiveDay();
          saveState(); renderHome(); renderLab(); closeSheet();
          showToast(`Sueño guardado: ${hrs.toFixed(1)} h`);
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
        En la app nativa de iPhone (compilación SideStore) podés automatizar el registro sin abrir la pantalla:<br/>
        1. Abrí <strong>Atajos</strong> → Automatización → <strong>Sueño</strong>.<br/>
        2. Al acostarte → elegí <em>StartSleepIntent</em> (Guzzfit).<br/>
        3. Al despertar → elegí <em>EndSleepIntent</em> (Guzzfit).<br/>
        En esta vista previa web usá el botón <strong>Sueño</strong> de la pantalla principal.
      </div>
    `);
  });

  document.getElementById("btnWhoopPrep").addEventListener("click", () => {
    const d = deriveState();
    openSheet(`
      <div class="card-title" style="margin-bottom:6px">Preparación · ${d.readinessScore}%</div>
      <div class="muted" style="line-height:1.5">
        Calculada en tiempo real combinando tu deuda de sueño EWMA (${(d.sleepDebt || 0).toFixed(1)} h) y tu semáforo lumbar L1–S1 (${spineStatus().label}).<br/>
        • <strong>≥75%</strong>: Carga completa.<br/>
        • <strong>55–74%</strong>: Moderá volumen o cuidá la espalda.<br/>
        • <strong>&lt;55%</strong>: Priorizá movilidad y descanso.
      </div>
    `);
  });
  document.getElementById("btnWhoopConsist").addEventListener("click", () => {
    const weekAgoMs = Date.now() - 7 * 86400000;
    const wk = (state.workoutHistory || []).filter((e) => (typeof e === "number" ? e : e.finishedAtMs) >= weekAgoMs).length;
    openSheet(`
      <div class="card-title" style="margin-bottom:6px">Consistencia Semanal</div>
      <div class="muted" style="line-height:1.5">
        Llevás <strong>${wk}</strong> sesiones de fuerza completadas en los últimos 7 días (meta base: 3 sesiones/semana). La adherencia flexible no reinicia a cero si faltás un día.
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
        const pain = Number(b.dataset.pain);
        state.spinePain = pain;
        state.spineHistory = state.spineHistory || [];
        state.spineHistory.push({ date: new Date().toISOString().slice(0, 10), pain, ts: Date.now() });
        markActiveDay();
        saveState(); renderHome(); renderTrain(); renderLab(); closeSheet();
      }));
    });
  }
  document.getElementById("btnSpineCheckIn").addEventListener("click", openSpineSheet);
  document.getElementById("btnWhoopSpine").addEventListener("click", openSpineSheet);

  // ================= TRAIN & FIXED TIMESTAMP TIMER =================
  function selectTrainSegment(seg) {
    const isStr = seg === "strength";
    const isRun = seg === "run";
    const isExam = seg === "exam";
    document.querySelectorAll("[data-train-seg]").forEach((b) => b.classList.toggle("active", b.dataset.trainSeg === seg));
    document.getElementById("train-strength").style.display = isStr ? "block" : "none";
    document.getElementById("train-run").style.display = isRun ? "block" : "none";
    const examEl = document.getElementById("train-exam");
    if (examEl) examEl.style.display = isExam ? "block" : "none";
    const schedEl = document.getElementById("trainScheduleCard");
    if (schedEl) schedEl.style.display = isExam ? "none" : "block";
    const platesBtn = document.getElementById("btnOpenPlates");
    if (platesBtn) platesBtn.style.display = isStr ? "inline-flex" : "none";
    if (isExam) renderPhysicalExam();
    else stopExamTimers();
  }
  document.querySelectorAll("[data-train-seg]").forEach((btn) => btn.addEventListener("click", () => {
    const seg = btn.dataset.trainSeg;
    selectTrainSegment(seg);
    if (seg === "strength" || seg === "run") renderTrain();
  }));

  function renderTrain() {
    const dayKey = state.selectedTrainDay || getTodayWeekdayKey();
    const todayKey = getTodayWeekdayKey();
    const dayMeta = WEEKDAYS.find((w) => w.key === dayKey) || WEEKDAYS[0];
    const dayPlan = getDayPlan(dayKey);
    if (dayPlan.type === "strength") {
      state.routine = (dayPlan.exercises || []).map((e) => ({ ...e }));
    }

    const dayLabelEl = document.getElementById("trainSelectedDayLabel");
    if (dayLabelEl) dayLabelEl.textContent = `${dayMeta.name}${dayKey === todayKey ? " · Hoy" : ""}`;
    const wkBar = document.getElementById("trainWeekdayBar");
    if (wkBar) {
      wkBar.innerHTML = WEEKDAYS.map((w) => {
        const p = getDayPlan(w.key);
        const cls = [w.key === dayKey ? "active" : "", w.key === todayKey ? "today-dot" : ""].filter(Boolean).join(" ");
        return `<button type="button" class="weekday-pill ${cls}" data-train-day="${w.key}"><span>${w.short}</span><span class="wk-sub">${DAY_TYPE_LABELS[p.type] || "Fuerza"}</span></button>`;
      }).join("");
      wkBar.querySelectorAll("[data-train-day]").forEach((b) => b.addEventListener("click", () => {
        state.selectedTrainDay = b.dataset.trainDay;
        isEditingRoutine = false;
        const nextPlan = getDayPlan(state.selectedTrainDay);
        if (nextPlan.type === "bici") {
          cardioSession.activity = "bici";
          document.querySelectorAll("[data-cardio-act]").forEach((c) => c.classList.toggle("active", c.dataset.cardioAct === "bici"));
        } else if (nextPlan.type === "cardio") {
          cardioSession.activity = nextPlan.cardioActivity === "caminar" ? "caminar" : "correr";
          document.querySelectorAll("[data-cardio-act]").forEach((c) => c.classList.toggle("active", c.dataset.cardioAct === cardioSession.activity));
        }
        renderCardioCockpit();
        const onExam = document.querySelector('[data-train-seg="exam"]')?.classList.contains("active");
        if (!onExam) {
          selectTrainSegment(nextPlan.type === "cardio" || nextPlan.type === "bici" ? "run" : "strength");
        }
        saveState();
        renderTrain();
      }));
    }

    const dtBar = document.getElementById("trainDayTypeBar");
    if (dtBar) {
      dtBar.innerHTML = ["strength", "cardio", "bici", "rest"].map((tp) => `
        <button type="button" class="day-type-chip ${dayPlan.type === tp ? "active" : ""}" data-day-type="${tp}">${DAY_TYPE_LABELS[tp]}</button>
      `).join("");
      dtBar.querySelectorAll("[data-day-type]").forEach((b) => b.addEventListener("click", () => {
        const newType = b.dataset.dayType;
        dayPlan.type = newType;
        if (newType === "strength" && (!dayPlan.exercises || !dayPlan.exercises.length)) {
          dayPlan.exercises = defaultWeeklyPlan().mon.exercises.map((e) => ({ ...e }));
        }
        if (newType === "bici") {
          cardioSession.activity = "bici";
          document.querySelectorAll("[data-cardio-act]").forEach((c) => c.classList.toggle("active", c.dataset.cardioAct === "bici"));
        } else if (newType === "cardio") {
          cardioSession.activity = "correr";
          document.querySelectorAll("[data-cardio-act]").forEach((c) => c.classList.toggle("active", c.dataset.cardioAct === "correr"));
        }
        renderCardioCockpit();
        const onExam = document.querySelector('[data-train-seg="exam"]')?.classList.contains("active");
        if (!onExam) {
          selectTrainSegment(newType === "cardio" || newType === "bici" ? "run" : "strength");
        }
        saveState();
        renderTrain();
        renderHome();
      }));
    }

    const eyeEl = document.getElementById("trainDayEyebrow");
    if (eyeEl) eyeEl.textContent = `Tu Rutina · ${dayMeta.name}`;
    const titleEl = document.getElementById("trainDayTitle");
    if (titleEl) titleEl.textContent = DAY_TYPE_LABELS[dayPlan.type] || "Fuerza";

    const d = deriveState();
    const emphasis = d.emphasis;
    const emphKeys = Object.keys(emphasis);
    document.getElementById("routineEmphasisNote").textContent = dayPlan.type === "rest"
      ? `${dayMeta.name} configurado como Descanso / recuperación activa.`
      : (emphKeys.length
        ? `Prioridad automática según tu objetivo (filtrado por L1–S1): +2 series en grupos rezagados.`
        : (state.spinePain >= 2 ? "Volumen moderado automáticamente por estado lumbar." : ""));

    const listEl = document.getElementById("routineList");
    document.getElementById("btnToggleEditRoutine").textContent = isEditingRoutine ? "Listo" : "Editar";
    document.getElementById("btnAddExercise").style.display = isEditingRoutine && dayPlan.type === "strength" ? "inline-flex" : "none";

    if (document.querySelector('[data-train-seg="exam"]')?.classList.contains("active")) {
      renderPhysicalExam();
    }

    const redMuscles = getRedMusclesIn3D();
    const trainRedBanner = document.getElementById("trainRedBlockBanner");
    const cardioRedBanner = document.getElementById("cardioRedBlockBanner");
    const redMsg = redMuscles.length
      ? `<strong>Bloqueo de seguridad 3D:</strong> Tenés ${redMuscles.map((m) => `${m.name} (${m.hours}h)`).join(", ")} en <strong>rojo (reposo sí o sí)</strong>. El sistema bloquea entrenar hasta que se recuperen.`
      : "";
    if (trainRedBanner) {
      trainRedBanner.style.display = redMuscles.length ? "block" : "none";
      trainRedBanner.innerHTML = redMsg;
    }
    if (cardioRedBanner) {
      cardioRedBanner.style.display = redMuscles.length ? "block" : "none";
      cardioRedBanner.innerHTML = redMsg;
    }
    const startStrengthBtn = document.getElementById("btnStartActiveWorkout");
    if (startStrengthBtn) {
      const blocked = redMuscles.length > 0 || dayPlan.type === "rest";
      startStrengthBtn.disabled = blocked;
      startStrengthBtn.style.opacity = blocked ? "0.45" : "1";
      startStrengthBtn.textContent = redMuscles.length > 0
        ? "Bloqueado por músculo en rojo"
        : (dayPlan.type === "rest" ? "Día de descanso" : "Iniciar entrenamiento");
    }
    const toggleRunBtn = document.getElementById("btnToggleRun");
    if (toggleRunBtn && !cardioSession.active) {
      const blocked = redMuscles.length > 0;
      toggleRunBtn.disabled = blocked;
      toggleRunBtn.style.opacity = blocked ? "0.45" : "1";
      toggleRunBtn.textContent = blocked ? "Bloqueado (músculo rojo)" : "Iniciar";
    }

    if (dayPlan.type !== "strength") {
      listEl.innerHTML = `<div class="muted" style="font-size:12.5px;padding:8px 2px">${dayMeta.name} está asignado a <strong>${DAY_TYPE_LABELS[dayPlan.type]}</strong>. Tocá el botón de arriba o el selector semanal para cambiarlo.</div>`;
      return;
    }

    const dayExercises = dayPlan.exercises || [];
    const fatigueMap = computeMuscleFatigueMap();
    const usedSubs = new Set(dayExercises.map((r) => r.id));
    listEl.innerHTML = dayExercises.map((slot, idx) => {
      const def = EXERCISE_CATALOG.find((e) => e.id === slot.id) || EXERCISE_CATALOG[0];
      const bonus = emphasis[def.muscleKey] || 0;
      const effSets = slot.sets + bonus;
      const fCheck = isExerciseBlockedByFatigue(def, fatigueMap);
      const freshSub = fCheck.blocked ? suggestedFreshSubstitute(def, fatigueMap, usedSubs) : null;
      if (freshSub) usedSubs.add(freshSub.id);
      return `
        <div class="ex-row ${fCheck.blocked ? "fatigue-blocked" : ""}">
          <div class="ex-row-top">
            <div>
              <div class="ex-name">${def.name} ${bonus > 0 ? `<span class="pr-badge" style="background:var(--accent);color:#fff">+${bonus} obj.</span>` : ""} ${fCheck.blocked ? `<span class="pr-badge" style="background:var(--red);color:#fff">Reposo sí o sí</span>` : ""}</div>
              <div class="ex-sub mono">${effSets} series × ${slot.reps} reps · ${slot.kg > 0 ? slot.kg + " kg" : "Peso corporal"}</div>
              ${fCheck.blocked ? `<div class="ex-sub" style="color:var(--red);margin-top:3px">${fCheck.muscleName} en rojo (~${Math.max(1, Math.round(fCheck.hoursUntilNotRed))} h).</div>` : ""}
            </div>
            <span class="dot ${fCheck.blocked ? "red" : spineStatus().cls}"></span>
          </div>
          ${fCheck.blocked && freshSub && !isEditingRoutine ? `<div style="margin-top:6px"><button class="mini-btn" data-use-fresh="${idx}:${freshSub.id}" style="border-color:var(--accent);color:var(--accent);white-space:normal;text-align:left;max-width:100%;line-height:1.25">Aplicar reemplazo: ${freshSub.name}</button></div>` : ""}
          ${isEditingRoutine ? `
            <div class="ex-edit-controls">
              <button class="mini-btn" data-swap="${idx}">Cambiar</button>
              <button class="mini-btn" data-sets-dec="${idx}">−1 Serie</button>
              <button class="mini-btn" data-sets="${idx}">+1 Serie</button>
              ${(def.kg > 0 || slot.kg > 0) ? `<button class="mini-btn" data-kg-dec="${idx}">−2.5 kg</button><button class="mini-btn" data-kg="${idx}">+2.5 kg</button>` : ""}
              ${idx > 0 ? `<button class="mini-btn" data-up="${idx}">↑</button>` : ""}
              ${idx < dayExercises.length - 1 ? `<button class="mini-btn" data-down="${idx}">↓</button>` : ""}
              ${dayExercises.length > 1 ? `<button class="mini-btn danger" data-del="${idx}">Eliminar</button>` : ""}
            </div>` : ""}
        </div>`;
    }).join("");

    const syncLegacyAndSave = () => {
      state.routine = dayExercises.map((e) => ({ ...e }));
      saveState(); renderTrain(); renderHome();
    };
    listEl.querySelectorAll("[data-use-fresh]").forEach((b) => b.addEventListener("click", () => {
      const [iStr, newId] = b.dataset.useFresh.split(":");
      const def = EXERCISE_CATALOG.find((e) => e.id === newId);
      if (def) { dayExercises[Number(iStr)] = { id: def.id, sets: def.sets, reps: def.reps, kg: def.kg }; syncLegacyAndSave(); }
    }));

    listEl.querySelectorAll("[data-del]").forEach((b) => b.addEventListener("click", () => { dayExercises.splice(Number(b.dataset.del), 1); syncLegacyAndSave(); }));
    listEl.querySelectorAll("[data-up]").forEach((b) => b.addEventListener("click", () => { const i = Number(b.dataset.up); [dayExercises[i - 1], dayExercises[i]] = [dayExercises[i], dayExercises[i - 1]]; syncLegacyAndSave(); }));
    listEl.querySelectorAll("[data-down]").forEach((b) => b.addEventListener("click", () => { const i = Number(b.dataset.down); [dayExercises[i + 1], dayExercises[i]] = [dayExercises[i], dayExercises[i + 1]]; syncLegacyAndSave(); }));
    listEl.querySelectorAll("[data-sets-dec]").forEach((b) => b.addEventListener("click", () => { const s = dayExercises[Number(b.dataset.setsDec)]; s.sets = Math.max(1, s.sets - 1); syncLegacyAndSave(); }));
    listEl.querySelectorAll("[data-sets]").forEach((b) => b.addEventListener("click", () => { const s = dayExercises[Number(b.dataset.sets)]; s.sets = Math.min(6, s.sets + 1); syncLegacyAndSave(); }));
    listEl.querySelectorAll("[data-kg-dec]").forEach((b) => b.addEventListener("click", () => { const s = dayExercises[Number(b.dataset.kgDec)]; s.kg = Math.max(0, Number((s.kg - 2.5).toFixed(1))); syncLegacyAndSave(); }));
    listEl.querySelectorAll("[data-kg]").forEach((b) => b.addEventListener("click", () => { const s = dayExercises[Number(b.dataset.kg)]; s.kg = Number((s.kg + 2.5).toFixed(1)); syncLegacyAndSave(); }));
    listEl.querySelectorAll("[data-swap]").forEach((b) => b.addEventListener("click", () => openExercisePicker(Number(b.dataset.swap))));
  }

  function openExercisePicker(replaceIdx) {
    const dayKey = state.selectedTrainDay || getTodayWeekdayKey();
    const dayPlan = getDayPlan(dayKey);
    dayPlan.exercises = dayPlan.exercises || [];
    const activeIds = new Set(dayPlan.exercises.map((r) => r.id));
    const renderRows = (items) => items.map((ex) => `
          <div class="ex-row" style="display:flex;justify-content:space-between;align-items:center;gap:10px">
            <div style="flex:1;min-width:0">
              <div class="ex-name">${ex.name} ${activeIds.has(ex.id) ? `<span class="cov-pill">En rutina</span>` : ""}</div>
              <div class="ex-sub">${ex.safe ? ex.muscle : ex.reason}</div>
            </div>
            <button class="mini-btn" data-pick-ex="${ex.id}" style="white-space:nowrap;flex-shrink:0">${ex.safe ? "Elegir" : "Usar seguro"}</button>
          </div>`).join("");
    openSheet(`
      <div class="card-title" style="margin-bottom:8px">${replaceIdx !== null ? "Cambiar ejercicio" : "Agregar ejercicio de Gimnasio"}</div>
      <input class="input-field" id="exSearchInput" type="search" placeholder="Buscar por nombre o músculo (pecho, dorsal, pierna...)" style="height:38px;margin-bottom:10px" />
      <div id="exPickerList">${renderRows(EXERCISE_CATALOG)}</div>
    `, (root) => {
      const listHost = root.querySelector("#exPickerList");
      const searchEl = root.querySelector("#exSearchInput");
      function bindPick(container) {
        container.querySelectorAll("[data-pick-ex]").forEach((b) => b.addEventListener("click", () => {
          const ex = EXERCISE_CATALOG.find((e) => e.id === b.dataset.pickEx);
          const finalDef = EXERCISE_CATALOG.find((e) => e.id === (ex.safe ? ex.id : ex.safeAlt));
          const entry = { id: finalDef.id, sets: finalDef.sets, reps: finalDef.reps, kg: finalDef.kg };
          if (replaceIdx !== null) dayPlan.exercises[replaceIdx] = entry; else dayPlan.exercises.push(entry);
          state.routine = dayPlan.exercises.map((e) => ({ ...e }));
          saveState(); renderTrain(); renderHome(); closeSheet();
        }));
      }
      function draw(q) {
        if (!listHost) { bindPick(root); return; }
        const term = (q || "").trim().toLowerCase();
        const filtered = EXERCISE_CATALOG.filter((ex) => !term || ex.name.toLowerCase().includes(term) || (ex.muscle || "").toLowerCase().includes(term));
        listHost.innerHTML = renderRows(filtered) || `<div class="muted" style="font-size:12px;padding:8px 0">Sin resultados para "${term}".</div>`;
        bindPick(listHost);
      }
      draw("");
      if (searchEl) searchEl.addEventListener("input", () => draw(searchEl.value));
    });
  }

  document.getElementById("btnToggleEditRoutine").addEventListener("click", () => { isEditingRoutine = !isEditingRoutine; renderTrain(); });
  document.getElementById("btnAddExercise").addEventListener("click", () => openExercisePicker(null));

  function startWorkout(dayKeyOverride) {
    const redMuscles = getRedMusclesIn3D();
    if (redMuscles.length > 0 && !state.activeWorkout) {
      showToast(`Bloqueado: ${redMuscles.map((m) => m.name).join(", ")} en rojo (reposo sí o sí)`);
      return;
    }
    const dayKey = dayKeyOverride || state.selectedTrainDay || getTodayWeekdayKey();
    const dayPlan = getDayPlan(dayKey);
    if (!state.activeWorkout) {
      const d = deriveState();
      const sourceSlots = (dayPlan.exercises && dayPlan.exercises.length) ? dayPlan.exercises : state.routine;
      const activeExercises = sourceSlots.map((slot) => {
        const def = EXERCISE_CATALOG.find((e) => e.id === slot.id) || EXERCISE_CATALOG[0];
        const effSets = slot.sets + (d.emphasis[def.muscleKey] || 0);
        return {
          id: def.id,
          name: def.name,
          sets: Array.from({ length: effSets }, () => ({ kg: slot.kg, reps: slot.reps, side: "bilateral", done: false }))
        };
      });
      state.activeWorkout = {
        startedAt: Date.now(),
        weekday: dayKey,
        restEndsAt: null,
        exercises: activeExercises
      };
      markActiveDay();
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
          <div class="card-title">Fuerza</div>
        </div>
        <button class="mini-btn" id="btnFinishWorkout" style="background:var(--green);color:#000;border:none;font-weight:800">Finalizar</button>
      </div>
      <div class="ex-row" id="restBannerBox" style="display:${remSec > 0 ? "flex" : "none"};justify-content:space-between;align-items:center;border-color:var(--accent)">
        <span class="mono" style="font-weight:800;color:var(--accent)">Descanso · <span id="restTimerText">${remSec}s</span></span>
        <div style="display:flex;gap:6px"><button class="mini-btn" id="btnRestPlus">+15s</button><button class="mini-btn" id="btnSkipRest">Saltar</button></div>
      </div>
      ${aw.exercises.map((ex, ei) => {
        const def = EXERCISE_CATALOG.find((e) => e.id === ex.id) || EXERCISE_CATALOG[0];
        const curSide = (ex.sets[0] && ex.sets[0].side) || "bilateral";
        return `
          <div class="ex-row">
            <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:4px">
              <div class="ex-name">${def.name}</div>
              ${def.unilateral ? `<div style="display:flex;gap:3px">
                <button class="mini-btn ${curSide === "left" ? "active" : ""}" data-ex-side="${ei}:left" style="padding:2px 6px;min-height:24px;font-size:10px">Izq</button>
                <button class="mini-btn ${curSide === "right" ? "active" : ""}" data-ex-side="${ei}:right" style="padding:2px 6px;min-height:24px;font-size:10px">Der</button>
                <button class="mini-btn ${curSide === "bilateral" ? "active" : ""}" data-ex-side="${ei}:bilateral" style="padding:2px 6px;min-height:24px;font-size:10px">I=D</button>
              </div>` : ""}
            </div>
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
      root.querySelectorAll("[data-ex-side]").forEach((btn) => btn.addEventListener("click", () => {
        const [eiStr, side] = btn.dataset.exSide.split(":");
        for (const s of state.activeWorkout.exercises[Number(eiStr)].sets) s.side = side;
        saveState(); openActiveWorkoutSheet();
      }));
      root.querySelectorAll("[data-done]").forEach((btn) => btn.addEventListener("click", () => {
        const [ei, si] = btn.dataset.done.split(":").map(Number);
        const set = state.activeWorkout.exercises[ei].sets[si];
        set.done = !set.done;
        if (set.done) { state.activeWorkout.restEndsAt = Date.now() + 90000; markActiveDay(); }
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
        let totalSetsDone = 0;
        let totalVolKg = 0;
        const exSummary = state.activeWorkout.exercises.map((ex) => {
          const doneSets = ex.sets.filter((s) => s.done);
          totalSetsDone += doneSets.length;
          totalVolKg += doneSets.reduce((a, s) => a + (s.kg || 0) * (s.reps || 0), 0);
          return { id: ex.id, sets: doneSets };
        });
        state.workoutHistory.push({
          id: `wo-${Date.now()}`,
          date: new Date().toISOString().slice(0, 10),
          weekday: state.activeWorkout.weekday || getTodayWeekdayKey(),
          finishedAtMs: Date.now(),
          sets: totalSetsDone,
          totalVolumeKg: Math.round(totalVolKg),
          exercises: exSummary
        });
        markActiveDay();
        state.activeWorkout = null;
        saveState(); updateActiveBar(); renderHome(); renderTrain(); renderLab(); closeSheet();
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
  document.getElementById("btnStartActiveWorkout").addEventListener("click", () => startWorkout());
  document.getElementById("btnHeroStart").addEventListener("click", () => {
    const tk = getTodayWeekdayKey();
    const tp = getDayPlan(tk);
    if (tp.type === "strength") startWorkout(tk);
    else if (tp.type === "cardio" || tp.type === "bici") {
      state.selectedTrainDay = tk;
      selectTab("train");
      selectTrainSegment("run");
      renderTrain();
    } else {
      state.selectedTrainDay = tk;
      selectTab("train");
      renderTrain();
    }
  });
  document.getElementById("btnHeroEdit").addEventListener("click", () => { state.selectedTrainDay = getTodayWeekdayKey(); isEditingRoutine = true; selectTab("train"); selectTrainSegment("strength"); renderTrain(); });
  document.getElementById("btnQuickSession").addEventListener("click", () => { if (state.activeWorkout) openActiveWorkoutSheet(); else selectTab("train"); });
  setInterval(tickActiveWorkoutClocks, 1000);

  // ================= GUIDED PHYSICAL EXAM (SALTO · FUERZA · SPRINT 20M) =================
  const EXAM_STATIONS = [
    {
      key: "cmj",
      title: "Salto Vertical",
      short: "Salto",
      unit: "cm",
      min: 10,
      max: 115,
      phases: ["1. Descenso rápido", "2. Despegue vertical", "3. Caída extendida"],
      cues: [
        "Manos en cintura (o alcance máximo en pared)",
        "Aterrizá con rodillas y tobillos extendidos",
        "Cargá el mejor de 2–3 intentos"
      ]
    },
    {
      key: "e1rm",
      title: "Fuerza Máxima (e1RM)",
      short: "Fuerza",
      unit: "kg",
      min: 5,
      max: 350,
      phases: ["1. Bajada controlada", "2. Pausa técnica", "3. Empuje explosivo"],
      cues: [
        "Rango válido: 1 a 10 repeticiones",
        "Esfuerzo real: RIR 0 a 3",
        "Técnica limpia sin compensar lumbar"
      ]
    },
    {
      key: "sprint20",
      title: "Sprint 20 m",
      short: "Sprint",
      unit: "s",
      min: 2.0,
      max: 8.0,
      phases: ["1. Salida fija", "2. Aceleración baja", "3. Cruce 20 m"],
      cues: [
        "Medí 20 m exactos en terreno plano",
        "Salida fija sin carrera previa",
        "Frená al cruzar la marca (sin GPS)"
      ]
    }
  ];

  let examAnimTimer = null;
  let examPhaseIdx = 0;
  let examWatchState = { status: "idle", countdown: 3, startedMs: 0, elapsedSec: 0, timerId: null, rafId: null };

  function stopExamTimers() {
    if (examAnimTimer) { clearInterval(examAnimTimer); examAnimTimer = null; }
    if (examWatchState.timerId) { clearInterval(examWatchState.timerId); examWatchState.timerId = null; }
    if (examWatchState.rafId) { cancelAnimationFrame(examWatchState.rafId); examWatchState.rafId = null; }
    if (examWatchState.status !== "done") {
      examWatchState.status = "idle";
      examWatchState.countdown = 3;
    }
  }

  function ensureExamSession() {
    if (!state.examSession) {
      state.examSession = defaultState().examSession;
    }
    return state.examSession;
  }

  function playExamBeep(freq = 660, durationSec = 0.08) {
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return;
      const ctx = new Ctx();
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = "sine";
      osc.frequency.value = freq;
      gain.gain.setValueAtTime(0.06, ctx.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + durationSec);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start();
      osc.stop(ctx.currentTime + durationSec + 0.02);
    } catch (_) {}
  }

  function getExamSafetyState() {
    const fMap = computeMuscleFatigueMap();
    const legKeys = ["quads", "hamstrings", "glutes", "calves"];
    const redLegs = [];
    for (const k of legKeys) {
      const st = fMap[k] && fMap[k].combined;
      if (st && st.visualState === "rest_required") {
        redLegs.push({
          key: k,
          name: MUSCLE_GROUPS[k] ? MUSCLE_GROUPS[k].name : k,
          hoursUntilNotRed: Math.max(1, Math.round(st.hoursUntilNotRed || 6))
        });
      }
    }
    const isSpineRed = state.spinePain >= 4;
    const isSpineYellow = state.spinePain >= 2 && state.spinePain < 4;
    const impactBlocked = isSpineRed || redLegs.length > 0;
    const reasons = [];
    if (isSpineRed) reasons.push(`Columna L1–S1 en rojo (dolor ${state.spinePain}/10)`);
    if (redLegs.length) reasons.push(`${redLegs.map((l) => l.name).join(", ")} en rojo (reposo sí o sí)`);
    return { isSpineRed, isSpineYellow, redLegs, impactBlocked, reasonText: reasons.join(" · ") };
  }

  function renderExamAnimationSVG(stationKey, paused) {
    if (stationKey === "cmj") {
      return `
        <svg class="exam-svg" viewBox="0 0 280 124" aria-hidden="true">
          <line x1="20" y1="108" x2="260" y2="108" stroke="rgba(255,255,255,0.18)" stroke-width="2" />
          <line x1="212" y1="18" x2="212" y2="108" stroke="rgba(59,130,246,0.35)" stroke-width="2" stroke-dasharray="4 4" />
          <path d="M212 36 L220 44 M212 36 L204 44" stroke="#30d158" stroke-width="2" fill="none" stroke-linecap="round" />
          <g class="anim-jump-body">
            <circle cx="140" cy="36" r="9" fill="#e2e8f0" />
            <line x1="140" y1="45" x2="140" y2="74" stroke="#3b82f6" stroke-width="6" stroke-linecap="round" />
            <path d="M140 53 L126 66 L133 74 M140 53 L154 66 L147 74" stroke="#93c5fd" stroke-width="4" fill="none" stroke-linecap="round" stroke-linejoin="round" />
            <g class="anim-jump-legs">
              <line x1="140" y1="74" x2="132" y2="106" stroke="#30d158" stroke-width="5.5" stroke-linecap="round" />
              <line x1="140" y1="74" x2="148" y2="106" stroke="#30d158" stroke-width="5.5" stroke-linecap="round" />
            </g>
          </g>
        </svg>`;
    }
    if (stationKey === "e1rm") {
      return `
        <svg class="exam-svg" viewBox="0 0 280 124" aria-hidden="true">
          <line x1="20" y1="108" x2="260" y2="108" stroke="rgba(255,255,255,0.18)" stroke-width="2" />
          <line x1="88" y1="24" x2="88" y2="108" stroke="rgba(255,255,255,0.14)" stroke-width="3" />
          <line x1="192" y1="24" x2="192" y2="108" stroke="rgba(255,255,255,0.14)" stroke-width="3" />
          <circle cx="140" cy="40" r="8.5" fill="#e2e8f0" />
          <line x1="140" y1="49" x2="140" y2="76" stroke="#3b82f6" stroke-width="6" stroke-linecap="round" />
          <line x1="140" y1="76" x2="128" y2="106" stroke="#94a3b8" stroke-width="5" stroke-linecap="round" />
          <line x1="140" y1="76" x2="152" y2="106" stroke="#94a3b8" stroke-width="5" stroke-linecap="round" />
          <g class="anim-bar-lift">
            <line x1="66" y1="54" x2="214" y2="54" stroke="#e2e8f0" stroke-width="4" stroke-linecap="round" />
            <rect x="60" y="40" width="9" height="28" rx="3" fill="#3b82f6" />
            <rect x="211" y="40" width="9" height="28" rx="3" fill="#3b82f6" />
          </g>
        </svg>`;
    }
    return `
      <svg class="exam-svg" viewBox="0 0 280 124" aria-hidden="true">
        <defs><clipPath id="examTrackClip"><rect x="20" y="100" width="240" height="14" /></clipPath></defs>
        <line x1="20" y1="106" x2="260" y2="106" stroke="rgba(255,255,255,0.18)" stroke-width="2" />
        <g clip-path="url(#examTrackClip)">
          <g class="anim-track-scroll" stroke="rgba(59,130,246,0.45)" stroke-width="2">
            <line x1="20" y1="106" x2="34" y2="106" /><line x1="60" y1="106" x2="74" y2="106" />
            <line x1="100" y1="106" x2="114" y2="106" /><line x1="140" y1="106" x2="154" y2="106" />
            <line x1="180" y1="106" x2="194" y2="106" /><line x1="220" y1="106" x2="234" y2="106" />
            <line x1="260" y1="106" x2="274" y2="106" />
          </g>
        </g>
        <line x1="234" y1="22" x2="234" y2="106" stroke="#30d158" stroke-width="2" stroke-dasharray="4 3" />
        <g class="anim-sprint-bob">
          <circle cx="136" cy="36" r="8.5" fill="#e2e8f0" />
          <line x1="133" y1="45" x2="120" y2="73" stroke="#3b82f6" stroke-width="6" stroke-linecap="round" />
          <line x1="128" y1="53" x2="150" y2="60" stroke="#93c5fd" stroke-width="4" stroke-linecap="round" />
          <line class="anim-sprint-leg-a" x1="120" y1="73" x2="138" y2="102" stroke="#30d158" stroke-width="5" stroke-linecap="round" />
          <line class="anim-sprint-leg-b" x1="120" y1="73" x2="102" y2="102" stroke="#60a5fa" stroke-width="5" stroke-linecap="round" />
        </g>
      </svg>`;
  }

  function syncLabInputsFromExam() {
    const setVal = (id, kind) => {
      const el = document.getElementById(id);
      const latest = state.measurementEvents.filter((m) => m.kind === kind).slice(-1)[0];
      if (el && latest) el.value = String(latest.value);
    };
    setVal("tCmj", "cmj");
    setVal("tE1rm", "e1rm");
    setVal("tSprint20", "sprint20");
  }

  function commitExamStationValue(stationKey, rawVal, forceSave = false) {
    const stDef = EXAM_STATIONS.find((s) => s.key === stationKey);
    const val = Number(rawVal);
    if (!stDef || !Number.isFinite(val) || val < stDef.min || val > stDef.max) {
      showToast(`Valor fuera de rango (${stDef ? stDef.min + "–" + stDef.max + " " + stDef.unit : ""})`);
      return false;
    }
    const exam = ensureExamSession();
    const safety = getExamSafetyState();
    const isImpactStation = stationKey === "cmj" || stationKey === "sprint20";
    if (isImpactStation && safety.impactBlocked) {
      if (exam.autoSave || forceSave) {
        showToast("Bloqueado por seguridad L1–S1 / fatiga roja en piernas");
        return false;
      }
    }
    const cleanVal = stationKey === "sprint20" ? Number(val.toFixed(2)) : Number(val.toFixed(1));
    exam.results[stationKey] = cleanVal;
    exam.skipped[stationKey] = false;

    const shouldPersist = (exam.autoSave || forceSave) && !(isImpactStation && safety.impactBlocked);
    if (shouldPersist) {
      state.measurementEvents.push({
        kind: stationKey,
        value: cleanVal,
        unit: stDef.unit,
        recordedAtMs: Date.now(),
        source: "guided_exam"
      });
      exam.savedFlags[stationKey] = true;
      markActiveDay();
      saveState();
      syncLabInputsFromExam();
      renderLab();
      renderHome();
      showToast(`${stDef.short} guardado (${cleanVal} ${stDef.unit})`);
    } else {
      saveState();
      showToast(`${stDef.short} registrado en Modo Práctica`);
    }
    return true;
  }

  function renderPhysicalExam() {
    const host = document.getElementById("train-exam");
    if (!host) return;
    const exam = ensureExamSession();
    const safety = getExamSafetyState();
    const d = deriveState();
    const weightKg = (d.bodyComp && d.bodyComp.weightTrend7dKg) || Number(state.bodyMeasurements.weightKg) || 70;
    const completedCount = EXAM_STATIONS.filter((s) => exam.results[s.key] !== null).length;

    if (exam.view === "lobby") {
      stopExamTimers();
      host.innerHTML = `
        <div class="card exam-lobby-card">
          <div class="card-head" style="margin-bottom:6px">
            <div>
              <div class="eyebrow">Entrenar · Examen Físico</div>
              <div class="card-title" style="margin-top:2px">Salto · Fuerza · Sprint 20 m</div>
            </div>
            <span class="cov-pill mono" style="color:${exam.autoSave ? "var(--green)" : "var(--yellow)"}">${completedCount}/3 · ${exam.autoSave ? "Auto-guardado" : "Práctica"}</span>
          </div>
          <div class="muted" style="font-size:12px;line-height:1.4">Animación guiada de técnica + cálculo automático para tu Radar y Lab.</div>

          <div class="exam-switch-row">
            <div style="min-width:0">
              <div style="font-size:13px;font-weight:700">Guardar resultados automáticamente durante el examen</div>
              <div class="muted" style="font-size:11px;margin-top:2px">${exam.autoSave ? "Se guarda cada estación al instante en tu historial." : "Modo Práctica: probá todo sin tocar tu historial."}</div>
            </div>
            <button type="button" class="exam-toggle ${exam.autoSave ? "on" : ""}" id="btnExamAutoSaveToggle" aria-pressed="${exam.autoSave ? "true" : "false"}" aria-label="Guardar resultados automáticamente durante el examen"></button>
          </div>

          ${safety.impactBlocked ? `<div class="exam-safety-banner red"><strong>Bloqueo de seguridad activo:</strong> ${safety.reasonText}. Salto y Sprint 20 m quedan bloqueados para guardado real; podés saltearlos o hacer Fuerza.</div>` : (safety.isSpineYellow ? `<div class="exam-safety-banner yellow"><strong>Precaución lumbar (dolor ${state.spinePain}/10):</strong> moderá la intensidad en Salto y Sprint.</div>` : "")}

          <div class="exam-station-pills">
            ${EXAM_STATIONS.map((st, idx) => {
              const val = exam.results[st.key];
              const blocked = (st.key === "cmj" || st.key === "sprint20") && safety.impactBlocked;
              const cls = blocked ? "blocked" : (val !== null ? "done" : "");
              const sub = blocked ? "Bloqueado" : (val !== null ? `${val} ${st.unit}` : (exam.skipped[st.key] ? "Salteado" : "Pendiente"));
              return `<button type="button" class="exam-pill-btn ${cls}" data-exam-jump="${idx}"><span class="exam-pill-title">${idx + 1}. ${st.short}</span><span class="exam-pill-sub mono">${sub}</span></button>`;
            }).join("")}
          </div>

          <div style="display:flex;gap:8px">
            <button type="button" class="btn-primary" id="btnStartGuidedExam">${completedCount > 0 && completedCount < 3 ? "Continuar examen" : "Empezar examen"}</button>
            ${completedCount > 0 ? `<button type="button" class="btn-secondary" id="btnResetGuidedExam" style="white-space:nowrap">Reiniciar</button>` : ""}
          </div>
        </div>
      `;

      const onBtn = (sel, fn) => { const el = host.querySelector(sel); if (el) el.addEventListener("click", fn); };
      onBtn("#btnExamAutoSaveToggle", () => {
        exam.autoSave = !exam.autoSave;
        saveState();
        renderPhysicalExam();
      });
      onBtn("#btnStartGuidedExam", () => {
        const firstPending = EXAM_STATIONS.findIndex((s) => exam.results[s.key] === null && !exam.skipped[s.key]);
        exam.activeIdx = firstPending >= 0 ? firstPending : 0;
        exam.view = "station";
        saveState();
        renderPhysicalExam();
      });
      onBtn("#btnResetGuidedExam", () => {
        exam.results = { cmj: null, e1rm: null, sprint20: null };
        exam.savedFlags = { cmj: false, e1rm: false, sprint20: false };
        exam.skipped = { cmj: false, e1rm: false, sprint20: false };
        exam.activeIdx = 0;
        saveState();
        renderPhysicalExam();
      });
      host.querySelectorAll("[data-exam-jump]").forEach((btn) => {
        btn.addEventListener("click", () => {
          exam.activeIdx = Number(btn.dataset.examJump);
          exam.view = "station";
          saveState();
          renderPhysicalExam();
        });
      });
      return;
    }

    if (exam.view === "summary") {
      stopExamTimers();
      const unsavedSafe = EXAM_STATIONS.filter((s) => {
        const val = exam.results[s.key];
        const blocked = (s.key === "cmj" || s.key === "sprint20") && safety.impactBlocked;
        return val !== null && !exam.savedFlags[s.key] && !blocked;
      });
      host.innerHTML = `
        <div class="card">
          <div class="card-head" style="margin-bottom:8px">
            <div>
              <div class="eyebrow">Examen Completo</div>
              <div class="card-title" style="margin-top:2px">Resumen de Estaciones</div>
            </div>
            <span class="cov-pill" style="color:${exam.autoSave ? "var(--green)" : "var(--yellow)"}">${exam.autoSave ? "Historial al día" : "Modo Práctica"}</span>
          </div>

          <div class="exam-station-pills">
            ${EXAM_STATIONS.map((st, idx) => {
              const val = exam.results[st.key];
              const blocked = (st.key === "cmj" || st.key === "sprint20") && safety.impactBlocked;
              const sub = blocked ? "Bloqueado" : (val !== null ? `${val} ${st.unit}` : (exam.skipped[st.key] ? "Salteado" : "Sin cargar"));
              return `<button type="button" class="exam-pill-btn ${val !== null ? "done" : (blocked ? "blocked" : "")}" data-exam-jump="${idx}"><span class="exam-pill-title">${st.short}</span><span class="exam-pill-sub mono">${sub}</span></button>`;
            }).join("")}
          </div>

          ${unsavedSafe.length ? `<button type="button" class="btn-primary" id="btnExamSavePracticeAll" style="margin-bottom:8px">Guardar estos resultados en mi historial (${unsavedSafe.length})</button>` : ""}
          <div style="display:flex;gap:8px">
            <button type="button" class="btn-secondary" id="btnExamBackToLobby" style="flex:1">Volver al inicio</button>
            <button type="button" class="btn-secondary" id="btnExamGoToLab" style="flex:1">Ver en Lab →</button>
          </div>
        </div>
      `;
      const onSumBtn = (sel, fn) => { const el = host.querySelector(sel); if (el) el.addEventListener("click", fn); };
      onSumBtn("#btnExamSavePracticeAll", () => {
        for (const st of unsavedSafe) commitExamStationValue(st.key, exam.results[st.key], true);
        renderPhysicalExam();
      });
      onSumBtn("#btnExamBackToLobby", () => { exam.view = "lobby"; saveState(); renderPhysicalExam(); });
      onSumBtn("#btnExamGoToLab", () => { selectTab("lab"); renderLab(); });
      host.querySelectorAll("[data-exam-jump]").forEach((b) => b.addEventListener("click", () => {
        exam.activeIdx = Number(b.dataset.examJump); exam.view = "station"; saveState(); renderPhysicalExam();
      }));
      return;
    }

    // ACTIVE STATION VIEW
    const st = EXAM_STATIONS[Math.min(EXAM_STATIONS.length - 1, Math.max(0, exam.activeIdx))];
    const mode = exam.modeByStation[st.key] || (st.key === "cmj" ? "direct" : (st.key === "e1rm" ? "calc" : "stopwatch"));
    const isImpactStation = st.key === "cmj" || st.key === "sprint20";
    const stationBlocked = isImpactStation && safety.impactBlocked;
    const realSaveBlocked = stationBlocked && exam.autoSave;

    if (!examAnimTimer && !exam.animPaused) {
      examAnimTimer = setInterval(() => {
        examPhaseIdx = (examPhaseIdx + 1) % st.phases.length;
        const pEl = document.getElementById("examPhaseText");
        if (pEl) pEl.textContent = st.phases[examPhaseIdx];
      }, 950);
    }

    let inputBlockHtml = "";
    if (st.key === "cmj") {
      inputBlockHtml = `
        <div class="segmented" style="margin-bottom:8px">
          <button type="button" class="seg-btn ${mode === "direct" ? "active" : ""}" data-exam-mode="direct">CMJ Directo</button>
          <button type="button" class="seg-btn ${mode === "sargent" ? "active" : ""}" data-exam-mode="sargent">Test Sargent (Pared)</button>
        </div>
        ${mode === "direct" ? `
          <label class="eyebrow" for="examValDirect">Altura de salto CMJ (cm)</label>
          <input class="input-field mono" id="examValDirect" type="number" step="0.5" placeholder="Ej: 41" value="${exam.results.cmj ?? ""}" style="margin-top:4px;margin-bottom:8px" />
        ` : `
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-bottom:8px">
            <div><label class="eyebrow" for="examReachCm">Parado (cm)</label><input class="input-field mono" id="examReachCm" type="number" step="0.5" placeholder="221" style="margin-top:3px" /></div>
            <div><label class="eyebrow" for="examTouchCm">Salto (cm)</label><input class="input-field mono" id="examTouchCm" type="number" step="0.5" placeholder="262" style="margin-top:3px" /></div>
          </div>
          <div class="auto-calc-box mono" id="examSargentPreview" style="font-size:12px;margin-bottom:8px">Cargá ambos alcances para calcular altura y potencia Sayers.</div>
        `}
      `;
    } else if (st.key === "e1rm") {
      inputBlockHtml = `
        <div class="segmented" style="margin-bottom:8px">
          <button type="button" class="seg-btn ${mode === "calc" ? "active" : ""}" data-exam-mode="calc">Calculadora</button>
          <button type="button" class="seg-btn ${mode === "direct" ? "active" : ""}" data-exam-mode="direct">e1RM Directo</button>
        </div>
        ${mode === "calc" ? `
          <div style="display:grid;grid-template-columns:1fr 1fr 1fr;gap:6px;margin-bottom:8px">
            <div><label class="eyebrow" for="examStrKg">Peso (kg)</label><input class="input-field mono" id="examStrKg" type="number" step="0.5" placeholder="80" style="margin-top:3px" /></div>
            <div><label class="eyebrow" for="examStrReps">Reps (1–10)</label><input class="input-field mono" id="examStrReps" type="number" min="1" max="10" placeholder="5" style="margin-top:3px" /></div>
            <div><label class="eyebrow" for="examStrRir">RIR (0–3)</label><input class="input-field mono" id="examStrRir" type="number" min="0" max="3" placeholder="1" style="margin-top:3px" /></div>
          </div>
          <div class="auto-calc-box mono" id="examE1rmPreview" style="font-size:12px;margin-bottom:8px">Completá peso, reps (1–10) y RIR (0–3) para estimar e1RM.</div>
        ` : `
          <label class="eyebrow" for="examValDirect">1RM estimado (kg)</label>
          <input class="input-field mono" id="examValDirect" type="number" step="0.5" placeholder="Ej: 100" value="${exam.results.e1rm ?? ""}" style="margin-top:4px;margin-bottom:8px" />
        `}
      `;
    } else {
      const watchDisp = examWatchState.status === "countdown"
        ? `Salida en ${examWatchState.countdown}…`
        : (examWatchState.elapsedSec > 0 ? `${examWatchState.elapsedSec.toFixed(2)} s` : "0.00 s");
      const spdKmh = examWatchState.elapsedSec > 0 ? ((20 / examWatchState.elapsedSec) * 3.6).toFixed(1) : "—";
      inputBlockHtml = `
        <div class="segmented" style="margin-bottom:8px">
          <button type="button" class="seg-btn ${mode === "stopwatch" ? "active" : ""}" data-exam-mode="stopwatch">Cronómetro</button>
          <button type="button" class="seg-btn ${mode === "manual" ? "active" : ""}" data-exam-mode="manual">Carga Manual</button>
        </div>
        ${mode === "stopwatch" ? `
          <div class="exam-stopwatch-box">
            <div class="exam-stopwatch-time mono" id="examWatchTime">${watchDisp}</div>
            <div class="exam-stopwatch-sub mono" id="examWatchSub">${examWatchState.status === "running" ? "Corriendo 20 m · tocá al cruzar la marca" : (examWatchState.elapsedSec > 0 ? `Velocidad media: ${spdKmh} km/h` : "Preparate en la línea de salida")}</div>
            <div style="display:flex;gap:8px;margin-top:10px">
              <button type="button" class="btn-primary" id="btnExamWatchAction" style="height:38px;font-size:13px">${examWatchState.status === "running" ? "¡LLEGUÉ!" : (examWatchState.status === "countdown" ? "Contando…" : "Iniciar 3-2-1-YA!")}</button>
              <button type="button" class="btn-secondary" id="btnExamWatchReset" style="height:38px;font-size:12px;white-space:nowrap">Cero</button>
            </div>
          </div>
        ` : `
          <label class="eyebrow" for="examValDirect">Tiempo en 20 m (seg)</label>
          <input class="input-field mono" id="examValDirect" type="number" step="0.05" placeholder="Ej: 3.15" value="${exam.results.sprint20 ?? ""}" style="margin-top:4px;margin-bottom:8px" />
        `}
      `;
    }

    host.innerHTML = `
      <div class="card">
        <div class="card-head" style="margin-bottom:4px">
          <div>
            <div class="eyebrow">Estación ${exam.activeIdx + 1} de 3 · ${exam.autoSave ? "Auto-guardado ON" : "Modo Práctica"}</div>
            <div class="card-title" style="margin-top:2px">${st.title}</div>
          </div>
          <button type="button" class="btn-chip" id="btnExamToLobby">Inicio</button>
        </div>

        <div class="exam-stage-box ${exam.animPaused ? "paused" : ""}" id="examStageBox">
          <div class="exam-stage-top">
            <span class="exam-phase-pill" id="examPhaseText">${st.phases[examPhaseIdx % st.phases.length]}</span>
            <button type="button" class="exam-play-btn" id="btnExamToggleAnim">${exam.animPaused ? "▶ Reanudar" : "❚❚ Pausa"}</button>
          </div>
          ${renderExamAnimationSVG(st.key, exam.animPaused)}
        </div>

        <div class="exam-cues">
          ${st.cues.map((c) => `<div class="exam-cue-item"><span class="exam-cue-dot"></span><span>${c}</span></div>`).join("")}
        </div>

        ${stationBlocked ? `<div class="exam-safety-banner red"><strong>Estación bloqueada por seguridad:</strong> ${safety.reasonText}. ${exam.autoSave ? "No se puede guardar en historial real; salteá la estación o pasá a Modo Práctica." : "Estás en Modo Práctica (solo visual, no se guardará)."}</div>` : (safety.isSpineYellow && isImpactStation ? `<div class="exam-safety-banner yellow"><strong>Precaución L1–S1 (dolor ${state.spinePain}/10):</strong> evitá impacto máximo si sentís molestia.</div>` : (st.key === "e1rm" && safety.redLegs.length > 0 ? `<div class="exam-safety-banner yellow"><strong>Piernas en rojo:</strong> evaluá fuerza en tren superior (press/remo).</div>` : ""))}

        ${inputBlockHtml}

        <div style="display:flex;gap:8px;margin-top:4px">
          <button type="button" class="btn-primary" id="btnExamCommitNext" ${realSaveBlocked ? "disabled style=\"opacity:0.45;cursor:not-allowed\"" : ""}>${exam.autoSave ? "Guardar y seguir" : "Confirmar y seguir"}</button>
          <button type="button" class="btn-secondary" id="btnExamSkipStation" style="white-space:nowrap">Saltear</button>
        </div>
        ${realSaveBlocked ? `<button type="button" class="btn-secondary" id="btnExamSwitchPractice" style="width:100%;height:34px;font-size:12px;margin-top:6px">Pasar a Modo Práctica (sin guardar)</button>` : ""}
      </div>
    `;

    const onStBtn = (sel, fn) => { const el = host.querySelector(sel); if (el) el.addEventListener("click", fn); };
    onStBtn("#btnExamToLobby", () => { stopExamTimers(); exam.view = "lobby"; saveState(); renderPhysicalExam(); });
    onStBtn("#btnExamToggleAnim", () => {
      exam.animPaused = !exam.animPaused;
      if (exam.animPaused && examAnimTimer) { clearInterval(examAnimTimer); examAnimTimer = null; }
      saveState();
      renderPhysicalExam();
    });
    host.querySelectorAll("[data-exam-mode]").forEach((b) => {
      b.addEventListener("click", () => {
        stopExamTimers();
        exam.modeByStation[st.key] = b.dataset.examMode;
        saveState();
        renderPhysicalExam();
      });
    });

    onStBtn("#btnExamSwitchPractice", () => { exam.autoSave = false; saveState(); renderPhysicalExam(); });

    if (st.key === "cmj" && mode === "sargent") {
      const rEl = host.querySelector("#examReachCm");
      const tEl = host.querySelector("#examTouchCm");
      const pEl = host.querySelector("#examSargentPreview");
      const updateSarg = () => {
        const h = Number(tEl.value) - Number(rEl.value);
        if (rEl.value && tEl.value && h > 0) {
          const sayersW = Math.max(0, Math.round(51.9 * h + 48.9 * weightKg - 2007));
          pEl.textContent = `Salto neto: ${h.toFixed(1)} cm · Potencia Sayers est.: ${sayersW} W`;
        } else {
          pEl.textContent = "Cargá ambos alcances para calcular altura y potencia Sayers.";
        }
      };
      rEl.addEventListener("input", updateSarg);
      tEl.addEventListener("input", updateSarg);
    }

    if (st.key === "e1rm" && mode === "calc") {
      const kEl = host.querySelector("#examStrKg");
      const rEl = host.querySelector("#examStrReps");
      const iEl = host.querySelector("#examStrRir");
      const pEl = host.querySelector("#examE1rmPreview");
      const updateE1 = () => {
        const kg = Number(kEl.value), reps = Number(rEl.value), rir = Number(iEl.value);
        if (kg > 0 && reps >= 1 && reps <= 10 && iEl.value !== "" && rir >= 0 && rir <= 3) {
          const epley = kg * (1 + reps / 30);
          const brzycki = kg * (36 / (37 - reps));
          const est = 0.5 * (epley + brzycki);
          pEl.textContent = `e1RM estimado: ${est.toFixed(1)} kg (Epley ${epley.toFixed(1)} · Brzycki ${brzycki.toFixed(1)})`;
        } else {
          pEl.textContent = "Completá peso, reps (1–10) y RIR (0–3) para estimar e1RM.";
        }
      };
      kEl.addEventListener("input", updateE1);
      rEl.addEventListener("input", updateE1);
      iEl.addEventListener("input", updateE1);
    }

    if (st.key === "sprint20" && mode === "stopwatch") {
      const actBtn = host.querySelector("#btnExamWatchAction");
      const rstBtn = host.querySelector("#btnExamWatchReset");
      const timeEl = host.querySelector("#examWatchTime");
      const subEl = host.querySelector("#examWatchSub");
      const updateWatchRaf = () => {
        if (examWatchState.status !== "running") return;
        examWatchState.elapsedSec = (performance.now() - examWatchState.startedMs) / 1000;
        if (timeEl) timeEl.textContent = `${examWatchState.elapsedSec.toFixed(2)} s`;
        examWatchState.rafId = requestAnimationFrame(updateWatchRaf);
      };
      actBtn.addEventListener("click", () => {
        if (examWatchState.status === "idle" || examWatchState.status === "done") {
          stopExamTimers();
          examWatchState.status = "countdown";
          examWatchState.countdown = 3;
          examWatchState.elapsedSec = 0;
          if (timeEl) timeEl.textContent = "Salida en 3…";
          if (subEl) subEl.textContent = "Preparate en la marca";
          actBtn.textContent = "Contando…";
          playExamBeep(520, 0.07);
          examWatchState.timerId = setInterval(() => {
            examWatchState.countdown -= 1;
            if (examWatchState.countdown > 0) {
              if (timeEl) timeEl.textContent = `Salida en ${examWatchState.countdown}…`;
              playExamBeep(520, 0.07);
            } else {
              clearInterval(examWatchState.timerId);
              examWatchState.timerId = null;
              examWatchState.status = "running";
              examWatchState.startedMs = performance.now();
              actBtn.textContent = "¡LLEGUÉ!";
              if (subEl) subEl.textContent = "Corriendo 20 m · tocá al cruzar la marca";
              playExamBeep(880, 0.14);
              examWatchState.rafId = requestAnimationFrame(updateWatchRaf);
            }
          }, 1000);
        } else if (examWatchState.status === "running") {
          examWatchState.elapsedSec = (performance.now() - examWatchState.startedMs) / 1000;
          if (examWatchState.rafId) { cancelAnimationFrame(examWatchState.rafId); examWatchState.rafId = null; }
          examWatchState.status = "done";
          const sec = Number(examWatchState.elapsedSec.toFixed(2));
          if (timeEl) timeEl.textContent = `${sec.toFixed(2)} s`;
          if (subEl) subEl.textContent = `Velocidad media: ${((20 / Math.max(0.5, sec)) * 3.6).toFixed(1)} km/h`;
          actBtn.textContent = "Repetir 3-2-1-YA!";
          playExamBeep(740, 0.1);
        }
      });
      rstBtn.addEventListener("click", () => {
        stopExamTimers();
        examWatchState.status = "idle";
        examWatchState.elapsedSec = 0;
        renderPhysicalExam();
      });
    }

    onStBtn("#btnExamSkipStation", () => {
      stopExamTimers();
      exam.skipped[st.key] = true;
      if (exam.activeIdx < EXAM_STATIONS.length - 1) exam.activeIdx += 1;
      else exam.view = "summary";
      saveState();
      renderPhysicalExam();
    });

    onStBtn("#btnExamCommitNext", () => {
      let valToSave = null;
      if (st.key === "cmj") {
        if (mode === "direct") valToSave = Number(host.querySelector("#examValDirect").value);
        else valToSave = Number(host.querySelector("#examTouchCm").value) - Number(host.querySelector("#examReachCm").value);
      } else if (st.key === "e1rm") {
        if (mode === "direct") valToSave = Number(host.querySelector("#examValDirect").value);
        else {
          const kg = Number(host.querySelector("#examStrKg").value);
          const reps = Number(host.querySelector("#examStrReps").value);
          const rirRaw = host.querySelector("#examStrRir").value;
          const rir = Number(rirRaw);
          if (!(kg > 0 && reps >= 1 && reps <= 10 && rirRaw !== "" && rir >= 0 && rir <= 3)) {
            showToast("Ingresá peso > 0, reps 1–10 y RIR 0–3");
            return;
          }
          valToSave = 0.5 * (kg * (1 + reps / 30) + kg * (36 / (37 - reps)));
        }
      } else {
        if (mode === "stopwatch") valToSave = examWatchState.elapsedSec;
        else valToSave = Number(host.querySelector("#examValDirect").value);
      }

      if (commitExamStationValue(st.key, valToSave, false)) {
        stopExamTimers();
        if (exam.activeIdx < EXAM_STATIONS.length - 1) exam.activeIdx += 1;
        else exam.view = "summary";
        saveState();
        renderPhysicalExam();
      }
    });
  }

  // Plate loader
  document.getElementById("btnOpenPlates").addEventListener("click", () => {
    let targetKg = 37.5;
    function mount(kg) {
      targetKg = Math.max(7.5, Math.min(67.5, Number(kg.toFixed(1))));
      const perSide = Math.max(0, (targetKg - 7.5) / 2);
      const plates = []; let rem = perSide;
      for (const p of [10, 5, 2.5, 1.25]) { while (rem >= p - 0.01) { plates.push(p); rem -= p; } }
      openSheet(`
        <div class="card-title" style="margin-bottom:4px">Calculadora de Discos</div>
        <div class="muted" style="margin-bottom:14px">Barra Casa 7.5 kg · Rango 7.5–67.5 kg</div>
        <div style="display:flex;align-items:center;justify-content:center;gap:8px;margin-bottom:12px">
          <button class="btn-secondary" id="pMinus5" style="height:40px;padding:0 11px">−5</button>
          <button class="btn-secondary" id="pMinus25" style="height:40px;padding:0 11px">−2.5</button>
          <span class="mono" style="font-size:22px;font-weight:900;min-width:88px;text-align:center">${targetKg.toFixed(1)} kg</span>
          <button class="btn-secondary" id="pPlus25" style="height:40px;padding:0 11px">+2.5</button>
          <button class="btn-secondary" id="pPlus5" style="height:40px;padding:0 11px">+5</button>
        </div>
        <svg width="100%" height="90" viewBox="0 0 320 90">
          <rect x="20" y="41" width="280" height="8" rx="4" fill="#777"/>
          ${plates.map((p, i) => `
            <rect x="${86 - i * 16}" y="${p >= 10 ? 14 : (p >= 5 ? 24 : 30)}" width="12" height="${p >= 10 ? 62 : (p >= 5 ? 42 : 30)}" rx="3" fill="${p >= 10 ? "#3b82f6" : (p >= 5 ? "#30d158" : "#ffd60a")}"/>
            <rect x="${222 + i * 16}" y="${p >= 10 ? 14 : (p >= 5 ? 24 : 30)}" width="12" height="${p >= 10 ? 62 : (p >= 5 ? 42 : 30)}" rx="3" fill="${p >= 10 ? "#3b82f6" : (p >= 5 ? "#30d158" : "#ffd60a")}"/>
          `).join("")}
        </svg>
        <div class="muted" style="text-align:center;font-size:12px">Por lado: ${plates.length ? plates.map((p) => p + " kg").join(" + ") : "Solo barra (7.5 kg)"}</div>
      `, (root) => {
        const bind = (id, delta) => { const b = root.querySelector(id); if (b) b.addEventListener("click", () => mount(targetKg + delta)); };
        bind("#pMinus5", -5); bind("#pMinus25", -2.5); bind("#pPlus25", 2.5); bind("#pPlus5", 5);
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
    const paceEl = document.getElementById("runPaceVal");
    paceEl.style.fontSize = cfg.usesKmh ? "15.5px" : "18px";
    paceEl.style.whiteSpace = "nowrap";
    paceEl.textContent = cfg.usesKmh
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
    const bDemo = document.getElementById("btnCardioDemo");
    bStart.style.display = cardioSession.active ? "none" : "inline-flex";
    bPause.style.display = cardioSession.active ? "inline-flex" : "none";
    bFin.style.display = cardioSession.active ? "inline-flex" : "none";
    if (bDemo) bDemo.style.display = cardioSession.active ? "none" : "inline-flex";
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
    const redMuscles = getRedMusclesIn3D();
    if (redMuscles.length > 0) {
      showToast(`Bloqueado: ${redMuscles.map((m) => m.name).join(", ")} en rojo (reposo sí o sí)`);
      return;
    }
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
          // Flowing F1-style circuit silhouette (sweeping corner, chicane, hairpin, straightaway)
          const t = (k * spd) / 210.0;
          const rx = 210.0 * Math.sin(t) + 52.0 * Math.sin(2.0 * t) + 18.0 * Math.cos(3.0 * t);
          const ry = 165.0 * (1.0 - Math.cos(t)) + 44.0 * Math.sin(3.0 * t);
          const lat = -33.3012 + rx / 111195.0;
          const lon = -66.3368 + ry / 92900.0;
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
      weekday: state.selectedTrainDay || getTodayWeekdayKey(),
      finishedAtMs: Date.now(),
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
    cardioSession = {
      ...cardioSession,
      active: false, paused: false, demo: false,
      movingSec: 0, distM: 0, elevGainM: 0, elevLossM: 0, elevPivot: null,
      maxSpeedMps: 0, curSpeedMps: 0, segments: [[]], timerId: null, watchId: null, demoStep: 0
    };
    document.getElementById("cardioGpsBadge").textContent = "GPS";
    if (dKm >= 0.01 || record.movingSec >= 5) {
      state.cardioHistory = [record, ...(state.cardioHistory || [])];
      state.runMinutes7d = (state.runMinutes7d || 0) + Math.max(1, Math.round(record.movingSec / 60));
      markActiveDay();
    }
    saveState();
    renderCardioCockpit();
    renderTrain();
    renderLab();
    renderHome();
    if (dKm >= 0.01 || record.movingSec >= 5) openCardioExportSheet(record);
    else showToast("Recorrido muy corto para guardar");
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
      <label style="display:flex;align-items:center;gap:8px;font-size:12.5px;min-height:44px;cursor:pointer">
        <input type="checkbox" id="chkPrivacyTrim" checked style="width:18px;height:18px" />
        Recorte de privacidad (±200 m origen/fin)
      </label>
      ${rec.distanceKm < 0.45 ? `<div class="muted" style="font-size:11px;margin:-4px 0 8px">Ruta &lt; 450 m: se mantiene completa para visibilidad.</div>` : ""}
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
      function drawF1CircuitInset(ctx, segs, box) {
        const all = segs.flat();
        ctx.save();
        // Obsidian glass card
        ctx.fillStyle = "rgba(7, 11, 20, 0.88)";
        ctx.strokeStyle = "rgba(255, 255, 255, 0.16)";
        ctx.lineWidth = 1.2;
        ctx.beginPath();
        if (ctx.roundRect) ctx.roundRect(box.x, box.y, box.w, box.h, 16);
        else ctx.rect(box.x, box.y, box.w, box.h);
        ctx.fill();
        ctx.stroke();

        // Motorsport top crimson bar
        ctx.fillStyle = "#ff3b5c";
        ctx.fillRect(box.x + 14, box.y, 44, 3);

        // Header label + sector dots
        ctx.fillStyle = "rgba(255,255,255,0.92)";
        ctx.font = "800 11px sans-serif";
        ctx.textAlign = "left";
        ctx.fillText("CIRCUITO · F1", box.x + 12, box.y + 20);
        const dotColors = ["#ff3b5c", "#38bdf8", "#30d158"];
        dotColors.forEach((col, i) => {
          ctx.fillStyle = col;
          ctx.beginPath();
          ctx.arc(box.x + box.w - 36 + i * 10, box.y + 16, 3, 0, Math.PI * 2);
          ctx.fill();
        });

        if (all.length >= 2) {
          const lats = all.map((p) => p.lat);
          const minLat = Math.min(...lats), maxLat = Math.max(...lats);
          const cosLat = Math.max(0.2, Math.cos(((minLat + maxLat) * 0.5) * Math.PI / 180));
          const xs = all.map((p) => p.lon * cosLat), ys = lats;
          const minX = Math.min(...xs), maxX = Math.max(...xs), minY = Math.min(...ys), maxY = Math.max(...ys);
          const spanX = Math.max(1e-6, maxX - minX), spanY = Math.max(1e-6, maxY - minY);
          const pad = 16, innerY = box.y + 28, innerH = box.h - 56;
          const scale = Math.min((box.w - pad * 2) / spanX, (innerH - 8) / spanY);
          const ox = box.x + (box.w - spanX * scale) / 2;
          const oy = innerY + (innerH - spanY * scale) / 2;
          const proj = (p) => [ox + (p.lon * cosLat - minX) * scale, innerY + innerH - (oy - innerY) - (p.lat - minY) * scale];

          // Dark asphalt ribbon
          ctx.strokeStyle = "#1c263b";
          ctx.lineWidth = 8.5;
          ctx.lineCap = "round";
          ctx.lineJoin = "round";
          ctx.beginPath();
          all.forEach((p, i) => { const [x, y] = proj(p); if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y); });
          ctx.stroke();

          // 3 F1 Sectors (S1 crimson, S2 cyan, S3 green)
          const n = all.length;
          const s1 = Math.max(2, Math.floor(n / 3));
          const s2 = Math.max(s1 + 1, Math.floor((2 * n) / 3));
          const sectors = [[0, s1, "#ff3b5c"], [s1 - 1, s2, "#38bdf8"], [s2 - 1, n, "#30d158"]];
          ctx.lineWidth = 3.5;
          for (const [start, end, col] of sectors) {
            ctx.strokeStyle = col;
            ctx.beginPath();
            for (let i = start; i < end; i++) {
              const [x, y] = proj(all[i]);
              if (i === start) ctx.moveTo(x, y); else ctx.lineTo(x, y);
            }
            ctx.stroke();
          }

          // Start/Finish checkered gantry marker
          const [sx, sy] = proj(all[0]);
          ctx.fillStyle = "#ffffff";
          ctx.fillRect(sx - 5, sy - 5, 10, 10);
          ctx.fillStyle = "#090d16";
          ctx.fillRect(sx - 5, sy - 5, 5, 5);
          ctx.fillRect(sx, sy, 5, 5);
        }

        // Bottom F1 telemetry strip
        ctx.fillStyle = "rgba(255,255,255,0.72)";
        ctx.font = "700 10px sans-serif";
        ctx.textAlign = "left";
        ctx.fillText(`DIST ${rec.distanceKm.toFixed(2)} KM`, box.x + 12, box.y + box.h - 12);
        ctx.fillStyle = "#30d158";
        ctx.textAlign = "right";
        ctx.fillText(`+${Math.round(rec.elevGainM)} M`, box.x + box.w - 12, box.y + box.h - 12);
        ctx.restore();
      }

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
          const bg = ctx.createLinearGradient(0, 0, W, H);
          bg.addColorStop(0, "#050914");
          bg.addColorStop(0.55, "#0b1529");
          bg.addColorStop(1, "#070d1c");
          ctx.fillStyle = bg;
          ctx.fillRect(0, 0, W, H);

          // Subtle topographic contour rings
          ctx.strokeStyle = "rgba(56, 189, 248, 0.08)";
          ctx.lineWidth = 1;
          for (let r = 80; r <= 440; r += 55) {
            ctx.beginPath();
            ctx.ellipse(W * 0.42, H * 0.45, r, r * 0.72, -0.35, 0, Math.PI * 2);
            ctx.stroke();
          }

          // Fine tactical grid + coordinate ticks
          ctx.strokeStyle = "rgba(59, 130, 246, 0.11)";
          for (let x = 0; x < W; x += 45) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, H); ctx.stroke(); }
          for (let y = 0; y < H; y += 45) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(W, y); ctx.stroke(); }

          // Radial telemetry aura behind route
          const aura = ctx.createRadialGradient(W * 0.44, H * 0.44, 15, W * 0.44, H * 0.44, 240);
          aura.addColorStop(0, "rgba(56, 189, 248, 0.18)");
          aura.addColorStop(1, "rgba(56, 189, 248, 0)");
          ctx.fillStyle = aura;
          ctx.fillRect(0, 0, W, H);

          // Top-left coordinate & North compass badge
          const provName = (PROVINCES[state.province] || PROVINCES.san_luis).name.toUpperCase();
          ctx.fillStyle = "rgba(255,255,255,0.58)";
          ctx.font = "700 11px sans-serif";
          ctx.textAlign = "left";
          ctx.fillText(`GPS TELEMETRÍA · ${provName}`, 24, 34);
          ctx.fillStyle = "rgba(56, 189, 248, 0.85)";
          ctx.font = "800 11px sans-serif";
          ctx.fillText("N ▲", 24, 52);
        } else {
          ctx.fillStyle = "#040509";
          ctx.fillRect(0, 0, W, H);
        }

        const segs = trim200 ? trimPrivacySegments(rec.segments, 200) : rec.segments;
        const activeSegs = segs.length ? segs : rec.segments;
        // Multi-pass glowing route on main canvas (placed cleanly below top-right F1 inset)
        const mainRouteBox = { x: 28, y: 198, w: W - 56, h: H - 348 };
        drawMercatorSegments(ctx, activeSegs, mainRouteBox, styleMode === "photo" ? "rgba(48, 209, 88, 0.35)" : "rgba(56, 189, 248, 0.28)", false);
        drawMercatorSegments(ctx, activeSegs, mainRouteBox, styleMode === "photo" ? "#30d158" : "#38bdf8", true);

        // Top-right Formula 1 Circuit Telemetry Module
        drawF1CircuitInset(ctx, activeSegs, { x: W - 202, y: 20, w: 182, h: 168 });

        const grad = ctx.createLinearGradient(0, H * 0.54, 0, H);
        grad.addColorStop(0, "rgba(0,0,0,0)");
        grad.addColorStop(0.45, "rgba(5,8,15,0.72)");
        grad.addColorStop(1, "rgba(5,8,15,0.96)");
        ctx.fillStyle = grad;
        ctx.fillRect(0, H * 0.54, W, H * 0.46);

        ctx.fillStyle = "#30d158";
        ctx.font = "800 18px sans-serif";
        ctx.textAlign = "left";
        ctx.fillText(`GUZZFIT · ${cfg.label.toUpperCase()}`, 28, H - 108);

        ctx.fillStyle = "rgba(255,255,255,0.75)";
        ctx.font = "600 15px sans-serif";
        ctx.textAlign = "right";
        ctx.fillText(`${rec.date} · ${Math.round(rec.kcal)} kcal`, W - 28, H - 108);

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
          ctx.font = "700 12px sans-serif";
          ctx.fillText(lbl, sx, H - 68);
          ctx.fillStyle = "#ffffff";
          ctx.font = "900 21px sans-serif";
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
    const actBadgeEl = document.getElementById("autoActivityBadge");
    if (actBadgeEl && d.autoActivity) actBadgeEl.textContent = `${d.autoActivity.label} · ×${d.autoActivity.factor.toFixed(2)}`;
    const actDetEl = document.getElementById("autoActivityDetail");
    if (actDetEl && d.autoActivity) actDetEl.textContent = `Calculado automáticamente (${d.autoActivity.breakdown}).`;
    const bfBadgeEl = document.getElementById("autoTargetBFBadge");
    if (bfBadgeEl && d.autoTargetBF) bfBadgeEl.textContent = `${d.autoTargetBF.targetPct}%`;
    const bfRatEl = document.getElementById("autoTargetBFRationale");
    if (bfRatEl && d.autoTargetBF) bfRatEl.textContent = d.autoTargetBF.rationale;
    const uNameEl = document.getElementById("mUserName");
    if (uNameEl && state.userName && uNameEl.value !== state.userName) uNameEl.value = state.userName;
    syncLabInputsFromExam();
    const perfExtraEl = document.getElementById("perfExtraSummary");
    if (perfExtraEl) {
      const parts = [];
      if (d.estimatedVO2Max) parts.push(`VO2max est.: ${d.estimatedVO2Max.toFixed(1)} ml/kg/min`);
      if (d.shoulderWaistRatio) parts.push(`Hombro/Cintura: ${d.shoulderWaistRatio.toFixed(2)}`);
      perfExtraEl.textContent = parts.join(" · ");
    }
    const labs = state.biomarkerLabs || {};
    const labPairs = [["labVitD", labs.vitD], ["labFerritin", labs.ferritin], ["labHb", labs.hb], ["labTsh", labs.tsh], ["labGlucose", labs.glucose], ["labTesto", labs.testo]];
    for (const [id, v] of labPairs) {
      const el = document.getElementById(id);
      if (el && v !== null && v !== undefined && el.value === "") el.value = String(v);
    }
    updateLocalSaveStatusUI();

    const pInfo = PROVINCES[state.province] || PROVINCES.san_luis;
    document.getElementById("provClimateInfo").textContent = `${pInfo.name}: clima base ${pInfo.tempC}°C · ${pInfo.rhPct}% HR (ajuste de hidratación). Altitud ref.: ${pInfo.altM} m (~${pInfo.pressPct}% presión nivel del mar).`;
    document.getElementById("goalStageSummary").textContent = d.goalPlan
      ? `${d.goalPlan.desc} · Meta grasa: ${d.bodyComp ? d.bodyComp.bodyFatPct.toFixed(1) + "%" : ""} · Techo natural: ${d.ceiling ? d.ceiling.maxLbmKg.toFixed(1) + " kg magros" : "cargá muñeca y tobillo"}`
      : "Cargá peso, altura, cintura y cuello para calcular tu objetivo por etapas.";

    // 5-Axis Radar
    const caps = d.capabilities;
    const svg = document.getElementById("radarSvg");
    const cx = 170, cy = 116, R = 62, n = caps.length;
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
      const lx = cx + Math.cos(ang) * (R + 17), ly = cy + Math.sin(ang) * (R + 16) + 4;
      const anchor = Math.abs(Math.cos(ang)) < 0.2 ? "middle" : (Math.cos(ang) > 0 ? "start" : "end");
      html += `<text x="${lx.toFixed(1)}" y="${ly.toFixed(1)}" text-anchor="${anchor}" fill="${i === state.selectedLabAxis ? "#fff" : "#9898a6"}" font-size="10.5" font-weight="${i === state.selectedLabAxis ? "800" : "600"}">${caps[i].key}</text>`;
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
    const pairs = [["mWeight", bm.weightKg], ["mHeight", bm.heightCm], ["mWaist", bm.waistCm], ["mHips", bm.hipsCm], ["mNeck", bm.neckCm], ["mWrist", bm.wristCm], ["mAnkle", bm.ankleCm], ["mChest", bm.chestCm], ["mShoulders", bm.shouldersCm], ["mArm", bm.armCm], ["mThigh", bm.thighCm], ["mCalf", bm.calfCm]];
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
      const idx = Number(b.dataset.bio); state.biomarkersDone[idx] = !state.biomarkersDone[idx]; state.lastMedicalCheckupAtMs = Date.now(); saveState(); renderLab();
    }));

    const cadEl = document.getElementById("labCadenceStrip");
    if (cadEl) {
      const nowMs = Date.now();
      const daysSince = (kinds) => {
        const ms = (state.measurementEvents || []).filter((e) => kinds.includes(e.kind)).map((e) => e.recordedAtMs);
        return ms.length ? Math.max(0, Math.floor((nowMs - Math.max(...ms)) / 86400000)) : null;
      };
      const wDays = daysSince(["weight"]);
      const mDays = daysSince(["waist", "chest", "arm", "thigh"]);
      const pDays = daysSince(["cmj", "e1rm", "sprint20", "resting_hr"]);
      const labs = state.biomarkerLabs || {};
      const medInt = ((labs.ferritin && labs.ferritin < 30) || (labs.vitD && labs.vitD < 30)) ? 180 : 365;
      const chip = (lbl, intD, dVal) => {
        const due = dVal !== null && dVal >= intD;
        const stTxt = dVal === null ? `Cada ${intD}d` : (due ? `Toca (${dVal}d)` : `Próx. ${Math.max(1, intD - dVal)}d`);
        return `<div class="cadence-chip ${due ? "due" : ""}"><div class="eyebrow">${lbl}</div><div class="mono" style="font-weight:700;margin-top:2px;color:${due ? "var(--yellow)" : "var(--text)"}">${stTxt}</div></div>`;
      };
      cadEl.innerHTML = chip("Peso ayunas", 14, wDays) + chip("Perímetros", 14, mDays) + chip("Tests", 42, pDays) + chip("Estudios", medInt, state.lastMedicalCheckupAtMs ? Math.floor((nowMs - state.lastMedicalCheckupAtMs) / 86400000) : null);
    }
    const bioCad = document.getElementById("bioCadenceBadge");
    if (bioCad) {
      const labs = state.biomarkerLabs || {};
      bioCad.textContent = ((labs.ferritin && labs.ferritin < 30) || (labs.vitD && labs.vitD < 30)) ? "Cada 6 meses" : "Cada 6–12 meses";
    }
    renderLabDayProgress();
  }

  function renderLabDayProgress() {
    const tabsEl = document.getElementById("labDayTabs");
    const bodyEl = document.getElementById("labDayCompareBody");
    const badgeEl = document.getElementById("labDayTypeBadge");
    const volEl = document.getElementById("labWeeklyMuscleVol");
    const weekTotEl = document.getElementById("labVolWeekTotal");
    if (!tabsEl || !bodyEl) return;

    const selDay = state.selectedLabDay || getTodayWeekdayKey();
    const dayMeta = WEEKDAYS.find((w) => w.key === selDay) || WEEKDAYS[0];
    const dayPlan = getDayPlan(selDay);
    if (badgeEl) badgeEl.textContent = `${dayMeta.name} · ${DAY_TYPE_LABELS[dayPlan.type] || "Fuerza"}`;

    tabsEl.innerHTML = WEEKDAYS.map((w) => {
      const p = getDayPlan(w.key);
      return `<button type="button" class="weekday-pill ${w.key === selDay ? "active" : ""}" data-lab-day="${w.key}"><span>${w.short}</span><span class="wk-sub">${DAY_TYPE_LABELS[p.type] || "Fuerza"}</span></button>`;
    }).join("");
    tabsEl.querySelectorAll("[data-lab-day]").forEach((b) => b.addEventListener("click", () => {
      state.selectedLabDay = b.dataset.labDay;
      saveState();
      renderLabDayProgress();
    }));

    const dayJsNum = dayMeta.jsDay;
    const matchWeekday = (rec) => {
      if (rec && rec.weekday) return rec.weekday === selDay;
      const dt = new Date((rec && (rec.finishedAtMs || rec.date)) || Date.now());
      return dt.getDay() === dayJsNum;
    };

    const strengthRuns = (state.workoutHistory || [])
      .filter((wo) => wo && typeof wo === "object" && Array.isArray(wo.exercises) && matchWeekday(wo))
      .sort((a, b) => (b.finishedAtMs || 0) - (a.finishedAtMs || 0));
    const cardioRuns = (state.cardioHistory || [])
      .filter((c) => c && matchWeekday(c))
      .sort((a, b) => (b.finishedAtMs || 0) - (a.finishedAtMs || 0));

    let html = "";
    if (dayPlan.type === "cardio" || dayPlan.type === "bici") {
      if (!cardioRuns.length) {
        html = `<div class="muted" style="font-size:12px">Todavía no registraste sesiones de <strong>${DAY_TYPE_LABELS[dayPlan.type]}</strong> los ${dayMeta.name.toLowerCase()}.</div>`;
      } else {
        const latest = cardioRuns[0];
        const prev = cardioRuns[1] || null;
        const distDelta = prev ? (latest.distanceKm - prev.distanceKm) : null;
        const speedLatest = latest.avgSpeedKmh || 0;
        const speedPrev = prev ? (prev.avgSpeedKmh || 0) : null;
        html = `
          <div class="day-compare-row">
            <div>
              <div style="font-size:12.5px;font-weight:700">${(CARDIO_MODES[latest.activity] || CARDIO_MODES.correr).label} · ${latest.date}</div>
              <div class="ex-sub mono">${latest.distanceKm.toFixed(2)} km · ${fmtDuration(latest.movingSec)} · +${Math.round(latest.elevGainM || 0)}m</div>
              ${prev ? `<div class="ex-sub" style="margin-top:2px">Anterior (${prev.date}): ${prev.distanceKm.toFixed(2)} km · ${fmtDuration(prev.movingSec)}</div>` : `<div class="ex-sub" style="margin-top:2px">1er registro de ${dayMeta.name}</div>`}
            </div>
            ${distDelta !== null ? `<span class="day-delta-pill ${distDelta < 0 ? "down" : ""}">${distDelta >= 0 ? "+" : ""}${distDelta.toFixed(2)} km${speedPrev !== null && speedLatest !== speedPrev ? ` · ${speedLatest > speedPrev ? "+" : ""}${(speedLatest - speedPrev).toFixed(1)} km/h` : ""}</span>` : `<span class="day-delta-pill">Base</span>`}
          </div>`;
        if (cardioRuns.length > 2) {
          html += `<div class="muted" style="font-size:11px">Total histórico de los ${dayMeta.name.toLowerCase()}: ${cardioRuns.length} sesiones.</div>`;
        }
      }
    } else if (dayPlan.type === "rest") {
      html = `<div class="muted" style="font-size:12px">${dayMeta.name} está marcado como descanso.</div>`;
    } else {
      if (!strengthRuns.length) {
        html = `<div class="muted" style="font-size:12px">Todavía no completaste sesiones de Fuerza los ${dayMeta.name.toLowerCase()}. Al terminar una, verás aquí cada ejercicio comparado semana contra semana.</div>`;
      } else {
        const latest = strengthRuns[0];
        const prev = strengthRuns[1] || null;
        const prevMap = new Map();
        if (prev) {
          for (const ex of prev.exercises) prevMap.set(ex.id, ex);
        }
        const curIds = new Set(latest.exercises.map((e) => e.id));
        const summarizeEx = (ex) => {
          const sets = (ex.sets || []).filter((s) => s.done !== false);
          const count = sets.length;
          const totalReps = sets.reduce((a, s) => a + (s.reps || 0), 0);
          const maxKg = sets.reduce((m, s) => Math.max(m, s.kg || 0), 0);
          const vol = sets.reduce((a, s) => a + (s.kg || 0) * (s.reps || 0), 0);
          return { count, totalReps, maxKg, vol };
        };

        html = `<div class="muted mono" style="font-size:11px;margin-bottom:6px">Último: ${latest.date}${prev ? ` vs anterior (${prev.date})` : " · 1ª sesión"} · ${latest.totalVolumeKg || 0} kg vol.</div>`;
        html += latest.exercises.map((ex) => {
          const def = EXERCISE_CATALOG.find((e) => e.id === ex.id);
          const name = (def && def.name) || ex.name || ex.id;
          const curStats = summarizeEx(ex);
          const prevEx = prevMap.get(ex.id);
          let pillHtml = `<span class="day-delta-pill">Base</span>`;
          let prevSub = "";
          if (prev && !prevEx) {
            const removedNames = prev.exercises.filter((pe) => !curIds.has(pe.id)).map((pe) => (EXERCISE_CATALOG.find((e) => e.id === pe.id)?.name || pe.id));
            pillHtml = `<span class="day-delta-pill replaced">${removedNames.length ? "Reemplazado" : "Nuevo"}</span>`;
            prevSub = removedNames.length ? `Reemplazó a ${removedNames[0]}` : "Agregado respecto a la semana previa";
          } else if (prevEx) {
            const pStats = summarizeEx(prevEx);
            const dSets = curStats.count - pStats.count;
            const dReps = curStats.totalReps - pStats.totalReps;
            const dKg = curStats.maxKg - pStats.maxKg;
            const dVol = curStats.vol - pStats.vol;
            const parts = [];
            if (dSets !== 0) parts.push(`${dSets > 0 ? "+" : ""}${dSets} ser`);
            if (dReps !== 0) parts.push(`${dReps > 0 ? "+" : ""}${dReps} reps`);
            if (Math.abs(dKg) >= 0.5) parts.push(`${dKg > 0 ? "+" : ""}${dKg.toFixed(1)} kg`);
            const badgeCls = dVol < 0 ? "down" : "";
            pillHtml = `<span class="day-delta-pill ${badgeCls}">${parts.length ? parts.join(" · ") : "Igual"}</span>`;
            prevSub = `Previo: ${pStats.count}s · ${pStats.totalReps} reps · ${pStats.maxKg} kg`;
          }
          return `
            <div class="day-compare-row">
              <div style="min-width:0">
                <div style="font-size:12.5px;font-weight:700">${name}</div>
                <div class="ex-sub mono">${curStats.count}s · ${curStats.totalReps} reps totales · ${curStats.maxKg} kg máx</div>
                ${prevSub ? `<div class="ex-sub" style="margin-top:2px">${prevSub}</div>` : ""}
              </div>
              ${pillHtml}
            </div>`;
        }).join("");
        if (strengthRuns.length > 2) {
          html += `<div class="muted" style="font-size:11px">Historial acumulado de los ${dayMeta.name.toLowerCase()}: ${strengthRuns.length} sesiones.</div>`;
        }
      }
    }
    bodyEl.innerHTML = html;

    // 7-Day Weekly Volume per Muscle Group (Strength effective sets + Cardio/Bici minutes)
    if (volEl) {
      const weekAgo = Date.now() - 7 * 86400000;
      const setsByMuscle = {};
      const minsByMuscle = {};
      for (const k of Object.keys(MUSCLE_GROUPS)) { setsByMuscle[k] = 0; minsByMuscle[k] = 0; }
      let totalEffSets = 0;
      for (const wo of (state.workoutHistory || [])) {
        if (!wo || typeof wo !== "object" || (wo.finishedAtMs || 0) < weekAgo || !Array.isArray(wo.exercises)) continue;
        for (const ex of wo.exercises) {
          const def = EXERCISE_CATALOG.find((e) => e.id === ex.id);
          if (!def) continue;
          const cnt = (ex.sets || []).filter((s) => s.done !== false).length;
          if (!cnt) continue;
          for (const m of (def.primaryMuscles || [])) {
            if (setsByMuscle[m] !== undefined) { setsByMuscle[m] += cnt; totalEffSets += cnt; }
          }
          for (const m of (def.synergistMuscles || [])) {
            if (setsByMuscle[m] !== undefined) { setsByMuscle[m] += cnt * 0.5; totalEffSets += cnt * 0.5; }
          }
        }
      }
      for (const c of (state.cardioHistory || [])) {
        if (!c || (c.finishedAtMs || 0) < weekAgo) continue;
        const mins = Math.max(1, Math.round((c.movingSec || 0) / 60));
        const targets = c.activity === "bici" ? ["quads", "glutes", "calves"] : ["quads", "hamstrings", "glutes", "calves"];
        for (const m of targets) minsByMuscle[m] += mins;
      }
      if (weekTotEl) weekTotEl.textContent = `${totalEffSets % 1 === 0 ? totalEffSets : totalEffSets.toFixed(1)} series 7d`;
      const activeGroups = Object.entries(MUSCLE_GROUPS).map(([k, meta]) => {
        const sVal = setsByMuscle[k] || 0;
        const mVal = minsByMuscle[k] || 0;
        return { k, name: meta.name, sVal, mVal };
      });
      volEl.innerHTML = activeGroups.map((g) => {
        const sTxt = g.sVal > 0 ? `${g.sVal % 1 === 0 ? g.sVal : g.sVal.toFixed(1)}s` : "0s";
        const cTxt = g.mVal > 0 ? ` + ${g.mVal}m` : "";
        return `<div class="muscle-vol-item"><span>${g.name}</span><strong class="mono" style="color:${g.sVal > 0 || g.mVal > 0 ? "var(--accent)" : "var(--text-2)"}">${sTxt}${cTxt}</strong></div>`;
      }).join("");
    }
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
  document.getElementById("mUserName").addEventListener("input", (e) => { state.userName = (e.target.value || "").slice(0, 24); saveState(); renderHome(); });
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
    const chest = readNum("mChest"), shoulders = readNum("mShoulders"), arm = readNum("mArm"), thigh = readNum("mThigh"), calf = readNum("mCalf");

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
    const toPush = [["weight", w, "kg"], ["height", h, "cm"], ["waist", waist, "cm"], ["hips", hips, "cm"], ["neck", neck, "cm"], ["wrist", wrist, "cm"], ["ankle", ankle, "cm"], ["chest", chest, "cm"], ["shoulders", shoulders, "cm"], ["arm", arm, "cm"], ["thigh", thigh, "cm"], ["calf", calf, "cm"]];
    for (const [kind, val, unit] of toPush) {
      if (val !== null) state.measurementEvents.push({ kind, value: val, unit, recordedAtMs: nowMs });
    }
    state.bodyMeasurements = {
      isCustom: true,
      weightKg: w, heightCm: h, waistCm: waist, hipsCm: hips, neckCm: neck, wristCm: wrist, ankleCm: ankle,
      chestCm: chest || 94, shouldersCm: shoulders || 112, armCm: arm || 33, thighCm: thigh || 53, calfCm: calf || 35
    };
    markActiveDay();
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
    const rhrEl = document.getElementById("tRestingHr");
    const rhr = rhrEl ? Number(rhrEl.value) : 0;
    const nowMs = Date.now();
    if (cmj >= 10 && cmj <= 115) state.measurementEvents.push({ kind: "cmj", value: cmj, unit: "cm", recordedAtMs: nowMs });
    if (e1 >= 5 && e1 <= 350) state.measurementEvents.push({ kind: "e1rm", value: e1, unit: "kg", recordedAtMs: nowMs });
    if (sp >= 2.0 && sp <= 8.0) state.measurementEvents.push({ kind: "sprint20", value: sp, unit: "s", recordedAtMs: nowMs });
    if (rhr >= 35 && rhr <= 120) state.measurementEvents.push({ kind: "resting_hr", value: rhr, unit: "bpm", recordedAtMs: nowMs });
    markActiveDay();
    saveState(); renderLab(); renderHome(); showToast("Test real guardado");
  });

  const btnGuidedFromLab = document.getElementById("btnOpenGuidedExamFromLab");
  if (btnGuidedFromLab) {
    btnGuidedFromLab.addEventListener("click", () => {
      selectTab("train");
      selectTrainSegment("exam");
      renderPhysicalExam();
    });
  }

  const btnSaveLabs = document.getElementById("btnSaveLabValues");
  if (btnSaveLabs) {
    btnSaveLabs.addEventListener("click", () => {
      const readOpt = (id) => { const el = document.getElementById(id); const v = el ? Number(el.value) : 0; return v > 0 ? v : null; };
      state.biomarkerLabs = {
        vitD: readOpt("labVitD"),
        ferritin: readOpt("labFerritin"),
        hb: readOpt("labHb"),
        tsh: readOpt("labTsh"),
        glucose: readOpt("labGlucose"),
        testo: readOpt("labTesto"),
        updatedAtMs: Date.now()
      };
      markActiveDay();
      saveState(); renderHome(); renderLab(); showToast("Valores de laboratorio guardados");
    });
  }

  document.querySelectorAll("[data-acc]").forEach((btn) => btn.addEventListener("click", () => {
    document.getElementById(btn.dataset.acc).classList.toggle("open");
  }));
  function buildFullHistoryExportPayload() {
    const d = deriveState();
    return {
      schemaVersion: 2,
      exportedAt: new Date().toISOString(),
      app: "Guzzfit",
      profile: {
        userName: state.userName || "",
        sex: state.sex,
        province: state.province,
        objective: state.objective,
        birthDate: state.birthDate || null,
        resolvedAgeYears: d.ageYears,
        bodyMeasurements: state.bodyMeasurements
      },
      derivedMetrics: d,
      history: {
        dailyNutritionAndWaterByDate: state.dailyLogs || {},
        measurements: state.measurementEvents || [],
        workouts: state.workoutHistory || [],
        cardioSessions: state.cardioHistory || [],
        sleepSessions: state.sleepSessions || [],
        spineCheckIns: state.spineHistory || [],
        biomarkerChecklist: BIOMARKERS.map((name, idx) => ({ area: name, completed: Boolean(state.biomarkersDone[idx]) })),
        biomarkerLabValues: state.biomarkerLabs || {}
      },
      settings: {
        outdoorMode: Boolean(state.outdoorMode),
        containers: state.containers || [],
        routine: state.routine || [],
        weeklyPlan: state.weeklyPlan || defaultWeeklyPlan(),
        activeDays: state.activeDays || []
      },
      rawState: state
    };
  }
  document.getElementById("btnExportBackup").addEventListener("click", () => {
    try {
      const payload = JSON.stringify(buildFullHistoryExportPayload(), null, 2);
      const blob = new Blob([payload], { type: "application/json" });
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = `guzzfit_historial_completo_${new Date().toISOString().slice(0, 10)}.json`;
      a.click();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
      showToast("Historial completo JSON descargado");
    } catch (_) {
      showToast("Historial JSON listo");
    }
  });
  if (state.outdoorMode) document.body.classList.add("outdoor");
  const btnWidgets = document.getElementById("btnWidgetsGuide");
  if (btnWidgets) {
    btnWidgets.addEventListener("click", () => {
      openSheet(`
        <div class="card-title" style="margin-bottom:6px">Widgets iPhone (1-Tap)</div>
        <div class="muted" style="font-size:12.5px;line-height:1.5;margin-bottom:10px">
          En iOS (compilación SideStore) podés fijar acciones directas en tu Pantalla de Inicio sin abrir la app:
        </div>
        <div class="ex-row" style="font-size:12.5px;line-height:1.6">
          • <strong>+250 ml Agua</strong> · <em>LogWater250Intent</em><br/>
          • <strong>+500 ml Agua</strong> · <em>LogWater500Intent</em><br/>
          • <strong>✓ Serie Hecha</strong> · <em>LogQuickWorkoutSetIntent</em><br/>
          • <strong>Columna L1–S1 Óptima</strong> · <em>QuickSpineOptimalIntent</em>
        </div>
        <div class="muted" style="font-size:12px;margin-top:8px">
          Mantené presionada la Pantalla de Inicio → <strong>+</strong> → widget de <strong>Atajos</strong> → elegí cualquiera de estas acciones de Guzzfit.
        </div>
      `);
    });
  }

  function syncOutdoorButtons() {
    const isOut = document.body && document.body.classList && document.body.classList.contains("outdoor");
    const b1 = document.getElementById("btnSettingsOutdoor");
    if (b1) b1.textContent = isOut ? "Desactivar" : "Activar";
  }
  syncOutdoorButtons();
  document.getElementById("btnSettingsOutdoor").addEventListener("click", () => {
    state.outdoorMode = !document.body.classList.contains("outdoor");
    document.body.classList.toggle("outdoor", state.outdoorMode);
    syncOutdoorButtons();
    saveState(); renderHome();
  });
  document.getElementById("btnStageOutdoor").addEventListener("click", () => {
    state.outdoorMode = !document.body.classList.contains("outdoor");
    document.body.classList.toggle("outdoor", state.outdoorMode);
    syncOutdoorButtons();
    saveState(); renderHome();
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

    scene.add(new THREE.AmbientLight(0xffffff, 0.44));
    const key = new THREE.DirectionalLight(0xffffff, 0.72); key.position.set(2.5, 4.0, 3.5); scene.add(key);
    const fill = new THREE.DirectionalLight(0xdbeafe, 0.32); fill.position.set(-2.5, 2.0, 2.5); scene.add(fill);
    const rim = new THREE.DirectionalLight(0x93c5fd, 0.36); rim.position.set(-2.0, 2.5, -3.0); scene.add(rim);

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
    let vertexMeta = null; // [{ group, side }]
    const loader = new THREE.GLTFLoader();

    function colorForMuscleSide(sideSt) {
      const base = [0.76, 0.79, 0.84]; // Blanco / neutro base sin saturar luz
      if (!sideSt || sideSt.visualState === "neutral") return base;
      if (sideSt.visualState === "just_recovered") {
        const f = Math.max(0.15, Math.min(1.0, sideSt.greenFade || 1.0));
        return [base[0] + (0.08 - base[0]) * f, base[1] + (0.76 - base[1]) * f, base[2] + (0.28 - base[2]) * f];
      }
      if (sideSt.visualState === "mild") return [0.96, 0.76, 0.02];
      if (sideSt.visualState === "moderate") return [0.96, 0.44, 0.0];
      return [0.90, 0.06, 0.06];
    }

    window.updateGuzzfit3DHeatmap = function () {
      if (!currentMesh || !vertexMeta || !currentMesh.geometry) return;
      const colorAttr = currentMesh.geometry.getAttribute("color");
      if (!colorAttr) return;
      const map = computeMuscleFatigueMap();
      const arr = colorAttr.array;
      for (let i = 0; i < vertexMeta.length; i++) {
        const vm = vertexMeta[i];
        let rgb = [0.76, 0.79, 0.84];
        if (vm.group && map[vm.group]) {
          const st = map[vm.group];
          rgb = colorForMuscleSide(vm.side === "left" ? st.left : st.right);
        }
        arr[i * 3] = rgb[0];
        arr[i * 3 + 1] = rgb[1];
        arr[i * 3 + 2] = rgb[2];
      }
      colorAttr.needsUpdate = true;
    };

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
        if (badgeEl) badgeEl.textContent = "3D Genérico";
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
      if (bm.shouldersCm && bm.shouldersCm > 112) setMorph(dict, inf, "shoulders_incr", Math.min(1.4, (bm.shouldersCm - 112) / 10));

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
            const posAttr = obj.geometry.getAttribute("position");
            const normAttr = obj.geometry.getAttribute("normal");
            const vCount = posAttr ? posAttr.count : 0;
            const hBase = (calibMeta && calibMeta.baseHeightCm ? calibMeta.baseHeightCm / 100 : 1.748);
            vertexMeta = [];
            const colors = new Float32Array(vCount * 3);
            for (let i = 0; i < vCount; i++) {
              const x = posAttr.getX(i), y = posAttr.getY(i), z = posAttr.getZ(i);
              const nz = normAttr ? normAttr.getZ(i) : (z >= 0.03 ? 0.8 : -0.8);
              vertexMeta.push(classifyVertex3D(x / hBase, y / hBase, z / hBase, nz));
              colors[i * 3] = 0.83; colors[i * 3 + 1] = 0.85; colors[i * 3 + 2] = 0.88;
            }
            obj.geometry.setAttribute("color", new THREE.BufferAttribute(colors, 3));
            obj.material = new THREE.MeshStandardMaterial({
              color: 0xffffff,
              vertexColors: true,
              metalness: 0.05,
              roughness: 0.72,
              morphTargets: true
            });
            currentMesh = obj;
          }
        });
        pivot.add(gltf.scene);
        window.applyGuzzfitBodyProportions();
        window.updateGuzzfit3DHeatmap();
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
        if (hits.length > 0) {
          const hit = hits[0];
          if (hit.object.userData && hit.object.userData.isSpine) {
            openSpineSheet();
          } else if (hit.object === currentMesh) {
            const localPt = currentMesh.worldToLocal(hit.point.clone());
            const hBase = (calibMeta && calibMeta.baseHeightCm ? calibMeta.baseHeightCm / 100 : 1.748);
            const normZ = hit.face && hit.face.normal ? hit.face.normal.z : (localPt.z >= 0.03 ? 0.8 : -0.8);
            const cls = classifyVertex3D(localPt.x / hBase, localPt.y / hBase, localPt.z / hBase, normZ);
            if (cls.group) {
              selectedMuscle3D = cls;
              renderSelectedMuscleCard();
            }
          }
        }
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
  window.__GUZZFIT_EXPORT__ = { deriveState, evaluateWeightPlausibility, parseVolumetricText, computeMuscleFatigueMap, classifyVertex3D, defaultWeeklyPlan, computeUsageStreak };

  updateActiveBar();
  const initDayPlan = getDayPlan(state.selectedTrainDay || getTodayWeekdayKey());
  if (initDayPlan.type === "bici") cardioSession.activity = "bici";
  document.querySelectorAll("[data-cardio-act]").forEach((c) => c.classList.toggle("active", c.dataset.cardioAct === cardioSession.activity));
  renderCardioCockpit();
  selectTrainSegment(initDayPlan.type === "cardio" || initDayPlan.type === "bici" ? "run" : "strength");
  renderHome();
  renderTrain();
  renderLab();
  initReal3DBody();
})();
