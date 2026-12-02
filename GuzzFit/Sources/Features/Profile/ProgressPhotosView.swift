import SwiftUI
import UniformTypeIdentifiers
import LocalAuthentication
import AxisCore
#if canImport(UIKit)
import UIKit
#endif

/// FaceID-protected (`BiometricAuthService` / `LAContext`) Progress Photos vault
/// backed by `PrivateVaultStorage` (`NSFileProtectionComplete`, excluded from iCloud/Finder backups)
/// with an alignment **ghost silhouette** overlay for consistent posture comparisons.
public struct ProgressPhotosView: View {
    @Environment(\.axisPalette) private var palette
    @Environment(\.axisLayout) private var layout
    @Environment(AppContainer.self) private var container

    @State private var selectedPose: String = "Frente"
    @State private var showGhostSilhouette: Bool = true
    @State private var ghostOpacity: Double = 0.45
    @State private var storedPhotoFiles: [URL] = []
    @State private var showImageImporter: Bool = false
    @State private var selectedPhotoName: String?
    @State private var statusMessage: String?

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: layout.cardSpacing) {
                if container.biometricAuthService.isUnlocked {
                    unlockedVaultContent
                } else {
                    lockedFaceIDCard
                }
            }
            .padding(.horizontal, layout.horizontalPadding)
            .padding(.vertical, 10)
        }
        .background(palette.canvas)
        .navigationTitle("Fotos de Progreso")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $showImageImporter,
            allowedContentTypes: [.image],
            allowsMultipleSelection: false
        ) { result in
            handlePhotoImport(result)
        }
        .onAppear {
            if container.biometricAuthService.isUnlocked {
                reloadVaultFiles()
            }
        }
    }

    private var lockedFaceIDCard: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "faceid")
                        .font(.largeTitle)
                        .foregroundStyle(palette.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bóveda Protegida con FaceID")
                            .font(AxisTypography.cardTitle)
                            .foregroundStyle(palette.textPrimary)
                        Text("Almacenamiento cifrado NSFileProtectionComplete y excluido de backups externos.")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                if let err = container.biometricAuthService.lastErrorMessage {
                    Text(err)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficYellow)
                }

                AxisPrimaryButton("Desbloquear con FaceID / Código", systemImage: "faceid") {
                    Task {
                        let res = await container.biometricAuthService.authenticate(
                            reason: "Desbloquear fotos de progreso en bóveda privada."
                        )
                        if case .success = res {
                            reloadVaultFiles()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var unlockedVaultContent: some View {
        AxisCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    AxisPillBadge("Bóveda Desbloqueada (FaceID)", systemImage: "lock.open.fill", tint: palette.trafficGreen)
                    Spacer()
                    Button("Bloquear") {
                        container.biometricAuthService.lock()
                    }
                    .font(.caption.weight(.bold))
                }

                Picker("Pose", selection: $selectedPose) {
                    Text("Frente").tag("Frente")
                    Text("Perfil").tag("Perfil")
                    Text("Espalda").tag("Espalda")
                }
                .pickerStyle(.segmented)

                Toggle("Silueta guía (ghost overlay)", isOn: $showGhostSilhouette)
                if showGhostSilhouette {
                    Slider(value: $ghostOpacity, in: 0.15...0.85) {
                        Text("Opacidad ghost")
                    }
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(palette.surfaceElevated)

                    #if canImport(UIKit)
                    if let name = selectedPhotoName,
                       let data = try? container.biometricAuthService.vault.loadProtectedData(fileName: name),
                       let uiImg = UIImage(data: data) {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        Text("Vista previa (\(selectedPose)) · \(storedPhotoFiles.count) fotos en bóveda")
                            .font(AxisTypography.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                    #else
                    Text("Vista previa (\(selectedPose)) · \(storedPhotoFiles.count) fotos en bóveda")
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.textSecondary)
                    #endif

                    if showGhostSilhouette {
                        ghostSilhouetteCanvas
                            .opacity(ghostOpacity)
                            .allowsHitTesting(false)
                    }
                }
                .frame(height: 240)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(palette.hairline, lineWidth: 1)
                )

                Button {
                    showImageImporter = true
                } label: {
                    Label("Importar Foto a Bóveda Privada", systemImage: "photo.badge.plus")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)

                if let statusMessage {
                    Text(statusMessage)
                        .font(AxisTypography.caption)
                        .foregroundStyle(palette.trafficGreen)
                }
            }
        }

        if !storedPhotoFiles.isEmpty {
            AxisCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Capturas Privadas (\(storedPhotoFiles.count))")
                        .font(AxisTypography.cardTitle)
                        .foregroundStyle(palette.textPrimary)

                    ForEach(storedPhotoFiles, id: \.lastPathComponent) { fileURL in
                        Button {
                            selectedPhotoName = fileURL.lastPathComponent
                        } label: {
                            HStack {
                                Image(systemName: "photo.fill")
                                    .foregroundStyle(palette.accent)
                                Text(fileURL.lastPathComponent)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                Spacer()
                                if selectedPhotoName == fileURL.lastPathComponent {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(palette.trafficGreen)
                                }
                            }
                            .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var ghostSilhouetteCanvas: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let cx = w * 0.5

            var path = Path()
            if selectedPose == "Perfil" {
                path.addEllipse(in: CGRect(x: cx - 18, y: h * 0.08, width: 36, height: 38))
                path.addRoundedRect(in: CGRect(x: cx - 22, y: h * 0.25, width: 44, height: h * 0.36), cornerSize: CGSize(width: 16, height: 16))
                path.addRoundedRect(in: CGRect(x: cx - 16, y: h * 0.62, width: 32, height: h * 0.30), cornerSize: CGSize(width: 10, height: 10))
            } else {
                path.addEllipse(in: CGRect(x: cx - 18, y: h * 0.08, width: 36, height: 38))
                path.addRoundedRect(in: CGRect(x: cx - 44, y: h * 0.25, width: 88, height: h * 0.35), cornerSize: CGSize(width: 18, height: 18))
                path.addRoundedRect(in: CGRect(x: cx - 36, y: h * 0.61, width: 28, height: h * 0.31), cornerSize: CGSize(width: 10, height: 10))
                path.addRoundedRect(in: CGRect(x: cx + 8, y: h * 0.61, width: 28, height: h * 0.31), cornerSize: CGSize(width: 10, height: 10))
            }

            context.stroke(path, with: .color(palette.accent), style: StrokeStyle(lineWidth: 2.0, dash: [6, 4]))
        }
    }

    private func reloadVaultFiles() {
        storedPhotoFiles = container.biometricAuthService.vault.listStoredFiles()
            .filter { $0.lastPathComponent.hasPrefix("photo_") }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        if selectedPhotoName == nil {
            selectedPhotoName = storedPhotoFiles.first?.lastPathComponent
        }
    }

    private func handlePhotoImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            statusMessage = "Error leyendo la imagen seleccionada."
            return
        }
        let stamp = Int(Date().timeIntervalSince1970)
        let ext = url.pathExtension.isEmpty ? "jpg" : url.pathExtension
        let name = "photo_\(selectedPose.lowercased())_\(stamp).\(ext)"
        do {
            _ = try container.biometricAuthService.vault.storeProtectedData(data, fileName: name)
            reloadVaultFiles()
            selectedPhotoName = name
            statusMessage = "Foto cifrada en bóveda privada (\(name))."
        } catch {
            statusMessage = "No se pudo guardar en bóveda privada."
        }
    }
}
