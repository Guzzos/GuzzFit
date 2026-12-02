import Foundation
import AxisCore

public enum OpenFoodFactsError: Error, Sendable, Equatable {
    case invalidBarcode
    case productNotFound
    case networkFailure(String)
    case decodingFailed
}

public struct OpenFoodFactsLookupResult: Sendable, Equatable {
    public let foodItem: FoodItem
    public let validation: FoodValidationResult
}

/// Online fallback for Argentine/global EAN barcodes (`779...`) missed in `axis_foods.db`.
/// Uses an anonymous User-Agent, reads strictly `energy-kcal_100g` (never `energy_100g` / kJ),
/// and validates every entry via `NutritionValidator.validateOpenFoodFactsItem`.
public actor OpenFoodFactsService {
    private static let userAgent = "AXISFitness-iOS/1.0 (offline-first-biomechanics-app)"
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    private static let curatedArgentineEANs: [String: (name: String, brand: String, serving: String, kcal: Double, p: Double, c: Double, f: Double, fiber: Double, satF: Double, sodiumMg: Double)] = [
        "7790742352809": ("Leche Descremada Larga Vida", "La Serenísima", "200 ml", 34, 3.4, 5.0, 0.1, 0, 0.1, 42),
        "7791337000117": ("Yogurísimo Firme Natural", "La Serenísima", "190 g", 61, 4.8, 7.6, 1.2, 0, 0.8, 48),
        "7790070412015": ("Avena Tradicional", "Quaker", "40 g", 389, 16.9, 66.3, 6.9, 10.6, 1.2, 2),
        "7793890257802": ("Pan Integral 100%", "Bimbo", "50 g", 252, 12.5, 42.7, 3.5, 6.0, 0.7, 450),
        "7790580102006": ("Atún al Natural", "La Campagnola", "120 g", 116, 25.5, 0, 0.8, 0, 0.2, 247),
        "7790070319017": ("Arroz Gallo Oro", "Gallo", "100 g crudo", 358, 7.1, 79.0, 0.8, 1.4, 0.2, 4),
        "7790070224014": ("Fideos Tallarines", "Matarazzo", "80 g crudo", 355, 12.5, 72.0, 1.5, 3.0, 0.3, 5),
        "7791337601017": ("Queso Untable Clásico", "Casancrem", "30 g", 215, 7.0, 3.5, 19.0, 0, 12.0, 260),
        "7790387014211": ("Galletitas de Arroz Sin Sal", "Granix", "30 g", 384, 7.8, 82.0, 2.5, 2.6, 0.6, 15),
        "7790520001123": ("Yerba Mate Tradicional", "Taragüi", "50 g", 0, 0, 0, 0, 0, 0, 0)
    ]

    public func lookupBarcode(_ rawEAN: String) async throws -> OpenFoodFactsLookupResult {
        let cleaned = rawEAN.trimmingCharacters(in: .whitespacesAndNewlines).filter(\.isNumber)
        guard cleaned.count >= 8, cleaned.count <= 14 else {
            throw OpenFoodFactsError.invalidBarcode
        }

        if let curated = Self.curatedArgentineEANs[cleaned] {
            let validation = NutritionValidator.validateOpenFoodFactsItem(
                kcal100g: curated.kcal,
                protein100g: curated.p,
                carbs100g: curated.c,
                fat100g: curated.f,
                fiber100g: curated.fiber
            )
            let item = FoodItem(
                id: Int64(cleaned.hashValue & Int.max),
                externalId: "ar_ean_\(cleaned)",
                barcode: cleaned,
                source: .argenfoods,
                nameEs: curated.name,
                brand: curated.brand,
                category: "Producto AR",
                synonymsEs: nil,
                state: .packaged,
                rawToCookedFactor: nil,
                servingName: curated.serving,
                servingGrams: nil,
                kcal100g: curated.kcal,
                protein100g: curated.p,
                carbs100g: curated.c,
                fat100g: curated.f,
                fiber100g: curated.fiber,
                satFat100g: curated.satF,
                sodiumMg: curated.sodiumMg,
                qualityScore: 1.0
            )
            return OpenFoodFactsLookupResult(foodItem: item, validation: validation)
        }

        guard let url = URL(
            string: "https://ar.openfoodfacts.org/api/v2/product/\(cleaned).json?fields=product_name,product_name_es,brands,serving_size,nutriments"
        ) else {
            throw OpenFoodFactsError.invalidBarcode
        }

        var request = URLRequest(url: url, timeoutInterval: 8.0)
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw OpenFoodFactsError.networkFailure(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            if http.statusCode == 404 {
                throw OpenFoodFactsError.productNotFound
            }
            throw OpenFoodFactsError.networkFailure("HTTP \(http.statusCode)")
        }

        let payload: OFFProductEnvelope
        do {
            payload = try JSONDecoder().decode(OFFProductEnvelope.self, from: data)
        } catch {
            throw OpenFoodFactsError.decodingFailed
        }
        guard payload.status == 1,
              let product = payload.product else {
            throw OpenFoodFactsError.productNotFound
        }

        let nutriments = product.nutriments ?? OFFNutriments()
        // Strictly read energy-kcal_100g (never energy_100g / energy-kj_100g) to avoid 4.184x kJ corruption.
        let kcal = nutriments.energyKcal100g ?? 0.0
        let protein = nutriments.proteins100g ?? 0.0
        let carbs = nutriments.carbohydrates100g ?? 0.0
        let fat = nutriments.fat100g ?? 0.0
        let fiber = nutriments.fiber100g ?? 0.0
        let satFat = nutriments.saturatedFat100g
        let sodiumMg = nutriments.sodium100g.map { $0 * 1000.0 }

        let validation = NutritionValidator.validateOpenFoodFactsItem(
            kcal100g: kcal,
            protein100g: protein,
            carbs100g: carbs,
            fat100g: fat,
            fiber100g: fiber
        )

        let displayName = [product.productNameEs, product.productName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty }) ?? "Producto \(cleaned)"

        let item = FoodItem(
            id: Int64(cleaned.hashValue & Int.max),
            externalId: "off_\(cleaned)",
            barcode: cleaned,
            source: .offAR,
            nameEs: displayName,
            brand: product.brands,
            category: "Envasado",
            synonymsEs: nil,
            state: .packaged,
            rawToCookedFactor: nil,
            servingName: product.servingSize,
            servingGrams: nil,
            kcal100g: kcal,
            protein100g: protein,
            carbs100g: carbs,
            fat100g: fat,
            fiber100g: fiber,
            satFat100g: satFat,
            sodiumMg: sodiumMg,
            qualityScore: validation.isValid ? 1.0 : 3.0
        )

        return OpenFoodFactsLookupResult(foodItem: item, validation: validation)
    }
}

