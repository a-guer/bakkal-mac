//
//  UpdateToolbar.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI
import ButtonKit

/// Güncellemeler toolbar: "Denetle" (refresh the store and re-check, like ⌘R) and
/// "Hepsini güncelle".
struct UpdateToolbar: ToolbarContent {
    @Environment(CaskManager.self) var caskManager
    /// Outdated casks shown; "Hepsini güncelle" appears only when there are any.
    let casks: [CaskViewModel]
    /// A bulk update is running (or was just requested).
    let hepsiSuruyor: Bool
    let hepsiniGuncelle: () -> Void

    var body: some ToolbarContent {
        ToolbarItemGroup {
            AsyncButton("Denetle", systemImage: "arrow.clockwise") {
                _ = await caskManager.loadData()
            }
            .labelStyle(.titleAndIcon)
            .help("Mağazayı tazeleyip güncellemeleri yeniden denetle (⌘R)")

            if !casks.isEmpty {
                Button(action: hepsiniGuncelle) {
                    Label("Hepsini güncelle", systemImage: "arrow.down.circle")
                }
                .labelStyle(.titleAndIcon)
                .buttonStyle(.borderedProminent)
                .disabled(hepsiSuruyor)
            }
        }
    }
}
