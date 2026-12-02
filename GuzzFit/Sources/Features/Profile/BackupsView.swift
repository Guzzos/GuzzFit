import SwiftUI
import UniformTypeIdentifiers
import AxisCore

private struct ExportedBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [CryptoBackupService.axisBackupUTType, .json, .commaSeparatedText, .data] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Encrypted `.axisbackup` export/import (`AES-256-GCM` + PBKDF2 + `VACUUM INTO`),
/// Security-Scoped Bookmark folder auto-export, and SideStore 7-day refresh tracker.
public struct BackupsView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container
    @Environment(DailyStore.self) private var dailyStore
    @Environment(SettingsStore.self) private var settingsStore

    @State private var passphrase: String = ""
    @State private var exportDocument: ExportedBackupDocument?
    @State private var showExporter: Bool = false
    @State private var exportJSONDocument: ExportedBackupDocument?
    @State private var showJSONExporter: Bool = false
    @State private var exportCSVDocument: ExportedBackupDocument?
    @State private var showCSVExporter: Bool = false
    @State private var showImporter: Bool = false
    @State private var showFolderPicker: Bool = false
    @State private var hasFolderBookmark: Bool = false
    @State private var statusMessage: String?
    @State private var isError: Bool = false

    public init() {}

    private var daysSinceRefresh: Int {
        max(0, Calendar.current.dateComponents([.day], from: settingsStore.lastSideStoreRefreshDate, to: Date()).day ?? 0)
    }

    private var daysRemaining: Int {
        max(0, 7 - daysSinceRefresh)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                sideStoreCountdownCard
                encryptedBackupCard
                autoFolderBookmarkCard
            }
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.vertical, 10)
        }
        .background(palette.canvas)
        .navigationTitle("Backups y SideStore")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: CryptoBackupService.axisBackupUTType,
            defaultFilename: "axis-backup"
        ) { result in
            switch result {
            case .success(let url):
                statusMessage = "Backup cifrado exportado en \(url.lastPathComponent)."
                isError = false
            case .failure(let err):
                statusMessage = "Error exportando backup: \(err.localizedDescription)"
                isError = true
            }
        }
        .fileExporter(
            isPresented: $showJSONExporter,
            document: exportJSONDocument,
            contentType: .json,
            defaultFilename: "guzzfit-historial-completo"
        ) { result in
            switch result {
            case .success(let url):
                statusMessage = "Historial completo exportado en \(url.lastPathComponent)."
                isError = false
            case .failure(let err):
                statusMessage = "Error exportando historial JSON: \(err.localizedDescription)"
                isError = true
            }
        }
        .fileExporter(
            isPresented: $showCSVExporter,
            document: exportCSVDocument,
            contentType: .commaSeparatedText,
            defaultFilename: "guzzfit-entrenamientos"
        ) { result in
            switch result {
            case .success(let url):
                statusMessage = "Entrenamientos exportados en \(url.lastPathComponent)."
                isError = false
            case .failure(let err):
                statusMessage = "Error exportando CSV: \(err.localizedDescription)"
                isError = true
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [CryptoBackupService.axisBackupUTType, .data],
            allowsMultipleSelection: false
        ) { result in
            handleImportBackup(result)
        }
        .fileImporter(
            isPresented: $showFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            handleFolderSelection(result)
        }
        .task {
            hasFolderBookmark = await container.keychainService.hasValue(account: KeychainService.Account.backupFolderBookmark)
        }
    }

    private var sideStoreCountdownCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("SideStore · Renovación 7 Días")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        "\(daysRemaining)d restantes",
                        systemImage: "clock.badge.checkmark",
                        tint: daysRemaining <= 2 ? palette.trafficYellow : palette.trafficGreen
                    )
                }

                Text("Recordatorios locales programados en Día 5 y Día 6 (0 APNs, StosVPN + SideStore).")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                AxisPrimaryButton("Marcar como renovada hoy", systemImage: "arrow.clockwise.circle.fill") {
                    Task {
                        await container.markSideStoreRefreshedToday()
                        statusMessage = "Ciclo SideStore de 7 días reiniciado hoy."
                        isError = false
                    }
                }
            }
        }
    }

    private var encryptedBackupCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Backup Cifrado .axisbackup (AES-256-GCM)")
                    .font(AxisTypography.cardTitle)
                    .foregroundStyle(palette.textPrimary)

                Text("Tu passphrase cifra localmente el snapshot atómico (VACUUM INTO + PBKDF2 + SHA-256). No se guarda en ningún servidor.")
                    .font(AxisTypography.caption)
                    .foregroundStyle(palette.textSecondary)

                SecureField("Passphrase de cifrado (mín. 8 caracteres)", text: $passphrase)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: 8) {
                    Button {
                        Task { await prepareExport() }
                    } label: {
                        Label("Exportar .axisbackup", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(passphrase.count < 6)

                    Button {
                        showImporter = true
                    } label: {
                        Label("Restaurar .axisbackup", systemImage: "square.and.arrow.down")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .disabled(passphrase.count < 6)
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(AxisTypography.caption)
                        .foregroundStyle(isError ? palette.trafficRed : palette.trafficGreen)
                }

                HStack(spacing: 8) {
                    Button {
                        if let data = dailyStore.buildFullHistoryJSONData() {
                            exportJSONDocument = ExportedBackupDocument(data: data)
                            showJSONExporter = true
                        } else {
                            statusMessage = "No se pudo generar el historial JSON."
                            isError = true
                        }
                    } label: {
                        Label("Exportar JSON", systemImage: "doc.text.fill")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        if let data = dailyStore.buildWorkoutsCSVData() {
                            exportCSVDocument = ExportedBackupDocument(data: data)
                            showCSVExporter = true
                        } else {
                            statusMessage = "No se pudo generar el CSV."
                            isError = true
                        }
                    } label: {
                        Label("Exportar CSV", systemImage: "tablecells.fill")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private var autoFolderBookmarkCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Carpeta Local Vinculada (Security-Scoped Bookmark)")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    AxisPillBadge(
                        hasFolderBookmark ? "Vinculada" : "Sin vincular",
                        systemImage: hasFolderBookmark ? "folder.fill.badge.gearshape" : "folder",
                        tint: hasFolderBookmark ? palette.trafficGreen : palette.textSecondary
                    )
                }

                HStack(spacing: 8) {
                    Button {
                        showFolderPicker = true
                    } label: {
                        Label("Elegir Carpeta", systemImage: "folder.badge.plus")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        Task { await exportToBookmarkedFolder() }
                    } label: {
                        Label("Guardar Auto-Backup", systemImage: "externaldrive.fill")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!hasFolderBookmark || passphrase.count < 6)
                }
            }
        }
    }

    private func prepareExport() async {
        do {
            let stagedURL = try await container.cryptoBackupService.stageEncryptedBackupFile(passphrase: passphrase)
            let data = try Data(contentsOf: stagedURL)
            await container.cryptoBackupService.removeStagedFile(at: stagedURL)
            exportDocument = ExportedBackupDocument(data: data)
            showExporter = true
        } catch {
            statusMessage = "Error preparando backup: \(error.localizedDescription)"
            isError = true
        }
    }

    private func handleImportBackup(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        Task {
            do {
                try await container.cryptoBackupService.restoreFromFileURL(url, passphrase: passphrase)
                dailyStore.reloadLogsFromDatabase()
                dailyStore.refreshPrescription()
                statusMessage = "Backup restaurado y verificado (PRAGMA integrity_check OK)."
                isError = false
            } catch {
                statusMessage = "Error restaurando backup: \(error.localizedDescription)"
                isError = true
            }
        }
    }

    private func handleFolderSelection(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let folderURL = urls.first else { return }
        Task {
            do {
                try await container.cryptoBackupService.saveAutoBackupFolderBookmark(for: folderURL)
                hasFolderBookmark = true
                statusMessage = "Carpeta vinculada en Keychain mediante Security-Scoped Bookmark."
                isError = false
            } catch {
                statusMessage = "No se pudo guardar el bookmark de carpeta."
                isError = true
            }
        }
    }

    private func exportToBookmarkedFolder() async {
        do {
            let dest = try await container.cryptoBackupService.exportToBookmarkedFolder(passphrase: passphrase)
            statusMessage = "Auto-backup guardado en \(dest.lastPathComponent)."
            isError = false
        } catch {
            statusMessage = "Error exportando a carpeta vinculada: \(error.localizedDescription)"
            isError = true
        }
    }
}