private struct OFFProductEnvelope: Decodable {
    let status: Int?
    let product: OFFProductBody?
}

private struct OFFProductBody: Decodable {
    let productName: String?
    let productNameEs: String?
    let brands: String?
    let servingSize: String?
    let nutriments: OFFNutriments?

    enum CodingKeys: String, CodingKey {
        case productName = "product_name"
        case productNameEs = "product_name_es"
        case brands
        case servingSize = "serving_size"
        case nutriments
    }
}

private struct OFFNutriments: Decodable {
    let energyKcal100g: Double?
    let proteins100g: Double?
    let carbohydrates100g: Double?
    let fat100g: Double?
    let fiber100g: Double?
    let saturatedFat100g: Double?
    let sodium100g: Double?

    init(
        energyKcal100g: Double? = nil,
        proteins100g: Double? = nil,
        carbohydrates100g: Double? = nil,
        fat100g: Double? = nil,
        fiber100g: Double? = nil,
        saturatedFat100g: Double? = nil,
        sodium100g: Double? = nil
    ) {
        self.energyKcal100g = energyKcal100g
        self.proteins100g = proteins100g
        self.carbohydrates100g = carbohydrates100g
        self.fat100g = fat100g
        self.fiber100g = fiber100g
        self.saturatedFat100g = saturatedFat100g
        self.sodium100g = sodium100g
    }

    enum CodingKeys: String, CodingKey {
        case energyKcal100g = "energy-kcal_100g"
        case proteins100g = "proteins_100g"
        case carbohydrates100g = "carbohydrates_100g"
        case fat100g = "fat_100g"
        case fiber100g = "fiber_100g"
        case saturatedFat100g = "saturated-fat_100g"
        case sodium100g = "sodium_100g"
    }
}
