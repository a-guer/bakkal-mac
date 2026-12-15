//
//  ComponentsInstallView.swift
//  Applite
//
//  Created by Milán Várady on 2025.07.06.
//

import SwiftUI

/// Non-dismissable status card shown (as an in-window overlay from `ContentView`) when no working
/// Homebrew was found. Bakkal never installs Homebrew itself; the card only explains the state and
/// offers Retry. No brew command runs while it is up.
struct ComponentsInstallView: View {
    let bootstrap: HomebrewBootstrap

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 42))
                .foregroundStyle(.orange)
                .frame(height: 46)

            Text("Homebrew bulunamadı", comment: "Homebrew yok ekranı başlığı")
                .font(.title2.weight(.semibold))

            Text("Bakkal, uygulamaları Homebrew ile kurar. /opt/homebrew ya da /usr/local altında çalışan bir Homebrew bulunamadı. Homebrew'u kurduktan sonra yeniden deneyin.", comment: "Homebrew yok ekranı açıklaması")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                bootstrap.requestReload()
            } label: {
                Label("Yeniden dene", systemImage: "arrow.clockwise")
            }
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .padding(28)
        .frame(width: 470)
    }
}
