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

    public func lookupBarcode(_ rawEAN: String) async throws -> OpenFoodFactsLookupResult {
        let cleaned = rawEAN.trimmingCharacters(in: .whitespacesAndNewlines).filter(\.isNumber)
        guard cleaned.count >= 8, cleaned.count <= 14 else {
            throw OpenFoodFactsError.invalidBarcode
        }

        guard let url = URL(
            string: "https://world.openfoodfacts.org/api/v2/product/\(cleaned).json?fields=product_name,product_name_es,brands,serving_size,nutriments"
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
