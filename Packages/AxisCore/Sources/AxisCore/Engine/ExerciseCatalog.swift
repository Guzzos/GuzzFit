import Foundation

/// Anonymized clinical exercise catalog calibrated for L1–S1 lumbar safety,
/// home equipment constraints, and 4-vector biomechanical scoring (0–3).
public enum ExerciseCatalog: Sendable {
    public static let allExercises: [ExerciseDefinition] = [
        // MARK: - Guided Spinal Warmup (0.0 fatigue/hypertrophy credit)
        ExerciseDefinition(
            id: "aplastando_pared",
            displayName: "Aplastando la pared",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 5.0,
            primaryMuscles: ["core_transverse"],
            stabilizerMuscles: ["spinal_erectors"],
            aliases: ["aplastando_la_pared"]
        ),
        ExerciseDefinition(
            id: "levantando_cielo",
            displayName: "Levantando el cielo",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 5.0,
            primaryMuscles: ["thoracic_extensors"],
            synergistMuscles: ["shoulders"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["levantando_el_cielo"]
        ),
        ExerciseDefinition(
            id: "gato_vaca",
            displayName: "Gato-Vaca (rango medio)",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 5.0,
            primaryMuscles: ["spine_mobility"],
            stabilizerMuscles: ["core_transverse"]
        ),

        // MARK: - Blocked Ballistic / Plyometric / Non-Bearing Barbell Exercises
        ExerciseDefinition(
            id: "arranque_colgado",
            displayName: "Arranque potencia colgado",
            vectors: SpineVectorScores(axial: 3, extensionFacet: 3, psoasL2Traction: 0, flexionTorsion: 1),
            isPlyometric: true,
            requiresBarbellBearings: true,
            safeSubstituteId: nil,
            phase1RpeCap: 0.0,
            preferredLoadMode: .barbell,
            primaryMuscles: ["quads", "glutes", "traps"],
            synergistMuscles: ["hamstrings", "delts"],
            stabilizerMuscles: ["spinal_erectors"],
            aliases: ["arranque_potencia_colgado"]
        ),
        ExerciseDefinition(
            id: "cargadas_colgado",
            displayName: "Cargadas potencia colgado",
            vectors: SpineVectorScores(axial: 2, extensionFacet: 2, psoasL2Traction: 0, flexionTorsion: 1),
            isPlyometric: true,
            requiresBarbellBearings: true,
            safeSubstituteId: nil,
            phase1RpeCap: 0.0,
            preferredLoadMode: .barbell,
            primaryMuscles: ["traps", "glutes", "hamstrings"],
            synergistMuscles: ["quads", "forearms"],
            stabilizerMuscles: ["spinal_erectors"],
            aliases: ["cargadas_potencia_colgado"]
        ),
        ExerciseDefinition(
            id: "salto_largo",
            displayName: "Salto largo sin impulso",
            vectors: SpineVectorScores(axial: 3, extensionFacet: 2, psoasL2Traction: 1, flexionTorsion: 1),
            isPlyometric: true,
            safeSubstituteId: nil,
            phase1RpeCap: 0.0,
            bodyweightFraction: 1.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["quads", "glutes"],
            synergistMuscles: ["hamstrings", "calves"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["salto_largo_sin_impulso"]
        ),
        ExerciseDefinition(
            id: "drop_jump",
            displayName: "Drop Jump / RSI",
            vectors: SpineVectorScores(axial: 3, extensionFacet: 2, psoasL2Traction: 1, flexionTorsion: 1),
            isPlyometric: true,
            safeSubstituteId: nil,
            phase1RpeCap: 0.0,
            bodyweightFraction: 1.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["quads", "calves", "glutes"],
            synergistMuscles: ["hamstrings"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["drop_jump_rsi"]
        ),
        ExerciseDefinition(
            id: "saltos_coordinativos",
            displayName: "Saltos coordinativos",
            vectors: SpineVectorScores(axial: 2, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            isPlyometric: true,
            safeSubstituteId: nil,
            phase1RpeCap: 0.0,
            bodyweightFraction: 1.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["calves"],
            synergistMuscles: ["quads"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "sprint_vmax",
            displayName: "Sprint Vmax",
            vectors: SpineVectorScores(axial: 2, extensionFacet: 2, psoasL2Traction: 2, flexionTorsion: 1),
            isSprint: true,
            safeSubstituteId: nil,
            phase1RpeCap: 0.0,
            bodyweightFraction: 1.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["hamstrings", "glutes", "calves"],
            synergistMuscles: ["quads"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["sprint_40m", "flying_sprint"]
        ),

        // MARK: - High-Risk Phase 1 Exercises with 1-Tap Safe Substitutions
        ExerciseDefinition(
            id: "pistol_squat",
            displayName: "Pistol Squat",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 1, flexionTorsion: 2),
            safeSubstituteId: "split_squat",
            phase1RpeCap: 8.0,
            bodyweightFraction: 0.85,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["quads"],
            synergistMuscles: ["glutes"],
            stabilizerMuscles: ["core_transverse", "adductors"],
            isUnilateral: true,
            aliases: ["pistol_squad"]
        ),
        ExerciseDefinition(
            id: "elevaciones_piernas",
            displayName: "Elevaciones de piernas",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 2, psoasL2Traction: 3, flexionTorsion: 1),
            safeSubstituteId: "dead_bug",
            phase1RpeCap: 7.5,
            bodyweightFraction: 0.40,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["rectus_abdominis", "iliopsoas"],
            synergistMuscles: ["obliques"],
            stabilizerMuscles: ["quads"]
        ),
        ExerciseDefinition(
            id: "lumbar_cama",
            displayName: "Lumbar - Cama",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 3, psoasL2Traction: 1, flexionTorsion: 0),
            safeSubstituteId: "bird_dog_glute_bridge",
            phase1RpeCap: 7.5,
            bodyweightFraction: 0.45,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["spinal_erectors"],
            synergistMuscles: ["glutes", "hamstrings"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "remo_1_mano_libre",
            displayName: "Dorsal - Mancuerna 45° / Remo 1 mano libre",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 2),
            safeSubstituteId: "remo_1_mano_apoyado_banco",
            phase1RpeCap: 8.0,
            preferredLoadMode: .oneDumbbell,
            primaryMuscles: ["lats", "mid_back"],
            synergistMuscles: ["biceps", "rear_delts"],
            stabilizerMuscles: ["spinal_erectors", "obliques"],
            isUnilateral: true,
            aliases: ["dorsal_mancuerna_45"]
        ),
        ExerciseDefinition(
            id: "press_militar_parado",
            displayName: "Press Militar Parado",
            vectors: SpineVectorScores(axial: 2, extensionFacet: 3, psoasL2Traction: 1, flexionTorsion: 0),
            safeSubstituteId: "press_sentado_respaldo",
            phase1RpeCap: 8.0,
            preferredLoadMode: .barbell,
            primaryMuscles: ["front_delts", "mid_delts"],
            synergistMuscles: ["triceps", "upper_chest"],
            stabilizerMuscles: ["core_transverse", "spinal_erectors"],
            aliases: ["press_militar_barra"]
        ),
        ExerciseDefinition(
            id: "calambres",
            displayName: "Calambres",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 1, flexionTorsion: 2),
            safeSubstituteId: "mcgill_curl_up",
            phase1RpeCap: 8.0,
            bodyweightFraction: 0.35,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["rectus_abdominis"],
            synergistMuscles: ["obliques"],
            stabilizerMuscles: ["hip_flexors"]
        ),
        ExerciseDefinition(
            id: "oblicuos_laterales",
            displayName: "Oblicuos laterales",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 1, flexionTorsion: 3),
            safeSubstituteId: "pallof_press_side_plank",
            phase1RpeCap: 8.0,
            bodyweightFraction: 0.35,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["obliques"],
            stabilizerMuscles: ["rectus_abdominis"],
            aliases: ["oblicuos_acostado"]
        ),
        ExerciseDefinition(
            id: "lagartijas_con_aplauso",
            displayName: "Lagartijas con aplauso",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            isPlyometric: true,
            safeSubstituteId: "flexiones_press_piso",
            phase1RpeCap: 8.0,
            bodyweightFraction: 0.65,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["chest"],
            synergistMuscles: ["triceps", "front_delts"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["lagartijas_aplauso"]
        ),
        ExerciseDefinition(
            id: "abs_con_disco",
            displayName: "Abs con disco / Abs bajos",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 2, psoasL2Traction: 3, flexionTorsion: 2),
            safeSubstituteId: "dead_bug",
            phase1RpeCap: 8.0,
            bodyweightFraction: 0.40,
            preferredLoadMode: .loosePlate,
            primaryMuscles: ["rectus_abdominis", "iliopsoas"],
            synergistMuscles: ["obliques"],
            stabilizerMuscles: ["quads"],
            aliases: ["abs_disco_bajos", "abdominales_completos"]
        ),
        ExerciseDefinition(
            id: "remo_pendlay",
            displayName: "Remo con barra estilo T / Pendlay",
            vectors: SpineVectorScores(axial: 2, extensionFacet: 0, psoasL2Traction: 1, flexionTorsion: 2),
            safeSubstituteId: "remo_1_mano_apoyado_banco",
            phase1RpeCap: 8.0,
            preferredLoadMode: .barbell,
            primaryMuscles: ["mid_back", "lats"],
            synergistMuscles: ["rear_delts", "biceps"],
            stabilizerMuscles: ["spinal_erectors", "hamstrings"],
            aliases: ["remo_barra_pendlay", "remo_barra_t"]
        ),
        ExerciseDefinition(
            id: "sentadilla_libre_barra",
            displayName: "Sentadilla libre con barra",
            vectors: SpineVectorScores(axial: 3, extensionFacet: 1, psoasL2Traction: 1, flexionTorsion: 2),
            requiresSquatRack: true,
            safeSubstituteId: "bulgarian_split_squat",
            phase1RpeCap: 8.0,
            bodyweightFraction: 1.0,
            preferredLoadMode: .barbell,
            primaryMuscles: ["quads", "glutes"],
            synergistMuscles: ["adductors"],
            stabilizerMuscles: ["spinal_erectors", "core_transverse"]
        ),
        ExerciseDefinition(
            id: "triceps_tras_nuca_mancuerna",
            displayName: "Tríceps tras nuca con mancuerna",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 2, psoasL2Traction: 0, flexionTorsion: 0),
            safeSubstituteId: "extensiones_triceps_barra",
            phase1RpeCap: 8.0,
            preferredLoadMode: .oneDumbbell,
            primaryMuscles: ["triceps"],
            stabilizerMuscles: ["core_transverse"]
        ),

        // MARK: - Conditional Hinge (RPE <= 7.5 in Phase 1)
        ExerciseDefinition(
            id: "peso_muerto_rumano",
            displayName: "Peso muerto rumano con barra",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 1),
            safeSubstituteId: "glute_bridge_neutro",
            phase1RpeCap: 7.5,
            preferredLoadMode: .barbell,
            primaryMuscles: ["hamstrings", "glutes"],
            synergistMuscles: ["spinal_erectors"],
            stabilizerMuscles: ["core_transverse", "forearms"],
            aliases: ["rdl"]
        ),

