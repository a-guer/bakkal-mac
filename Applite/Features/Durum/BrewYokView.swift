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
        DurumEkrani(
            simge: "shippingbox",
            baslik: "Homebrew bulunamadı",
            aciklama: "Bakkal, uygulamaları Homebrew ile yükler. /opt/homebrew ya da /usr/local altında çalışan bir Homebrew bulunamadı. Homebrew'u kurduktan sonra yeniden deneyin."
        ) {
            Button {
                bootstrap.requestReload()
            } label: {
                Label("Yeniden dene", systemImage: "arrow.clockwise")
            }
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .onAppear { DenemeModu.tani("durum: brew-yok") }
    }
}
