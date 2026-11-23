import Foundation

/// Deterministic Rioplatense Spanish normalization, number parsing, culinary
/// units, and food/symptom lexicon for offline NLP parsing.
public enum RioplatenseLexicon: Sendable {
    public static func foldDiacritics(_ text: String) -> String {
        let scalars = text.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
            $0.properties.generalCategory != .nonspacingMark
        }
        return String(String.UnicodeScalarView(scalars)).lowercased()
    }

    public static let unitNumbers: [String: Double] = [
        "cero": 0, "un": 1, "uno": 1, "una": 1, "dos": 2, "tres": 3,
        "cuatro": 4, "cinco": 5, "seis": 6, "siete": 7, "ocho": 8, "nueve": 9,
        "diez": 10, "once": 11, "doce": 12, "trece": 13, "catorce": 14, "quince": 15,
        "dieciseis": 16, "diecisiete": 17, "dieciocho": 18, "diecinueve": 19,
        "veinte": 20, "veintiuno": 21, "veintiun": 21, "veintiuna": 21,
        "veintidos": 22, "veintitres": 23, "veinticuatro": 24, "veinticinco": 25,
        "veintiseis": 26, "veintisiete": 27, "veintiocho": 28, "veintinueve": 29,
    ]

    public static let tensWords: [String: Double] = [
        "treinta": 30, "cuarenta": 40, "cincuenta": 50,
        "sesenta": 60, "setenta": 70, "ochenta": 80, "noventa": 90,
    ]

    public static let hundredsWords: [String: Double] = [
        "cien": 100, "ciento": 100, "doscientos": 200, "doscientas": 200,
    ]

    public static let foodKeywords: [(pattern: String, canonical: String)] = [
        ("pechuga cruda", "pechuga cruda"),
        ("pechuga de pollo", "pechuga de pollo"),
        ("bife de chorizo", "bife de chorizo"),
        ("queso cremoso", "queso cremoso"),
        ("scoop de whey", "scoop de whey"),
        ("proteina whey", "whey"),
        ("whey", "whey"),
        ("pollo", "pollo"),
        ("arroz", "arroz"),
        ("fideos", "fideos"),
        ("avena", "avena"),
        ("palta", "palta"),
        ("huevo", "huevo"),
        ("huevos", "huevo"),
        ("atun", "atun"),
        ("carne", "carne"),
        ("milanesa", "milanesa"),
        ("papa", "papa"),
        ("batata", "batata"),
        ("banana", "banana"),
        ("leche", "leche"),
        ("yogur", "yogur"),
        ("lentejas", "lentejas"),
        ("aceite", "aceite"),
        ("mate", "mate"),
        ("cafe", "cafe"),
    ]

    public static func parseNumberToken(_ raw: String) -> Double? {
        let cleaned = raw.replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }
}
