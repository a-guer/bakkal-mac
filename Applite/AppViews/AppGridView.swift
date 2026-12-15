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
///   - yalnizBakkalNotu: Under Bakkal's card, a line saying where store apps appear (it is alone)
struct AppGridView: View {
    let casks: [CaskViewModel]
    var appRole: AppRole
    var kendiKarti: Bool = true
    var yalnizBakkalNotu: Bool = false

    let columns = [
        GridItem(.adaptive(minimum: AppView.dimensions.width), spacing: AppView.dimensions.spacing, alignment: .leading)
    ]

    var body: some View {
        // In the installed list Bakkal is its own card, not its cask's (no "Open" on itself, no
        // self-uninstall). Done once per body pass rather than per row.
        let displayedCasks = appRole == .installed ? casks.filter { !kendisiMi($0.fullToken) } : casks

        let bakkalKarti = appRole == .installed && kendiKarti

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: columns, alignment: .leading, spacing: AppView.dimensions.spacing) {
                    if bakkalKarti {
                        BakkalKartiView()
                    }

                    ForEach(displayedCasks) { cask in
                        AppView(cask: cask, role: appRole)
                            .transition(.scale(scale: 0.85).combined(with: .opacity))
                    }
                }

                if bakkalKarti && yalnizBakkalNotu {
                    YalnizBakkalNotu()
                        .transition(.opacity)
                }
            }
            .padding(20)
            // Animate cards fading/scaling in and out as they join or leave the list
            // (install/update/uninstall, search results), keyed on membership only.
            .animation(.smooth(duration: 0.35), value: displayedCasks.map(\.id))
        }
        // Smoke test: the cards this grid lays out on the installed page.
        .onAppear {
            if appRole == .installed {
                DenemeModu.tani(YukluSayfasi.izgaraTanisi(bakkalKarti: bakkalKarti, digerKart: displayedCasks.count))
            }
        }
        .onChange(of: displayedCasks.count + (bakkalKarti ? 1 : 0)) { _, _ in
            if appRole == .installed {
                DenemeModu.tani(YukluSayfasi.izgaraTanisi(bakkalKarti: bakkalKarti, digerKart: displayedCasks.count))
            }
        }
    }
}

/// Under Bakkal's card when it is the only installed app: where store apps will appear, and a
/// way to the store.
private struct YalnizBakkalNotu: View {
    @Environment(CaskManager.self) private var caskManager

    var body: some View {
        HStack(spacing: 10) {
            Text("Mağaza'dan yüklediğiniz uygulamalar burada, Bakkal'ın yanında görünür.")
                .foregroundStyle(.secondary)

            Button("Mağaza'ya git") {
                caskManager.requestedTab = .magaza
            }
            .buttonStyle(.link)
        }
        .font(.callout)
        .padding(.leading, 5)
        .onAppear { DenemeModu.tani("yuklu-notu: gorunur") }
    }
}

#Preview {
    AppGridView(casks: Array(repeating: .dummy, count: 8), appRole: .installAndManage)
}
