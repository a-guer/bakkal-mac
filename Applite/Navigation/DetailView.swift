//
//  DetailView.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI

struct DetailView: View {
    @Environment(CaskManager.self) var caskManager
    let selection: SidebarItem

    var body: some View {
        Group {
            switch selection {
            case .magaza:
                TapView()
            case .yuklu:
                InstalledView(casks: caskManager.installedViewModels)
            case .guncellemeler:
                UpdateView(casks: caskManager.outdatedViewModels)
            case .gorevler:
                ActiveTasksView()
            }
        }
        // Smoke test: which page is on screen.
        .onAppear { DenemeModu.tani("sayfa: \(selection.rawValue)") }
        .onChange(of: selection) { _, yeni in DenemeModu.tani("sayfa: \(yeni.rawValue)") }
    }
}
