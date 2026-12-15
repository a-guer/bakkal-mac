//
//  DurumEkrani.swift
//  Bakkal
//

import SwiftUI
import ButtonKit

/// The shared layout of Bakkal's status screens (no Homebrew, store not defined, tap unreadable):
/// one calm, centred column — a large hierarchical symbol, a title, an explanation, optional
/// extra content and the actions. Every status screen looks the same, so none of them reads as a
/// crash.
struct DurumEkrani<Ek: View, Eylemler: View>: View {
    let simge: String
    let baslik: LocalizedStringKey
    let aciklama: LocalizedStringKey
    var renk: Color = .secondary
    @ViewBuilder var ek: Ek
    @ViewBuilder var eylemler: Eylemler

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: simge)
                .font(.system(size: 50, weight: .light))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(renk)
                .frame(height: 60)
                .padding(.bottom, 18)

            Text(baslik)
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)

            Text(aciklama)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            if Ek.self != EmptyView.self {
                ek
                    .padding(.top, 18)
            }

            eylemler
                .padding(.top, 22)
        }
        .frame(maxWidth: 470)
        .padding(.horizontal, 40)
        .padding(.vertical, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The page has no title of its own; without this the window shows the bundle name.
        .navigationTitle(Text(verbatim: "Bakkal"))
    }
}

extension DurumEkrani where Ek == EmptyView {
    init(simge: String, baslik: LocalizedStringKey, aciklama: LocalizedStringKey, renk: Color = .secondary,
         @ViewBuilder eylemler: () -> Eylemler) {
        self.init(simge: simge, baslik: baslik, aciklama: aciklama, renk: renk,
                  ek: { EmptyView() }, eylemler: eylemler)
    }
}

/// `brew tap-info` didn't answer (a Homebrew lock, a timeout) and the tap has never been read:
/// Bakkal can't tell whether the store is defined, so it says exactly that instead of claiming
/// it isn't.
struct TapOkunamadiView: View {
    @Environment(CaskManager.self) private var caskManager

    var body: some View {
        DurumEkrani(
            simge: "exclamationmark.triangle",
            baslik: "Mağaza bilgisi okunamadı",
            aciklama: "Homebrew, Keceli Mağaza'nın bu Mac'teki tanımını şu an okuyamadı. Başka bir Homebrew işlemi sürüyor olabilir; biraz sonra yeniden deneyin."
        ) {
            AsyncButton("Yeniden dene", systemImage: "arrow.clockwise") {
                _ = await caskManager.loadData()
            }
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .onAppear { DenemeModu.tani("durum: tap-okunamadi") }
    }
}
