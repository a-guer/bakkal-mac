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
            Divider()
            
            Label("Updates", systemImage: "square.and.arrow.down")
                .badge(caskManager.outdatedCount)
                .tag(SidebarItem.updates)
            
            Label("Installed", systemImage: "externaldrive.badge.checkmark")
                .tag(SidebarItem.installed)
            
            Label("Active Tasks", systemImage: "gearshape")
                .badge(caskManager.activeTasks.count)
                .tag(SidebarItem.activeTasks)
            
            if !caskManager.taps.isEmpty {
                Section("Taps") {
                    ForEach(caskManager.taps) { tap in
                        Label(tap.title, systemImage: "spigot")
                            .tag(SidebarItem.tap(tap: tap))
                            .truncationMode(.head)
                    }
                }
            }
        }
    }
}
