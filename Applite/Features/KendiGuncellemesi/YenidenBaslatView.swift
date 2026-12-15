//
//  YenidenBaslatView.swift
//  Bakkal
//

import SwiftUI

/// Bakkal updated its own cask (`kendisiMi`, also through "Hepsini güncelle"): the bundle on disk
/// is the new version, this process is still the old one. The bar offers the restart, which opens
/// the new copy as a new instance (`open -n`) and quits this one — only once no brew operation is
/// running, so nothing is left half done.
struct YenidenBaslatView: View {
    @Environment(CaskManager.self) private var caskManager

    private var mesaj: LocalizedStringKey {
        caskManager.gorevSuruyor
            ? "Bakkal'ın yeni sürümü yüklendi. Süren görevler bitince yeniden başlatabilirsiniz."
            : "Bakkal'ın yeni sürümü yüklendi."
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.app.fill")
                .font(.system(size: 22))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)

            Text(mesaj)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 12)

            Button {
                Task { await caskManager.yenidenBaslat() }
            } label: {
                Label("Bakkal güncellendi — yeniden başlat", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .disabled(caskManager.gorevSuruyor)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }
}
