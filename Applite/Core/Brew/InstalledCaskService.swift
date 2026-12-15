//
//  InstalledCaskService.swift
//  Applite
//
//  Created by Milán Várady on 2025.05.09.
//

import Foundation
import OSLog

/// Service for interacting with the brew CLI to manage installed casks
struct InstalledCaskService {
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier!,
        category: String(describing: InstalledCaskService.self)
    )

    /// Gets the installed Keceli casks (`keceli/magaza/<token>`) from one `list --cask --full-name`
    /// (it names no cask, so it needs no tap check). Casks from every other tap are not Keceli's
    /// (`keceliKurulular`); a Keceli token installed from another source is reported separately
    /// (`baskaKaynaktanKurulular`) so its card doesn't offer an Install that would `--force` over
    /// the other one.
    /// - Returns: installed Keceli full names, and Keceli full names whose token another source holds
    func getInstalledCasks() async throws -> (keceli: Set<CaskId>, baskaKaynaktan: Set<CaskId>) {
        let output = try await Shell.runBrewCommand(BrewKomutu.liste())

        if output.isEmpty {
            logger.notice("No installed casks were found.")
        }

        return (Set(keceliKurulular(listeCiktisi: output)), baskaKaynaktanKurulular(listeCiktisi: output))
    }

    /// Gets the outdated casks among `installed` (full Keceli names, see `getInstalledCasks`).
    ///
    /// Runs `outdated --cask --json=v2 <installed>`; brew prints bare tokens there, which
    /// `eskiCasklar` maps back only through the installed Keceli list. With named arguments brew
    /// exits 1 whenever something is outdated, so exit 1 with a JSON body is a normal result.
    /// - Returns: A set of full Cask IDs representing outdated casks
    func getOutdatedCasks(installed: Set<CaskId>) async throws -> Set<CaskId> {
        let kurulu = installed.filter(keceliMi).sorted()
        guard !kurulu.isEmpty else { return [] }

        let arguments = try BrewKomutu.eskiler(kurulu: kurulu)
        try await MagazaIzni.denetle()

        let output: String
        do {
            output = try await Shell.runBrewCommand(arguments)
        } catch ShellError.nonZeroExit(_, 1, let partialOutput) where jsonKesiti(partialOutput) != nil {
            output = partialOutput
        }

        guard let json = jsonKesiti(output) else {
            logger.error("outdated output contains no JSON")
            return []
        }

        return Set(eskiCasklar(json: json, kurulu: kurulu).map(\.tamAd))
    }
}
