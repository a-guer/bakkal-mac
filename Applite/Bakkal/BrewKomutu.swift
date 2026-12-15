// Bakkal'ın bütün `--cask` brew komutları buradan geçer. Her ad `keceliMi`
// denetiminden geçmezse komut kurulmaz: Bakkal `keceli/magaza` dışındaki
// hiçbir cask'a komut çalıştırmaz. Yalnız Foundation.
//
// Argüman sırası ve bayraklar yukarı akışla aynıdır
// (Applite/Core/Brew/BrewService.swift, InstalledCaskService.swift).
import Foundation

/// Bir brew komutu kurulamadı ya da çalıştırılmadı.
enum KomutHatasi: Error, Equatable {
    /// Ad `keceli/magaza/<token>` biçiminde değil; bütün komut reddedildi.
    case keceliDisi(String)
    /// Hiç ad verilmedi.
    case bos
    /// Komuttan hemen önce okunan tap durumu `komutIzinli` değil: tap kurulu
    /// değil ya da remote'u mağaza adresi değil. brew çalıştırılmadı.
    case tapIzinsiz
    /// Aynı token bu Mac'e başka bir kaynaktan (resmî depo ya da başka tap) kurulu: `kur`
    /// `--force` ile onun üstüne yazardı. Değer uygulamanın görünen adı.
    case baskaKaynaktan(String)
}

extension KomutHatasi: LocalizedError {
    /// Kullanıcıya gösterilir (uygulama kartı, Görevler); arayüz yalnız Türkçe.
    var errorDescription: String? {
        switch self {
        case .keceliDisi(let ad):
            "\(ad) Keceli Mağaza'dan değil. Bakkal yalnız Keceli Mağaza uygulamalarıyla çalışır."
        case .bos:
            "Hiç uygulama seçilmedi."
        case .tapIzinsiz:
            "Keceli Mağaza bu Mac'te tanımlı değil ya da adresi bir mağaza adresi değil. "
                + "Bakkal güvenlik için bu işlemi yapmadı."
        case .baskaKaynaktan(let ad):
            "\(ad) bu Mac'e başka bir kaynaktan kurulmuş. Bakkal onun üstüne yüklemez."
        }
    }
}

/// `keceli/magaza/<token>`: token küçük harf ya da rakamla başlar, yalnız
/// `[a-z0-9.+@_-]` içerir ve `..` içermez. Büyük harf, boşluk, ek `/`,
/// Unicode ve bayrak gibi başlayan adlar reddedilir.
func keceliMi(_ tamAd: String) -> Bool {
    guard tamAd.hasPrefix(KeceliMagaza.onek) else { return false }
    let token = tamAd.unicodeScalars.dropFirst(KeceliMagaza.onek.unicodeScalars.count)
    guard let ilk = token.first, kucukHarfYaDaRakam(ilk) else { return false }
    guard token.allSatisfy({ kucukHarfYaDaRakam($0) || ".+@_-".unicodeScalars.contains($0) })
    else { return false }
    return !tamAd.contains("..")
}

private func kucukHarfYaDaRakam(_ s: Unicode.Scalar) -> Bool {
    ("a"..."z").contains(s) || ("0"..."9").contains(s)
}

/// Bakkal'ın kendi cask'ı mı (kendini güncelleme akışı için).
func kendisiMi(_ tamAd: String) -> Bool {
    tamAd == KeceliMagaza.onek + "bakkal"
}

/// brew argüman listeleri (`brew` sözcüğü olmadan).
enum BrewKomutu {
    /// `install --cask <adlar> --force`. Yukarı akış her kurulumda `--force`
    /// verir: izlenmeyen eski kopyanın üstüne yazar, yoksa düz kurulumdur.
    static func kur(_ adlar: [String]) throws(KomutHatasi) -> [String] {
        ["install", "--cask"] + (try denetle(adlar)) + ["--force"]
    }

    /// `upgrade --cask <adlar>`.
    static func guncelle(_ adlar: [String]) throws(KomutHatasi) -> [String] {
        ["upgrade", "--cask"] + (try denetle(adlar))
    }

    /// `reinstall --cask <ad>`.
    static func yenidenKur(_ ad: String) throws(KomutHatasi) -> [String] {
        ["reinstall", "--cask"] + (try denetle([ad]))
    }

    /// `info --json=v2 --cask <ad>` (yukarı akıştaki sıra).
    static func bilgi(_ ad: String) throws(KomutHatasi) -> [String] {
        ["info", "--json=v2", "--cask"] + (try denetle([ad]))
    }

    /// `uninstall --cask <ad> --force [--zap]`. `--zap` uygulama verisini de siler.
    static func kaldir(_ ad: String, zap: Bool) throws(KomutHatasi) -> [String] {
        ["uninstall", "--cask"] + (try denetle([ad])) + ["--force"] + (zap ? ["--zap"] : [])
    }

    /// `list --cask --full-name`: Keceli cask'ları `keceli/magaza/<token>` olarak görünür.
    static func liste() -> [String] {
        ["list", "--cask", "--full-name"]
    }

    /// `outdated --cask --json=v2 <kurulu>`. Adsız `brew outdated --cask` bütün
    /// cask'lara bakar; bu yüzden boş liste de reddedilir.
    static func eskiler(kurulu: [String]) throws(KomutHatasi) -> [String] {
        ["outdated", "--cask", "--json=v2"] + (try denetle(kurulu))
    }

    /// `trust --tap keceli/magaza`. CI keşfi (Homebrew 7.0.20): `--tap, --taps
    /// Trust the named tap.`; özel remote'lu tap'te güven remote adresine yazılır
    /// (`Trusted tap: <remote>`), yani remote değişirse güven düşer.
    static func guven() -> [String] {
        ["trust", "--tap", KeceliMagaza.tap]
    }

    /// `tap-info --json keceli/magaza`: ad geçen her komuttan önce yeniden okunur
    /// (`TapDurumu.coz`, `komutIzinli`). Cask adı içermez.
    static func tapBilgisi() -> [String] {
        ["tap-info", "--json", KeceliMagaza.tap]
    }

    /// Boş liste `.bos`; ilk Keceli dışı ad `.keceliDisi` ile bütün komutu reddeder.
    private static func denetle(_ adlar: [String]) throws(KomutHatasi) -> [String] {
        guard !adlar.isEmpty else { throw .bos }
        if let yabanci = adlar.first(where: { !keceliMi($0) }) { throw .keceliDisi(yabanci) }
        return adlar
    }
}
