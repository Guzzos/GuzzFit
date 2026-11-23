import Foundation
import AxisCore

public struct CoachActionCardDraft: Sendable, Equatable, Identifiable {
    public let id: UUID
    public let userPrompt: String
    public let nlpParse: CoachNLPParseResult
    public let assistantSummary: String
    public let auditedExercises: [ExerciseID: ExerciseAuditResult]
    public let usedRemoteGemini: Bool
    public let requiresUserConfirmation: Bool

    public init(
        id: UUID = UUID(),
        userPrompt: String,
        nlpParse: CoachNLPParseResult,
        assistantSummary: String,
        auditedExercises: [ExerciseID: ExerciseAuditResult],
        usedRemoteGemini: Bool,
        requiresUserConfirmation: Bool = true
    ) {
        self.id = id
        self.userPrompt = userPrompt
        self.nlpParse = nlpParse
        self.assistantSummary = assistantSummary
        self.auditedExercises = auditedExercises
        self.usedRemoteGemini = usedRemoteGemini
        self.requiresUserConfirmation = requiresUserConfirmation
    }
}

/// Offline-first Rioplatense coach with optional opt-in BYOK Gemini transport.
/// Scrubs all prompts/context via `PIIScrubber` before network transmission and
/// re-validates every proposed exercise deterministically through `PrescriptionEngine` / `SpineEngine`.
public actor GeminiCoachService {
    public static let defaultModelID = "gemini-2.5-flash"

    private let keychain: KeychainService
    private let session: URLSession

    public init(
        keychain: KeychainService = .shared,
        session: URLSession = .shared
    ) {
        self.keychain = keychain
        self.session = session
    }

    public func processCoachInput(
        _ rawPrompt: String,
        snapshot: DailySnapshot,
        byokEnabled: Bool,
        now: Date = Date()
    ) async -> CoachActionCardDraft {
        let nlp = CoachNLPEngine.parse(rawPrompt)
        let baselinePrescription = PrescriptionEngine.evaluate(snapshot: snapshot, now: now)

        guard byokEnabled,
              let apiKey = try? await keychain.loadString(account: KeychainService.Account.geminiAPIKey),
              !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            let localAudit = auditProposedExercises(
                extractCandidateExerciseIDs(from: rawPrompt),
                snapshot: snapshot,
                now: now
            )
            return CoachActionCardDraft(
                userPrompt: rawPrompt,
                nlpParse: nlp,
                assistantSummary: buildOfflineSummary(nlp: nlp, prescription: baselinePrescription),
                auditedExercises: localAudit.audits,
                usedRemoteGemini: false,
                requiresUserConfirmation: true
            )
        }

        let storedModel = (try? await keychain.loadString(account: KeychainService.Account.geminiModelID))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let modelID = (storedModel?.isEmpty == false ? storedModel : nil) ?? Self.defaultModelID

        // Mandatory PIIScrubber pass on BOTH context and user prompt (~500-token compact payload).
        let scrubbedContext = PIIScrubber.scrub(
            buildCompactAnonymousContext(snapshot: snapshot, prescription: baselinePrescription)
        )
        let scrubbedPrompt = PIIScrubber.scrub(rawPrompt)

        let remoteReply = await callGeminiAPI(
            modelID: modelID,
            apiKey: apiKey,
            systemContext: scrubbedContext,
            userPrompt: scrubbedPrompt
        )

        let replyText = remoteReply ?? buildOfflineSummary(nlp: nlp, prescription: baselinePrescription)
        let proposedIDs = extractCandidateExerciseIDs(from: rawPrompt + " " + replyText)
        let overrideResult = auditProposedExercises(proposedIDs, snapshot: snapshot, now: now)
        let finalSummary = appendClinicalOverrides(to: replyText, audits: overrideResult.audits)

        return CoachActionCardDraft(
            userPrompt: rawPrompt,
            nlpParse: nlp,
            assistantSummary: finalSummary,
            auditedExercises: overrideResult.audits,
            usedRemoteGemini: remoteReply != nil,
            requiresUserConfirmation: true
        )
    }

    public func buildCompactAnonymousContext(
        snapshot: DailySnapshot,
        prescription: DailyPrescription
    ) -> String {
        let blocked = prescription.blockedExerciseIDs.sorted().joined(separator: ",")
        return """
        AXIS_CONTEXT(v1):
        phase=\(snapshot.phase.rawValue), traffic=\(prescription.spineTrafficLight.rawValue), volMult=\(prescription.volumeMultiplier)
        plyo=\(prescription.plyometricsAllowed), sprints=\(prescription.sprintsAllowed), pain=\(snapshot.latestPainScore)/10
        readiness=\(Int(prescription.readinessScore)), kcalTarget=\(Int(prescription.calorieTarget)), proteinG=\(Int(prescription.proteinTargetG)), hydrationMl=\(Int(prescription.hydrationTargetMl))
        sleepDebtH=\(String(format: "%.1f", snapshot.sleepDebtHours)), equipment=\(snapshot.equipmentProfile.id), blocked=[\(blocked)]
        """
    }

    private func auditProposedExercises(
        _ ids: [ExerciseID],
        snapshot: DailySnapshot,
        now: Date
    ) -> (prescription: DailyPrescription, audits: [ExerciseID: ExerciseAuditResult]) {
        var auditedSnapshot = snapshot
        auditedSnapshot.proposedLLMExercises = ids
        let evaluated = PrescriptionEngine.evaluate(snapshot: auditedSnapshot, now: now)

        var results: [ExerciseID: ExerciseAuditResult] = [:]
        for id in ids {
            results[id] = SpineEngine.auditExercise(
                id,
                phase: snapshot.phase,
                clearance: snapshot.clearance,
                trafficLight: evaluated.spineTrafficLight,
                hasBearings: snapshot.equipmentProfile.hasBearings,
                hasRack: snapshot.equipmentProfile.hasRack
            )
        }
        return (evaluated, results)
    }

    private func extractCandidateExerciseIDs(from text: String) -> [ExerciseID] {
        let lower = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_AR"))
        let locale = Locale(identifier: "es_AR")
        return ExerciseCatalog.allExercises
            .filter { def in
                let idWords = def.id.replacingOccurrences(of: "_", with: " ")
                let displayNorm = def.displayName.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: locale)
                return lower.contains(def.id)
                    || lower.contains(idWords)
                    || lower.contains(displayNorm)
                    || def.aliases.contains(where: {
                        let aliasNorm = $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: locale)
                        return lower.contains(aliasNorm) || lower.contains(aliasNorm.replacingOccurrences(of: "_", with: " "))
                    })
            }
            .map(\.id)
    }

    private func appendClinicalOverrides(
        to baseReply: String,
        audits: [ExerciseID: ExerciseAuditResult]
    ) -> String {
        var warnings: [String] = []
        for (id, audit) in audits.sorted(by: { $0.key < $1.key }) {
            switch audit {
            case .allowed:
                break
            case let .blocked(reason):
                warnings.append("Bloqueo clínico (\(id)): \(reason)")
            case let .substitute(safeId, reason):
                warnings.append("Sustitución segura (\(id) -> \(safeId)): \(reason)")
            }
        }
        guard !warnings.isEmpty else { return baseReply }
        return baseReply + "\n\n[Validación Espinal Local]\n" + warnings.joined(separator: "\n")
    }

    private func buildOfflineSummary(
        nlp: CoachNLPParseResult,
        prescription: DailyPrescription
    ) -> String {
        var parts: [String] = []
        if !nlp.detectedFoods.isEmpty {
            parts.append("Alimentos detectados: \(nlp.detectedFoods.joined(separator: ", ")).")
        }
        if !nlp.detectedWeightsKg.isEmpty {
            let weights = nlp.detectedWeightsKg.map { "\(String(format: "%.1f", $0)) kg" }.joined(separator: ", ")
            parts.append("Cargas detectadas: \(weights).")
        }
        if nlp.addedOilKcal > 0 {
            parts.append("Aceite extra: +\(Int(nlp.addedOilKcal)) kcal.")
        }
        if let pain = nlp.detectedPainLevel {
            parts.append("Dolor lumbar detectado: \(pain)/10.")
        }
        if let cafHour = nlp.detectedCaffeineHour {
            parts.append("Cafeína/mate registrado a las \(cafHour):00 h.")
        }
        if parts.isEmpty {
            parts.append("Modo local activo. Semáforo \(prescription.spineTrafficLight.rawValue.uppercased()), objetivo \(Int(prescription.calorieTarget)) kcal.")
        }
        return parts.joined(separator: " ") + " Confirmá la tarjeta antes de guardar."
    }

    private func callGeminiAPI(
        modelID: String,
        apiKey: String,
        systemContext: String,
        userPrompt: String
    ) async -> String? {
        let sanitizedModel = modelID.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "." }
        guard let url = URL(
            string: "https://generativelanguage.googleapis.com/v1beta/models/\(sanitizedModel):generateContent"
        ) else {
            return nil
        }

        let body = GeminiGenerateRequest(
            contents: [
                GeminiContent(
                    role: "user",
                    parts: [
                        GeminiPart(text: systemContext + "\n\nConsulta del atleta:\n" + userPrompt)
                    ]
                )
            ]
        )

        guard let encoded = try? JSONEncoder().encode(body) else { return nil }

        var request = URLRequest(url: url, timeoutInterval: 12.0)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = encoded

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let decoded = try? JSONDecoder().decode(GeminiGenerateResponse.self, from: data) else {
                return nil
            }
            return decoded.candidates?.first?.content?.parts?.compactMap(\.text).joined(separator: "\n")
        } catch {
            return nil
        }
    }
}

private struct GeminiGenerateRequest: Encodable {
    let contents: [GeminiContent]
}

private struct GeminiContent: Codable {
    let role: String?
    let parts: [GeminiPart]?
}

private struct GeminiPart: Codable {
    let text: String?
}

private struct GeminiGenerateResponse: Decodable {
    let candidates: [GeminiCandidate]?
}

private struct GeminiCandidate: Decodable {
    let content: GeminiContent?
}
