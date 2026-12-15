//
//  UpdateView.swift
//  Applite
//
//  Created by Milán Várady on 2022. 10. 14..
//

import SwiftUI
import ButtonKit

/// Güncellemeler: installed Keceli apps with a newer store version, one by one or all at once.
struct UpdateView: View {
    var casks: [CaskViewModel]

    @Environment(CaskManager.self) var caskManager

    @State private var aranan = ""
    /// Covers the gap between the press and the batch actually starting.
    @State private var hepsiIstendi = false

    private var suzulmus: [CaskViewModel] {
        let sorgu = aranan.trimmingCharacters(in: .whitespaces)
        guard !sorgu.isEmpty else { return casks }
        return casks.filter {
            $0.name.localizedStandardContains(sorgu) || $0.token.localizedStandardContains(sorgu)
        }
    }

    /// A bulk update is running. Reads the observable batch state, which survives leaving the
    /// tab, OR the just-pressed local flag.
    private var hepsiSuruyor: Bool {
        hepsiIstendi || caskManager.batchProgress?.isUpdate == true
    }

    private var altBaslik: Text {
        casks.isEmpty ? Text(verbatim: "") : Text("\(casks.count) güncelleme")
    }

    var body: some View {
        let liste = suzulmus
        AppGridView(casks: liste, appRole: .update)
            .overlay {
                if casks.isEmpty {
                    if caskManager.outdatedRefreshFailed {
                        // The check failed or never ran — don't claim everything is up to date.
                        ContentUnavailableView {
                            Label("Güncellemeler denetlenemedi", systemImage: "exclamationmark.triangle")
                        } description: {
                            Text("Bakkal, yüklü uygulamalarınızın güncel olup olmadığını denetleyemedi. Biraz sonra yeniden deneyin.")
                        } actions: {
                            AsyncButton("Yeniden dene", systemImage: "arrow.clockwise") {
                                // No alert on failure: this empty state *is* the failure report.
                                try? await caskManager.refreshOutdated()
                            }
                        }
                    } else {
                        ContentUnavailableView(
                            "Her şey güncel",
                            systemImage: "checkmark.circle",
                            description: Text("Yüklü uygulamalarınızın hepsi mağazadaki son sürümde.")
                        )
                    }
                } else if liste.isEmpty {
                    ContentUnavailableView(
                        "Sonuç yok",
                        systemImage: "magnifyingglass",
                        description: Text("“\(aranan)” ile eşleşen bir güncelleme yok.")
                    )
                }
            }
            .navigationTitle("Güncellemeler")
            .navigationSubtitle(altBaslik)
            .searchable(text: $aranan, placement: .toolbar, prompt: "Güncellemelerde ara")
            .toolbar {
                UpdateToolbar(casks: casks, hepsiSuruyor: hepsiSuruyor) {
                    hepsiIstendi = true
                    caskManager.updateAll(caskManager.outdatedViewModels)
                }
            }
            .onChange(of: caskManager.batchProgress) { old, new in
                // The bulk update finished (even if some casks failed) — clear the press flag.
                // Only for an update batch, so an install batch ending doesn't reset it.
                if new == nil, old?.isUpdate == true {
                    hepsiIstendi = false
                }
            }
    }
}

#Preview {
    UpdateView(casks: Array(repeating: .dummy, count: 8))
        .frame(width: 500, height: 400)
}
