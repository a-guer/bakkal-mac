//
//  MagazaTanimsizView.swift
//  Bakkal
//

import SwiftUI
import ButtonKit

/// Keceli Mağaza isn't defined on this Mac (the tap is missing, or its remote is not a store
/// address). Nothing is listed and no brew command runs. Explains where the setup steps are and
/// shows the one command, with `<adres>` as a placeholder: the store address is never written in
/// the app.
struct MagazaTanimsizView: View {
    @Environment(CaskManager.self) private var caskManager
    @State private var kopyalandi = false

    static let ornekKomut = "brew tap keceli/magaza <adres>"

    var body: some View {
        DurumEkrani(
            simge: "storefront",
            baslik: "Keceli Mağaza bu Mac'te tanımlı değil",
            aciklama: caskManager.tapDurumu.kurulu
                ? "keceli/magaza tanımlı, ama adresi bir mağaza adresi değil; Bakkal güvenlik için ondan hiçbir şey yüklemez. Tanımı `brew untap keceli/magaza` ile kaldırıp Keceli Mağaza'nın KURULUM.md belgesindeki Mac adımlarıyla yeniden yapın."
                : "Bakkal yalnız Keceli Mağaza'daki uygulamaları gösterir. Mağazayı tanımlamak için Keceli Mağaza'nın KURULUM.md belgesindeki Mac adımlarını izleyin. Terminal'de çalıştırılacak komut şudur:"
        ) {
            VStack(spacing: 10) {
                komutKutusu
                Text("`<adres>` yerine KURULUM.md'de yazan mağaza adresini koyun.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        } eylemler: {
            AsyncButton("Yeniden dene", systemImage: "arrow.clockwise") {
                _ = await caskManager.loadData()
            }
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .onAppear { DenemeModu.tani("durum: magaza-tanimsiz") }
    }

    private var komutKutusu: some View {
        HStack(spacing: 12) {
            Text(verbatim: Self.ornekKomut)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
                .lineLimit(1)
                .layoutPriority(1)

            Spacer(minLength: 0)

            Button {
                Self.ornekKomut.copyToClipboard()
                kopyalandi = true
                Task {
                    try? await Task.sleep(for: .seconds(1.6))
                    kopyalandi = false
                }
            } label: {
                Label(kopyalandi ? "Kopyalandı" : "Kopyala",
                      systemImage: kopyalandi ? "checkmark" : "doc.on.doc")
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.borderless)
            .help("Komutu panoya kopyala")
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 11)
        .frame(maxWidth: 400)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.quaternary)
        }
    }
}
