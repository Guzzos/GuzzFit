import SwiftUI
import UniformTypeIdentifiers
import AxisCore
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(UIKit)
import UIKit
#endif

/// Argentine FTS5 Nutrition View (`axis_foods.db` + EAN-779 + OCR label scan),
/// raw↔cooked yield toggle, Quick-4, Combos/Recipes, `+1 cda aceite`, `Repetir ayer`,
/// `Comida Social`, 21d Adaptive TDEE / 28d Canvas chart, and 3-state `% kcal` micronutrient coverage.
public struct NutritionView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    private enum NutritionSubTab: String, CaseIterable, Identifiable {
        case meals = "Comidas"
        case tech = "Perfil Técnico"
        var id: String { rawValue }
    }

    @State private var activeSubTab: NutritionSubTab = .meals
    @State private var activeMealSlot: String = "Almuerzo"
    @State private var showContainersSheet: Bool = false
    @State private var hasYesterdayMeals: Bool = false
    @State private var searchTask: Task<Void, Never>?
    @State private var searchText: String = ""
    @State private var searchResults: [FoodItem] = []
    @State private var selectedFood: FoodItem?
    @State private var gramInput: Double = 150.0
    @State private var convertToCooked: Bool = false

    // Barcode EAN-779 & OCR Label Scan
    @State private var eanInput: String = ""
    @State private var showBarcodeScannerSheet: Bool = false
    @State private var showOCRImageImporter: Bool = false
    @State private var scannerStatus: String?
    @State private var ocrDraft: ParsedNutritionLabelDraft?

    // Quick-4 Manual Entry
    @State private var showQuick4Sheet: Bool = false
    @State private var quick4Name: String = "Comida Rápida"
    @State private var quick4ProteinG: Double = 30.0
    @State private var quick4CarbsG: Double = 50.0
    @State private var quick4FatG: Double = 12.0

    // Combos / Recipes
    @State private var combos: [MealComboTemplate] = []
    @State private var showComboBuilder: Bool = false
    @State private var newComboName: String = "Desayuno Clásico"
    @State private var newComboKcal100g: Double = 180.0
    @State private var newComboProtein100g: Double = 12.0
    @State private var newComboCarbs100g: Double = 22.0
    @State private var newComboFat100g: Double = 5.0

    // 28d Trend & Adaptive TDEE
    @State private var trendDates: [String] = []
    @State private var trendIntakes: [Double?] = []
    @State private var trendWeights: [Double?] = []
    @State private var statusBanner: String?

    public init() {}

    private var adaptiveTDEE: AdaptiveTDEEResult {
        EnergyEngine.adaptiveTDEE(
            dailyIntakesKcal: trendIntakes,
            dailyFastedWeightsKg: trendWeights,
            holdOutActive: dailyStore.isHoldOutActive,
            previousTDEE: dailyStore.previousAdaptiveTDEE ?? dailyStore.prescription.calorieTarget
        )
    }

    private var microCoverage: [String: MicronutrientCoverageResult] {
        NutritionValidator.micronutrientCoverage(meals: dailyStore.todayMeals)
    }

    private var yesterdayLogicalDate: String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = LogicalClock.buenosAiresTimeZone
        let yesterday = cal.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        return LogicalClock.logicalDay(for: yesterday, cutoffHour: settingsStore.logicalCutoffHour)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: layout.cardSpacing) {
                    dailyMacroSummaryCard

                    Picker("Vista de nutrición", selection: $activeSubTab) {
                        ForEach(NutritionSubTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)

                    if activeSubTab == .meals {
                        mealSlotSelectorCard
                        searchAndBarcodeCard
                        DisclosureGroup("Más opciones · Quick-4, Combos y Registro") {
                            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                                quickActionsBarCard
                                combosAndRecipesCard
                                todayMealsLogCard
                            }
                            .padding(.top, 8)
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.textSecondary)
                        .padding(12)
                        .background(palette.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    } else {
                        fitiaProSignalsCard
                        lipidAndMicrosVisualCard
                        adaptiveTDEETrendCard
                        micronutrientCoverageCard
                    }
                }
                .padding(.horizontal, layout.horizontalPadding)
                .padding(.vertical, 10)
            }
            .background(palette.canvas)
            .navigationTitle("Nutrición")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Recipientes") {
                        showContainersSheet = true
                    }
                    .font(.caption.weight(.semibold))
                }
            }
            .onAppear {
                reloadNutritionContext()
            }
            .sheet(isPresented: $showContainersSheet) {
                containersCalibrationSheet
            }
            .sheet(item: $selectedFood) { food in
                foodPortionSheet(food)
            }
            .sheet(isPresented: $showQuick4Sheet) {
                quick4Modal
            }
            .sheet(isPresented: $showComboBuilder) {
                comboBuilderModal
            }
            .sheet(isPresented: $showBarcodeScannerSheet) {
                barcodeScannerSheet
            }
            .fileImporter(
                isPresented: $showOCRImageImporter,
                allowedContentTypes: [.image],
                allowsMultipleSelection: false
            ) { result in
                handleOCRLabelImport(result)
            }
        }
    }

    private var dailyMacroSummaryCard: some View {
        let targets = dailyStore.derivedState.nutritionTargets
        let kcalToday = dailyStore.totalCaloriesToday
        let targetKcal = max(1.0, targets.targetKcal)
        let pct = min(1.0, max(0.0, kcalToday / targetKcal))
        let remKcal = max(0, Int((targetKcal - kcalToday).rounded()))
        let proteinToday = dailyStore.totalProteinTodayG
        let carbsToday = dailyStore.todayMeals.reduce(0.0) { $0 + $1.totalCarbsG }
        let fatToday = dailyStore.todayMeals.reduce(0.0) { $0 + $1.totalFatG }

        return AxisCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .stroke(palette.surfaceElevated, lineWidth: 7)
                        Circle()
                            .trim(from: 0, to: pct)
                            .stroke(
                                LinearGradient(
                                    colors: [palette.trafficGreen, palette.accent],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                style: StrokeStyle(lineWidth: 7, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 1) {
                            Text("\(Int((pct * 100).rounded()))%")
                                .font(.headline.weight(.black).monospacedDigit())
                                .foregroundStyle(palette.textPrimary)
                            Text("del día")
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                    .frame(width: 82, height: 82)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("ENERGÍA HOY")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(palette.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(Int(kcalToday.rounded()))")
                                .font(.title2.weight(.black).monospacedDigit())
                                .foregroundStyle(palette.textPrimary)
                            Text("/ \(Int(targetKcal.rounded())) kcal")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(palette.textSecondary)
                        }
                        Text(remKcal > 0 ? "Restan \(remKcal) kcal" : "Objetivo diario cubierto")
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                        Button {
                            dailyStore.addHydrationMl(250)
                            statusBanner = "+250 ml de agua agregados."
                        } label: {
                            Text("Agua: \(Int(dailyStore.waterIntakeMlToday.rounded())) / \(Int(targets.hydrationTargetMl.rounded())) ml +")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(palette.accent)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(palette.accent.opacity(0.14))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 10) {
                    macroChip("Proteína", current: proteinToday, target: targets.proteinG, tint: palette.accent)
                    macroChip("Carbos", current: carbsToday, target: targets.carbsG, tint: palette.trafficGreen)
                    macroChip("Grasas", current: fatToday, target: targets.fatTargetG, tint: palette.trafficYellow)
                }

                Text(targets.climateNote)
                    .font(.caption2)
                    .foregroundStyle(palette.textSecondary)

                if let statusBanner {
                    Text(statusBanner)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficGreen)
                }
            }
        }
    }

    private var mealSlotSelectorCard: some View {
        let targets = dailyStore.derivedState.nutritionTargets
        let slots: [(name: String, share: Double)] = [
            ("Desayuno", 0.25),
            ("Almuerzo", 0.35),
            ("Merienda", 0.15),
            ("Cena", 0.25)
        ]
        return VStack(spacing: 10) {
            ForEach(slots, id: \.name) { slot in
                let slotMeals = dailyStore.todayMeals.filter { ($0.mealSlot ?? "Almuerzo") == slot.name }
                let slotKcal = slotMeals.reduce(0.0) { $0 + $1.totalKcal }
                let slotTarget = max(150.0, targets.targetKcal * slot.share)
                let isSelected = activeMealSlot == slot.name
                AxisCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(slot.name)
                                    .font(AxisTypography.cardTitle)
                                    .foregroundStyle(palette.textPrimary)
                                Text("\(Int(slotKcal.rounded())) / \(Int(slotTarget.rounded())) kcal")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            Button {
                                activeMealSlot = slot.name
                                showBarcodeScannerSheet = true
                            } label: {
                                Image(systemName: "barcode.viewfinder")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(palette.accent)
                                    .frame(width: 34, height: 34)
                                    .background(palette.surfaceElevated)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                activeMealSlot = slot.name
                            } label: {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(isSelected ? palette.trafficGreen : palette.accent)
                            }
                            .buttonStyle(.plain)
                        }

                        if !slotMeals.isEmpty {
                            ForEach(slotMeals) { meal in
                                HStack {
                                    Text(meal.foodName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(palette.textPrimary)
                                    Spacer()
                                    Text("\(Int(meal.weightGrams))g · \(Int(meal.totalKcal)) kcal")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var fitiaProSignalsCard: some View {
        let targets = dailyStore.derivedState.nutritionTargets
        let intake = todayIntake
        let coveragePct = intake.coveragePct(for: "sugars")
        let todayCardioMin = dailyStore.recentRunMinutesByLogicalDate[dailyStore.logicalDate] ?? 0.0
        let microT = MicronutrientEngine.targets(
            ageYears: dailyStore.derivedState.resolvedAgeYears,
            sex: dailyStore.athleteGoal.sex,
            weightKg: dailyStore.snapshot.massKg,
            cardioMinutesToday: todayCardioMin
        )
        let signals = MicronutrientEngine.evaluatePhysiologicalSignals(
            intake: intake,
            targets: microT,
            macroTargets: targets,
            waterMl: dailyStore.waterIntakeMlToday,
            sleepHours: dailyStore.derivedState.sleep.lastNightHours,
            lastCaffeineHoursAgo: dailyStore.derivedState.sleep.caffeineFractionRemaining > 0.5 ? 2.0 : 10.0,
            cardioMinutesToday: todayCardioMin
        )

        return VStack(spacing: layout.cardSpacing) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                signalPulseCard(
                    title: "Recuperación",
                    verdict: signals.muscleRecoveryVerdict,
                    note: signals.muscleRecoveryNote
                )
                signalPulseCard(
                    title: "Sueño y SNC",
                    verdict: signals.sleepCnsVerdict,
                    note: signals.sleepCnsNote
                )
                signalPulseCard(
                    title: "Hormonal",
                    verdict: signals.hormonalVerdict,
                    note: signals.hormonalNote
                )
                signalPulseCard(
                    title: "Piel y Electrolitos",
                    verdict: signals.electrolyteSkinVerdict,
                    note: signals.electrolyteSkinNote
                )
            }

            AxisCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Azúcares, Carbos y Fibra")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("Cobertura DB \(Int(coveragePct.rounded()))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(palette.textSecondary)
                    }
                    meterRow("Azúcar añadido (est.)", value: intake.addedSugarG, target: targets.addedSugarMaxG, unit: "g máx", tint: intake.addedSugarG > targets.addedSugarMaxG ? palette.trafficRed : palette.trafficGreen)
                    meterRow("Fructosa natural", value: intake.naturalSugarG, target: 40.0, unit: "g", tint: palette.trafficGreen)
                    meterRow("Fibra dietética", value: intake.fiberG, target: targets.fiberMinG, unit: "g mín", tint: palette.accent)
                    HStack {
                        Text("Carbos netos: \(Int(intake.netCarbsG.rounded())) g")
                        Spacer()
                        Text("Leucina est.: \(String(format: "%.1f", intake.leucineEstG)) / \(Int(microT.leucineDailyG)) g")
                    }
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }

    private var lipidAndMicrosVisualCard: some View {
        let intake = todayIntake
        let todayCardioMin = dailyStore.recentRunMinutesByLogicalDate[dailyStore.logicalDate] ?? 0.0
        let microT = MicronutrientEngine.targets(
            ageYears: dailyStore.derivedState.resolvedAgeYears,
            sex: dailyStore.athleteGoal.sex,
            weightKg: dailyStore.snapshot.massKg,
            cardioMinutesToday: todayCardioMin
        )
        let sum = max(0.01, intake.satFatG + intake.monoFatG + intake.polyFatG)

        return VStack(spacing: layout.cardSpacing) {
            AxisCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Perfil Lipídico y Omega-3")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text("Colesterol \(Int(intake.cholesterolMg.rounded())) mg")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(palette.textSecondary)
                    }
                    GeometryReader { geo in
                        HStack(spacing: 2) {
                            Rectangle().fill(palette.trafficYellow).frame(width: max(4, geo.size.width * CGFloat(intake.satFatG / sum)))
                            Rectangle().fill(palette.trafficGreen).frame(width: max(4, geo.size.width * CGFloat(intake.monoFatG / sum)))
                            Rectangle().fill(palette.accent).frame(maxWidth: .infinity)
                        }
                        .clipShape(Capsule())
                    }
                    .frame(height: 10)
                    HStack {
                        Text("Sat: \(Int(intake.satFatG.rounded()))g").foregroundStyle(palette.trafficYellow)
                        Spacer()
                        Text("Mono: \(Int(intake.monoFatG.rounded()))g").foregroundStyle(palette.trafficGreen)
                        Spacer()
                        Text("Poli: \(Int(intake.polyFatG.rounded()))g").foregroundStyle(palette.accent)
                    }
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    meterRow("Omega-3 (antiinflamatorio)", value: intake.omega3G, target: microT.omega3G, unit: "g", tint: palette.accent)
                }
            }

            AxisCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Micronutrientes por Objetivo")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        if let ratio = intake.sodiumPotassiumRatio {
                            Text("Na:K \(String(format: "%.2f", ratio))")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(ratio > 1.25 ? palette.trafficYellow : palette.trafficGreen)
                        }
                    }

                    Text("Sueño y SNC")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(palette.accent)
                    HStack(spacing: 8) {
                        microProgressTile("Magnesio", value: intake.magnesiumMg, target: microT.magnesiumMg, unit: "mg", cov: intake.coveragePct(for: "magnesium"))
                        microProgressTile("Vit. B6", value: intake.vitB6Mg, target: microT.vitB6Mg, unit: "mg", cov: intake.coveragePct(for: "vit_b6"), decimals: 1)
                    }

                    Text("Músculo y Hormonas")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(palette.accent)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        microProgressTile("Zinc", value: intake.zincMg, target: microT.zincMg, unit: "mg", cov: intake.coveragePct(for: "zinc"), decimals: 1)
                        microProgressTile("Vit. D", value: intake.vitDUg, target: microT.vitDUg, unit: "µg", cov: intake.coveragePct(for: "vit_d"), decimals: 1)
                        microProgressTile("Vit. C", value: intake.vitCMg, target: microT.vitCMg, unit: "mg", cov: intake.coveragePct(for: "vit_c"))
                        microProgressTile("Omega-3", value: intake.omega3G, target: microT.omega3G, unit: "g", cov: intake.coveragePct(for: "omega3"), decimals: 1)
                    }

                    Text("Oxígeno y Energía")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(palette.accent)
                    HStack(spacing: 8) {
                        microProgressTile("Hierro", value: intake.ironMg, target: microT.ironMg, unit: "mg", cov: intake.coveragePct(for: "iron"), decimals: 1)
                        microProgressTile("Vit. B12", value: intake.vitB12Ug, target: microT.vitB12Ug, unit: "µg", cov: intake.coveragePct(for: "vit_b12"), decimals: 1)
                        microProgressTile("Folato", value: intake.folateUg, target: microT.folateUg, unit: "µg", cov: intake.coveragePct(for: "folate"))
                    }

                    Text("Electrolitos y Huesos L1–S1")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(palette.accent)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        microProgressTile("Potasio", value: intake.potassiumMg, target: microT.potassiumMg, unit: "mg", cov: intake.coveragePct(for: "potassium"))
                        microProgressTile("Sodio", value: intake.sodiumMg, target: microT.sodiumTargetMg, unit: "mg", cov: intake.coveragePct(for: "sodium"))
                        microProgressTile("Calcio", value: intake.calciumMg, target: microT.calciumMg, unit: "mg", cov: intake.coveragePct(for: "calcium"))
                        microProgressTile("Fósforo", value: intake.phosphorusMg, target: microT.phosphorusMg, unit: "mg", cov: intake.coveragePct(for: "phosphorus"))
                    }
                }
            }
        }
    }

    private func signalPulseCard(title: String, verdict: HormoneAndAcneVerdict, note: String) -> some View {
        let tint: Color = switch verdict {
        case .optimal: palette.trafficGreen
        case .watch: palette.trafficYellow
        case .alert: palette.trafficRed
        }
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Text(verdict.rawValue)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(tint)
            }
            Text(note)
                .font(.caption2)
                .foregroundStyle(palette.textSecondary)
                .lineLimit(4)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(tint.opacity(0.35), lineWidth: 1))
    }

    private func meterRow(_ label: String, value: Double, target: Double, unit: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.caption).foregroundStyle(palette.textSecondary)
                Spacer()
                Text("\(Int(value.rounded())) / \(Int(target.rounded())) \(unit)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
            }
            ProgressView(value: min(1.0, max(0.0, value / max(1.0, target))))
                .tint(tint)
        }
    }

    private func microProgressTile(
        _ name: String,
        value: Double,
        target: Double,
        unit: String,
        cov: Double,
        decimals: Int = 0
    ) -> some View {
        let pct = min(1.0, max(0.0, value / max(0.01, target)))
        let valStr = cov <= 0 && value == 0
            ? "Sin dato"
            : String(format: "%.\(decimals)f %@", value, unit)
        let metaStr = String(format: "Meta %.\(decimals)f %@", target, unit)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name).font(.caption2.weight(.bold)).foregroundStyle(palette.textSecondary)
                Spacer()
                Text("\(Int((pct * 100).rounded()))%").font(.caption2.monospacedDigit()).foregroundStyle(palette.textSecondary)
            }
            Text(valStr)
                .font(.subheadline.weight(.black).monospacedDigit())
                .foregroundStyle(cov <= 0 && value == 0 ? palette.textSecondary : palette.textPrimary)
            ProgressView(value: pct)
                .tint(pct >= 0.85 ? palette.trafficGreen : (pct >= 0.5 ? palette.accent : palette.trafficYellow))
            Text(metaStr).font(.caption2).foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var containersCalibrationSheet: some View {
        NavigationStack {
            List {
                Section {
                    Text("Medí una vez tu vaso o taper con agua de una botella con etiqueta (ml) o regla (cm) para registrar sin balanza.")
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                }
                ForEach(dailyStore.userContainers, id: \.id) { containerSpec in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(containerSpec.name).font(.subheadline.weight(.semibold))
                            Text(containerSpec.calibrated ? "Calibrado · ±12%" : "Referencia · ±22%")
                                .font(.caption2)
                                .foregroundStyle(containerSpec.calibrated ? palette.trafficGreen : palette.textSecondary)
                        }
                        Spacer()
                        HStack(spacing: 8) {
                            Button("-25") {
                                dailyStore.saveCalibratedContainer(UserContainerSpec(
                                    id: containerSpec.id,
                                    name: containerSpec.name,
                                    volumeMl: max(50, containerSpec.volumeMl - 25),
                                    calibrated: true
                                ))
                            }
                            .buttonStyle(.bordered)
                            Text("\(Int(containerSpec.volumeMl)) ml")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                            Button("+25") {
                                dailyStore.saveCalibratedContainer(UserContainerSpec(
                                    id: containerSpec.id,
                                    name: containerSpec.name,
                                    volumeMl: containerSpec.volumeMl + 25,
                                    calibrated: true
                                ))
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            .navigationTitle("Mis Recipientes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { showContainersSheet = false }
                }
            }
        }
    }

    private func macroChip(_ title: String, current: Double, target: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.weight(.bold))
                .foregroundStyle(palette.textSecondary)
            Text("\(Int(current.rounded()))/\(Int(target.rounded()))g")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(palette.textPrimary)
            ProgressView(value: min(1.0, max(0.0, current / max(1.0, target))))
                .tint(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var todayIntake: DailyNutrientIntake {
        MicronutrientEngine.aggregate(meals: dailyStore.todayMeals)
    }

    private var quickActionsBarCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        showQuick4Sheet = true
                    } label: {
                        Label("Carga rápida", systemImage: "plus.circle.fill")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        dailyStore.addHydrationMl(500)
                    } label: {
                        Label("+500 ml", systemImage: "drop.fill")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)

                    if hasYesterdayMeals {
                        Button {
                            repeatYesterdayMeals()
                        } label: {
                            Label("Repetir ayer", systemImage: "arrow.uturn.backward")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private var searchAndBarcodeCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Buscar alimento")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                HStack(spacing: 8) {
                    TextField("Buscar alimento (ej. bife, mate, avena, atún)...", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: searchText) { _, newValue in
                            runFoodSearch(newValue)
                        }

                    Button {
                        runFoodSearch(searchText)
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                }

                HStack(spacing: 8) {
                    TextField("EAN 779...", text: $eanInput)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)

                    Button("Buscar EAN") {
                        Task { await lookupEAN(eanInput) }
                    }
                    .buttonStyle(.bordered)
                    .frame(minHeight: 44)

                    Button {
                        _ = container.videoAnalysisService.configureBarcodeScanner()
                        container.videoAnalysisService.startSession()
                        showBarcodeScannerSheet = true
                    } label: {
                        Image(systemName: "barcode.viewfinder")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showOCRImageImporter = true
                    } label: {
                        Image(systemName: "text.viewfinder")
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }

                if let scannerStatus {
                    Text(scannerStatus)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficYellow)
                }

                if let ocrDraft, let k = ocrDraft.kcal100g {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(String(format: "Borrador OCR: %.0f kcal · P %.1f · C %.1f · G %.1f (por 100 g)", k, ocrDraft.protein100g ?? 0, ocrDraft.carbs100g ?? 0, ocrDraft.fat100g ?? 0))
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textPrimary)
                        if let warn = ocrDraft.validationResult?.warning {
                            Text(warn)
                                .font(.caption2)
                                .foregroundStyle(palette.trafficYellow)
                        }
                        Button("Registrar borrador OCR (100 g)") {
                            logCustomMeal(
                                name: "Etiqueta OCR",
                                kcal100g: k,
                                protein100g: ocrDraft.protein100g ?? 0,
                                carbs100g: ocrDraft.carbs100g ?? 0,
                                fat100g: ocrDraft.fat100g ?? 0,
                                grams: 100.0,
                                badge: .userCustom
                            )
                            self.ocrDraft = nil
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(8)
                    .background(palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                if !searchResults.isEmpty {
                    ForEach(searchResults.prefix(8)) { food in
                        Button {
                            selectedFood = food
                            gramInput = food.servingGrams ?? 100.0
                            convertToCooked = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(food.nameEs)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.textPrimary)
                                    Text("\(food.source.rawValue) · \(Int(food.kcal100g)) kcal · P \(String(format: "%.1f", food.protein100g))g / 100g")
                                        .font(.caption2)
                                        .foregroundStyle(palette.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(palette.accent)
                            }
                            .padding(.vertical, 6)
                            .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var combosAndRecipesCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Combos y Recetas Guardadas")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Button("+ Nuevo Combo") {
                        showComboBuilder = true
                    }
                    .font(.caption.weight(.bold))
                }

                if combos.isEmpty {
                    Text("Creá combos frecuentes (ej. Desayuno Clásico o Merienda Mate) para registrar en 1 tap.")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                } else {
                    ForEach(combos) { combo in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(combo.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                Text(String(format: "%.0f kcal · P %.1f · C %.1f · G %.1f (100 g)", combo.kcal100g, combo.protein100g, combo.carbs100g, combo.fat100g))
                                    .font(.caption2)
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            Button("Log 100g") {
                                logCustomMeal(
                                    name: combo.name,
                                    kcal100g: combo.kcal100g,
                                    protein100g: combo.protein100g,
                                    carbs100g: combo.carbs100g,
                                    fat100g: combo.fat100g,
                                    grams: 100.0,
                                    comboId: combo.id,
                                    badge: .recipe
                                )
                            }
                            .buttonStyle(.bordered)
                            .frame(minHeight: 44)
                        }
                    }
                }
            }
        }
    }

    private var adaptiveTDEETrendCard: some View {
        let tdee = adaptiveTDEE
        return AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("TDEE Adaptativo (21d) & Tendencia (28d)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        tdee.isHoldOutPaused ? "Hold-out" : "\(tdee.validIntakeDays)/21d",
                        systemImage: "waveform.path.ecg",
                        tint: tdee.isHoldOutPaused ? palette.trafficYellow : palette.accent
                    )
                }

                Text(tdee.reason)
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                // 28-day Canvas Weight EMA & Intake Trend Chart
                Canvas { context, size in
                    let rect = CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 12)
                    let validW = trendWeights.compactMap { $0 }
                    if validW.count >= 2 {
                        let minW = (validW.min() ?? 60.0) - 0.8
                        let maxW = (validW.max() ?? 80.0) + 0.8
                        let span = max(0.5, maxW - minW)
                        var path = Path()
                        var started = false
                        for (idx, maybeW) in trendWeights.enumerated() {
                            guard let w = maybeW else { continue }
                            let x = rect.minX + CGFloat(idx) / CGFloat(max(1, trendWeights.count - 1)) * rect.width
                            let y = rect.maxY - CGFloat((w - minW) / span) * rect.height
                            if !started {
                                path.move(to: CGPoint(x: x, y: y))
                                started = true
                            } else {
                                path.addLine(to: CGPoint(x: x, y: y))
                            }
                        }
                        context.stroke(path, with: .color(palette.accent), lineWidth: 2.5)
                    } else {
                        let midY = rect.midY
                        var baseLine = Path()
                        baseLine.move(to: CGPoint(x: rect.minX, y: midY))
                        baseLine.addLine(to: CGPoint(x: rect.maxX, y: midY))
                        context.stroke(baseLine, with: .color(palette.hairline), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    }
                }
                .frame(height: 110)
                .background(palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                if let rec = tdee.recommendedTDEE {
                    Text("Gasto adaptativo sugerido: \(Int(rec.rounded())) kcal/día")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(palette.trafficGreen)
                }
            }
        }
    }

    private var micronutrientCoverageCard: some View {
        let trackedKeys: [(key: String, label: String)] = [
            ("vit_d", "Vitamina D"),
            ("vit_b12", "Vitamina B12"),
            ("iron", "Hierro"),
            ("calcium", "Calcio"),
            ("magnesium", "Magnesio"),
            ("zinc", "Zinc"),
            ("potassium", "Potasio"),
            ("omega3", "Omega-3"),
        ]
        return AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Cobertura de Micronutrientes (% kcal, 3 estados)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)
                Text("Datos NULL no disparan alertas falsas de déficit; solo se evalúa cuando la cobertura ≥ 60% de tus kcal registradas.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                ForEach(trackedKeys, id: \.key) { item in
                    let cov = microCoverage[item.key]
                    let pct = Int(((cov?.coverageFraction ?? 0.0) * 100.0).rounded())
                    let sufficient = cov?.shouldWarnDeficiency ?? false
                    HStack {
                        Text(item.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Text(
                            dailyStore.todayMeals.isEmpty
                            ? "Sin datos hoy (NULL)"
                            : (sufficient ? "Cobertura \(pct)% · Evaluable" : "Cobertura \(pct)% (datos NULL parciales)")
                        )
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(sufficient ? palette.trafficGreen : palette.textSecondary)
                    }
                }
            }
        }
    }

    private var todayMealsLogCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Registro Inmutable de Hoy (\(dailyStore.todayMeals.count))")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)
                if dailyStore.todayMeals.isEmpty {
                    Text("Aún no registraste comidas hoy.")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                } else {
                    ForEach(dailyStore.todayMeals) { meal in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(meal.foodName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                Text("\(Int(meal.weightGrams.rounded())) g · \(meal.state.rawValue) · \(meal.trustBadge.rawValue)")
                                    .font(.caption2)
                                    .foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            Text("\(Int(meal.totalKcal.rounded())) kcal")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(palette.accent)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Sheets

    private func foodPortionSheet(_ food: FoodItem) -> some View {
        let factor = food.rawToCookedFactor ?? 1.0
        let effectiveGrams = (food.rawToCookedFactor != nil && convertToCooked)
            ? NutritionValidator.convertRawCooked(grams: gramInput, factor: factor, toCooked: false)
            : gramInput
        let kcal = food.kcal100g * (effectiveGrams / 100.0)

        return NavigationStack {
            Form {
                Section(food.nameEs) {
                    Stepper(value: $gramInput, in: 5...1500, step: 10) {
                        Text("Cantidad: \(Int(gramInput)) g")
                            .monospacedDigit()
                    }
                    if let f = food.rawToCookedFactor {
                        Toggle(String(format: "Peso en cocido (factor %.2f×)", f), isOn: $convertToCooked)
                    }
                    Text(String(format: "Equivalente nutricional: %.0f kcal · P %.1f g · C %.1f g · G %.1f g",
                                kcal,
                                food.protein100g * effectiveGrams / 100.0,
                                food.carbs100g * effectiveGrams / 100.0,
                                food.fat100g * effectiveGrams / 100.0))
                        .font(.caption)
                }
                Section {
                    Button("Guardar en Registro Inmutable") {
                        let snap = MealLogSnapshot(
                            logicalDate: dailyStore.logicalDate,
                            foodExternalId: food.externalId,
                            barcode: food.barcode,
                            foodName: food.nameEs,
                            kcal100g: food.kcal100g,
                            protein100g: food.protein100g,
                            carbs100g: food.carbs100g,
                            fat100g: food.fat100g,
                            fiber100g: food.fiber100g,
                            vitDUg: food.vitDUg,
                            vitB12Ug: food.vitB12Ug,
                            folateUg: food.folateUg,
                            ironMg: food.ironMg,
                            calciumMg: food.calciumMg,
                            magnesiumMg: food.magnesiumMg,
                            zincMg: food.zincMg,
                            sodiumMg: food.sodiumMg,
                            potassiumMg: food.potassiumMg,
                            omega3G: food.omega3G,
                            vitCMg: food.vitCMg,
                            vitB6Mg: food.vitB6Mg,
                            phosphorusMg: food.phosphorusMg,
                            cholesterolMg: food.cholesterolMg,
                            sugars100g: food.sugars100g,
                            sugarClass: food.sugarClass,
                            satFat100g: food.satFat100g,
                            monoFat100g: food.monoFat100g,
                            polyFat100g: food.polyFat100g,
                            mealSlot: activeMealSlot,
                            weightGrams: effectiveGrams,
                            state: convertToCooked ? .cooked : food.state,
                            trustBadge: FoodTrustBadge(source: food.source)
                        )
                        try? container.databaseManager.userDatabase?.logMealSnapshot(snap)
                        dailyStore.notifyMealLogged()
                        reloadNutritionContext()
                        selectedFood = nil
                    }
                }
            }
            .navigationTitle("Agregar Alimento")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { selectedFood = nil }
                }
            }
        }
    }

    private var quick4Modal: some View {
        let computedKcal = quick4ProteinG * 4.0 + quick4CarbsG * 4.0 + quick4FatG * 9.0
        return NavigationStack {
            Form {
                Section("Quick-4 (Macros Directos)") {
                    TextField("Nombre", text: $quick4Name)
                    Stepper("Proteína: \(Int(quick4ProteinG)) g", value: $quick4ProteinG, in: 0...200, step: 5)
                    Stepper("Carbohidratos: \(Int(quick4CarbsG)) g", value: $quick4CarbsG, in: 0...400, step: 5)
                    Stepper("Grasas: \(Int(quick4FatG)) g", value: $quick4FatG, in: 0...150, step: 2)
                    Text("Total estimado: \(Int(computedKcal)) kcal")
                        .font(.headline.monospacedDigit())
                }
                Section {
                    Button("Guardar Quick-4") {
                        logCustomMeal(
                            name: quick4Name,
                            kcal100g: computedKcal,
                            protein100g: quick4ProteinG,
                            carbs100g: quick4CarbsG,
                            fat100g: quick4FatG,
                            grams: 100.0,
                            badge: .userCustom
                        )
                        showQuick4Sheet = false
                    }
                }
            }
            .navigationTitle("Quick-4")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { showQuick4Sheet = false }
                }
            }
        }
    }

    private var comboBuilderModal: some View {
        NavigationStack {
            Form {
                Section("Nuevo Combo / Receta") {
                    TextField("Nombre del combo", text: $newComboName)
                    Stepper("kcal / 100 g: \(Int(newComboKcal100g))", value: $newComboKcal100g, in: 10...900, step: 10)
                    Stepper("Proteína / 100 g: \(Int(newComboProtein100g)) g", value: $newComboProtein100g, in: 0...100, step: 1)
                    Stepper("Carbs / 100 g: \(Int(newComboCarbs100g)) g", value: $newComboCarbs100g, in: 0...100, step: 1)
                    Stepper("Grasas / 100 g: \(Int(newComboFat100g)) g", value: $newComboFat100g, in: 0...100, step: 1)
                }
                Section {
                    Button("Guardar Combo") {
                        try? container.databaseManager.userDatabase?.saveOrUpdateCombo(
                            id: UUID().uuidString,
                            name: newComboName,
                            kcal100g: newComboKcal100g,
                            protein100g: newComboProtein100g,
                            carbs100g: newComboCarbs100g,
                            fat100g: newComboFat100g
                        )
                        reloadNutritionContext()
                        showComboBuilder = false
                    }
                }
            }
            .navigationTitle("Combo / Receta")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { showComboBuilder = false }
                }
            }
        }
    }

    private var barcodeScannerSheet: some View {
        NavigationStack {
            VStack(spacing: 14) {
                #if canImport(UIKit) && canImport(AVFoundation)
                ZStack {
                    BarcodeCameraPreviewView(session: container.videoAnalysisService.captureSession)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(palette.accent, lineWidth: 2)
                        .frame(width: 240, height: 110)
                    Rectangle()
                        .fill(palette.trafficGreen.opacity(0.8))
                        .frame(width: 224, height: 2)
                }
                .frame(height: 250)
                .background(Color.black)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                #endif

                AxisCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Escáner EAN-779 (Zoom Macro 1.0x–2.0x)")
                            .font(AxisTypography.cardTitle)
                        HStack(spacing: 8) {
                            ForEach([1.0, 1.5, 2.0], id: \.self) { zoom in
                                Button("\(String(format: "%.1fx", zoom))") {
                                    container.videoAnalysisService.setMacroZoomFactor(zoom)
                                }
                                .buttonStyle(.bordered)
                            }
                            Button(container.videoAnalysisService.isTorchEnabled ? "Linterna ON" : "Linterna OFF") {
                                container.videoAnalysisService.toggleTorch(!container.videoAnalysisService.isTorchEnabled)
                            }
                            .buttonStyle(.bordered)
                        }
                        HStack(spacing: 8) {
                            TextField("Código manual (ej. 779...)", text: $eanInput)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.roundedBorder)
                            Button("Buscar") {
                                let code = eanInput
                                container.videoAnalysisService.stopSession()
                                showBarcodeScannerSheet = false
                                Task { await lookupEAN(code) }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(eanInput.trimmingCharacters(in: .whitespacesAndNewlines).count < 8)
                        }
                        if let scanned = container.videoAnalysisService.lastScannedBarcode {
                            Text("Último código: \(scanned)")
                                .font(.headline.monospacedDigit())
                        }
                        if let err = container.videoAnalysisService.lastErrorMessage {
                            Text(err)
                                .font(AxisTypography.caption)
                                .foregroundStyle(palette.trafficYellow)
                        }
                    }
                }
                Spacer()
            }
            .padding()
            .background(palette.canvas)
            .navigationTitle("Escáner EAN-779")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        container.videoAnalysisService.stopSession()
                        showBarcodeScannerSheet = false
                    }
                }
            }
            .onAppear {
                container.videoAnalysisService.onBarcodeDetected = { code in
                    eanInput = code
                    container.videoAnalysisService.stopSession()
                    showBarcodeScannerSheet = false
                    Task { await lookupEAN(code) }
                }
                _ = container.videoAnalysisService.configureBarcodeScanner()
                container.videoAnalysisService.startSession()
            }
            .onDisappear {
                container.videoAnalysisService.stopSession()
            }
        }
    }

    // MARK: - Actions

    private func reloadNutritionContext() {
        combos = (try? container.databaseManager.userDatabase?.fetchCombos()) ?? []
        hasYesterdayMeals = ((try? container.databaseManager.userDatabase?.fetchMealLogs(logicalDate: yesterdayLogicalDate)) ?? []).isEmpty == false
        let history = dailyStore.fetchLastNDaysNutritionAndWeights(days: 28)
        trendDates = history.dates
        trendIntakes = history.intakes
        trendWeights = history.weights
        if let rec = adaptiveTDEE.recommendedTDEE {
            dailyStore.previousAdaptiveTDEE = rec
            dailyStore.persistState()
        }
    }

    private func runFoodSearch(_ query: String) {
        searchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchResults = []
            return
        }
        searchTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }
            searchResults = (try? container.databaseManager.foodsDatabase?.search(query: trimmed, limit: 25)) ?? []
        }
    }

    private func lookupEAN(_ rawCode: String) async {
        let cleaned = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).filter(\.isNumber)
        guard !cleaned.isEmpty else { return }

        if let local = try? container.databaseManager.foodsDatabase?.lookupBarcode(cleaned) {
            selectedFood = local
            gramInput = local.servingGrams ?? 100.0
            scannerStatus = "Encontrado localmente en axis_foods.db"
            return
        }

        do {
            let remote = try await container.openFoodFactsService.lookupBarcode(cleaned)
            if !remote.validation.isValid, let warn = remote.validation.warning {
                scannerStatus = "Alerta anti-basura OFF: \(warn)"
            } else {
                scannerStatus = "Producto encontrado en Open Food Facts"
            }
            selectedFood = remote.foodItem
            gramInput = 100.0
        } catch {
            scannerStatus = "No se encontró el código EAN \(cleaned) en DB local ni en Open Food Facts."
        }
    }

    private func handleOCRLabelImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        #if canImport(UIKit)
        guard let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else {
            scannerStatus = "No se pudo leer la imagen para OCR."
            return
        }
        Task {
            do {
                let lines = try await container.ocrService.recognizeTextLines(from: image)
                ocrDraft = await container.ocrService.parseNutritionLabel(lines: lines)
                scannerStatus = "OCR completado (\(lines.count) líneas)."
            } catch {
                scannerStatus = "Error ejecutando Vision OCR offline."
            }
        }
        #endif
    }

    private func logOneTablespoonOil() {
        logCustomMeal(
            name: "+1 cda aceite de oliva/girasol",
            kcal100g: 900.0,
            protein100g: 0.0,
            carbs100g: 0.0,
            fat100g: 100.0,
            grams: 10.0,
            badge: .userCustom
        )
        statusBanner = "+1 cda aceite (+90 kcal) registrada."
    }

    private func repeatYesterdayMeals() {
        guard let userDB = container.databaseManager.userDatabase,
              let yesterdayMeals = try? userDB.fetchMealLogs(logicalDate: yesterdayLogicalDate),
              !yesterdayMeals.isEmpty else {
            statusBanner = "No hay comidas guardadas ayer (\(yesterdayLogicalDate))."
            return
        }
        for meal in yesterdayMeals {
            let copy = MealLogSnapshot(
                logicalDate: dailyStore.logicalDate,
                foodExternalId: meal.foodExternalId,
                barcode: meal.barcode,
                comboId: meal.comboId,
                foodName: meal.foodName,
                kcal100g: meal.kcal100g,
                protein100g: meal.protein100g,
                carbs100g: meal.carbs100g,
                fat100g: meal.fat100g,
                fiber100g: meal.fiber100g,
                vitDUg: meal.vitDUg,
                vitB12Ug: meal.vitB12Ug,
                folateUg: meal.folateUg,
                ironMg: meal.ironMg,
                calciumMg: meal.calciumMg,
                magnesiumMg: meal.magnesiumMg,
                zincMg: meal.zincMg,
                sodiumMg: meal.sodiumMg,
                potassiumMg: meal.potassiumMg,
                omega3G: meal.omega3G,
                vitCMg: meal.vitCMg,
                vitB6Mg: meal.vitB6Mg,
                phosphorusMg: meal.phosphorusMg,
                cholesterolMg: meal.cholesterolMg,
                sugars100g: meal.sugars100g,
                sugarClass: meal.sugarClass,
                satFat100g: meal.satFat100g,
                monoFat100g: meal.monoFat100g,
                polyFat100g: meal.polyFat100g,
                mealSlot: meal.mealSlot ?? activeMealSlot,
                weightGrams: meal.weightGrams,
                state: meal.state,
                trustBadge: meal.trustBadge
            )
            try? userDB.logMealSnapshot(copy)
        }
        dailyStore.notifyMealLogged()
        reloadNutritionContext()
        statusBanner = "Repetidas \(yesterdayMeals.count) comidas de ayer."
    }

    private func logSocialMeal() {
        logCustomMeal(
            name: "Comida Social (estimación flexible)",
            kcal100g: 185.0,
            protein100g: 10.0,
            carbs100g: 18.0,
            fat100g: 8.0,
            grams: 350.0,
            badge: .userCustom
        )
        statusBanner = "Comida Social registrada sin sesgo punitivo."
    }

    private func logCustomMeal(
        name: String,
        kcal100g: Double,
        protein100g: Double,
        carbs100g: Double,
        fat100g: Double,
        grams: Double,
        comboId: String? = nil,
        badge: FoodTrustBadge
    ) {
        let snap = MealLogSnapshot(
            logicalDate: dailyStore.logicalDate,
            comboId: comboId,
            foodName: name,
            kcal100g: kcal100g,
            protein100g: protein100g,
            carbs100g: carbs100g,
            fat100g: fat100g,
            mealSlot: activeMealSlot,
            weightGrams: grams,
            state: .unknown,
            trustBadge: badge
        )
        try? container.databaseManager.userDatabase?.logMealSnapshot(snap)
        dailyStore.notifyMealLogged()
        reloadNutritionContext()
    }
}

#if canImport(UIKit) && canImport(AVFoundation)
private final class BarcodePreviewContainerView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

private struct BarcodeCameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> BarcodePreviewContainerView {
        let view = BarcodePreviewContainerView()
        view.backgroundColor = .black
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: BarcodePreviewContainerView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
    }
}
#endif
