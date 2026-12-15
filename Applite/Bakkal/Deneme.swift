// Duman testi (test/duman/kosu.sh) ayarları: `BAKKAL_*` ortam değişkenleri.
// Değişkenler verilmediğinde hiçbir etkileri yoktur. Yalnız Foundation.
import Foundation

/// Uygulamanın duman testinde nasıl açılacağı.
///
/// - `BAKKAL_SAYFA`: açılışta seçilen sayfa (`sayfalar`'dan biri, yoksa yok sayılır).
/// - `BAKKAL_TANI=1`: stdout'a tanı satırları (`katalog:`, `kurulu:`, `eski:`, `eylem-bitti:` …).
///
/// Davranışı değiştiren iki kanca yalnız root sahipli işaret dosyası (`isaretYolu`) varken
/// dinlenir (`kancaIzni`); yoksa yok sayılır. CI işareti `sudo` ile kurar:
/// - `BAKKAL_EYLEM`: `kur|guncelle|kaldir|bilgi:<token>` ya da `guven`; ilk yüklemeden sonra bir
///   kez, düğmelerle aynı yoldan yapılır. `keceli/magaza/<token>` `keceliMi`'den geçmezse yok sayılır.
/// - `BAKKAL_BREW_ADAYLARI`: iki nokta ile ayrık brew yolları; verilirse yalnız bunlar denenir.
/// - `BAKKAL_YENIDEN_BASLAT=<saniye>` (0…120): eylem Bakkal'ın kendi cask'ını güncellediyse
///   (yeniden başlatma çubuğu göründüyse) o kadar bekler, sonra "Yeniden başlat" düğmesinin yolunu
///   çalıştırır. Bekleme, çubuğun ekran görüntüsü için.
struct DenemeAyari: Equatable {
    let sayfa: String?
    let eylem: String?
    let tani: Bool
    let brewAdaylari: [String]?
    /// İşaret dosyası vardı: `BAKKAL_EYLEM` ve `BAKKAL_BREW_ADAYLARI` dinlendi.
    let kancalarAcik: Bool
    /// `BAKKAL_YENIDEN_BASLAT`: kendi güncellemesinden sonra yeniden başlatmadan önceki bekleme.
    var yenidenBaslatGecikmesi: Int? = nil

    static let sayfalar = ["magaza", "yuklu", "guncellemeler", "gorevler", "ayarlar", "hakkinda"]
    static let eylemTurleri = ["kur", "guncelle", "kaldir", "bilgi"]
    /// Adsız eylem: mağazaya güven (`BrewKomutu.guven()`), "Mağazaya güven" düğmesinin yolu.
    static let guvenEylemiAdi = "guven"
    /// `BAKKAL_YENIDEN_BASLAT`'ın üst sınırı (saniye).
    static let enUzunYenidenBaslatGecikmesi = 120

    /// Kancaların izni: root sahipli, başkasınca yazılamayan düzenli dosya. Kullanıcı dizini ve
    /// Homebrew öneki dışındadır (`/usr/local` Intel'de kullanıcıya yazılabilir).
    static let isaretYolu = "/Library/Application Support/Bakkal/duman-testi-izni"

    static func ortamdan(_ env: [String: String], kancaIzni: Bool) -> DenemeAyari {
        let sayfa = env["BAKKAL_SAYFA"].flatMap { sayfalar.contains($0) ? $0 : nil }
        let eylem = kancaIzni
            ? env["BAKKAL_EYLEM"].flatMap { $0 == guvenEylemiAdi || hedef($0) != nil ? $0 : nil }
            : nil
        let adaylar = kancaIzni
            ? env["BAKKAL_BREW_ADAYLARI"].map {
                $0.split(separator: ":", omittingEmptySubsequences: true).map(String.init)
            }
            : nil
        let gecikme = kancaIzni ? env["BAKKAL_YENIDEN_BASLAT"].flatMap(saniye) : nil
        return DenemeAyari(sayfa: sayfa, eylem: eylem, tani: env["BAKKAL_TANI"] == "1",
                           brewAdaylari: adaylar, kancalarAcik: kancaIzni,
                           yenidenBaslatGecikmesi: gecikme)
    }

    /// Yalnız rakamlardan oluşan 0…`enUzunYenidenBaslatGecikmesi` saniye; başka her şey `nil`.
    private static func saniye(_ deger: String) -> Int? {
        guard !deger.isEmpty, deger.count <= 3, deger.allSatisfy({ $0.isASCII && $0.isNumber }),
              let n = Int(deger), n <= enUzunYenidenBaslatGecikmesi
        else { return nil }
        return n
    }

    /// Herhangi bir deneme ayarı verildi mi.
    var etkin: Bool {
        sayfa != nil || eylem != nil || tani || brewAdaylari != nil || yenidenBaslatGecikmesi != nil
    }

    /// `BAKKAL_EYLEM=guven`.
    var guvenEylemi: Bool { eylem == Self.guvenEylemiAdi }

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

    /// İşaret dosyası ve bulunduğu dizin kancalara izin veriyor mu: ikisi de root'un, grup ve
    /// başkaları yazamaz; dosya düzenli dosya (bağ değil), dizin dizin. Biri yoksa hayır.
    static func isaretGuvenilir(dosya: DosyaOzelligi?, dizin: DosyaOzelligi?) -> Bool {
        guard let dosya, let dizin else { return false }
        func korunakli(_ o: DosyaOzelligi) -> Bool { o.sahip == 0 && o.izinler & 0o022 == 0 }
        return dosya.tur == .dosya && korunakli(dosya) && dizin.tur == .dizin && korunakli(dizin)
    }
}

/// Bir dosyanın sahibi, izin bitleri ve türü (`lstat`; bağ izlenmez).
struct DosyaOzelligi: Equatable, Sendable {
    enum Tur: Equatable, Sendable { case dosya, dizin, diger }
    let sahip: UInt
    let izinler: Int
    let tur: Tur
}
