//
//  AppView.swift
//  Applite
//
//  Created by Milán Várady on 2022. 09. 24..
//

import SwiftUI

/// App view role
enum AppRole {
    case installAndManage   // Used in the download section, or when searching
    case update             // Used in the update section
    case installed          // Used in the installed section
}

/// Shows an application's icon and provides controls for installing, updating, uninstalling and opening the app. Used all across the app.
struct AppView: View {
    /// A ``CaskViewModel`` object to display
    var cask: CaskViewModel
    /// Role of the app, e.g. install, updated or uninstall
    var role: AppRole

    @Environment(\.openWindow) var openWindow

    @Environment(CaskManager.self) var caskManager

    // Alerts
    @State var failureAlertMessage = ""
    @State var showingFailureAlert = false

    // Success animation
    @State var keepSuccessIndicator = false
    /// Clears `keepSuccessIndicator` a beat after a success ends, so a card that stays put
    /// (e.g. reinstall) never gets stuck on the badge. Cancelled if a new success starts.
    @State private var successResetTask: Task<Void, Never>? = nil

    /// Shown when the stop button is pressed on a cask that's part of a running bulk operation.
    @State var showingBatchStopInfo = false

    /// App view dimensions, and spacing
    /// 340 wide (upstream 320): room for a two-line description beside the pill; two columns still
    /// fit the 970 pt minimum window.
    public static let dimensions: (width: CGFloat, height: CGFloat, spacing: CGFloat) = (width: 340, height: 80, spacing: 20)

    var body: some View {
        HStack {
            // The buttons keep their natural width (a pill never collapses into its icon); the
            // name/description column takes all the rest of the card (no gap before the buttons).
            IconAndDescriptionView(cask: cask)
            IconsAndWarnings(cask: cask)
                .fixedSize(horizontal: true, vertical: false)
            actionsView
                .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .frame(width: Self.dimensions.width, height: Self.dimensions.height)
        .modify { view in
            // Right-click access to the same actions as the ellipsis menu
            if showsOptionsMenu {
                view.contextMenu { optionsMenuContent }
            } else {
                view
            }
        }
        .alert(
            "\(cask.name) toplu bir işlemin parçası",
            isPresented: $showingBatchStopInfo
        ) {
            Button("Görevler'e git") {
                caskManager.requestedTab = .gorevler
            }
            Button("Vazgeç", role: .cancel) { }
        } message: {
            Text("Durdurmak için Görevler'deki Durdur düğmesini kullanın; bütün toplu işlemi iptal eder.", comment: "Batch stop redirect message")
        }
        .onChange(of: cask.progressState) { oldState, newState in
            manageSuccessIndicator(from: oldState, to: newState)
        }
    }

    /// Keeps the success badge on screen through the brief async gap between `progressState`
    /// hitting `.idle` and the row leaving its list (update/uninstall), then *always* clears the
    /// flag via `defer` so a card that stays put (reinstall) returns to its buttons instead of
    /// sticking on the checkmark. Discover cards persist and swap to Open on their own, so they
    /// don't need the flag at all.
    private func manageSuccessIndicator(from oldState: CaskProgressState, to newState: CaskProgressState) {
        guard role != .installAndManage else { return }

        if newState == .success {
            successResetTask?.cancel()
            successResetTask = nil
            keepSuccessIndicator = true
        } else if oldState == .success {
            successResetTask?.cancel()
            successResetTask = Task { @MainActor in
                defer { keepSuccessIndicator = false }
                try? await Task.sleep(for: .milliseconds(600))
            }
        }
    }

    /// The ellipsis and right-click menu are shown for installable/installed apps,
    /// but not in the update list.
    private var showsOptionsMenu: Bool {
        role != .update
    }

    /// "More options" menu shared by the ellipsis button and the card's
    /// right-click context menu. Items depend on whether the app is installed.
    @ViewBuilder
    private var optionsMenuContent: some View {
        if cask.isInstalled && kendisi {
            // Bakkal's own card: it can't open or uninstall itself from inside itself.
            getInfoButton
        } else if cask.isInstalled {
            getInfoButton

            Button {
                caskManager.reinstall(cask)
            } label: {
                Label("Yeniden yükle", systemImage: "arrow.2.squarepath")
            }

            Divider()

            Button(role: .destructive) {
                caskManager.uninstall(cask)
            } label: {
                Label("Kaldır", systemImage: "trash")
            }

            Button(role: .destructive) {
                caskManager.uninstall(cask, zap: true)
            } label: {
                Label("Kaldır ve verilerini sil", systemImage: "trash.fill")
            }
        } else {
            if let homepage = cask.homepage {
                Link(destination: homepage) {
                    Label("Ana sayfa", systemImage: "house")
                }
            }

            getInfoButton
        }
    }

    /// This card is Bakkal's own cask (`keceli/magaza/bakkal`).
    private var kendisi: Bool { kendisiMi(cask.fullToken) }

    private var getInfoButton: some View {
        Button {
            Task { await getInfo() }
        } label: {
            Label("Bilgi", systemImage: "info.circle")
        }
    }

    /// Ellipsis button that opens the "more options" menu (native dropdown).
    private var optionsMenuButton: some View {
        Menu {
            optionsMenuContent
        } label: {
            Image(systemName: "ellipsis")
                .padding(.vertical)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Diğer seçenekler")
    }

    private func getInfo() async {
        do {
            let info = try await caskManager.getAdditionalInfoForCask(cask)
            openWindow(value: info)
        } catch {
            caskManager.alert.show(error: error, title: "Uygulama bilgisi alınamadı")
        }
    }

    @ViewBuilder
    var actionsView: some View {
        Group {
            if showsSuccessIndicator {
                successCheckmark
                    // Grow in via the badge's own onAppear; shrink away on exit
                    // (role change → Open, or the card leaving its list).
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .scale(scale: 0.3).combined(with: .opacity)
                    ))
            } else if self.cask.progressState == .idle {
                mainButtons
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            } else {
                progressView
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.3), value: cask.progressState)
        .animation(.smooth(duration: 0.3), value: keepSuccessIndicator)
    }

