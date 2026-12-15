//
//  SidebarView.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI

struct SidebarView: View {
    @Environment(CaskManager.self) var caskManager
    @Binding var selection: SidebarItem?

    var body: some View {
        List(selection: $selection) {
            Label("Mağaza", systemImage: "storefront")
                .tag(SidebarItem.magaza)

            Label("Yüklü", systemImage: "checkmark.circle")
                .tag(SidebarItem.yuklu)

            Label("Güncellemeler", systemImage: "arrow.down.circle")
                .badge(caskManager.outdatedCount)
                .tag(SidebarItem.guncellemeler)

            Label("Görevler", systemImage: "list.bullet.rectangle")
                .badge(caskManager.activeTasks.count)
                .tag(SidebarItem.gorevler)
        }
    }
}
