//
//  CaskDataLoader.swift
//  Applite
//
//  Created by Milán Várady on 2026. 02. 11..
//

import Foundation
import OSLog

// MARK: - CaskDataLoader

/// Orchestrates loading cask data from the database, network, and brew CLI.
@MainActor
final class CaskDataLoader {
    private let dbService: CaskDatabaseService
    private let registry: CaskViewModelRegistry
    private let installedService: InstalledCaskService

    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier!,
        category: String(describing: CaskDataLoader.self)
    )

    init(
        dbService: CaskDatabaseService = CaskDatabaseService(),
        registry: CaskViewModelRegistry = CaskViewModelRegistry(),
        installedService: InstalledCaskService = InstalledCaskService()
    ) {
        self.dbService = dbService
        self.registry = registry
        self.installedService = installedService
    }

    // MARK: - Main Loading Flow

    /// Loads the Keceli catalog: syncs the database from the local `keceli/magaza` tap (the
    /// `brew-tap-cask-info.rb` script, no network), then builds the tap result from the database.
    ///
    /// The tap is local, so the sync runs on every load. When `izinli` is false (tap missing, or
    /// its remote is not a store address — see `komutIzinli`) the script is not run and the
    /// database is emptied, so nothing is listed. If a non-forced sync fails but the database
    /// already holds a catalog, that stale catalog is used instead of throwing.
    func loadCatalogData(forceSync: Bool = false, izinli: Bool) async throws -> [TapLoadResult] {
        logger.info("Starting catalog load (forceSync: \(forceSync), izinli: \(izinli))")

        do {
            try await performSync(izinli: izinli)
        } catch {
            guard !forceSync, try await dbService.hasCasks() else { throw error }
            logger.warning("Catalog sync failed (\(error.localizedDescription)); using existing database data")
        }

        let tapResults = try await buildTapResults()

        logger.info("Catalog load completed: \(tapResults.count) taps")

        return tapResults
    }

    // MARK: - Search

    /// Searches casks using FTS5 and returns view models (reuses existing instances)
    func search(query: String, limit: Int = 50) async throws -> [CaskViewModel] {
        let records = try await dbService.search(query: query, limit: limit)
            .filter { keceliMi($0.fullToken) }
        return registry.viewModels(for: records)
    }

    // MARK: - Refresh

    /// Re-queries brew CLI for installed Keceli casks, ensures view models exist for each,
    /// and marks them installed in the registry.
    func refreshInstalled() async throws {
        let (tokens, baskaKaynaktan) = try await installedService.getInstalledCasks()
        let records = try await dbService.fetchCasks(forTokens: Array(tokens))
        _ = registry.viewModels(for: records)
        registry.markInstalled(tokens: tokens)
        registry.markBaskaKaynaktan(tokens: baskaKaynaktan)
    }

    /// Re-queries brew CLI for outdated Keceli casks, ensures view models exist for each,
    /// and marks them outdated in the registry.
    ///
    /// The query names exactly the casks the registry holds as installed (`brew outdated` with no
    /// names would look at every cask). That set is reconciled by `refreshInstalled` and kept
    /// current by every install/uninstall, so it never names a cask that is gone.
    func refreshOutdated() async throws {
        let installed = Set(registry.installedViewModels.map(\.fullToken))
        let tokens = try await installedService.getOutdatedCasks(installed: installed)
        let records = try await dbService.fetchCasks(forTokens: Array(tokens))
        _ = registry.viewModels(for: records)
        registry.markOutdated(tokens: tokens)
    }

    /// Clears installed/outdated flags (the tap is not permitted, so no brew state is read).
    func resetInstalledState() {
        registry.markInstalled(tokens: [])
        registry.markOutdated(tokens: [])
        registry.markBaskaKaynaktan(tokens: [])
    }

    // MARK: - Sync

    /// Syncs the database from the local Keceli tap. Only `keceli/magaza/<token>` casks are kept.
    private func performSync(izinli: Bool) async throws {
        logger.info("Syncing catalog from the Keceli tap")

        let tapDTOs: [CaskDTO]
        if izinli {
            // `nil` means the script failed (vs. `[]` = genuinely no casks); keep the database.
            guard let fetched = await fetchTapDTOs() else {
                throw CaskLoadError.failedToLoadCatalog
            }
            tapDTOs = fetched
        } else {
            tapDTOs = []
        }

        let records = tapDTOs
            .filter { keceliMi($0.fullToken) }
            .map { CaskRecord(fromDTO: $0) }

        // Sync to database. FTS5 stays in lock-step via synchronize(withTable:) triggers.
        try await dbService.syncFromAPI(records: records, pruneTapCasks: true)

        logger.info("Sync completed: \(records.count) casks")
    }

    // MARK: - Tap Fetching

    /// Fetches cask DTOs from the `keceli/magaza` tap via brew ruby script.
    ///
    /// Returns `nil` to signal a *failure* (script missing, brew error, unparseable output) as
    /// distinct from `[]` (tap not installed, or genuinely no casks). Callers must not prune the
    /// database on `nil`.
    private func fetchTapDTOs() async -> [CaskDTO]? {
        guard let scriptPath = Bundle.main.path(forResource: "brew-tap-cask-info", ofType: "rb") else {
            logger.error("Failed to locate tap info ruby script")
            return nil
        }

        logger.info("Running tap fetch: brew ruby \(scriptPath)")

        var shellOutput = ""
        do {
            for try await line in Shell.streamBrewCommand(["ruby", scriptPath]) {
                shellOutput += line + "\n"
            }
        } catch {
            logger.error("Failed to load tap cask info: \(error). Output: \(shellOutput.suffix(800), privacy: .public)")
            for satir in shellOutput.split(whereSeparator: \.isNewline).suffix(20) {
                DenemeModu.tani("katalog-hata: \(satir)")
            }
            return nil
        }

        logger.info("Tap script output length: \(shellOutput.count) chars")

        guard let match = shellOutput.firstMatch(of: /\[((.|\n|\r)*)\]/) else {
            logger.error("Tap script output did not contain a JSON array. First 500 chars: \(shellOutput.prefix(500))")
            return nil
        }

        guard let jsonData = String(match.0).data(using: .utf8) else {
            logger.error("Failed to convert tap JSON string to data")
            return nil
        }

        do {
            let dtos = try JSONDecoder().decode([CaskDTO].self, from: jsonData)
            logger.info("Tap fetch decoded \(dtos.count) DTOs")
            return dtos
        } catch {
            logger.error("Failed to decode tap DTOs from JSON: \(error)")
            return nil
        }
    }

    // MARK: - Private Helpers

    /// Builds tap results from the database in a single query, grouped in-memory by tap.
    /// Records are pre-ordered by `tap, name` so each tap's casks come out name-sorted.
    private func buildTapResults() async throws -> [TapLoadResult] {
        let records = try await dbService.fetchAllNonDefaultTapCasks()
            .filter { $0.tap == KeceliMagaza.tap && keceliMi($0.fullToken) }
        let grouped = Dictionary(grouping: records, by: \.tap)
        return grouped
            .map { TapLoadResult(id: $0.key, casks: registry.viewModels(for: $0.value)) }
            .sorted { $0.id < $1.id }
    }
}
