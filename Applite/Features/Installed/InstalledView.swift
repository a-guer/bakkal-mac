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

    /// Installed apps other than Bakkal itself.
    private var digerleri: [CaskViewModel] { casks.filter { !kendisiMi($0.fullToken) } }

    private var suzulmus: [CaskViewModel] {
        let sorgu = aranan.trimmingCharacters(in: .whitespaces)
        guard !sorgu.isEmpty else { return digerleri }
        return digerleri.filter {
            $0.name.localizedStandardContains(sorgu) || $0.token.localizedStandardContains(sorgu)
        }
    }

    /// Store apps installed besides Bakkal (whose own card always leads the list).
    private var altBaslik: Text {
        digerleri.isEmpty ? Text(verbatim: "") : Text("\(digerleri.count) uygulama")
    }

    var body: some View {
        let liste = suzulmus
        Group {
            if !aranan.isEmpty && liste.isEmpty {
                ContentUnavailableView(
                    "Sonuç yok",
                    systemImage: "magnifyingglass",
                    description: Text("“\(aranan)” ile eşleşen yüklü bir uygulama yok.")
                )
            } else {
                AppGridView(casks: liste, appRole: .installed, kendiKarti: aranan.isEmpty)
                    .overlay {
                        if digerleri.isEmpty && aranan.isEmpty {
                            ContentUnavailableView(
                                "Henüz yüklü uygulama yok",
                                systemImage: "square.and.arrow.down",
                                description: Text("Mağaza'dan yüklediğiniz uygulamalar burada görünür.")
                            )
                            .allowsHitTesting(false)
                        }
                    }
            }
        }
        .navigationTitle("Yüklü")
        .navigationSubtitle(altBaslik)
        .searchable(text: $aranan, placement: .toolbar, prompt: "Yüklülerde ara")
    }
}

#Preview {
    InstalledView(casks: Array(repeating: .dummy, count: 8))
}
