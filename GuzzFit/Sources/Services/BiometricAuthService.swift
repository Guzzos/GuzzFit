import Foundation
import LocalAuthentication
import Observation

public enum BiometricAuthError: Error, Sendable, Equatable {
    case unavailable(String)
    case failed(String)
    case cancelled
}

public enum PrivateVaultError: Error, Sendable, Equatable {
    case writeFailed(String)
    case fileNotFound
}

/// Manages private medical PDFs, lab captures, and progress photos using
/// `NSFileProtectionComplete` (`FileProtectionType.complete`) and excluded-from-backup flags.
public struct PrivateVaultStorage: Sendable {
    public let directoryURL: URL

    public init(directoryURL: URL? = nil) {
        let baseSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        self.directoryURL = directoryURL
            ?? baseSupport.appendingPathComponent("GuzzFit/PrivateVault", isDirectory: true)
    }

    public func ensureVaultDirectory() throws {
        let fm = FileManager.default
        try fm.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete]
        )
        var mutableURL = directoryURL
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? mutableURL.setResourceValues(values)
    }

    public func storeProtectedData(_ data: Data, fileName: String) throws -> URL {
        try ensureVaultDirectory()
        let safeName = fileName.replacingOccurrences(of: "/", with: "_")
        let targetURL = directoryURL.appendingPathComponent(safeName, isDirectory: false)
        do {
            try data.write(to: targetURL, options: [.atomic, .completeFileProtection])
            try? FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.complete],
                ofItemAtPath: targetURL.path
            )
            var mutableTarget = targetURL
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? mutableTarget.setResourceValues(values)
            return targetURL
        } catch {
            throw PrivateVaultError.writeFailed(error.localizedDescription)
        }
    }

    public func loadProtectedData(fileName: String) throws -> Data {
        let safeName = fileName.replacingOccurrences(of: "/", with: "_")
        let targetURL = directoryURL.appendingPathComponent(safeName, isDirectory: false)
        guard FileManager.default.fileExists(atPath: targetURL.path) else {
            throw PrivateVaultError.fileNotFound
        }
        return try Data(contentsOf: targetURL)
    }

    public func listStoredFiles() -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []
    }
}

/// Face ID / Touch ID / Passcode guard for Studies, Progress Photos, Backups, and Sensitive Settings.
/// Creates a fresh `LAContext` on every challenge and auto-locks on background transitions.
@MainActor
@Observable
public final class BiometricAuthService {
    public private(set) var isUnlocked: Bool = false
    public private(set) var lastErrorMessage: String?
    public let vault: PrivateVaultStorage

    public init(vault: PrivateVaultStorage = PrivateVaultStorage()) {
        self.vault = vault
    }

    public func lock() {
        isUnlocked = false
    }

    public func authenticate(
        reason: String = "Desbloquear estudios clínicos, fotos de progreso y backups cifrados."
    ) async -> Result<Void, BiometricAuthError> {
        let context = LAContext()
        context.localizedCancelTitle = "Cancelar"

        var authError: NSError?
        let policy: LAPolicy
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError) {
            policy = .deviceOwnerAuthenticationWithBiometrics
        } else if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) {
            policy = .deviceOwnerAuthentication
        } else {
            let msg = authError?.localizedDescription ?? "Autenticación biométrica no disponible en este dispositivo."
            lastErrorMessage = msg
            isUnlocked = false
            return .failure(.unavailable(msg))
        }

        do {
            let success = try await context.evaluatePolicy(policy, localizedReason: reason)
            if success {
                isUnlocked = true
                lastErrorMessage = nil
                return .success(())
            } else {
                isUnlocked = false
                let msg = "Autenticación rechazada."
                lastErrorMessage = msg
                return .failure(.failed(msg))
            }
        } catch let laError as LAError {
            isUnlocked = false
            if laError.code == .userCancel || laError.code == .appCancel || laError.code == .systemCancel {
                lastErrorMessage = nil
                return .failure(.cancelled)
            }
            if laError.code == .biometryLockout || laError.code == .biometryNotAvailable || laError.code == .userFallback {
                return await evaluatePasscodeFallback(reason: reason)
            }
            lastErrorMessage = laError.localizedDescription
            return .failure(.failed(laError.localizedDescription))
        } catch {
            isUnlocked = false
            lastErrorMessage = error.localizedDescription
            return .failure(.failed(error.localizedDescription))
        }
    }

    private func evaluatePasscodeFallback(reason: String) async -> Result<Void, BiometricAuthError> {
        let fallbackContext = LAContext()
        var err: NSError?
        guard fallbackContext.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            let msg = err?.localizedDescription ?? "Sin código de dispositivo configurado."
            lastErrorMessage = msg
            return .failure(.unavailable(msg))
        }
        do {
            let ok = try await fallbackContext.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            isUnlocked = ok
            lastErrorMessage = ok ? nil : "Código incorrecto."
            return ok ? .success(()) : .failure(.failed("Código incorrecto."))
        } catch {
            isUnlocked = false
            lastErrorMessage = error.localizedDescription
            return .failure(.failed(error.localizedDescription))
        }
    }
}
