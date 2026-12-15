// brew çıktılarının Keceli'ye süzülmesi. Yalnız Foundation.
import Foundation

/// `brew list --cask --full-name` çıktısından yalnız Keceli cask'ları.
/// Başka tap'lerin cask'ları (çekirdek cask'lar çıplak adla görünür) atılır.
func keceliKurulular(listeCiktisi: String) -> [String] {
    listeCiktisi
        .split(whereSeparator: \.isNewline)
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter(keceliMi)
}

/// `brew list --cask --full-name` çıktısında Keceli'den değil de başka bir kaynaktan kurulu olan
/// token'ların Keceli tam adları: resmî depo çıplak adla (`plaatje`), başka tap tam adla
/// (`baska/dukkan/ornek`) görünür. Caskroom token'la anahtarlandığı için aynı token'lı Keceli
/// cask'ı "kurulu değil" görünür; Bakkal onu kurmayı önermemeli (`BrewKomutu.kur` `--force` ile
/// öbürünün üstüne yazardı). Adı `keceliMi`'den geçmeyen token'lar atılır.
func baskaKaynaktanKurulular(listeCiktisi: String) -> Set<String> {
    let satirlar = listeCiktisi
        .split(whereSeparator: \.isNewline)
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty }
    let keceli = Set(satirlar.filter(keceliMi))
    var sonuc = Set<String>()
    for satir in satirlar where !keceliMi(satir) && !satir.hasPrefix(KeceliMagaza.onek) {
        let parcalar = satir.split(separator: "/", omittingEmptySubsequences: false)
        guard parcalar.count == 1 || parcalar.count == 3, let token = parcalar.last else { continue }
        let tamAd = KeceliMagaza.onek + token
        if keceliMi(tamAd), !keceli.contains(tamAd) { sonuc.insert(tamAd) }
    }
    return sonuc
}

/// brew çıktısındaki JSON gövdesi: ilk `[` ya da `{`'dan, ona uyan son `]` ya
/// da `}`'ye kadar. brew JSON'un önüne ve ardına uyarı satırları yazabilir
/// (çıkış birleşik stdout+stderr okunur). JSON yoksa `nil`; içerik denetlenmez.
func jsonKesiti(_ metin: String) -> Data? {
    guard let bas = metin.firstIndex(where: { $0 == "[" || $0 == "{" }) else { return nil }
    let kapanis: Character = metin[bas] == "[" ? "]" : "}"
    guard let son = metin.lastIndex(of: kapanis), son > bas else { return nil }
    return Data(metin[bas...son].utf8)
}

/// Güncellemesi olan bir Keceli cask'ı.
struct EskiCask: Equatable {
    /// `keceli/magaza/<token>`.
    let tamAd: String
    /// Kurulu sürüm.
    let kurulu: String
    /// Mağazadaki sürüm.
    let guncel: String
}

/// `brew outdated --cask --json=v2` çıktısından yalnız kurulu Keceli cask'ları.
///
/// brew bu çıktıda cask'ı tam adla değil çıplak token ile verir
/// (Homebrew `Cask#outdated_info`). Bir token yalnız `keceli/magaza/<token>`
/// `kurulu`'da varsa o tam ada eşlenir. Caskroom token'la anahtarlandığı için
/// aynı token'lı iki cask aynı anda kurulu olamaz; eşleme bu yüzden tektir.
/// Tam adlı girdi de (brew ileride değişirse) aynı koşulla kabul edilir.
/// `kurulu` `keceliKurulular` çıktısıdır; Keceli dışı adları yok sayılır.
/// Bozuk JSON boş liste verir.
func eskiCasklar(json: Data, kurulu: [String]) -> [EskiCask] {
    let keceliKurulu = Set(kurulu.filter(keceliMi))
    guard !keceliKurulu.isEmpty,
          let cikti = try? JSONDecoder().decode(OutdatedCiktisi.self, from: json)
    else { return [] }
    return (cikti.casks ?? []).compactMap { girdi in
        let tamAd = girdi.name.contains("/") ? girdi.name : KeceliMagaza.onek + girdi.name
        guard keceliMi(tamAd), keceliKurulu.contains(tamAd),
              let kuruluSurum = girdi.installed_versions.first
        else { return nil }
        return EskiCask(tamAd: tamAd, kurulu: kuruluSurum, guncel: girdi.current_version)
    }
}

/// `brew outdated --json=v2`'nin kullanılan alanları.
private struct OutdatedCiktisi: Decodable {
    let casks: [Girdi]?

    struct Girdi: Decodable {
        let name: String
        let installed_versions: [String]
        let current_version: String
    }
}
