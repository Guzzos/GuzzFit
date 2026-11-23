import Foundation

/// Privacy scrubber applied before optional BYOK Gemini prompt transmission.
/// Redacts names after clinical prefixes, personal IDs (DNI/CUIL/CUIT/Afiliado),
/// DICOM UIDs, URLs, home filesystem paths, emails, and birth/visit dates while
/// preserving 1–3 digit workout loads, pain scores, and hours for downstream parsing.
public enum PIIScrubber: Sendable {
    public static func scrub(_ text: String) -> String {
        var result = text

        let uidParamPattern = "(?i)" + "study" + "_iuid\\s*=\\s*[A-Za-z0-9._-]+"
        let patterns: [(String, String)] = [
            // URLs & study UID query params
            (#"https?://[^\s,;\)]+"#, "[REDACTED_URL]"),
            (uidParamPattern, "[REDACTED_UID_PARAM]"),
            // DICOM OIDs (1.2.840..., 1.2.156..., 1.3.12..., 2.16.840...)
            (#"\b(?:1\.(?:2\.840|2\.156|3\.12|3\.76)|2\.16\.840)\.\d+(?:\.\d+){2,}\b"#, "[REDACTED_UID]"),
            // Local filesystem home/tmp paths
            (#"(?:/Users|/home|/var|/tmp)/[^\s,;\)\"'`]+"#, "[REDACTED_PATH]"),
            // Emails
            (#"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#, "[REDACTED_EMAIL]"),
            // ISO dates & Argentine DD/MM/YYYY dates
            (#"\b\d{4}-\d{2}-\d{2}\b"#, "[REDACTED_DATE]"),
            (#"\b\d{1,2}/\d{1,2}/\d{2,4}\b"#, "[REDACTED_DATE]"),
            // Labeled DNI / CUIL / CUIT / Admission / Affiliate IDs
            (#"(?i)\b(?:D\.?\s*N\.?\s*I\.?|C\.?U\.?I\.?[LT]\.?|L\.?C\.?|L\.?E\.?|N[°º]?\s*Afiliado|N[°º]?\s*Admisi[oó]n)\b[:#\-\s]*[0-9.\-]{5,15}"#, "[REDACTED_ID]"),
            // Patient/clinician name prefix: supports colon/dash separators and capitalized or dictated lowercase 2–4 word names
            (#"\b(?i:Paciente|Dr\.?|Dra\.?|Lic\.?|Sr\.?|Sra\.?)(?:\s*[:\-]\s*|\s+)[A-ZÁÉÍÓÚÑ][a-záéíóúñA-ZÁÉÍÓÚÑ]+(?:[ \t]+[A-ZÁÉÍÓÚÑ][a-záéíóúñA-ZÁÉÍÓÚÑ]+){0,3}"#, "[REDACTED_PERSON]"),
            (#"\b(?i:Paciente|Dr\.?|Dra\.?|Lic\.?|Sr\.?|Sra\.?)(?:\s*[:\-]\s*|\s+)(?!(?:hoy|ayer|hice|hizo|hacer|tengo|tiene|tuve|con|sin|para|por|en|de|del|la|el|las|los|un|una|me|se|le|que|y|o|dolor|lumbar|nivel|press|sentadilla|peso|kg|mate|cafe|dormi|comi|tome|agregue|sume|quiero|consulta|nacio|fecha|ruta|email)\b)[a-záéíóúñ]{2,}(?:[ \t]+(?!(?:hoy|ayer|hice|hizo|hacer|tengo|tiene|tuve|con|sin|para|por|en|de|del|la|el|las|los|un|una|me|se|le|que|y|o|dolor|lumbar|nivel|press|sentadilla|peso|kg|mate|cafe|dormi|comi|tome|agregue|sume|quiero|consulta|nacio|fecha|ruta|email)\b)[a-záéíóúñ]{2,}){1,3}"#, "[REDACTED_PERSON]"),
            // Standalone 7-11 digit identifiers (keeps 1-3 digit loads/pain/hours intact)
            (#"\b\d{7,11}\b"#, "[REDACTED_NUMBER]"),
        ]

        for (pattern, replacement) in patterns {
            if let regex = try? Regex(pattern) {
                result = result.replacing(regex, with: replacement)
            }
        }

        return result
    }
}
