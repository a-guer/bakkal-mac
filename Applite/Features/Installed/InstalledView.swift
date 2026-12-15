//
//  InstalledView.swift
//  Applite
//
//  Created by Milán Várady on 2022. 10. 14..
//

import SwiftUI

/// Installed Keceli apps, where the user can open and uninstall them. Bakkal's own card leads the
/// list (in place of its cask's card).
struct InstalledView: View {
    var casks: [CaskViewModel]

    @State private var aranan = ""

    /// Installed store apps other than Bakkal itself.
    private var digerleri: [CaskViewModel] { casks.filter { !kendisiMi($0.fullToken) } }

    private var suzulmus: [CaskViewModel] {
        let sorgu = aranan.trimmingCharacters(in: .whitespaces)
        guard !sorgu.isEmpty else { return digerleri }
        return digerleri.filter {
            $0.name.localizedStandardContains(sorgu) || $0.token.localizedStandardContains(sorgu)
        }
    }

    var body: some View {
        let liste = suzulmus
        let sayfa = YukluSayfasi(digerleri: digerleri.count, eslesen: liste.count,
                                 aramaVar: !aranan.trimmingCharacters(in: .whitespaces).isEmpty)
        Group {
            if sayfa.sonucYok {
                ContentUnavailableView(
                    "Sonuç yok",
                    systemImage: "magnifyingglass",
                    description: Text("“\(aranan)” ile eşleşen yüklü bir uygulama yok.")
                )
            } else {
                // Bakkal alone: a line under its card says where store apps appear, rather than a
                // full-page "nothing installed" beside a card that is plainly there.
                AppGridView(casks: liste, appRole: .installed, kendiKarti: sayfa.bakkalKarti,
                            yalnizBakkalNotu: sayfa.ipucu)
            }
        }
        .navigationTitle("Yüklü")
        // The count is the cards on screen (Bakkal's own card included).
        .navigationSubtitle(sayfa.kartSayisi > 0 ? Text("\(sayfa.kartSayisi) uygulama") : Text(verbatim: ""))
        .searchable(text: $aranan, placement: .toolbar, prompt: "Yüklülerde ara")
        // Smoke test: what the page shows.
        .onAppear { DenemeModu.tani(sayfa.tani) }
        .onChange(of: sayfa) { _, yeni in DenemeModu.tani(yeni.tani) }
    }
}

#Preview {
    InstalledView(casks: Array(repeating: .dummy, count: 8))
}
