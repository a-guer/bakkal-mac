//
//  DetailView.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI

struct DetailView: View {
    @Environment(CaskManager.self) var caskManager
    @Binding var selection: SidebarItem?

    var body: some View {
        switch selection {
        case .updates:
            UpdateView(casks: caskManager.outdatedViewModels)

        case .installed:
            InstalledView(casks: caskManager.installedViewModels)

        case .activeTasks:
            ActiveTasksView()

        case .tap(let tap):
            TapView(tap: tap)

        case .none:
            EmptyView()
        }
    }
}
