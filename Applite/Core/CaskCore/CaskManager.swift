//
//  CaskManager.swift
//  Applite
//
//  Created by Milán Várady on 2022. 10. 04..
//

import AppKit
import Foundation
import OSLog
import SwiftUI

typealias CaskId = String
typealias TapId = String

/// Thin coordinator that owns the data loader, registry, and brew service.
/// Views access it via `@Environment(CaskManager.self)`.
@Observable
@MainActor
final class CaskManager {
    private let dataLoader: CaskDataLoader
    private let registry: CaskViewModelRegistry
    private let brewService: BrewService

    /// Detects brew on launch (`/opt/homebrew`, then `/usr/local`); never installs it.
    /// `ContentView` observes `bootstrap.phase` to show the "Homebrew not found" card.
    let bootstrap = HomebrewBootstrap()

    /// The Keceli tap (only ever `keceli/magaza`), resolved after stage 1.
    private(set) var taps: [TapLoadResult] = []

    /// `keceli/magaza` on this Mac, read with `brew tap-info --json` on every load. Brew commands
    /// that name a cask additionally re-read it right before they run (`MagazaIzni.denetle`).
    private(set) var tapDurumu: TapDurumu = .kuruluDegil

    /// Store root (icons), derived from the tap remote; `nil` unless the tap is `komutIzinli`.
    var magazaKoku: URL? { tapDurumu.kok }

    /// `tapDurumu` has been read at least once (until then "not defined" must not flash up).
    private(set) var tapOkundu = false

    /// `brew tap-info` failed (no JSON: a Homebrew lock, a timeout) and the tap was never read
    /// successfully. Shown as its own "couldn't read" state with Retry — never as "not defined".
    private(set) var tapOkumaHatasi = false

    /// The tap was read and is not usable: not installed, or its remote is not a store address.
    var magazaTanimsiz: Bool { tapOkundu && !komutIzinli(tapDurumu) }

    /// The tap is usable but Homebrew does not trust it yet (`trusted: false`); the store page
    /// offers "Mağazaya güven" (`magazayaGuven`).
    var guvenGerekli: Bool { komutIzinli(tapDurumu) && tapDurumu.guvenilir == false }

    /// The catalog was built at least once (the store page shows a spinner until then).
    private(set) var katalogYuklendi = false

    /// Installed/outdated state was read at least once (or can't be: the tap isn't usable). An icon
    /// whose store copy failed waits for this before choosing between the installed app's icon and
    /// the generic one — otherwise an offline launch would settle on generic before stage 2 lands.
    private(set) var kuruluDurumHazir = false

    /// Why the last store refresh (`MagazaTazele`) failed, or `nil`. The list still comes from the
    /// local tap copy; the window shows the reason as a quiet note (`TazelemeHatasi.aciklama`).
    private(set) var tazelemeHatasi: TazelemeHatasi?

    /// The Keceli store's casks (the store page's single list).
    var magazaCasklari: [CaskViewModel] {
        taps.first { $0.id == KeceliMagaza.tap }?.casks ?? []
    }

    /// No working Homebrew was found (the status card is up; no brew command runs).
    var brewYok: Bool { bootstrap.phase == .brewMissing }

    /// True while brew CLI is being queried for installed/outdated state.
    /// The catalog lights up before this flips false.
    private(set) var isResolvingInstalledState: Bool = false

    /// True while a manual catalog refresh is running (toolbar action).
    private(set) var isRefreshingCatalog: Bool = false

    /// True when the last `brew outdated` check failed (or couldn't run). `UpdateView` reads this so
    /// an empty outdated list shows "couldn't check for updates" instead of a false "all up to date"
    /// when the check never actually ran (P3-3).
    private(set) var outdatedRefreshFailed: Bool = false

