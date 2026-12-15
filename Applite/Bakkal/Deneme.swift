// Duman testi (test/duman/kosu.sh) ayarları: `BAKKAL_*` ortam değişkenleri.
// Değişkenler verilmediğinde hiçbir etkileri yoktur. Yalnız Foundation.
import Foundation

/// Uygulamanın duman testinde nasıl açılacağı.
///
/// - `BAKKAL_SAYFA`: açılışta seçilen sayfa (`sayfalar`'dan biri, yoksa yok sayılır).
/// - `BAKKAL_EYLEM`: `kur:<token>`, `guncelle:<token>` ya da `kaldir:<token>`; ilk yüklemeden
///   sonra bir kez, `BrewService` üzerinden yapılır. `keceli/magaza/<token>` `keceliMi`'den
///   geçmezse yok sayılır.
/// - `BAKKAL_TANI=1`: stdout'a tanı satırları (`katalog:`, `kurulu:`, `eski:`, `eylem-bitti:` …).
/// - `BAKKAL_BREW_ADAYLARI`: iki nokta ile ayrık brew yolları; verilirse yalnız bunlar denenir.
struct DenemeAyari: Equatable {
    let sayfa: String?
    let eylem: String?
    let tani: Bool
    let brewAdaylari: [String]?

    static let sayfalar = ["magaza", "yuklu", "guncellemeler", "gorevler", "ayarlar", "hakkinda"]
    static let eylemTurleri = ["kur", "guncelle", "kaldir"]

    static func ortamdan(_ env: [String: String]) -> DenemeAyari {
        let sayfa = env["BAKKAL_SAYFA"].flatMap { sayfalar.contains($0) ? $0 : nil }
        let eylem = env["BAKKAL_EYLEM"].flatMap { hedef($0) != nil ? $0 : nil }
        let adaylar = env["BAKKAL_BREW_ADAYLARI"].map {
            $0.split(separator: ":", omittingEmptySubsequences: true).map(String.init)
        }
        return DenemeAyari(sayfa: sayfa, eylem: eylem, tani: env["BAKKAL_TANI"] == "1",
                           brewAdaylari: adaylar)
    }

    /// Herhangi bir deneme ayarı verildi mi.
    var etkin: Bool {
        sayfa != nil || eylem != nil || tani || brewAdaylari != nil
    }

    /// Eylemin türü ve Keceli tam adı: `kur:ornek` → (`kur`, `keceli/magaza/ornek`).
    var eylemHedefi: (tur: String, tamAd: String)? {
        eylem.flatMap(Self.hedef)
    }

    private static func hedef(_ deger: String) -> (tur: String, tamAd: String)? {
        let parcalar = deger.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parcalar.count == 2, eylemTurleri.contains(String(parcalar[0])) else { return nil }
        let tamAd = KeceliMagaza.onek + parcalar[1]
        guard keceliMi(tamAd) else { return nil }
        return (String(parcalar[0]), tamAd)
    }
}
