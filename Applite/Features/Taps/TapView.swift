//
//  TapView.swift
//  Applite
//
//  Created by Milán Várady on 2025.01.09.
//

import SwiftUI

/// The Mağaza page: Keceli Mağaza's casks as one list in the upstream card layout. The search
/// field filters this same list (name, token, description); there is no sorting or popularity.
struct TapView: View {
    @Environment(CaskManager.self) private var caskManager

    @State private var aranan = ""

    private var casks: [CaskViewModel] { caskManager.magazaCasklari }

    private var suzulmus: [CaskViewModel] {
        let sorgu = aranan.trimmingCharacters(in: .whitespaces)
        guard !sorgu.isEmpty else { return casks }
        return casks.filter {
            $0.name.localizedStandardContains(sorgu)
                || $0.token.localizedStandardContains(sorgu)
                || $0.descriptionText.localizedStandardContains(sorgu)
        }
    }

    private var altBaslik: Text {
        caskManager.katalogYuklendi && !casks.isEmpty ? Text("\(casks.count) uygulama") : Text(verbatim: "")
    }

    var body: some View {
        let liste = suzulmus
        VStack(spacing: 0) {
            if caskManager.guvenGerekli {
                GuvenView()
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 4)
            }

            if !caskManager.katalogYuklendi {
                ProgressView("Mağaza yükleniyor…")
                    .controlSize(.large)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if casks.isEmpty {
                ContentUnavailableView(
                    "Mağazada henüz uygulama yok",
                    systemImage: "storefront",
                    description: Text("Keceli Mağaza'ya eklenen uygulamalar burada görünür.")
                )
            } else if liste.isEmpty {
                ContentUnavailableView(
                    "Sonuç yok",
                    systemImage: "magnifyingglass",
                    description: Text("“\(aranan)” ile eşleşen bir uygulama mağazada yok.")
                )
            } else {
                AppGridView(casks: liste, appRole: .installAndManage)
            }
        }
        .navigationTitle("Mağaza")
        .navigationSubtitle(altBaslik)
        .searchable(text: $aranan, placement: .toolbar, prompt: "Mağazada ara")
    }
}
