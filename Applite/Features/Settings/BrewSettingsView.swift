//
//  BrewSettingsView.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI

/// Read-only Homebrew location. Bakkal detects brew on every launch (`/opt/homebrew`, then
/// `/usr/local`); there is no path selector, no own Homebrew, no tap/appdir/greedy options.
struct BrewSettingsView: View {
    var body: some View {
        Section {
            LabeledContent("Konum") {
                Text(verbatim: BrewPaths.currentBrewExecutable.path(percentEncoded: false))
                    .font(.body.monospaced())
                    .textSelection(.enabled)
            }
        } header: {
            Text("Homebrew")
        } footer: {
            Text("Bakkal, Homebrew'u her açılışta kendisi bulur: önce /opt/homebrew, sonra /usr/local.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
