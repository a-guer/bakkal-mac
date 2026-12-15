//
//  GuvenView.swift
//  Bakkal
//

import SwiftUI

/// Homebrew doesn't trust the Keceli tap yet (Homebrew 6+ `trusted: false`). One button fixes it:
/// "Mağazaya güven" runs `brew trust --tap keceli/magaza` (`BrewKomutu.guven()`) — it needs no
/// address — after re-checking the tap. Shown above the store list.
struct GuvenView: View {
    @Environment(CaskManager.self) private var caskManager

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: "checkmark.shield")
                .font(.system(size: 30, weight: .regular))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)
                .frame(width: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text("Homebrew bu mağazaya henüz güvenmiyor")
                    .font(.headline)
                Text("Uygulama bilgilerini görmek ve güncellemeleri sorunsuz almak için Keceli Mağaza'ya bir kez güvenin. Bu onay yalnız bu mağaza içindir.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let hata = caskManager.guvenHatasi {
                    Text(hata)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 12)

            Button {
                Task { await caskManager.magazayaGuven() }
            } label: {
                if caskManager.guveniliyor {
                    ProgressView()
                        .controlSize(.small)
                        .frame(minWidth: 110)
                } else {
                    Text("Mağazaya güven")
                        .frame(minWidth: 110)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(caskManager.guveniliyor)
        }
        .padding(16)
        .background(Color.accentColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.22))
        }
        .onAppear { DenemeModu.tani("guven-dugmesi: gorunur") }
    }
}
