//
//  SettingsView.swift
//  Applite
//
//  Created by Milán Várady on 2022. 12. 29..
//

import SwiftUI
import AppKit

/// The Settings window's tabs (stored in `Preferences.ayarSekmesi`).
enum AyarSekmesi: String, CaseIterable {
    case genel
    case hakkinda
}

/// Settings: notifications and the (read-only) Homebrew location, and About. Nothing else is
/// configurable: the store, the brew path and the install location are fixed or detected.
struct SettingsView: View {
    @AppStorage(Preferences.ayarSekmesi) private var sekme

    var body: some View {
        TabView(selection: $sekme) {
            // Each tab is sized to its content (the window follows, `.contentSize`), so neither
            // leaves a band of empty space under it.
            GeneralSettingsView()
                .frame(width: 520, height: 270)
                .tabItem {
                    Label("Genel", systemImage: "gearshape")
                }
                .tag(AyarSekmesi.genel.rawValue)

            HakkindaView()
                .frame(width: 520, height: 318)
                .tabItem {
                    Label("Hakkında", systemImage: "info.circle")
                }
                .tag(AyarSekmesi.hakkinda.rawValue)
        }
        .labelStyle(.titleAndIcon)
        // Smoke test: which tab is on screen.
        .onAppear { taniSekme(sekme) }
        .onChange(of: sekme) { _, yeni in taniSekme(yeni) }
    }

    private func taniSekme(_ sekme: String) {
        DenemeModu.tani("sayfa: \(sekme == AyarSekmesi.hakkinda.rawValue ? "hakkinda" : "ayarlar")")
    }
}

/// About: Bakkal's icon, name, version (`1.4.2-bakkal.<n>`) and the upstream licence note.
/// Lives in Settings rather than the standard About panel.
struct HakkindaView: View {
    var body: some View {
        VStack(spacing: 0) {
            BakkalSimgesi(boyut: 88)
                .padding(.bottom, 14)

            Text(verbatim: "Bakkal")
                .font(.title.weight(.semibold))

            Text("Sürüm \(gorunenSurum(Bundle.main.version))")
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .padding(.top, 2)

            Text("Keceli Mağaza'daki uygulamaları yükler, günceller ve kaldırır.")
                .multilineTextAlignment(.center)
                .padding(.top, 14)

            Divider()
                .frame(width: 240)
                .padding(.vertical, 16)

            Text(verbatim: KeceliMagaza.lisansNotu)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    SettingsView()
}
