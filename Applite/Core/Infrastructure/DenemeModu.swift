//
//  DenemeModu.swift
//  Bakkal
//

import Foundation

/// Duman testi (`test/duman/kosu.sh`) bağlantısı. Ayarlar yalnız `BAKKAL_*` ortam değişkenleri
/// verildiğinde etkilidir (`DenemeAyari`); verilmediklerinde uygulama olağan davranır.
enum DenemeModu {
    static let ayar = DenemeAyari.ortamdan(ProcessInfo.processInfo.environment)

    /// `BAKKAL_TANI=1` ise stdout'a bir tanı satırı yazar. Arabelleksiz: betik satırları uygulama
    /// çalışırken okur.
    static func tani(_ satir: String) {
        guard ayar.tani else { return }
        try? FileHandle.standardOutput.write(contentsOf: Data((satir + "\n").utf8))
    }
}
