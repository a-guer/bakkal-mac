//
//  OpenButton.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI
import ButtonKit

/// Pill button shown on installed app cards; launches the app.
struct OpenButton: View {
    var cask: CaskViewModel

    @State private var showAppNotFoundAlert = false

    var body: some View {
        // Launch app
        AsyncButton("Aç") {
            // Handle the failure here rather than through ButtonKit's `.onButtonStateError`.
            // That handler re-fires on every re-render while the button stays in its sticky
            // `.errored` state, so dismissing the alert (which re-renders this view) would
            // immediately re-present it in an endless loop.
            do {
                try await cask.launchApp()
            } catch {
                showAppNotFoundAlert = true
            }
        }
        .cardActionPill()
        .asyncButtonStyle(.none)
        .alert("\(cask.name) açılamadı", isPresented: $showAppNotFoundAlert) {
        } message: {
            Text(
                "Bakkal, \(cask.name) uygulamasını bu Mac'te bulamadı. Başka bir adla yüklenmiş olabilir; Spotlight'tan (⌘ Boşluk) ya da Uygulamalar klasöründen açmayı deneyin.",
                comment: "Shown when Bakkal can't locate an installed app's bundle to launch it"
            )
        }
    }
}