    /// The main window's single alert surface — brew failures, catalog/load failures and errors
    /// raised by views all queue here, and `ContentView` presents it once at the window root.
    /// Windows that can't see that root (Settings, the uninstaller) own a local one instead.
    ///
    /// Note what does *not* feed it: `BrewService` reports install/update failures on the cask's own
    /// card and in Active Tasks, so it needs no alert surface at all.
    let alert = AlertManager()

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier!,
        category: String(describing: CaskManager.self)
    )

    // MARK: - Convenience Forwarding

    var installedViewModels: [CaskViewModel] { registry.installedViewModels }
    var outdatedViewModels: [CaskViewModel] { registry.outdatedViewModels }
    /// Sort-free counts for sidebar badges (see registry) — avoids sorting the whole registry just
    /// to render a number.
    var installedCount: Int { registry.installedCount }
    var outdatedCount: Int { registry.outdatedCount }
    var activeTasks: [ActiveBrewTask] { brewService.activeTasks }
    var batchProgress: BatchProgress? { brewService.batchProgress }
    /// Bakkal's own cask was updated in this session (see `YenidenBaslatView`).
    var kendiGuncellendi: Bool { brewService.kendiGuncellendi }
    /// Brew work in flight: anything queued or running on the brew queue (installs, updates,
    /// store refresh, trust, installed/outdated checks), a load in progress (its `tap-info` read
    /// runs outside the queue), or an active task card. The restart waits for all of it.
    var gorevSuruyor: Bool {
        brewService.kuyruktakiIs > 0
            || yuklemeSayisi > 0
            || activeTasks.contains { $0.viewModel.progressState.isActive }
    }

    /// `loadAll` passes in progress (launch, ⌘R, retry, after trust).
    private var yuklemeSayisi = 0

    /// One-shot navigation request from deep views (e.g. the "See Active Tasks" button on a
    /// batched app card) to the `ContentView`, which applies it to its sidebar selection and
    /// resets this to nil. Lives here because `CaskManager` is the shared environment object
    /// every card already holds, so no extra wiring is needed.
    var requestedTab: SidebarItem?

    // MARK: - Init

    init(
        dataLoader: CaskDataLoader? = nil,
        registry: CaskViewModelRegistry? = nil,
        brewService: BrewService? = nil
    ) {
        let reg = registry ?? CaskViewModelRegistry()
        self.registry = reg
        self.dataLoader = dataLoader ?? CaskDataLoader(registry: reg)
        self.brewService = brewService ?? BrewService()

        // An operation that finds the brew path invalid re-resolves brew through `bootstrap` — the
        // one owned "is brew usable" state — instead of handling a broken brew its own way (E1/F1).
        let bootstrap = self.bootstrap
        self.brewService.recoverBrew = {
            await bootstrap.run()
            return bootstrap.isBrewReady
        }
    }

    // MARK: - Brew Operation Forwarding

    func install(_ cask: CaskViewModel) {
        brewService.install(cask)
    }

    func uninstall(_ cask: CaskViewModel, zap: Bool = false) {
        brewService.uninstall(cask, zap: zap)
    }

    func update(_ cask: CaskViewModel) {
        brewService.update(cask)
    }

    func reinstall(_ cask: CaskViewModel) {
        brewService.reinstall(cask)
    }

    func cancel(_ cask: CaskViewModel) {
        brewService.cancel(cask)
    }

    func cancelBatch() {
        brewService.cancelBatch()
    }

    func dismissFailure(_ cask: CaskViewModel) {
        brewService.dismissFailure(cask)
    }

    func cancelAllAndWait() async {
        await brewService.cancelAllAndWait()
    }

    func installAll(_ casks: [CaskViewModel]) {
        brewService.installAll(casks)
    }

    func updateAll(_ casks: [CaskViewModel]) {
        brewService.updateAll(casks)
    }

    func getAdditionalInfoForCask(_ cask: CaskViewModel) async throws -> CaskAdditionalInfo {
        try await brewService.getAdditionalInfoForCask(cask)
    }

    // MARK: - Data Loading

    /// Buttons for a load-failure alert. These used to live in a hand-rolled `.alert` in
    /// `ContentView` — the only consumer that bypassed `.alertManager(_:)` — which is why
    /// `AlertManager`'s action fields went unused there (F5). Now the alert carries its own buttons,
    /// so every surface goes through the same modifier.
    ///
    /// No "Quit" button: it dates from when a failed load meant an empty, useless window. The DB
    /// catalog renders regardless now, so quitting isn't a remedy — offering it as the loudest
    /// option told a non-technical user their app was broken when it wasn't.
    private func loadFailureActions(surfacingIn surface: AlertManager) -> [AppAlert.Action] {
        [
            // `surface` is captured weakly: it holds the alert, which holds this action — a strong
            // capture would be a manager retaining itself through its own presented alert.
            AppAlert.Action("Yeniden dene") { [weak self, weak surface] in
                Task { await self?.loadData(surfacingErrorsIn: surface) }
            },
            .ok
        ]
    }

    /// Launch entry point. Detects brew via `bootstrap`; a missing brew leaves `bootstrap.phase`
    /// `.brewMissing`, which is the single surface for it (the status card `ContentView` shows), so
    /// nothing else has to react here and no brew command runs. Otherwise loads everything.
    func bootstrapAndLoad() async {
        Self.logger.info("Bootstrap + load started")
        if DenemeModu.ayar.tani, !denemeBasligiYazildi {
            denemeBasligiYazildi = true
            DenemeModu.tani("deneme: kancalar \(DenemeModu.ayar.kancalarAcik ? "acik" : "kapali")")
        }

        await bootstrap.run()

        guard bootstrap.isBrewReady else {
            Self.logger.error("No usable Homebrew")
            DenemeModu.tani("brew: yok")
            DenemeModu.tani("yukleme-bitti")
            return
        }

        await loadAll(forceSync: false, surfacingErrorsIn: alert)
        await denemeEyleminiYap()
        await denemeYenidenBaslat()
    }

    /// Explicit reload used by the ⌘R menu action and the load-failure alert's retry. If the
    /// selected brew is no longer valid it re-runs `bootstrap` first, leaving the resulting
    /// `bootstrap.phase` to surface a brew that's genuinely missing.
    /// Returns whether the load actually completed.
    ///
    /// `surfacingErrorsIn` decides *which window* hears about a failure; it defaults to the main
    /// window's alert.
    @discardableResult
    func loadData(
        forceSync: Bool = false,
        surfacingErrorsIn errorSurface: AlertManager? = nil
    ) async -> Bool {
        let surface = errorSurface ?? alert
        Self.logger.info("Starting data load process (forceSync: \(forceSync))")

        if forceSync { isRefreshingCatalog = true }
        defer { if forceSync { isRefreshingCatalog = false } }

        let brewValid = await BrewPaths.isSelectedBrewPathValid()
        if !brewValid {
            await bootstrap.run()
            guard bootstrap.isBrewReady else {
                // `bootstrap` is now `.brewMissing`, so ContentView is already showing the status
                // card. That phase is the single surface for a missing brew.
                Self.logger.error("Load skipped: no usable Homebrew")
                return false
            }
        }

        return await loadAll(forceSync: forceSync, surfacingErrorsIn: surface)
    }

    /// Reads the tap, then stage 1 (catalog from the local tap copy), then — only if the tap is
    /// `komutIzinli` — stage 2 (installed/outdated), and only then the store refresh. If the
    /// refresh brought new commits, the catalog is re-synced and outdated re-checked.
    ///
    /// Order matters when the store is unreachable (tailnet down): the refresh can take its whole
    /// timeout, and neither the list nor the installed/outdated state may wait for it.
    @discardableResult
    private func loadAll(forceSync: Bool, surfacingErrorsIn surface: AlertManager) async -> Bool {
        yuklemeSayisi += 1
        defer { yuklemeSayisi -= 1 }
        switch await MagazaIzni.tapOku() {
        case .okundu(let durum):
            tapDurumu = durum
            tapOkundu = true
            tapOkumaHatasi = false
        case .okunamadi:
            // A transient failure keeps the last good reading; with none, its own state (never
            // "not defined"). Commands still re-read the tap and refuse on their own.
            DenemeModu.tani("tap: okunamadi")
            if !tapOkundu { tapOkumaHatasi = true }
        }
        let izinli = komutIzinli(tapDurumu)
        DenemeModu.tani("tap: kurulu=\(tapDurumu.kurulu) izinli=\(izinli) guvenilir=\(tapDurumu.guvenilir.map { String($0) } ?? "yok")")
        if !izinli {
            Self.logger.error("keceli/magaza is not usable (installed: \(self.tapDurumu.kurulu)); no cask commands will run")
        }

        var catalogError = await loadCatalog(forceSync: forceSync, izinli: izinli)
        katalogYuklendi = true
        taniKatalog()

        if izinli {
            await loadInstalledState(surfacingErrorsIn: surface)
            kuruluDurumHazir = true
            taniDurum()

            switch await tazele() {
            case .guncellendi:
                tazelemeHatasi = nil
                DenemeModu.tani("tazele: guncellendi")
                catalogError = await loadCatalog(forceSync: forceSync, izinli: izinli)
                taniKatalog()
                try? await refreshOutdated()
                taniDurum()
            case .degismedi:
                tazelemeHatasi = nil
                DenemeModu.tani("tazele: degismedi")
            case .hata(let sinif, let ayrinti):
                tazelemeHatasi = sinif
                DenemeModu.tani("tazele: hata \(sinif.rawValue) \(ayrinti)")
            }
        } else {
            tazelemeHatasi = nil
            dataLoader.resetInstalledState()
            kuruluDurumHazir = true
        }

        if let catalogError {
            surface.show(error: catalogError, title: "Mağaza listesi yüklenemedi", actions: loadFailureActions(surfacingIn: surface))
        }
        DenemeModu.tani("yukleme-bitti")
        return catalogError == nil
    }

    /// The store refresh, on the serial brew queue (a pull must not change tap files under a
    /// running install), re-checking the tap first inside the queue slot (`MagazaIzni.denetle`):
    /// the tap may have changed while earlier operations ran.
    private func tazele() async -> MagazaTazele.Sonuc {
        do {
            return try await brewService.runSerialized { () async -> MagazaTazele.Sonuc in
                do {
                    try await MagazaIzni.denetle()
                } catch {
                    return MagazaTazele.Sonuc.hata(.izinsiz, ayrinti: error.localizedDescription)
                }
                return await MagazaTazele.calistir()
            }
        } catch {
            return .hata(.diger, ayrinti: error.localizedDescription)
        }
    }

    /// Smoke-test diagnostics: installed and outdated Keceli casks.
    private func taniDurum() {
        guard DenemeModu.ayar.tani else { return }
        for vm in installedViewModels { DenemeModu.tani("kurulu: \(vm.fullToken)") }
        for vm in outdatedViewModels { DenemeModu.tani("eski: \(vm.fullToken)") }
        for vm in registry.baskaKaynaktanViewModels { DenemeModu.tani("baska-kaynak: \(vm.fullToken)") }
    }

    // MARK: - Trust

    /// Running "Mağazaya güven".
    private(set) var guveniliyor = false
    /// The last trust attempt's failure (shown under the button), or `nil`.
    private(set) var guvenHatasi: String?

    /// "Mağazaya güven": `brew trust --tap keceli/magaza` on the brew queue, after re-checking the
    /// tap, then a reload so the state (and the button) follow. Returns whether it worked.
    @discardableResult
    func magazayaGuven() async -> Bool {
        guard !guveniliyor else { return false }
        guveniliyor = true
        guvenHatasi = nil
        defer { guveniliyor = false }
        do {
            try await brewService.runSerialized { () async throws -> Void in
                try await MagazaIzni.denetle()
                _ = try await Shell.runBrewCommand(BrewKomutu.guven(), timeout: .seconds(60))
            }
        } catch {
            Self.logger.error("brew trust failed: \(error.localizedDescription)")
            guvenHatasi = (error as? KomutHatasi)?.localizedDescription
                ?? String(localized: "Mağazaya güven onayı verilemedi. Biraz sonra yeniden deneyin.")
            return false
        }
        await loadData()
        return tapDurumu.guvenilir == true
    }

    // MARK: - Self update

    /// "Yeniden başlat" (`YenidenBaslatView`): quits this process and opens the new copy once it
    /// has fully exited. Only when the brew queue is idle (`gorevSuruyor`), so the old process
    /// never leaves brew work half done. A detached `sh` (`YenidenBaslatma.komut`) waits for this
    /// pid to disappear, then `open -n`s the bundle — the new copy never overlaps the old one.
    /// Returns `false` (and alerts) if the helper couldn't be started.
    @discardableResult
    func yenidenBaslat() async -> Bool {
        guard !gorevSuruyor else { return false }
        // Where brew put the new copy (normally where this one runs from).
        let kurulu = await Task.detached(priority: .userInitiated) {
            InstalledAppLocator.appURL(token: "bakkal", displayName: "Bakkal")
        }.value
        guard !gorevSuruyor else { return false }
        let hedef = kurulu ?? Bundle.main.bundleURL
        let komut = YenidenBaslatma.komut(pid: ProcessInfo.processInfo.processIdentifier,
                                          uygulama: hedef.path(percentEncoded: false))
        let yardimci = Process()
        yardimci.executableURL = URL(fileURLWithPath: komut.yol)
        yardimci.arguments = komut.argumanlar
        yardimci.standardInput = FileHandle.nullDevice
        yardimci.standardOutput = FileHandle.nullDevice
        yardimci.standardError = FileHandle.nullDevice
        do {
            try yardimci.run()
        } catch {
            Self.logger.error("Restart failed: \(error.localizedDescription)")
            alert.show(title: "Bakkal yeniden başlatılamadı",
                       message: String(localized: "Bakkal'ı Uygulamalar klasöründen kendiniz açabilirsiniz."))
            return false
        }
        NSApp.terminate(nil)
        return true
    }

    /// Smoke-test diagnostics: one `katalog:` line per listed cask.
    private func taniKatalog() {
        guard DenemeModu.ayar.tani else { return }
        for tap in taps {
            for cask in tap.casks { DenemeModu.tani("katalog: \(cask.fullToken)") }
        }
        DenemeModu.tani("katalog-bitti: \(taps.reduce(0) { $0 + $1.casks.count })")
    }

    // MARK: - Smoke test action

    /// `BAKKAL_EYLEM` was run (it runs once, after the first load).
    private var denemeEylemiYapildi = false
    /// The `deneme:` header line was printed (once per launch).
    private var denemeBasligiYazildi = false

    /// Smoke test (`BAKKAL_EYLEM=kur|guncelle|kaldir|bilgi:<token>` or `guven`; only with the
    /// root-owned marker): runs the action the way its button does — tap check included — and
    /// prints `eylem-bitti: <eylem> basarili|basarisiz|bulunamadi`.
    private func denemeEyleminiYap() async {
        guard !denemeEylemiYapildi, let eylem = DenemeModu.ayar.eylem else { return }
        denemeEylemiYapildi = true

        if DenemeModu.ayar.guvenEylemi {
            let basarili = await magazayaGuven()
            DenemeModu.tani("eylem-bitti: \(eylem) \(basarili ? "basarili" : "basarisiz")")
            return
        }
        guard let hedef = DenemeModu.ayar.eylemHedefi else { return }

        guard let vm = registry.viewModel(forFullToken: hedef.tamAd) else {
            DenemeModu.tani("eylem-bitti: \(eylem) bulunamadi")
            return
        }

        if hedef.tur == "bilgi" {
            // The Info window's path: `brew info`, then the size probe (the app's own request to
            // the store host).
            do {
                let info = try await getAdditionalInfoForCask(vm)
                let boyut = await DownloadSizeProbe.size(of: info.url, kok: magazaKoku)
                DenemeModu.tani("boyut: \(boyut.map(String.init) ?? "yok")")
                DenemeModu.tani("eylem-bitti: \(eylem) \(boyut != nil ? "basarili" : "basarisiz")")
            } catch {
                DenemeModu.tani("eylem-cikti: \(error.localizedDescription)")
                DenemeModu.tani("eylem-bitti: \(eylem) basarisiz")
            }
            return
        }

        let task: Task<Void, Never>
        switch hedef.tur {
        case "kur": task = brewService.install(vm)
        case "guncelle": task = brewService.update(vm)
        default: task = brewService.uninstall(vm)
        }
        await task.value

        let basarili: Bool
        switch hedef.tur {
        case "kur": basarili = !vm.progressState.isFailed && vm.isInstalled
        case "guncelle": basarili = !vm.progressState.isFailed && !vm.isOutdated
        default: basarili = !vm.progressState.isFailed && !vm.isInstalled
        }
        if case .failed(let cikti) = vm.progressState {
            for satir in cikti.split(whereSeparator: \.isNewline).suffix(15) {
                DenemeModu.tani("eylem-cikti: \(satir)")
            }
        }
        DenemeModu.tani("eylem-bitti: \(eylem) \(basarili ? "basarili" : "basarisiz")")
    }

    /// Smoke test (`BAKKAL_YENIDEN_BASLAT=<seconds>`; only with the root-owned marker): once the
    /// action has updated Bakkal's own cask (the restart bar is up), waits the given seconds (for
    /// the bar's screenshot) and for the brew queue to go idle, then takes the "Yeniden başlat"
    /// button's path (`yenidenBaslat`).
    private func denemeYenidenBaslat() async {
        guard let gecikme = DenemeModu.ayar.yenidenBaslatGecikmesi else { return }
        guard kendiGuncellendi else {
            DenemeModu.tani("yeniden-baslat: gerekmedi")
            return
        }
        try? await Task.sleep(for: .seconds(gecikme))
        var bekleme = 0
        while gorevSuruyor, bekleme < 600 {
            try? await Task.sleep(for: .milliseconds(100))
            bekleme += 1
        }
        DenemeModu.tani("yeniden-baslat: istendi pid=\(ProcessInfo.processInfo.processIdentifier)")
        let basladi = await yenidenBaslat()
        if !basladi {
            DenemeModu.tani("yeniden-baslat: basarisiz gorev-suruyor=\(gorevSuruyor ? "evet" : "hayir")")
        }
    }

    /// Stage 1: the Keceli catalog from the local tap (synced into the DB).
    ///
    /// Returns the failure (or `nil` on success) instead of surfacing it directly, so the caller
    /// decides where the alert goes.
    @discardableResult
    private func loadCatalog(forceSync: Bool = false, izinli: Bool) async -> Error? {
        do {
            // Animate the placeholder→full transition so cask cards cross-fade into place
            // rather than swapping instantly mid-shimmer-cycle.
            let taps = try await dataLoader.loadCatalogData(forceSync: forceSync, izinli: izinli)
            withAnimation(.easeInOut(duration: 0.25)) {
                self.taps = taps
            }
            return nil
        } catch {
            Self.logger.error("Catalog load failure. Reason: \(error.localizedDescription)")
            return error
        }
    }

    /// Stage 2: installed/outdated state from the brew CLI (slow). Updates the registry reactively,
    /// so view models already on screen flip their flags without rebuilding the catalog views.
    private func loadInstalledState(surfacingErrorsIn surface: AlertManager) async {
        self.isResolvingInstalledState = true
        defer { self.isResolvingInstalledState = false }

        do {
            // Run the refresh on the serial brew queue so its `brew list`/`outdated` snapshot can't
            // interleave with — and then revert — a concurrent install/update's optimistic state
            // write (F2 / P2-3 dual-writer stomp).
            //
            // Within the queue slot the two calls stay serial, not concurrent: Homebrew doesn't
            // support concurrent invocations, and the outdated query names the installed list.
            try await brewService.runSerialized {
                try await self.dataLoader.refreshInstalled()
                // Outdated is a nested best-effort step: if it fails, keep the (good) installed state
                // and just flag the failure, so UpdateView shows "couldn't check" instead of a false
                // "all up to date" (P3-3).
                do {
                    try await self.dataLoader.refreshOutdated()
                    self.outdatedRefreshFailed = false
                } catch {
                    self.outdatedRefreshFailed = true
                    Self.logger.error("Outdated refresh failed: \(error.localizedDescription)")
                }
            }
            Self.logger.info("Installed/outdated state loaded successfully!")
        } catch {
            // Installed refresh itself failed — outdated state is unknown too, so don't let
            // UpdateView claim everything is up to date.
            self.outdatedRefreshFailed = true
            surface.show(error: error, title: "Yüklü uygulamalar okunamadı", actions: loadFailureActions(surfacingIn: surface))
            Self.logger.error("Installed-state load failure. Reason: \(error.localizedDescription)")
        }
    }

    /// Refreshes the list of outdated casks (the toolbar "Refresh" action and UpdateView's retry).
    /// Serialized behind the brew queue (like `loadInstalledState`) so it can't race an install's
    /// optimistic write, and updates `outdatedRefreshFailed` so the empty-state UI stays accurate.
    func refreshOutdated() async throws {
        do {
            try await brewService.runSerialized {
                try await self.dataLoader.refreshOutdated()
            }
            outdatedRefreshFailed = false
        } catch {
            outdatedRefreshFailed = true
            Self.logger.error("Outdated refresh failed: \(error.localizedDescription)")
            throw error
        }
    }

}
