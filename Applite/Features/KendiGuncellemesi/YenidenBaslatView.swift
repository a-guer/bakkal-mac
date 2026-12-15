//
//  YenidenBaslatView.swift
//  Bakkal
//

import SwiftUI

/// Bakkal installed, updated or reinstalled its own cask (`kendisiMi`, also through "Hepsini
/// güncelle"): the bundle on disk is the new copy, this process is still the old one. The bar says
/// so once — "Bakkal güncellendi" — and its button restarts: this process quits and the new copy
/// opens after it has exited. Only once the brew queue is idle, so nothing is left half done.
struct YenidenBaslatView: View {
    @Environment(CaskManager.self) private var caskManager

    private var aciklama: LocalizedStringKey {
        caskManager.gorevSuruyor
            ? "Süren görevler bitince yeniden başlatabilirsiniz."
            : "Yeni sürüm, yeniden başlatınca açılır."
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.app.fill")
                .font(.system(size: 22))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 1) {
                Text("Bakkal güncellendi")
                    .font(.callout.weight(.semibold))
                Text(aciklama)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            Button {
                Task { await caskManager.yenidenBaslat() }
            } label: {
                Label("Yeniden başlat", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .disabled(caskManager.gorevSuruyor)
            .help(caskManager.gorevSuruyor
                  ? "Süren görevler bitince etkinleşir"
                  : "Bakkal kapanır ve yeni sürüm açılır")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
        .onAppear { DenemeModu.tani("yeniden-baslat-cubugu: gorunur") }
    }
}