    /// The success badge owns a single branch across the `.success` → `.idle` boundary so the
    /// drawn checkmark isn't re-mounted (and re-animated) when `progressState` settles.
    private var showsSuccessIndicator: Bool {
        cask.progressState == .success || keepSuccessIndicator
    }

    @ViewBuilder
    private var mainButtons: some View {
        switch role {
        case .installAndManage:
            if cask.isInstalled && kendisi {
                // The running app: no "Aç" (it is already open), no uninstall from inside itself.
                // Stacked and small, so the description keeps its two lines beside it.
                durumNotu(Text("Bu uygulama"), simge: "checkmark.circle.fill")
            } else if cask.isInstalled {
                OpenButton(cask: cask)
            } else if cask.baskaKaynaktanKurulu {
                // Same token installed from another source: Install would `--force` over it.
                durumNotu(Text("Başka bir kaynaktan kurulu"), simge: "exclamationmark.circle")
                    .help("Bu uygulama bu Mac'e Keceli Mağaza dışından kurulmuş. Bakkal onun üstüne yüklemez.")
                    .onAppear { DenemeModu.tani("baska-kaynak-notu: \(cask.fullToken)") }
            } else {
                DownloadButton(cask: cask)
            }

            optionsMenuButton

        case .update:
            UpdateButton(cask: cask)

        case .installed:
            OpenButton(cask: cask)

            optionsMenuButton
        }
    }

    /// A small stacked status in place of the card's action button (icon over a short caption).
    private func durumNotu(_ metin: Text, simge: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: simge)
                .font(.system(size: 14))
            metin
                .font(.caption)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: 92)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.secondary)
    }

    private var successCheckmark: some View {
        SuccessCheckmark()
    }

    @ViewBuilder
    private var progressView: some View {
        switch cask.progressState {
        case .busy(let task):
            ProgressView() {
                if !task.isEmpty {
                    Text(task)
                        .font(.system(size: 12))
                }
            }
            .scaleEffect(0.8)

        case .downloading(let percent):
            Button {
                // A batch is one brew process, so a per-card stop can't cancel just this cask —
                // redirect to Active Tasks (its header has a "Stop" for the whole bulk op) instead
                // of silently aborting all of them.
                if caskManager.batchProgress != nil {
                    showingBatchStopInfo = true
                } else {
                    caskManager.cancel(cask)
                }
            } label: {
                ZStack {
                    CircularProgressRing(progress: percent)
                    Image(systemName: "stop.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .frame(width: 30, height: 30)
            .help(caskManager.batchProgress != nil ? "Toplu işlemin parçası" : "İndirmeyi durdur")
            .accessibilityLabel("İndirmeyi durdur")

        case .success:
            // Handled upstream by `showsSuccessIndicator` in `actionsView`; unreachable here.
            EmptyView()

        case .failed(let output):
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)

                Text("Hata", comment: "Cask action failed (e.g. installation failed)")
                    .foregroundStyle(.red)

                Button {
                    // Open new window with terminal output
                    openWindow(value: output)
                } label: {
                    Image(systemName: "terminal")
                }
                .buttonStyle(.bordered)
                .help("Terminal çıktısını göster")
                .accessibilityLabel("Terminal çıktısını göster")

                Button {
                    caskManager.dismissFailure(cask)
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.bordered)
                .help("Kapat")
                .accessibilityLabel("Hatayı kapat")
            }

        case .idle:
            EmptyView()
        }
    }
}

#Preview {
    AppView(cask: .dummy, role: .installAndManage)
}
