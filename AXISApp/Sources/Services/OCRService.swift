import Foundation
import Vision
import AxisCore
#if canImport(UIKit)
import UIKit
#endif
#if canImport(VisionKit)
import VisionKit
#endif

public struct ParsedNutritionLabelDraft: Sendable, Equatable {
    public var kcal100g: Double?
    public var protein100g: Double?
    public var carbs100g: Double?
    public var fat100g: Double?
    public var fiber100g: Double?
    public var sodiumMg100g: Double?
    public var rawLines: [String]
    public var validationResult: FoodValidationResult?
}

public struct ParsedLabAnalyteCandidate: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let analyte: BiomarkerAnalyte
    public let value: Double
    public let unitLabel: String
    public let plausibility: BiomarkerPlausibilityResult
    public let sourceLine: String

    public init(
        id: UUID = UUID(),
        analyte: BiomarkerAnalyte,
        value: Double,
        unitLabel: String,
        plausibility: BiomarkerPlausibilityResult,
        sourceLine: String
    ) {
        self.id = id
        self.analyte = analyte
        self.value = value
        self.unitLabel = unitLabel
        self.plausibility = plausibility
        self.sourceLine = sourceLine
    }
}

public enum OCRServiceError: Error, Sendable, Equatable {
    case invalidImage
    case recognitionFailed(String)
}

/// Offline OCR service powered by `Vision.VNRecognizeTextRequest` (`es-AR`, `es-ES`, `en-US`)
/// and optional iOS 17+ `VisionKit.DataScannerViewController` live scanner.
/// Produces editable draft candidates validated by `NutritionValidator` / `BiomarkerEngine`.
public actor OCRService {
    public init() {}

    @MainActor
    public static var isLiveDataScannerSupported: Bool {
        #if canImport(VisionKit)
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
        #else
        return false
        #endif
    }

    #if canImport(UIKit)
    public func recognizeTextLines(from image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else {
            throw OCRServiceError.invalidImage
        }
        return try await recognizeTextLines(from: cgImage)
    }
    #endif

    public func recognizeTextLines(from cgImage: CGImage) async throws -> [String] {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let request = VNRecognizeTextRequest()
                    request.recognitionLevel = .accurate
                    request.recognitionLanguages = ["es-AR", "es-ES", "en-US"]
                    request.usesLanguageCorrection = true

                    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                    try handler.perform([request])

                    let observations = request.results ?? []
                    let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                    continuation.resume(returning: lines)
                } catch {
                    continuation.resume(throwing: OCRServiceError.recognitionFailed(error.localizedDescription))
                }
            }
        }
    }

    public func parseNutritionLabel(lines: [String]) -> ParsedNutritionLabelDraft {
        var kcal: Double?
        var protein: Double?
        var carbs: Double?
        var fat: Double?
        var fiber: Double?
        var sodium: Double?

        for line in lines {
            let lower = line.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_AR"))
            let number = extractFirstDecimal(in: lower)
            guard let number else { continue }

            if lower.contains("valor energetico") || lower.contains("kcal") || lower.contains("calorias") {
                if !lower.contains("kj") || lower.contains("kcal") {
                    kcal = kcal ?? number
                }
            } else if lower.contains("proteina") {
                protein = protein ?? number
            } else if lower.contains("carbohidrato") || lower.contains("hidratos de carbono") {
                carbs = carbs ?? number
            } else if lower.contains("grasas totales") || lower.contains("lipidos") {
                fat = fat ?? number
            } else if lower.contains("fibra") {
                fiber = fiber ?? number
            } else if lower.contains("sodio") {
                sodium = sodium ?? number
            }
        }

        var validation: FoodValidationResult?
        if let k = kcal, let p = protein, let c = carbs, let f = fat {
            validation = NutritionValidator.validateOpenFoodFactsItem(
                kcal100g: k,
                protein100g: p,
                carbs100g: c,
                fat100g: f,
                fiber100g: fiber ?? 0.0
            )
        }

        return ParsedNutritionLabelDraft(
            kcal100g: kcal,
            protein100g: protein,
            carbs100g: carbs,
            fat100g: fat,
            fiber100g: fiber,
            sodiumMg100g: sodium,
            rawLines: lines,
            validationResult: validation
        )
    }

    public func parseLabReportAnalytes(lines: [String]) -> [ParsedLabAnalyteCandidate] {
        let analyteMap: [(keyword: String, analyte: BiomarkerAnalyte)] = [
            ("glucemia", .glucose),
            ("glucosa", .glucose),
            ("testosterona total", .testosteroneTotal),
            ("cortisol", .cortisol),
            ("vitamina d", .vitaminD),
            ("25-oh", .vitaminD),
            ("vitamina b12", .vitaminB12),
            ("ferritina", .ferritin),
            ("shbg", .shbg),
            ("albumina", .albumin),
            ("cpk", .cpk),
        ]
        let supportedUnits = ["mg/dl", "g/l", "ng/ml", "ng/dl", "nmol/l", "ug/dl", "µg/dl", "pg/ml", "pmol/l", "u/l"]

        var candidates: [ParsedLabAnalyteCandidate] = []
        for line in lines {
            let lower = line.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_AR"))
            guard let matched = analyteMap.first(where: { lower.contains($0.keyword) }),
                  let value = extractFirstDecimal(in: lower) else {
                continue
            }
            let unit = supportedUnits.first(where: { lower.contains($0) }) ?? ""
            let plausibility = BiomarkerEngine.validatePlausibility(
                analyte: matched.analyte,
                value: value,
                unitLabel: unit
            )
            candidates.append(
                ParsedLabAnalyteCandidate(
                    analyte: matched.analyte,
                    value: value,
                    unitLabel: unit,
                    plausibility: plausibility,
                    sourceLine: line
                )
            )
        }
        return candidates
    }

    private func extractFirstDecimal(in text: String) -> Double? {
        guard let regex = try? Regex(#"\b\d+(?:[.,]\d+)?\b"#),
              let match = text.firstMatch(of: regex) else {
            return nil
        }
        let normalized = String(text[match.range]).replacingOccurrences(of: ",", with: ".")
        return Double(normalized)
    }
}
