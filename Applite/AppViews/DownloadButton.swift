//
//  DownloadButton.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI

/// Install pill shown on app cards when the app isn't installed yet.
struct DownloadButton: View {
    var cask: CaskViewModel

    @Environment(CaskManager.self) var caskManager

    // Alerts
    @State var showCaveatsAndWarnings = false

    var body: some View {
        /// Install button
        Button {
            if cask.warning != nil {
                // Show download confirmation
                showCaveatsAndWarnings = true
                return
            }

            caskManager.install(cask)
        } label: {
            Label("Yükle", systemImage: "arrow.down")
        }
        .cardActionPill()
        .disabled(cask.warning?.isDisabled ?? false)
        .alert(cask.warning?.title ?? "Uyarı", isPresented: $showCaveatsAndWarnings) {
            Button("Yine de yükle") {
                caskManager.install(cask)
            }

            Button("Vazgeç", role: .cancel) { }
        } message: {
            if let warning = cask.warning {
                switch warning {
                case .hasCaveat(let caveat):
                    Text(caveat)
                case .deprecated(let date, let reason):
                    Text("**Bu uygulama artık desteklenmiyor**\n**Neden:** \(reason)\n**Tarih:** \(date)")
                case .disabled(let date, let reason):
                    Text("**Bu uygulama devre dışı**\n**Neden:** \(reason)\n**Tarih:** \(date)")
                }
            }
        }
    }
}