        // MARK: - Spine-Safe Phase 1 Exercises & Substitutes
        ExerciseDefinition(
            id: "split_squat",
            displayName: "Split Squat Neutro",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 1, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 0.85,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["quads", "glutes"],
            synergistMuscles: ["hamstrings"],
            stabilizerMuscles: ["core_transverse"],
            isUnilateral: true,
            aliases: ["split_squat_neutro"]
        ),
        ExerciseDefinition(
            id: "bulgarian_split_squat",
            displayName: "Sentadilla Búlgara Neutra",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 1, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 0.85,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["quads", "glutes"],
            synergistMuscles: ["hamstrings"],
            stabilizerMuscles: ["core_transverse"],
            isUnilateral: true,
            aliases: ["sentadilla_bulgara"]
        ),
        ExerciseDefinition(
            id: "zancadas_mancuernas",
            displayName: "Zancadas con mancuernas",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 1, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 0.80,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["quads", "glutes"],
            synergistMuscles: ["hamstrings", "adductors"],
            stabilizerMuscles: ["core_transverse", "calves"],
            isUnilateral: true
        ),
        ExerciseDefinition(
            id: "remo_1_mano_apoyado_banco",
            displayName: "Remo a 1 mano apoyado en banco",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 1),
            phase1RpeCap: 8.5,
            preferredLoadMode: .oneDumbbell,
            primaryMuscles: ["lats", "mid_back"],
            synergistMuscles: ["biceps", "rear_delts"],
            stabilizerMuscles: ["core_transverse"],
            isUnilateral: true,
            aliases: ["remo_apoyado_banco", "remo_mancuerna_1_mano"]
        ),
        ExerciseDefinition(
            id: "press_sentado_respaldo",
            displayName: "Press sentado con respaldo neutro",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["front_delts", "mid_delts"],
            synergistMuscles: ["triceps"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["press_landmine_semiarrodillado"]
        ),
        ExerciseDefinition(
            id: "press_inclinado_suelo",
            displayName: "Press inclinado / de piso",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .barbell,
            primaryMuscles: ["upper_chest"],
            synergistMuscles: ["front_delts", "triceps"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["press_inclinado", "press_piso"]
        ),
        ExerciseDefinition(
            id: "flexiones_press_piso",
            displayName: "Flexiones / Press de piso",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 0.65,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["chest"],
            synergistMuscles: ["triceps", "front_delts"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["flexiones_controladas"]
        ),
        ExerciseDefinition(
            id: "extensiones_triceps_barra",
            displayName: "Extensiones de tríceps con barra",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .barbell,
            primaryMuscles: ["triceps"],
            stabilizerMuscles: ["shoulder_stabilizers"]
        ),
        ExerciseDefinition(
            id: "elevaciones_laterales",
            displayName: "Elevaciones laterales",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .loosePlate,
            primaryMuscles: ["mid_delts"],
            synergistMuscles: ["upper_traps"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["elevaciones_laterales_mancuernas"]
        ),
        ExerciseDefinition(
            id: "curl_martillo_parado",
            displayName: "Curl martillo parado",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["brachialis", "biceps"],
            synergistMuscles: ["forearms"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["curl_martillo_mancuernas"]
        ),
        ExerciseDefinition(
            id: "curl_biceps_barra",
            displayName: "Curl de bíceps con barra",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .barbell,
            primaryMuscles: ["biceps"],
            synergistMuscles: ["brachialis", "forearms"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "pantorrillas_con_peso",
            displayName: "Pantorrillas con peso",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            bodyweightFraction: 0.85,
            preferredLoadMode: .oneDumbbell,
            primaryMuscles: ["calves"],
            stabilizerMuscles: ["foot_intrinsics"],
            isUnilateral: true,
            aliases: ["pantorrilleras_con_peso"]
        ),
        ExerciseDefinition(
            id: "dead_bug",
            displayName: "Dead Bug (Estabilidad L2)",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 0.25,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["core_transverse"],
            synergistMuscles: ["obliques"],
            stabilizerMuscles: ["rectus_abdominis"]
        ),
        ExerciseDefinition(
            id: "bird_dog_glute_bridge",
            displayName: "Bird-Dog / Glute Bridge Neutro",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 0.35,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["glutes", "spinal_stabilizers"],
            synergistMuscles: ["hamstrings"],
            stabilizerMuscles: ["core_transverse"],
            aliases: ["bird_dog", "glute_bridge_neutro"]
        ),
        ExerciseDefinition(
            id: "mcgill_curl_up",
            displayName: "McGill Curl-Up",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 1),
            phase1RpeCap: 8.5,
            bodyweightFraction: 0.20,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["rectus_abdominis"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "pallof_press_side_plank",
            displayName: "Pallof Press / McGill Side Plank",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 0.40,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["obliques", "core_transverse"],
            synergistMuscles: ["glute_med"],
            stabilizerMuscles: ["shoulders"],
            isUnilateral: true,
            aliases: ["pallof_press", "mcgill_side_plank"]
        ),

        // MARK: - Full Commercial Gym Catalog (Pecho, Espalda, Piernas, Hombros, Brazos, Core)
        ExerciseDefinition(
            id: "press_banca_barra",
            displayName: "Press de Banca Plano (Barra)",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .barbell,
            primaryMuscles: ["chest"],
            synergistMuscles: ["triceps", "shoulders"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "press_inclinado_mancuernas",
            displayName: "Press Inclinado con Mancuernas",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["chest"],
            synergistMuscles: ["shoulders", "triceps"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "press_pecho_maquina",
            displayName: "Press de Pecho en Máquina Convergente",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["chest"],
            synergistMuscles: ["triceps", "shoulders"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "aperturas_polea",
            displayName: "Aperturas en Polea / Peck Deck",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["chest"],
            synergistMuscles: ["shoulders"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "fondos_paralelas",
            displayName: "Fondos en Paralelas",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 1.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["chest", "triceps"],
            synergistMuscles: ["shoulders"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "jalon_pecho_polea",
            displayName: "Jalón al Pecho (Polea Alta)",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["lats"],
            synergistMuscles: ["biceps", "traps", "forearms"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "remo_polea_baja",
            displayName: "Remo en Polea Baja (Gironda)",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["lats", "traps"],
            synergistMuscles: ["biceps", "forearms"],
            stabilizerMuscles: ["spinal_erectors", "core_transverse"]
        ),
        ExerciseDefinition(
            id: "remo_maquina_pecho_apoyado",
            displayName: "Remo en Máquina Pecho Apoyado / T-Bar",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["lats", "traps"],
            synergistMuscles: ["biceps", "shoulders", "forearms"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "dominadas_pronas",
            displayName: "Dominadas Pronas / Asistidas",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            bodyweightFraction: 1.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["lats"],
            synergistMuscles: ["biceps", "traps", "forearms"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "pullover_polea",
            displayName: "Pull-Over en Polea Alta",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["lats"],
            synergistMuscles: ["triceps", "chest"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "face_pull_polea",
            displayName: "Face Pull en Polea",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["traps", "shoulders"],
            synergistMuscles: ["forearms"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "prensa_45",
            displayName: "Prensa de Piernas 45°",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["quads", "glutes"],
            synergistMuscles: ["hamstrings", "adductors"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "hack_squat_maquina",
            displayName: "Hack Squat en Máquina",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["quads"],
            synergistMuscles: ["glutes", "adductors"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "extension_cuadriceps",
            displayName: "Extensión de Cuádriceps en Máquina",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["quads"],
            synergistMuscles: [],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "curl_femoral_maquina",
            displayName: "Curl Femoral Sentado / Acostado",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["hamstrings"],
            synergistMuscles: ["calves"],
            stabilizerMuscles: ["glutes"]
        ),
        ExerciseDefinition(
            id: "hip_thrust_barra",
            displayName: "Hip Thrust (Barra / Máquina)",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .barbell,
            primaryMuscles: ["glutes"],
            synergistMuscles: ["hamstrings", "quads"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "aductores_maquina",
            displayName: "Aductores en Máquina",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["adductors"],
            synergistMuscles: ["quads"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "gemelos_maquina",
            displayName: "Elevación de Gemelos en Máquina",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["calves"],
            synergistMuscles: [],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "press_militar_mancuernas",
            displayName: "Press Militar Sentado (Mancuernas / Máquina)",
            vectors: SpineVectorScores(axial: 1, extensionFacet: 1, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["shoulders"],
            synergistMuscles: ["triceps", "traps"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "elevaciones_laterales_polea",
            displayName: "Elevaciones Laterales (Polea / Mancuernas)",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["shoulders"],
            synergistMuscles: ["traps"],
            stabilizerMuscles: ["core_transverse"],
            isUnilateral: true
        ),
        ExerciseDefinition(
            id: "pajaros_peck_deck",
            displayName: "Pájaros / Peck Deck Inverso",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["shoulders", "traps"],
            synergistMuscles: [],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "curl_barra_z",
            displayName: "Curl de Bíceps con Barra Z / Predicador",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .barbell,
            primaryMuscles: ["biceps"],
            synergistMuscles: ["forearms"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "curl_inclinado_mancuernas",
            displayName: "Curl Inclinado con Mancuernas",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .twoDumbbells,
            primaryMuscles: ["biceps"],
            synergistMuscles: ["forearms"],
            stabilizerMuscles: ["shoulders"],
            isUnilateral: true
        ),
        ExerciseDefinition(
            id: "extension_triceps_polea",
            displayName: "Extensión de Tríceps en Polea (Soga / Barra)",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 9.0,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["triceps"],
            synergistMuscles: ["forearms"],
            stabilizerMuscles: ["core_transverse"]
        ),
        ExerciseDefinition(
            id: "press_frances_z",
            displayName: "Press Francés con Barra Z",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 0),
            phase1RpeCap: 8.5,
            preferredLoadMode: .barbell,
            primaryMuscles: ["triceps"],
            synergistMuscles: ["forearms"],
            stabilizerMuscles: ["shoulders"]
        ),
        ExerciseDefinition(
            id: "crunch_polea_alta",
            displayName: "Crunch Abdominal en Polea Alta",
            vectors: SpineVectorScores(axial: 0, extensionFacet: 0, psoasL2Traction: 0, flexionTorsion: 1),
            phase1RpeCap: 8.5,
            preferredLoadMode: .bodyweight,
            primaryMuscles: ["core"],
            synergistMuscles: ["obliques"],
            stabilizerMuscles: ["lats"]
        ),
    ]

    public static let byNormalizedID: [String: ExerciseDefinition] = {
        var map: [String: ExerciseDefinition] = [:]
        for item in allExercises {
            map[normalizeID(item.id)] = item
            for alias in item.aliases {
                map[normalizeID(alias)] = item
            }
        }
        return map
    }()

    public static func normalizeID(_ raw: String) -> String {
        RioplatenseLexicon.foldDiacritics(raw)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")
    }

    public static func lookup(_ id: ExerciseID) -> ExerciseDefinition? {
        byNormalizedID[normalizeID(id)]
    }
}
