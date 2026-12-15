//
//  DenemeModu.swift
//  Bakkal
//

import Foundation

/// Duman testi (`test/duman/kosu.sh`) bağlantısı. Ayarlar yalnız `BAKKAL_*` ortam değişkenleri
/// verildiğinde etkilidir (`DenemeAyari`); verilmediklerinde uygulama olağan davranır.
/// Davranışı değiştiren kancalar (`BAKKAL_EYLEM`, `BAKKAL_BREW_ADAYLARI`) ayrıca root sahipli
/// işaret dosyası ister (`DenemeAyari.isaretYolu`; CI `sudo` ile kurar).
enum DenemeModu {
    static let ayar = DenemeAyari.ortamdan(ProcessInfo.processInfo.environment, kancaIzni: isaretVar())

    /// `BAKKAL_TANI=1` ise stdout'a bir tanı satırı yazar. Arabelleksiz: betik satırları uygulama
    /// çalışırken okur.
    static func tani(_ satir: String) {
        guard ayar.tani else { return }
        try? FileHandle.standardOutput.write(contentsOf: Data((satir + "\n").utf8))
    }

    /// İşaret dosyası ve dizini `DenemeAyari.isaretGuvenilir`'den geçiyor mu. Kancalar
    /// istenmediyse dosyaya hiç bakılmaz.
    private static func isaretVar() -> Bool {
        let env = ProcessInfo.processInfo.environment
        guard env["BAKKAL_EYLEM"] != nil || env["BAKKAL_BREW_ADAYLARI"] != nil else { return false }
        let yol = DenemeAyari.isaretYolu
        let dizin = (yol as NSString).deletingLastPathComponent
        return DenemeAyari.isaretGuvenilir(dosya: ozellik(yol), dizin: ozellik(dizin))
    }

    /// `lstat` özellikleri (bağ izlenmez); yoksa `nil`.
    private static func ozellik(_ yol: String) -> DosyaOzelligi? {
        guard let o = try? FileManager.default.attributesOfItem(atPath: yol),
              let sahip = (o[.ownerAccountID] as? NSNumber)?.uintValue,
              let izinler = (o[.posixPermissions] as? NSNumber)?.intValue
        else { return nil }
        let tur: DosyaOzelligi.Tur = switch o[.type] as? FileAttributeType {
        case .typeRegular?: .dosya
        case .typeDirectory?: .dizin
        default: .diger
        }
        return DosyaOzelligi(sahip: sahip, izinler: izinler, tur: tur)
    }
}
