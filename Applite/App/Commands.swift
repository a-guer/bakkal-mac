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

    var body: some Commands {
        SidebarCommands()

        CommandGroup(after: .appInfo) {
            Divider()

            AsyncButton("Refresh App Catalog") {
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
