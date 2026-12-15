// Başarısız brew komutunun kullanıcıya giden iletisi. Yalnız Foundation.
//
// Mağaza tailnet'te IP ile çalışır; tailnet kapalıyken brew'un (curl'ün) çıktısı İngilizcedir ve
// mağazanın adresini taşır. Kullanıcı bunun yerine Türkçe sabit metni görür; başka her hata
// iletisinden de adresler ve URL'ler ayıklanır.
import Foundation

/// curl, git ve brew'un "sunucuya ulaşılamadı" izleri (küçük harf). Mağaza tazelemesi
/// (`TazelemeHatasi`) ve kurma/güncelleme iletisi (`BasarisizKomut`) aynı listeyi kullanır.
let agIzleri = [
    "could not resolve host", "couldn't resolve host", "couldn't connect", "failed to connect",
    "connection refused", "connection timed out", "operation timed out", "timed out",
    "timeout was reached", "network is unreachable", "no route to host",
]

/// Çıktıda sunucuya ulaşılamadığını gösteren bir iz var mı (büyük/küçük harf duyarsız).
func agaUlasilamadi(_ cikti: String) -> Bool {
    let metin = cikti.lowercased()
    return agIzleri.contains(where: metin.contains)
}

/// Başarısız bir brew komutunun kullanıcıya nasıl anlatılacağı.
enum BasarisizKomut: Equatable, Sendable {
    /// Mağazaya ulaşılamadı: çağıran Türkçe sabit metni gösterir.
    case ulasilamadi
    /// brew'un ilk `Error:` satırı; adresler ve URL'ler ayıklanmış (`adresleriAyikla`).
    case brewHatasi(String)
    /// Ne iz var ne `Error:` satırı: çağıran kendi Türkçe metnini gösterir.
    case bilinmiyor

    static func sinifla(cikti: String) -> BasarisizKomut {
        if agaUlasilamadi(cikti) { return .ulasilamadi }
        for satir in cikti.split(whereSeparator: \.isNewline) {
            guard let aralik = satir.range(of: "Error:") else { continue }
            let govde = adresleriAyikla(String(satir[aralik.upperBound...]))
                .trimmingCharacters(in: .whitespaces)
            if !govde.isEmpty { return .brewHatasi(govde) }
        }
        return .bilinmiyor
    }
}

/// URL'leri (`şema://…`) ve IPv4 adreslerini (kapı numarasıyla birlikte) `…` ile değiştirir.
/// Dört parçalı bir sürüm (`1.4.2.1`) IPv4'ten ayırt edilemez; o da gizlenir.
func adresleriAyikla(_ metin: String) -> String {
    let url = /[A-Za-z][A-Za-z0-9+.\-]*:\/\/[^\s'"<>()]*/
    // Rakam-nokta dizisinin tamamı alınır (lookbehind yok); yalnız tam dört sekizli IPv4 sayılır.
    let noktali = /(\d+(?:\.\d+)+)(?::\d+)?/
    let urlsuz = metin.replacing(url, with: "…")
    return urlsuz.replacing(noktali) { eslesme in
        let sekizliler = eslesme.1.split(separator: ".")
        let ipv4 = sekizliler.count == 4
            && sekizliler.allSatisfy { $0.count <= 3 && (Int($0) ?? 256) <= 255 }
        return ipv4 ? "…" : String(eslesme.0)
    }
}
