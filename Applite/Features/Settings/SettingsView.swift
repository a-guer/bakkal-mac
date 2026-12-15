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
            GeneralSettingsView()
                .tabItem {
                    Label("Genel", systemImage: "gearshape")
                }
                .tag(AyarSekmesi.genel.rawValue)

            HakkindaView()
                .tabItem {
                    Label("Hakkında", systemImage: "info.circle")
                }
                .tag(AyarSekmesi.hakkinda.rawValue)
        }
        .labelStyle(.titleAndIcon)
        .frame(width: 520, height: 410)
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
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)

            Divider()
                .frame(width: 240)
                .padding(.vertical, 16)

            Text(verbatim: KeceliMagaza.lisansNotu)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    SettingsView()
}
