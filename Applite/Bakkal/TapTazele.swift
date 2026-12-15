// Keceli Mağaza tap'inin tazelenmesi. Bakkal'ın brew çağrıları
// `HOMEBREW_NO_AUTO_UPDATE=1` ile koşar: brew hiçbir tap'i kendisi güncellemez
// (`brew update` de bütün tap'leri ve Homebrew'un kendisini günceller, kullanılmaz).
// Bu yüzden Bakkal açılışta ve ⌘R'de yalnız `keceli/magaza`'nın git kopyasını
// çeker; yeni mağaza sürümleri ve Bakkal'ın kendi güncellemesi böyle görünür.
// Yalnız `komutIzinli` geçtikten sonra kullanılır. Yalnız Foundation.
import Foundation

enum TapTazele {
    /// macOS'un git'i (Homebrew zaten Komut Satırı Araçları'nı gerektirir).
    static let git = "/usr/bin/git"

    /// `brew --repository keceli/magaza`: tap'in yerel git dizini.
    static func depoKomutu() -> [String] {
        ["--repository", KeceliMagaza.tap]
    }

    /// `git -C <tap> pull --ff-only --quiet`: yalnız ileri sarma; yerel değişiklik ya da
    /// ayrışmış geçmişte hiçbir şeyi birleştirmeden başarısız olur.
    static func argumanlar(tapDizini: String) -> [String] {
        ["-C", tapDizini, "pull", "--ff-only", "--quiet"]
    }

    /// `git -C <tap> rev-parse HEAD`: tazelemeden önce ve sonra okunur; değiştiyse katalog
    /// yeniden eşitlenir.
    static func surumArgumanlari(tapDizini: String) -> [String] {
        ["-C", tapDizini, "rev-parse", "HEAD"]
    }

    /// `brew --repository keceli/magaza` çıktısının son dolu satırı; mutlak olmalı,
    /// `/Library/Taps/keceli/homebrew-magaza` ile bitmeli ve `..` bileşeni içermemeli.
    static func tapDizini(brewCiktisi: String) -> String? {
        guard let satir = brewCiktisi
            .split(whereSeparator: \.isNewline)
            .map({ $0.trimmingCharacters(in: .whitespaces) })
            .last(where: { !$0.isEmpty })
        else { return nil }
        let bilesenler = satir.split(separator: "/", omittingEmptySubsequences: false)
        guard satir.hasPrefix("/"),
              satir.hasSuffix("/Library/Taps/keceli/homebrew-magaza"),
              !bilesenler.contains(".."), !bilesenler.contains(".")
        else { return nil }
        return satir
    }
}
