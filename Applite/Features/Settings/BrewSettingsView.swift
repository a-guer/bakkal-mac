//
//  BrewSettingsView.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI

/// Read-only Homebrew info. Bakkal detects brew itself (`/opt/homebrew`, then `/usr/local`); there
/// is no path selector, no own Homebrew, no tap/appdir/greedy options.
struct BrewSettingsView: View {
    var body: some View {
        Form {
            Section("Homebrew") {
                LabeledContent("Yol") {
                    Text(BrewPaths.currentBrewExecutable.path(percentEncoded: false))
                        .textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
    }
}
