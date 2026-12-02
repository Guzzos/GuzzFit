import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

/// Non-destructive crash-safe recovery screen displayed whenever `UserDatabase` fails
/// `PRAGMA integrity_check` or a versioned migration (`FM-STRUCT-01`).
/// Exposes raw `.sqlite` + `.bak` export via `ShareLink` and `UIActivityViewController` before any reset.
public struct DatabaseRecoveryView: View {
    @Environment(\.axisPalette) private var palette

    public let state: DatabaseRecoveryContext
    public let cryptoBackupService: CryptoBackupService
    public let onRetry: () -> Void
    public let onRollbackBak: () -> Void
    public let onResetConfirmed: () -> Void

    @State private var showResetAlert: Bool = false
    @State private var showRestoreImporter: Bool = false
    @State private var restorePassphrase: String = ""
    @State private var restoreFeedback: String?
    @State private var showShareSheet: Bool = false

    public init(
        state: DatabaseRecoveryContext,
        cryptoBackupService: CryptoBackupService,
        onRetry: @escaping () -> Void,
        onRollbackBak: @escaping () -> Void,
        onResetConfirmed: @escaping () -> Void
    ) {
        self.state = state
        self.cryptoBackupService = cryptoBackupService
        self.onRetry = onRetry
        self.onRollbackBak = onRollbackBak
        self.onResetConfirmed = onResetConfirmed
    }

    private var databaseURL: URL {
        URL(fileURLWithPath: state.databasePath)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(state.title, systemImage: "externaldrive.badge.exclamationmark")
                                .font(AxisTypography.sectionTitle)
                                .foregroundStyle(palette.trafficRed)

                            Text("GuzzFit protegió tus datos y evitó borrar la base local automáticamente. Exportá una copia antes de reiniciar.")
                                .font(AxisTypography.body)
                                .foregroundStyle(palette.textPrimary)

                            Text("Detalle del error: \(state.errorMessage)")
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(palette.textSecondary)
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("1. Exportar Base Cruda y Respaldo")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)

                            if FileManager.default.fileExists(atPath: state.databasePath) {
                                ShareLink(item: databaseURL) {
                                    Label("Compartir axis_user.db (ShareLink)", systemImage: "square.and.arrow.up")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }
                                .buttonStyle(.borderedProminent)
                            }

                            if let bakPath = state.backupPath, FileManager.default.fileExists(atPath: bakPath) {
                                ShareLink(item: URL(fileURLWithPath: bakPath)) {
                                    Label("Exportar respaldo pre-migración (.bak)", systemImage: "doc.zipper")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }
                                .buttonStyle(.bordered)
                            }

                            #if canImport(UIKit)
                            Button {
                                showShareSheet = true
                            } label: {
                                Label("Exportar archivos vía UIActivityViewController", systemImage: "tray.and.arrow.up")
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.bordered)
                            #endif
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("2. Recuperación y Restauración")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.textPrimary)

                            AxisPrimaryButton("Reintentar apertura", systemImage: "arrow.clockwise") {
                                onRetry()
                            }

                            if state.backupPath != nil {
                                Button(action: onRollbackBak) {
                                    Label("Revertir al respaldo pre-migración (.bak)", systemImage: "clock.arrow.circlepath")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }
                                .buttonStyle(.bordered)
                            }

                            SecureField("Frase clave para .axisbackup", text: $restorePassphrase)
                                .textFieldStyle(.roundedBorder)

                            Button {
                                showRestoreImporter = true
                            } label: {
                                Label("Restaurar desde .axisbackup", systemImage: "lock.doc")
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.bordered)
                            .disabled(restorePassphrase.isEmpty)

                            if let restoreFeedback {
                                Text(restoreFeedback)
                                    .font(AxisTypography.caption)
                                    .foregroundStyle(palette.trafficYellow)
                            }
                        }
                    }

                    AxisCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("3. Reinicio Limpio (Último Recurso)")
                                .font(AxisTypography.cardTitle)
                                .foregroundStyle(palette.trafficRed)

                            Button(role: .destructive) {
                                showResetAlert = true
                            } label: {
                                Label("Reiniciar base de datos local", systemImage: "trash")
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding()
            }
            .background(palette.canvas)
            .navigationTitle("Recuperación SQLite")
            .navigationBarTitleDisplayMode(.inline)
            .alert("¿Reiniciar base local?", isPresented: $showResetAlert) {
                Button("Cancelar", role: .cancel) {}
                Button("Reiniciar después de exportar", role: .destructive) {
                    onResetConfirmed()
                }
            } message: {
                Text("Esta acción elimina el archivo actual de axis_user.db. Asegurate de haber exportado el archivo primero.")
            }
            .fileImporter(
                isPresented: $showRestoreImporter,
                allowedContentTypes: [CryptoBackupService.axisBackupUTType, .data],
                allowsMultipleSelection: false
            ) { result in
                handleBackupImport(result)
            }
            #if canImport(UIKit)
            .sheet(isPresented: $showShareSheet) {
                let items = collectShareItems()
                RecoveryActivityView(activityItems: items)
            }
            #endif
        }
    }

    private func collectShareItems() -> [URL] {
        var urls: [URL] = []
        let candidates = [state.databasePath, state.walPath, state.shmPath, state.backupPath].compactMap { $0 }
        for path in candidates where FileManager.default.fileExists(atPath: path) {
            urls.append(URL(fileURLWithPath: path))
        }
        return urls
    }

    private func handleBackupImport(_ result: Result<[URL], Error>) {
        switch result {
        case let .failure(err):
            restoreFeedback = "Error seleccionando backup: \(err.localizedDescription)"
        case let .success(urls):
            guard let url = urls.first else { return }
            let passphrase = restorePassphrase
            Task {
                do {
                    try await cryptoBackupService.restoreFromFileURL(url, passphrase: passphrase)
                    restoreFeedback = "Backup restaurado correctamente."
                    onRetry()
                } catch {
                    restoreFeedback = "No se pudo restaurar el backup: \(error.localizedDescription)"
                }
            }
        }
    }
}

#if canImport(UIKit)
private struct RecoveryActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
