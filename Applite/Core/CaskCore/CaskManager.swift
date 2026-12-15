//
//  CaskManager.swift
//  Applite
//
//  Created by Milán Várady on 2022. 10. 04..
//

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

    // MARK: - Search Forwarding

    func search(query: String) async throws -> [CaskViewModel] {
        try await dataLoader.search(query: query)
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
            AppAlert.Action("Retry") { [weak self, weak surface] in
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

        await bootstrap.run()

        guard bootstrap.isBrewReady else {
            Self.logger.error("No usable Homebrew")
            return
        }

        await loadAll(forceSync: false, surfacingErrorsIn: alert)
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

    /// Reads the tap, then stage 1 (catalog), then — only if the tap is `komutIzinli` — stage 2.
    @discardableResult
    private func loadAll(forceSync: Bool, surfacingErrorsIn surface: AlertManager) async -> Bool {
        tapDurumu = await MagazaIzni.tapDurumuOku()
        let izinli = komutIzinli(tapDurumu)
        if !izinli {
            Self.logger.error("keceli/magaza is not usable (installed: \(self.tapDurumu.kurulu)); no cask commands will run")
        }

        let catalogError = await loadCatalog(forceSync: forceSync, izinli: izinli)
        if let catalogError {
            surface.show(error: catalogError, title: "Couldn't load app catalog", actions: loadFailureActions(surfacingIn: surface))
        }

        if izinli {
            await loadInstalledState(surfacingErrorsIn: surface)
        } else {
            dataLoader.resetInstalledState()
        }
        return catalogError == nil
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
            surface.show(error: error, title: "Couldn't load installed apps", actions: loadFailureActions(surfacingIn: surface))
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
