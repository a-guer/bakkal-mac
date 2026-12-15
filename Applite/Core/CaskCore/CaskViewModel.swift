//
//  CaskViewModel.swift
//  Applite
//
//  Created by Milán Várady on 2026. 02. 11..
//

import SwiftUI
import OSLog

/// View model that combines static cask data from the database with runtime state
@Observable
@MainActor
final class CaskViewModel {
    /// Immutable identity token, used for nonisolated protocol conformances
    nonisolated private let _token: String
    /// Immutable identity full token, used for nonisolated protocol conformances
    nonisolated private let _fullToken: String

    /// Cask information from database
    private var record: CaskRecord

    // MARK: - Runtime State (not persisted)

    /// Whether the cask is currently installed
    var isInstalled: Bool = false

    /// Whether the cask has an update available
    var isOutdated: Bool = false

    /// Progress state when installing, updating, or uninstalling
    var progressState: CaskProgressState = .idle

    // MARK: - Initialization

    init(record: CaskRecord, isInstalled: Bool = false, isOutdated: Bool = false) {
        self._token = record.token
        self._fullToken = record.fullToken
        self.record = record
        self.isInstalled = isInstalled
        self.isOutdated = isOutdated
    }

    /// Updates the underlying record (e.g. after a database sync)
    func updateRecord(_ newRecord: CaskRecord) {
        self.record = newRecord
    }

    // MARK: - Computed Properties (forwarding from record)

    var token: String { record.token }
    var fullToken: String { record.fullToken }
    var tap: String { record.tap }
    var name: String { record.name }
    var descriptionText: String { record.descriptionText }
    var homepageURL: String? { record.homepageURL }
    var pkgInstaller: Bool { record.pkgInstaller }

    /// Homepage as URL
    var homepage: URL? { record.homepage }

    /// Warning information (deprecated, disabled, caveat)
    var warning: CaskWarning? { record.warning }

    /// True if this cask's short *or* full token is in `tokens`. Brew reports either form
    /// depending on the command, so membership checks must accept both.
    /// Exact identity match against full Keceli names — `keceliKurulular` (from `brew list --cask
    /// --full-name`) and `eskiCasklar` (which maps `outdated`'s bare tokens back to full names via
    /// the installed list). There is deliberately no bare-token match: another tap may ship a cask
    /// with the same token.
    func matchesFullName(in names: Set<CaskId>) -> Bool {
        names.contains(fullToken)
    }

    // MARK: - App Launch

    func launchApp() async throws {
        let token = self.token
        let displayName = self.name

        // Resolve the real bundle location off the main actor — a few stat calls plus a small
        // JSON read. `InstalledAppLocator` tries the Caskroom symlink, the cask's `app` artifact
        // name, a display-name guess, and finally a LaunchServices bundle-id lookup.
        let appURL = await Task.detached {
            InstalledAppLocator.appURL(token: token, displayName: displayName)
        }.value

        guard let appURL else {
            throw AppLaunchError.appNotFound(name: displayName)
        }

        let configuration = NSWorkspace.OpenConfiguration()
        try await NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
    }

    // MARK: - Dummy for Previews

    static let dummy = CaskViewModel(
        record: CaskRecord(
            token: "test",
            fullToken: "keceli/magaza/test",
            tap: "keceli/magaza",
            name: "Test",
            descriptionText: "Test application",
            homepageURL: nil,
            pkgInstaller: false,
            warningType: nil,
            warningDate: nil,
            warningReason: nil
        ),
        isInstalled: false
    )
}

// MARK: - Icon URLs

extension CaskViewModel {
    /// App-icon URL. The only icon source is the Keceli store (`simgeAdresi`), wired up with the
    /// store root later; until then there is no remote icon and cards show the fallback.
    ///
    /// Centralized here so every icon call site shares one source.
    var iconURL: URL? {
        nil
    }

    /// Stable Kingfisher cache key for the icon.
    var iconCacheKey: String { "magaza-\(token)" }
}

// MARK: -  Protocol conformances

// MARK: - Identifiable
extension CaskViewModel: Identifiable {
    nonisolated var id: String {
        _fullToken
    }
}

// MARK: - Hashable
extension CaskViewModel: Hashable {
    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

// MARK: - Equatable
extension CaskViewModel: Equatable {
    nonisolated static func == (lhs: CaskViewModel, rhs: CaskViewModel) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Comparable
extension CaskViewModel: Comparable {
    nonisolated static func < (lhs: CaskViewModel, rhs: CaskViewModel) -> Bool {
        lhs._token < rhs._token
    }
}
