import Foundation
import CryptoKit
import UniformTypeIdentifiers
import AxisCore
#if canImport(UIKit)
import UIKit
#endif

public enum CryptoBackupError: Error, Sendable, Equatable {
    case sealingFailed
    case databaseUnavailable
    case stagingFailed(String)
    case bookmarkResolutionFailed
    case securityScopedAccessDenied
    case invalidBackupFile
}

/// CryptoKit AES-256-GCM implementation of `AxisCore.AESGCMProvider`.
public struct CryptoKitAESGCMProvider: AESGCMProvider, Sendable {
    public init() {}

    public func seal(_ data: Data, key: Data) throws -> Data {
        let symmetricKey = SymmetricKey(data: key)
        let sealedBox = try AES.GCM.seal(data, using: symmetricKey)
        guard let combined = sealedBox.combined else {
            throw CryptoBackupError.sealingFailed
        }
        return combined
    }

    public func open(_ combined: Data, key: Data) throws -> Data {
        let symmetricKey = SymmetricKey(data: key)
        let sealedBox = try AES.GCM.SealedBox(combined: combined)
        return try AES.GCM.open(sealedBox, using: symmetricKey)
    }
}

/// Encrypted `.axisbackup` export/import service using `AxisCore.BackupEnvelope` (`VACUUM INTO` +
/// PBKDF2-HMAC-SHA256 + SHA-256 + `CryptoKit.AES.GCM`) with `NSFileProtectionComplete` staging
/// and Security-Scoped Bookmark folder exports via `UIDocumentPickerViewController`.
public actor CryptoBackupService {
    public static let axisBackupUTType = UTType(filenameExtension: "axisbackup", conformingTo: .data) ?? .data

    private let databaseManager: DatabaseManager
    private let keychain: KeychainService
    private let provider: CryptoKitAESGCMProvider

    public init(
        databaseManager: DatabaseManager,
        keychain: KeychainService = .shared,
        provider: CryptoKitAESGCMProvider = CryptoKitAESGCMProvider()
    ) {
        self.databaseManager = databaseManager
        self.keychain = keychain
        self.provider = provider
    }

    public func createEncryptedBackupData(passphrase: String) throws -> Data {
        guard let userDB = databaseManager.userDatabase else {
            throw CryptoBackupError.databaseUnavailable
        }
        return try userDB.exportEncryptedBackup(passphrase: passphrase, provider: provider)
    }

    /// Stages an encrypted `.axisbackup` file using `NSFileProtectionComplete` (`FileProtectionType.complete`).
    /// Callers must delete the returned URL once export finishes.
    public func stageEncryptedBackupFile(
        passphrase: String,
        date: Date = Date()
    ) throws -> URL {
        let data = try createEncryptedBackupData(passphrase: passphrase)
        let stagingDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AxisBackupStaging", isDirectory: true)
        try FileManager.default.createDirectory(
            at: stagingDir,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete]
        )

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let fileName = "axis-backup-\(formatter.string(from: date)).axisbackup"
        let stagedURL = stagingDir.appendingPathComponent(fileName, isDirectory: false)

        // NSFileProtectionComplete: readable/writable only while device is unlocked.
        try data.write(to: stagedURL, options: [.atomic, .completeFileProtection])
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: stagedURL.path
        )
        return stagedURL
    }

    public func removeStagedFile(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    public func restoreFromEncryptedData(_ data: Data, passphrase: String) throws {
        if let userDB = databaseManager.userDatabase {
            try userDB.restoreEncryptedBackup(data: data, passphrase: passphrase, provider: provider)
        } else {
            let bootState = try databaseManager.restoreEncryptedBackupReplacingStore(
                data: data,
                passphrase: passphrase,
                provider: provider
            )
            if case let .recoveryRequired(context) = bootState {
                throw CryptoBackupError.stagingFailed(context.errorMessage)
            }
        }
    }

    public func restoreFromFileURL(_ url: URL, passphrase: String) throws {
        let granted = url.startAccessingSecurityScopedResource()
        defer {
            if granted { url.stopAccessingSecurityScopedResource() }
        }
        let data = try Data(contentsOf: url)
        guard !data.isEmpty else {
            throw CryptoBackupError.invalidBackupFile
        }
        try restoreFromEncryptedData(data, passphrase: passphrase)
    }

    // MARK: - External Folder Security-Scoped Bookmarks (SideStore-safe, 0 CloudKit)

    public func saveAutoBackupFolderBookmark(for folderURL: URL) async throws {
        let granted = folderURL.startAccessingSecurityScopedResource()
        defer {
            if granted { folderURL.stopAccessingSecurityScopedResource() }
        }
        let bookmarkData = try folderURL.bookmarkData(
            options: .minimalBookmark,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        try await keychain.save(data: bookmarkData, forAccount: KeychainService.Account.backupFolderBookmark)
    }

    public func exportToBookmarkedFolder(passphrase: String, date: Date = Date()) async throws -> URL {
        guard let bookmarkData = try await keychain.loadData(account: KeychainService.Account.backupFolderBookmark) else {
            throw CryptoBackupError.bookmarkResolutionFailed
        }
        var isStale = false
        let folderURL = try URL(
            resolvingBookmarkData: bookmarkData,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
        guard folderURL.startAccessingSecurityScopedResource() else {
            throw CryptoBackupError.securityScopedAccessDenied
        }
        defer { folderURL.stopAccessingSecurityScopedResource() }

        let encryptedData = try createEncryptedBackupData(passphrase: passphrase)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let destination = folderURL.appendingPathComponent("axis-auto-\(formatter.string(from: date)).axisbackup")
        try encryptedData.write(to: destination, options: [.atomic, .completeFileProtection])

        if isStale {
            let refreshed = try folderURL.bookmarkData(
                options: .minimalBookmark,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            try await keychain.save(data: refreshed, forAccount: KeychainService.Account.backupFolderBookmark)
        }
        return destination
    }

    #if canImport(UIKit)
    @MainActor
    public static func makeExportPicker(stagedURL: URL, delegate: UIDocumentPickerDelegate) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [stagedURL], asCopy: true)
        picker.delegate = delegate
        return picker
    }

    @MainActor
    public static func makeImportPicker(delegate: UIDocumentPickerDelegate) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [axisBackupUTType, .data],
            asCopy: true
        )
        picker.allowsMultipleSelection = false
        picker.delegate = delegate
        return picker
    }

    @MainActor
    public static func makeFolderPicker(delegate: UIDocumentPickerDelegate) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
        picker.allowsMultipleSelection = false
        picker.delegate = delegate
        return picker
    }
    #endif
}
