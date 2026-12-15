import Foundation
import Testing
@testable import BakkalCekirdek

/// Başarısız brew komutunun kullanıcıya giden iletisi: mağazaya ulaşılamıyorsa Türkçe sabit metin,
/// değilse brew'un hata satırı; hiçbirinde adres ya da URL yok.
@Suite("Hata iletisi")
struct HataIletisiTests {
    /// Homebrew 7 + curl, mağaza sunucusu IP ile ve tailnet kapalı (bağlantı kurulamıyor).
    static let baglantiYok = """
    ==> Fetching downloads for: keceli/magaza/plaatje
    ✘ Cask plaatje (0.3.1)
    curl: (7) Failed to connect to 198.51.100.7 port 8800 after 3 ms: Couldn't connect to server
    Error: Download failed on Cask 'plaatje' with message: Download failed: http://198.51.100.7:8800/mac/plaatje/Plaatje-0.3.1.dmg
    """

    /// Aynısı, yanıtsız adres (zaman aşımı).
    static let zamanAsimi = """
    ==> Fetching downloads for: keceli/magaza/plaatje
    curl: (28) Failed to connect to 198.51.100.7 port 8800 after 15002 ms: Timeout was reached
    Error: Download failed on Cask 'plaatje' with message: Download failed: http://198.51.100.7:8800/mac/plaatje/Plaatje-0.3.1.dmg
    """

    @Test("bağlantı kurulamadı ve zaman aşımı → ulaşılamadı", arguments: [
        baglantiYok,
        zamanAsimi,
        "curl: (6) Could not resolve host: magaza.example.invalid",
        "curl: (7) Failed to connect to 198.51.100.7 port 8800: Connection refused",
        "Error: Download failed: Operation timed out",
        "curl: (7) Failed to connect to 198.51.100.7 port 8800: No route to host",
        "curl: (7) Couldn't connect to server",
        "curl: (7) Failed to connect: Network is unreachable",
    ])
    func ulasilamadi(cikti: String) {
        #expect(BasarisizKomut.sinifla(cikti: cikti) == .ulasilamadi)
    }

    @Test("brew'un Error: satırı adressiz ve URL'siz döner")
    func brewHatasi() {
        let cikti = """
        ==> Downloading http://198.51.100.7:8800/mac/ornek/Ornek-1.0.dmg
        curl: (22) The requested URL returned error: 404
        Error: Download failed on Cask 'ornek' with message: Download failed: http://198.51.100.7:8800/mac/ornek/Ornek-1.0.dmg
        """
        let sonuc = BasarisizKomut.sinifla(cikti: cikti)
        #expect(sonuc == .brewHatasi("Download failed on Cask 'ornek' with message: Download failed: …"))
    }

    @Test("Error: satırı yoksa bilinmiyor")
    func bilinmiyor() {
        #expect(BasarisizKomut.sinifla(cikti: "") == .bilinmiyor)
        #expect(BasarisizKomut.sinifla(cikti: "==> Installing Cask ornek\nsomething odd") == .bilinmiyor)
    }

    @Test("adres ayıklama: URL'ler, IPv4 adresleri (kapılı ya da değil) ve dosya URL'leri")
    func adresAyikla() {
        #expect(adresleriAyikla("Download failed: http://198.51.100.7:8800/mac/x.dmg") == "Download failed: …")
        #expect(adresleriAyikla("see https://magaza.example.invalid/a?b=c, then retry") == "see … then retry")
        #expect(adresleriAyikla("connect to 198.51.100.7 port 8800") == "connect to … port 8800")
        #expect(adresleriAyikla("host 198.51.100.7:8800 down") == "host … down")
        #expect(adresleriAyikla("file:///var/empty/x.dmg missing") == "… missing")
        #expect(adresleriAyikla("sürüm 0.3.1 kurulu") == "sürüm 0.3.1 kurulu")
        #expect(adresleriAyikla("300.1.1.1 ve 1.2.3.4.5") == "300.1.1.1 ve 1.2.3.4.5")
        // Dört parçalı sürüm IPv4'ten ayırt edilemez: adres sızdırmamak için o da gizlenir.
        #expect(adresleriAyikla("bakkal 1.4.2.1") == "bakkal …")
        #expect(adresleriAyikla("Bakkal") == "Bakkal")
    }

    @Test("iletide hiçbir durumda http ya da IP kalmaz", arguments: [
        baglantiYok, zamanAsimi,
        "Error: It seems there is already an App at '/Applications/X.app' (http://198.51.100.7:8800/)",
        "Error: Cask 'x' is unavailable: No Cask with this name exists. 198.51.100.7",
    ])
    func adresYok(cikti: String) {
        if case .brewHatasi(let satir) = BasarisizKomut.sinifla(cikti: cikti) {
            #expect(!satir.contains("http"))
            #expect(!satir.contains("198.51.100.7"))
        }
    }

    @Test("tazeleme sınıflaması aynı ağ izlerini kullanır")
    func ortakSiniflayici() {
        #expect(TazelemeHatasi.sinifla(gitCiktisi: "fatal: Failed to connect to 198.51.100.7 port 8800: Couldn't connect to server") == .ulasilamadi)
        #expect(agaUlasilamadi("Failed to connect to 198.51.100.7 port 8800 after 15002 ms: Timeout was reached"))
        #expect(!agaUlasilamadi("Error: Cask 'x' is unavailable"))
    }
}
