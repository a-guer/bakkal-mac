// Keceli Mağaza tap'inin tazelenmesi. Bakkal'ın brew çağrıları
// `HOMEBREW_NO_AUTO_UPDATE=1` ile koşar: brew hiçbir tap'i kendisi güncellemez
// (`brew update` de bütün tap'leri ve Homebrew'un kendisini günceller, kullanılmaz).
// Bu yüzden Bakkal açılışta ve ⌘R'de yalnız `keceli/magaza`'nın git kopyasını
// çeker; yeni mağaza sürümleri ve Bakkal'ın kendi güncellemesi böyle görünür.
// Yalnız `komutIzinli` geçtikten sonra kullanılır. Yalnız Foundation.
import Foundation

enum TapTazele {
    /// `xcode-select -p`: seçili geliştirici dizinini yazar. Komut Satırı Araçları yoksa
    /// başarısız olur ama kurulum penceresi açmaz (`/usr/bin/git` kabuğunun aksine).
    static let xcodeSelect = "/usr/bin/xcode-select"
    static let xcodeSelectArgumanlari = ["-p"]

    /// Tazelemede kullanılacak git; yoksa `nil` (tazeleme atlanır, Türkçe not).
    ///
    /// `/usr/bin/git` bir kabuktur: Komut Satırı Araçları kurulu değilse her çağrıda macOS'un
    /// kurulum penceresini açar. Bu yüzden sıra:
    /// 1. `<brew öneki>/bin/git` (Homebrew'un git'i) varsa o;
    /// 2. `xcode-select -p` başarılıysa (`xcodeSelectCiktisi` nil değil) ve yazdığı mutlak dizinde
    ///    `usr/bin/git` varsa `/usr/bin/git`;
    /// 3. yoksa `nil`.
    static func gitSec(brewOneki: String, xcodeSelectCiktisi: String?, varMi: (String) -> Bool) -> String? {
        let onek = brewOneki.hasSuffix("/") ? String(brewOneki.dropLast()) : brewOneki
        let brewGit = onek + "/bin/git"
        if varMi(brewGit) { return brewGit }

        guard let dizin = xcodeSelectCiktisi?
            .split(whereSeparator: \.isNewline)
            .map({ $0.trimmingCharacters(in: .whitespaces) })
            .first(where: { !$0.isEmpty }),
              dizin.hasPrefix("/")
        else { return nil }
        let gelistiriciDizini = dizin.hasSuffix("/") ? String(dizin.dropLast()) : dizin
        return varMi(gelistiriciDizini + "/usr/bin/git") ? "/usr/bin/git" : nil
    }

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

/// Mağaza tazelenemedi: neden. Kullanıcıya her biri ayrı Türkçe metinle gösterilir; liste her
/// durumda bu Mac'teki kopyadan gelir. `rawValue` tanı satırında kullanılır.
enum TazelemeHatasi: String, Equatable, Sendable {
    /// Mağaza sunucusuna ulaşılamadı (tailnet kapalı, sunucu yanıt vermiyor, zaman aşımı).
    case ulasilamadi
    /// Yerel tap kopyasında değişiklik var ya da geçmişi mağazadan ayrışmış (`--ff-only` reddi).
    case yerelDegisiklik = "yerel-degisiklik"
    /// Kullanılabilir git yok (Komut Satırı Araçları kurulu değil).
    case gitYok = "git-yok"
    /// Tazelemeden hemen önce okunan tap artık `komutIzinli` değil.
    case izinsiz
    case diger

    /// git'in çıktısından neden. Büyük/küçük harf duyarsız; bilinmeyen çıktı `.diger`.
    static func sinifla(gitCiktisi: String) -> TazelemeHatasi {
        let metin = gitCiktisi.lowercased()
        let gitYokIzleri = ["invalid active developer path", "xcrun: error", "no developer tools"]
        let ulasilamadiIzleri = [
            "unable to access", "could not resolve host", "couldn't connect", "failed to connect",
            "connection refused", "connection timed out", "operation timed out", "timed out",
            "network is unreachable", "no route to host", "rpc failed", "repository '",
        ]
        let yerelIzleri = [
            "not possible to fast-forward", "diverging branches", "would be overwritten by merge",
            "local changes", "unmerged files", "not concluded your merge", "unrelated histories",
        ]
        if gitYokIzleri.contains(where: metin.contains) { return .gitYok }
        if ulasilamadiIzleri.contains(where: metin.contains) { return .ulasilamadi }
        if yerelIzleri.contains(where: metin.contains) { return .yerelDegisiklik }
        return .diger
    }

    /// Pencerenin altındaki sakin not.
    var aciklama: String {
        switch self {
        case .ulasilamadi:
            "Mağazaya ulaşılamadı; liste bu Mac'teki kopyadan gösteriliyor."
        case .yerelDegisiklik:
            "Mağazanın bu Mac'teki kopyası değiştirilmiş; yeni sürümler alınamadı."
        case .gitYok:
            "Mağaza tazelenemedi: git bulunamadı (Komut Satırı Araçları kurulu değil)."
        case .izinsiz:
            "Mağaza tanımı değiştiği için tazeleme yapılmadı."
        case .diger:
            "Mağaza tazelenemedi; liste bu Mac'teki kopyadan gösteriliyor."
        }
    }
}
