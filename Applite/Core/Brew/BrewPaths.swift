//
//  BrewPaths.swift
//  Applite
//
//  Created by Milán Várady on 2023. 06. 12..
//

import Foundation
import os

/// The `brew` executable Bakkal uses. There is no saved choice: every launch detects it again,
/// `/opt/homebrew` first, then `/usr/local` (Bakkal never installs Homebrew, and has no own copy,
/// custom path or PATH search). A brew that moved or was removed is simply detected anew.
enum BrewPaths {
    /// The two standard locations, in detection order.
    static let adaylar: [URL] = [
        URL(fileURLWithPath: "/opt/homebrew/bin/brew"),
        URL(fileURLWithPath: "/usr/local/bin/brew"),
    ]

    /// The result of the last detection (in memory only).
    private static let algilanan = OSAllocatedUnfairLock<URL?>(initialState: nil)

    /// The prefix (Homebrew root) of the brew in use: `<prefix>/bin/brew`.
    static var currentBrewDirectory: URL {
        currentBrewExecutable
            .deletingLastPathComponent()  // drop "brew"
            .deletingLastPathComponent()  // drop "bin"
    }

    /// The `brew` executable in use: the detected one, else the first standard location (which
    /// then fails validation and triggers detection).
    ///
    /// Smoke test (`BAKKAL_BREW_ADAYLARI`, only with the root-owned marker): only the given
    /// candidates are used — the first executable one, else the first one.
    static var currentBrewExecutable: URL {
        if let adaylar = denemeAdaylari {
            return adaylar.first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
                ?? adaylar.first
                ?? URL(fileURLWithPath: "/dev/null")
        }
        return algilanan.withLock { $0 } ?? adaylar[0]
    }

    /// `BAKKAL_BREW_ADAYLARI` (smoke test only); `nil` means normal detection.
    private static let denemeAdaylari: [URL]? = DenemeModu.ayar.brewAdaylari?.map {
        URL(fileURLWithPath: $0)
    }

    /// Checks if a brew executable path is valid: `brew --version` must mention Homebrew.
    /// Argv-based and time-boxed so a hung/locked/network-mounted brew can't stall launch.
    static func isBrewPathValid(at url: URL) async -> Bool {
        guard let output = try? await Shell.run(url, ["--version"], timeout: .seconds(10)) else {
            return false
        }
        return output.contains("Homebrew")
    }

    /// Checks the brew in use.
    static func isSelectedBrewPathValid() async -> Bool {
        await isBrewPathValid(at: currentBrewExecutable)
    }

    // MARK: - Detection

    /// Looks for a working Homebrew: `/opt/homebrew` first, then `/usr/local`, each validated by
    /// running `brew --version`. The match is remembered in memory only.
    ///
    /// - Returns: The matched brew executable, or `nil` if no working brew was found.
    static func detectHomebrew() async -> URL? {
        let adaylar = denemeAdaylari ?? Self.adaylar
        for aday in adaylar {
            if await isBrewPathValid(at: aday) {
                algilanan.withLock { $0 = aday }
                return aday
            }
        }
        algilanan.withLock { $0 = nil }
        return nil
    }
}
