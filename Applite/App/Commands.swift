//
//  Commands.swift
//  Applite
//
//  Created by Milán Várady on 2022. 10. 11..
//

import SwiftUI
import ButtonKit

struct CommandsMenu: Commands {
    let caskManager: CaskManager

    @Environment(\.openSettings) private var openSettings

    var body: some Commands {
        SidebarCommands()

        // About lives in Settings (version and the upstream licence note), not the standard panel.
        CommandGroup(replacing: .appInfo) {
            Button("Bakkal Hakkında") {
                UserDefaults.standard.setValue(AyarSekmesi.hakkinda.rawValue, for: Preferences.ayarSekmesi)
                openSettings()
            }

            Divider()

            AsyncButton("Mağazayı yenile") {
                await caskManager.loadData(forceSync: true)
            }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(caskManager.isRefreshingCatalog)
        }

        CommandGroup(replacing: .newItem) {}

        // No web links: Bakkal makes no network calls besides the store and brew's own downloads.
        CommandGroup(replacing: .help) {}
    }
}
