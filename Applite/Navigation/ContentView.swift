//
//  ContentView.swift
//  Applite
//
//  Created by Milán Várady on 2022. 09. 24..
//

import SwiftUI

struct ContentView: View {
    @Environment(CaskManager.self) var caskManager

    /// Currently selected sidebar tab. Optional only because `List(selection:)` wants it; a
    /// missing selection shows the store.
    @State var selection: SidebarItem? = .magaza

    @Environment(\.openSettings) private var openSettings
    @AppStorage(Preferences.ayarSekmesi) private var ayarSekmesi

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selection)
                .navigationSplitViewColumnWidth(min: 190, ideal: 210)
        } detail: {
            detay
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .top, spacing: 0) {
                    if caskManager.kendiGuncellendi {
                        YenidenBaslatView()
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if let hata = caskManager.tazelemeHatasi, !durumEkraniVar {
                        tazelemeNotu(hata)
                    }
                }
                .animation(.smooth(duration: 0.3), value: caskManager.kendiGuncellendi)
        }
        // Re-runs on launch and whenever a status screen's Retry bumps `attempt`.
        .task(id: caskManager.bootstrap.attempt) {
            await caskManager.bootstrapAndLoad()
        }
        // Smoke test (`BAKKAL_SAYFA`): open the requested page.
        .onAppear { denemeSayfasiniAc() }
        // A deep view (e.g. "Görevler'e git" on a batched card) requested a tab — apply it.
        .onChange(of: caskManager.requestedTab) { _, requested in
            if let requested {
                selection = requested
                caskManager.requestedTab = nil
            }
        }
        // The window's one alert surface, presented once at its root (F5/P3-5).
        .alertManager(caskManager.alert)
    }

    /// A status screen replaces every tab while Bakkal can't work: no Homebrew, the tap couldn't
    /// be read, or Keceli Mağaza isn't defined on this Mac. No brew command runs behind them.
    private var durumEkraniVar: Bool {
        caskManager.brewYok || caskManager.tapOkumaHatasi || caskManager.magazaTanimsiz
    }

    @ViewBuilder
    private var detay: some View {
        if caskManager.brewYok {
            BrewYokView(bootstrap: caskManager.bootstrap)
        } else if caskManager.tapOkumaHatasi {
            TapOkunamadiView()
        } else if caskManager.magazaTanimsiz {
            MagazaTanimsizView()
        } else {
            DetailView(selection: selection ?? .magaza)
        }
    }

    /// Quiet note: the store couldn't be refreshed; the list is the local copy.
    private func tazelemeNotu(_ hata: TazelemeHatasi) -> some View {
        Label(hata.aciklama, systemImage: hata == .ulasilamadi ? "wifi.exclamationmark" : "exclamationmark.circle")
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.quaternary))
            .padding(.bottom, 12)
            .help("Bakkal mağazayı her açılışta ve ⌘R ile yeniden dener.")
    }

    private func denemeSayfasiniAc() {
        switch DenemeModu.ayar.sayfa {
        case "magaza": selection = .magaza
        case "yuklu": selection = .yuklu
        case "guncellemeler": selection = .guncellemeler
        case "gorevler": selection = .gorevler
        case "ayarlar":
            ayarSekmesi = AyarSekmesi.genel.rawValue
            openSettings()
        case "hakkinda":
            ayarSekmesi = AyarSekmesi.hakkinda.rawValue
            openSettings()
        default: break
        }
    }
}

#Preview {
    ContentView()
}
