//
//  BrewPaths.swift
//  Applite
//
//  Created by Milán Várady on 2023. 06. 12..
//

import Foundation

/// Holds the different brew directory and executable paths, provides methods to retrieve and verify the currently selected path
struct BrewPaths {
    /// Brew executable path options
    /// Bakkal yalnız iki bilinen yeri tanır (kendi Homebrew'u, özel yol ve PATH araması yok).
    enum PathOption: Int, CaseIterable, Identifiable {
        /// Default path for Apple Silicon macs
        case defaultAppleSilicon = 1
        /// Default path for Intel based macs
        case defaultIntel = 2
        
        var id: Int {
            return self.rawValue
        }
    }
    
    /// Retrieves and sets the currently selected ``PathOption`` from user defaults
    static var selectedBrewOption: PathOption {
        set {
            UserDefaults.standard.setValue(newValue.rawValue, for: Preferences.brewPathOption)
        }
        get {
            return PathOption(rawValue: UserDefaults.standard.value(for: Preferences.brewPathOption)) ?? .defaultAppleSilicon
        }
    }
    
    /// Returns the `brew` executable URL for the specified option.
    static func brewExecutable(for option: PathOption) -> URL {
        switch option {
        case .defaultAppleSilicon:
            return URL(fileURLWithPath: "/opt/homebrew/bin/brew")

        case .defaultIntel:
            return URL(fileURLWithPath: "/usr/local/bin/brew")
        }
    }

    /// The prefix (Homebrew root) of the currently selected brew. Every option's executable is
    /// `<prefix>/bin/brew`, so the directory is that path with the two trailing components dropped.
    static var currentBrewDirectory: URL {
        currentBrewExecutable
            .deletingLastPathComponent()  // drop "brew"
            .deletingLastPathComponent()  // drop "bin"
    }

    /// The `brew` executable currently in use (selected in settings).
    static var currentBrewExecutable: URL {
        return brewExecutable(for: selectedBrewOption)
    }

    /// Checks if a brew executable path is valid or not
    ///
    /// - Parameters:
    ///   - path: Path to be checked
    ///
    /// - Returns: Whether the path is valid or not
    static func isBrewPathValid(at url: URL) async -> Bool {
        // Check if Homebrew is returned when checking version. Argv-based (the path is never
        // spliced into a shell) and time-boxed so a hung/locked/network-mounted brew can't stall
        // app launch — the whole bootstrap awaits this before it can leave `.checking`.
        guard let output = try? await Shell.run(url, ["--version"], timeout: .seconds(10)) else {
            return false
        }

        return output.contains("Homebrew")
    }

    /// Checks if currently selected brew executable path is valid
    static func isSelectedBrewPathValid() async -> Bool {
        return await isBrewPathValid(at: Self.currentBrewExecutable)
    }

    // MARK: - Detection

    /// Looks for a working Homebrew in the two standard prefixes: `/opt/homebrew` first, then
    /// `/usr/local`. Both are probed concurrently; every candidate is validated by actually running
    /// `brew --version`. Bakkal never installs or repairs Homebrew.
    ///
    /// - Parameter setPathOption: When `true`, the first match is written to ``selectedBrewOption``.
    /// - Returns: The matched ``PathOption``, or `nil` if no working brew was found.
    static func detectHomebrew(setPathOption: Bool) async -> PathOption? {
        async let appleSilicon = isBrewPathValid(at: brewExecutable(for: .defaultAppleSilicon))
        async let intel = isBrewPathValid(at: brewExecutable(for: .defaultIntel))

        if await appleSilicon {
            if setPathOption { selectedBrewOption = .defaultAppleSilicon }
            return .defaultAppleSilicon
        }

        if await intel {
            if setPathOption { selectedBrewOption = .defaultIntel }
            return .defaultIntel
        }

        return nil
    }
}
