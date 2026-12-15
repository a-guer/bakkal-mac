//
//  BrewYokView.swift
//  Bakkal
//

import SwiftUI

/// No working Homebrew in `/opt/homebrew` or `/usr/local`. Bakkal never installs Homebrew; this
/// only explains the state and offers Retry (which detects brew afresh). No brew command runs.
struct BrewYokView: View {
    let bootstrap: HomebrewBootstrap

    var body: some View {
        ContentUnavailableView {
            Label("Homebrew bulunamadı", systemImage: "shippingbox")
        } description: {
            Text("Bakkal, uygulamaları Homebrew ile yükler. /opt/homebrew ya da /usr/local altında çalışan bir Homebrew bulunamadı. Homebrew'u kurduktan sonra yeniden deneyin.")
        } actions: {
            Button {
                bootstrap.requestReload()
            } label: {
                Label("Yeniden dene", systemImage: "arrow.clockwise")
            }
        }
        .navigationTitle(Text(verbatim: "Bakkal"))
        .onAppear { DenemeModu.tani("durum: brew-yok") }
    }
}
