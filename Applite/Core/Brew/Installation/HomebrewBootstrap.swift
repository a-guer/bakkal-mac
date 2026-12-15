//
//  HomebrewBootstrap.swift
//  Applite
//
//  Created by Milán Várady on 2025.07.06.
//

import Foundation
import OSLog

/// Finds a usable Homebrew on launch. Bakkal only *detects* brew (`/opt/homebrew`, then
/// `/usr/local`); it never installs or repairs one. The `phase` drives a non-dismissable status
/// overlay over `ContentView` when brew is missing.
@MainActor
@Observable
final class HomebrewBootstrap {
    enum Phase: Equatable {
        /// Detecting brew.
        case checking
        /// A valid brew is selected; the app can use brew. No overlay.
        case ready
        /// No working brew in either standard prefix. The overlay explains it and offers Retry.
        case brewMissing
    }

    /// The single source of truth for "can Bakkal use brew". Every surface that reacts to a
    /// missing brew derives from this — there is no parallel flag anywhere (E1/F1).
    private(set) var phase: Phase = .checking

    /// Whether brew is usable. Data loading gates on this.
    var isBrewReady: Bool {
        phase == .ready
    }

    /// Whether the non-dismissable status card should cover the window.
    var needsSetupOverlay: Bool {
        phase == .brewMissing
    }

    /// Bumped to ask `ContentView` to re-run the bootstrap+load (`.task(id:)`). The overlay's
    /// Retry button calls this.
    private(set) var attempt = 0

    /// Requests a fresh bootstrap+load pass.
    func requestReload() {
        attempt += 1
    }

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier!,
        category: String(describing: HomebrewBootstrap.self)
    )

    /// Extra detection passes before declaring brew missing. A single `brew --version` probe can
    /// fail transiently (cold start, machine under load), and we must not throw a "Homebrew not
    /// found" overlay at a user whose brew is actually fine.
    private static let detectionRetries = 2
    private static let detectionRetryDelay: Duration = .milliseconds(400)

    /// The in-flight pass, so a second entry point (`loadData` from ⌘R) awaits it instead of
    /// probing concurrently.
    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var runningAttempt = -1

    /// Resolves brew. Safe to call again (Retry). Single-flight per `attempt` generation.
    func run() async {
        if let runTask, runningAttempt == attempt {
            await runTask.value
            return
        }

        runTask?.cancel()
        await runTask?.value

        let started = attempt
        let task = Task { await self.runBootstrap() }
        runningAttempt = started
        runTask = task
        await task.value

        if runningAttempt == started { runTask = nil }
    }

    private func runBootstrap() async {
        phase = .checking

        if await BrewPaths.isSelectedBrewPathValid() {
            Self.logger.info("Selected brew path is valid — ready")
            phase = .ready
            return
        }

        for pass in 0...Self.detectionRetries {
            if pass > 0 {
                try? await Task.sleep(for: Self.detectionRetryDelay)
            }
            if Task.isCancelled { return }  // Retry superseded us
            if let detected = await BrewPaths.detectHomebrew(setPathOption: true) {
                Self.logger.info("Detected brew (\(detected.path(percentEncoded: false))) — ready")
                phase = .ready
                return
            }
        }

        Self.logger.error("No working Homebrew in /opt/homebrew or /usr/local")
        phase = .brewMissing
    }
}
