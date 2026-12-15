// Keceli Mağaza'nın kök adresi. Depoda ve uygulamada adres tutulmaz; kök
// yalnız çalışma anında `brew tap-info --json keceli/magaza` → `remote`'tan
// çıkarılır. Bu dosya yalnız Foundation kullanır.
import Foundation

/// Tap remote'unun sonundaki depo bölümleri; uzun olan önce denenir.
private let depoEkleri = ["/homebrew-magaza.git", "/homebrew-magaza"]

/// Tap remote'undan mağaza kökünü çıkarır.
///
/// Yalnız `http`/`https` kabul edilir. Sondaki `/homebrew-magaza.git` ya da
/// `/homebrew-magaza` atılır; ikisi de yoksa, sorgu ya da parça varsa `nil`.
/// Remote'taki `kullanıcı:parola` köke taşınmaz.
///
/// GitHub (`github.com` ve alt adları) mağaza değildir: `brew tap keceli/magaza`
/// adressiz yapılırsa ya da tap yokken `brew install keceli/magaza/x` çalışırsa
/// Homebrew `github.com/keceli/homebrew-magaza`'yı (üçüncü kişi deposu) tap'ler.
/// Mağaza hiçbir zaman GitHub'da durmaz.
///
///     http://10.0.0.5:8800/homebrew-magaza.git → http://10.0.0.5:8800
///     https://ornek.test/a/homebrew-magaza     → https://ornek.test/a
///     https://github.com/keceli/homebrew-magaza → nil
func magazaKoku(tapRemote: String) -> URL? {
    guard var bilesen = URLComponents(string: tapRemote),
          let sema = bilesen.scheme?.lowercased(), sema == "http" || sema == "https",
          let sunucu = bilesen.host?.lowercased(), !sunucu.isEmpty,
          sunucu != "github.com", !sunucu.hasSuffix(".github.com"),
          bilesen.percentEncodedQuery == nil, bilesen.percentEncodedFragment == nil
    else { return nil }

    let yol = bilesen.percentEncodedPath
    guard let ek = depoEkleri.first(where: { yol.hasSuffix($0) }) else { return nil }
    bilesen.scheme = sema
    bilesen.user = nil
    bilesen.password = nil
    bilesen.percentEncodedPath = String(yol.dropLast(ek.count))
    return bilesen.url
}

/// Bir cask'ın mağazadaki Mac simgesi: `<kök>/simgeler/mac/<token>.png`.
/// `token` çıplak addır (`plaatje`), tam ad değil.
func simgeAdresi(kok: URL, token: String) -> URL {
    kok.appendingPathComponent("simgeler")
        .appendingPathComponent("mac")
        .appendingPathComponent(token + ".png")
}

/// `adres` mağaza kökünün sunucusunda mı: şema, sunucu ve kapı (varsayılanı 80/443) aynı,
/// adreste kullanıcı bilgisi yok. Kök yoksa (tap `komutIzinli` değil) hiçbir adres değildir.
/// İndirme boyutu yoklaması (Bilgi penceresi) yalnız buna uyan adrese istek atar.
func magazadanMi(_ adres: URL, kok: URL?) -> Bool {
    guard let kok,
          let sema = adres.scheme?.lowercased(), sema == "http" || sema == "https",
          sema == kok.scheme?.lowercased(),
          adres.user == nil, adres.password == nil,
          let sunucu = adres.host?.lowercased(), !sunucu.isEmpty,
          sunucu == kok.host?.lowercased()
    else { return false }
    let varsayilan = sema == "https" ? 443 : 80
    return (adres.port ?? varsayilan) == (kok.port ?? varsayilan)
}
