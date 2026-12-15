// `brew tap-info --json keceli/magaza` çıktısının çözümü. Yalnız Foundation.
//
// Çıktı bir JSON dizisidir; her tap için `Tap#to_hash` (Homebrew
// Library/Homebrew/tap.rb). `installed` ve `name` her zaman vardır; `remote`
// yalnız kurulu tap'te bulunur.
import Foundation

/// Keceli Mağaza tap'inin bu Mac'teki durumu.
struct TapDurumu: Equatable {
    /// Tap kurulu mu (`brew tap keceli/magaza` yapılmış mı).
    let kurulu: Bool
    /// Tap'in git remote'u; mağaza kökü buradan çıkarılır (`magazaKoku`).
    let remote: String?
    /// Tap güveni: `tap-info --json`'daki `trusted` alanı
    /// (`Homebrew::Trust.trusted_tap?`). Alan yoksa (eski Homebrew) `nil`.
    ///
    /// CI keşfi (Homebrew 7.0.20): özel remote'lu tap `brew trust --tap` öncesi
    /// `false`, sonrası `true`. Güvenilmeyen tap'te `brew info` reddedilir
    /// ("Refusing to load cask … from untrusted tap"); `brew install --cask
    /// <tam ad>` ise yalnız o cask'a kendiliğinden güvenir ve kurar, tap
    /// `false` kalır.
    let guvenilir: Bool?

    static let kuruluDegil = TapDurumu(kurulu: false, remote: nil, guvenilir: nil)

    /// Çözülemeyen, boş ya da `keceli/magaza` girdisi olmayan çıktı
    /// `kurulu == false` verir.
    static func coz(_ json: Data) -> TapDurumu {
        cozumle(json) ?? .kuruluDegil
    }

    /// `brew tap-info --json keceli/magaza` çıktısının okunuşu. Komut başarısızsa (`nil`), çıktıda
    /// JSON yoksa ya da JSON çözülemiyorsa `okunamadi`: geçici bir hata (Homebrew kilidi, zaman
    /// aşımı) "tanımlı değil" diye gösterilmez. Kurulu olmayan tap da bir okumadır.
    /// Komut izni (`komutIzinli`) yine kapalı başarısızdır: okunamayan durum hiç izin vermez.
    static func oku(brewCiktisi: String?) -> TapOkuma {
        guard let brewCiktisi, let json = jsonKesiti(brewCiktisi), let durum = cozumle(json)
        else { return .okunamadi }
        return .okundu(durum)
    }

    /// JSON dizisi çözülemezse `nil`; çözülürse durum.
    private static func cozumle(_ json: Data) -> TapDurumu? {
        guard let girdiler = try? JSONDecoder().decode([Girdi].self, from: json) else { return nil }
        guard let girdi = girdiler.first(where: { $0.name == KeceliMagaza.tap }),
              girdi.installed == true
        else { return .kuruluDegil }
        return TapDurumu(kurulu: true, remote: girdi.remote, guvenilir: girdi.trusted)
    }

    /// `Tap#to_hash`'in kullanılan alanları; diğerleri yok sayılır.
    private struct Girdi: Decodable {
        let name: String?
        let installed: Bool?
        let remote: String?
        let trusted: Bool?
    }
}

/// `brew tap-info` okuması: durum ya da geçici hata.
enum TapOkuma: Equatable {
    case okundu(TapDurumu)
    case okunamadi
}

/// Bakkal'ın brew'a bir cask adı verip veremeyeceği.
///
/// Tap kurulu değilken `brew install --cask keceli/magaza/x`, Homebrew'a
/// `github.com/keceli/homebrew-magaza`'yı (üçüncü kişi deposu) kendiliğinden
/// tap'letir. Bu yüzden ad geçen her komuttan hemen önce tap yeniden okunur ve
/// yalnız tap kuruluysa ve remote'u bir mağaza adresiyse (`magazaKoku` nil
/// değil: http/https, GitHub değil) izin verilir.
func komutIzinli(_ tap: TapDurumu) -> Bool {
    guard tap.kurulu, let remote = tap.remote else { return false }
    return magazaKoku(tapRemote: remote) != nil
}

extension TapDurumu {
    /// Mağaza kök adresi (simgeler); tap `komutIzinli` değilse `nil`.
    var kok: URL? {
        guard komutIzinli(self), let remote else { return nil }
        return magazaKoku(tapRemote: remote)
    }
}
