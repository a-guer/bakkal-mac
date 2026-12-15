//
//  AppGridView.swift
//  Applite
//
//  Created by Milán Várady on 2022. 10. 03..
//

import SwiftUI

/// Displays a list of ``CaskViewModel`` objects in a flexible grid
///
/// - Parameters:
///   - casks: List of ``CaskViewModel`` objects to display
///   - appRole: Role of the casks displayed
///   - kendiKarti: In the installed list, lead with Bakkal's own card (which replaces its cask's)
struct AppGridView: View {
    let casks: [CaskViewModel]
    var appRole: AppRole
    var kendiKarti: Bool = true

    let columns = [
        GridItem(.adaptive(minimum: AppView.dimensions.width), spacing: AppView.dimensions.spacing, alignment: .leading)
    ]

    var body: some View {
        // In the installed list Bakkal is its own card, not its cask's (no "Open" on itself, no
        // self-uninstall). Done once per body pass rather than per row.
        let displayedCasks = appRole == .installed ? casks.filter { !kendisiMi($0.fullToken) } : casks

        ScrollView {
            LazyVGrid(columns: columns, alignment: .leading, spacing: AppView.dimensions.spacing) {
                if appRole == .installed && kendiKarti {
                    BakkalKartiView()
                }

                ForEach(displayedCasks) { cask in
                    AppView(cask: cask, role: appRole)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .padding(20)
            // Animate cards fading/scaling in and out as they join or leave the list
            // (install/update/uninstall, search results), keyed on membership only.
            .animation(.smooth(duration: 0.35), value: displayedCasks.map(\.id))
        }
    }
}

#Preview {
    AppGridView(casks: Array(repeating: .dummy, count: 8), appRole: .installAndManage)
}
