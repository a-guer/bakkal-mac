import Foundation
import Testing
@testable import BakkalCekirdek

/// Duman testi ayarları: yalnız `BAKKAL_*` ortam değişkenleri verildiğinde etkilidir.
@Suite("Deneme ayarı")
struct DenemeTests {
    @Test("boş ortam → hiçbir ayar etkin değil")
    func bos() {
        let ayar = DenemeAyari.ortamdan([:], kancaIzni: true)
        #expect(ayar == DenemeAyari(sayfa: nil, eylem: nil, tani: false, brewAdaylari: nil, kancalarAcik: true))
        #expect(!ayar.etkin)
        #expect(ayar.eylemHedefi == nil)
    }

    @Test("ilgisiz değişkenler yok sayılır")
    func ilgisiz() {
        let ayar = DenemeAyari.ortamdan(["HOME": "/Users/x", "PATH": "/usr/bin", "BAKKAL": "1"], kancaIzni: true)
        #expect(!ayar.etkin)
    }

    @Test("BAKKAL_SAYFA: yalnız bilinen sayfalar", arguments: [
        "magaza", "yuklu", "guncellemeler", "gorevler", "ayarlar", "hakkinda",
    ])
    func sayfa(ad: String) {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_SAYFA": ad], kancaIzni: true)
        #expect(ayar.sayfa == ad)
        #expect(ayar.etkin)
    }

    @Test("BAKKAL_SAYFA: bilinmeyen değer yok sayılır", arguments: [
        "", "Magaza", "magaza ", "kesfet", "taps",
    ])
    func sayfaReddi(deger: String) {
        #expect(DenemeAyari.ortamdan(["BAKKAL_SAYFA": deger], kancaIzni: true).sayfa == nil)
    }

    @Test("BAKKAL_EYLEM: tür ve Keceli tam adı", arguments: [
        ("kur:ornek", "kur", "keceli/magaza/ornek"),
        ("bilgi:ornek", "bilgi", "keceli/magaza/ornek"),
        ("guncelle:ornek", "guncelle", "keceli/magaza/ornek"),
        ("kaldir:foo@2", "kaldir", "keceli/magaza/foo@2"),
        ("kur:collabora-office", "kur", "keceli/magaza/collabora-office"),
    ])
    func eylem(deger: String, tur: String, tamAd: String) throws {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_EYLEM": deger], kancaIzni: true)
        #expect(ayar.eylem == deger)
        let hedef = try #require(ayar.eylemHedefi)
        #expect(hedef.tur == tur)
        #expect(hedef.tamAd == tamAd)
        #expect(ayar.etkin)
    }

    @Test("BAKKAL_EYLEM: token keceliMi'den geçmezse ya da tür bilinmiyorsa yok sayılır", arguments: [
        "", "ornek", "kur:", "kur", ":ornek", "sil:ornek", "KUR:ornek", "guven:ornek", "Guven",
        "kur:../x", "kur:Ornek", "kur:a b", "kur:-x", "kur:a/b",
        "kur:keceli/magaza/ornek", "kur:baska/dukkan/ornek", "kur:ornek:fazla",
    ])
    func eylemReddi(deger: String) {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_EYLEM": deger], kancaIzni: true)
        #expect(ayar.eylem == nil)
        #expect(ayar.eylemHedefi == nil)
    }

    @Test("BAKKAL_TANI: yalnız 1 açar", arguments: [
        ("1", true), ("0", false), ("", false), ("evet", false), ("true", false),
    ])
    func tani(deger: String, beklenen: Bool) {
        #expect(DenemeAyari.ortamdan(["BAKKAL_TANI": deger], kancaIzni: true).tani == beklenen)
    }

    @Test("BAKKAL_BREW_ADAYLARI: iki nokta ile ayrık yollar", arguments: [
        ("/yok", ["/yok"]),
        ("/opt/homebrew/bin/brew:/usr/local/bin/brew", ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]),
        ("::/x/brew:", ["/x/brew"]),
        ("", []),
    ])
    func brewAdaylari(deger: String, beklenen: [String]) {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_BREW_ADAYLARI": deger], kancaIzni: true)
        #expect(ayar.brewAdaylari == beklenen)
        #expect(ayar.etkin)
    }

    @Test("BAKKAL_BREW_ADAYLARI verilmezse nil (olağan algılama)")
    func brewAdaylariYok() {
        #expect(DenemeAyari.ortamdan(["BAKKAL_TANI": "1"], kancaIzni: true).brewAdaylari == nil)
    }

    @Test("hepsi birlikte")
    func hepsi() {
        let ayar = DenemeAyari.ortamdan([
            "BAKKAL_SAYFA": "guncellemeler",
            "BAKKAL_EYLEM": "guncelle:ornek",
            "BAKKAL_TANI": "1",
            "BAKKAL_BREW_ADAYLARI": "/a/brew",
        ], kancaIzni: true)
        #expect(ayar == DenemeAyari(sayfa: "guncellemeler", eylem: "guncelle:ornek",
                                    tani: true, brewAdaylari: ["/a/brew"], kancalarAcik: true))
    }

    // MARK: - Kancalar yalnız root sahipli işaretle (inceleme M9)

    @Test("işaret yoksa BAKKAL_EYLEM ve BAKKAL_BREW_ADAYLARI yok sayılır; TANI ve SAYFA serbest")
    func isaretsiz() {
        let ayar = DenemeAyari.ortamdan([
            "BAKKAL_SAYFA": "yuklu",
            "BAKKAL_EYLEM": "kur:ornek",
            "BAKKAL_TANI": "1",
            "BAKKAL_BREW_ADAYLARI": "/yok",
        ], kancaIzni: false)
        #expect(ayar == DenemeAyari(sayfa: "yuklu", eylem: nil, tani: true, brewAdaylari: nil,
                                    kancalarAcik: false))
        #expect(ayar.eylemHedefi == nil)
        #expect(!ayar.guvenEylemi)
    }

    @Test("BAKKAL_EYLEM=guven: adsız güven eylemi")
    func guven() {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_EYLEM": "guven"], kancaIzni: true)
        #expect(ayar.eylem == "guven")
        #expect(ayar.guvenEylemi)
        #expect(ayar.eylemHedefi == nil)
        #expect(ayar.etkin)
        #expect(DenemeAyari.ortamdan(["BAKKAL_EYLEM": "guven"], kancaIzni: false).eylem == nil)
    }

    // MARK: - Kendini güncelleme sonrası yeniden başlatma (cask uçtan uca)

    @Test("BAKKAL_YENIDEN_BASLAT: 0…120 saniye bekleme", arguments: [
        ("0", 0), ("8", 8), ("120", 120),
    ])
    func yenidenBaslat(deger: String, beklenen: Int) {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_YENIDEN_BASLAT": deger], kancaIzni: true)
        #expect(ayar.yenidenBaslatGecikmesi == beklenen)
        #expect(ayar.etkin)
    }

    @Test("BAKKAL_YENIDEN_BASLAT: geçersiz değer yok sayılır", arguments: [
        "", "x", "-1", "121", "3.5", " 8", "8s",
    ])
    func yenidenBaslatGecersiz(deger: String) {
        #expect(DenemeAyari.ortamdan(["BAKKAL_YENIDEN_BASLAT": deger], kancaIzni: true).yenidenBaslatGecikmesi == nil)
    }

    @Test("BAKKAL_YENIDEN_BASLAT: işaretsiz yok sayılır (davranışı değiştiren kanca)")
    func yenidenBaslatIsaretsiz() {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_YENIDEN_BASLAT": "8"], kancaIzni: false)
        #expect(ayar.yenidenBaslatGecikmesi == nil)
        #expect(!ayar.etkin)
    }

    @Test("BAKKAL_YENIDEN_BASLAT verilmezse nil")
    func yenidenBaslatYok() {
        #expect(DenemeAyari.ortamdan(["BAKKAL_EYLEM": "guncelle:bakkal"], kancaIzni: true).yenidenBaslatGecikmesi == nil)
    }

    @Test("işaret: root sahipli, başkasınca yazılamayan düzenli dosya, root sahipli dizinde")
    func isaretGecerli() {
        let dosya = DosyaOzelligi(sahip: 0, izinler: 0o644, tur: .dosya)
        let dizin = DosyaOzelligi(sahip: 0, izinler: 0o755, tur: .dizin)
        #expect(DenemeAyari.isaretGuvenilir(dosya: dosya, dizin: dizin))
        #expect(DenemeAyari.isaretGuvenilir(dosya: DosyaOzelligi(sahip: 0, izinler: 0o400, tur: .dosya),
                                            dizin: dizin))
    }

    @Test("işaret reddedilir", arguments: [
        (DosyaOzelligi(sahip: 501, izinler: 0o644, tur: .dosya), DosyaOzelligi(sahip: 0, izinler: 0o755, tur: .dizin)),
        (DosyaOzelligi(sahip: 0, izinler: 0o666, tur: .dosya), DosyaOzelligi(sahip: 0, izinler: 0o755, tur: .dizin)),
        (DosyaOzelligi(sahip: 0, izinler: 0o664, tur: .dosya), DosyaOzelligi(sahip: 0, izinler: 0o755, tur: .dizin)),
        (DosyaOzelligi(sahip: 0, izinler: 0o644, tur: .diger), DosyaOzelligi(sahip: 0, izinler: 0o755, tur: .dizin)),
        (DosyaOzelligi(sahip: 0, izinler: 0o644, tur: .dizin), DosyaOzelligi(sahip: 0, izinler: 0o755, tur: .dizin)),
        (DosyaOzelligi(sahip: 0, izinler: 0o644, tur: .dosya), DosyaOzelligi(sahip: 501, izinler: 0o755, tur: .dizin)),
        (DosyaOzelligi(sahip: 0, izinler: 0o644, tur: .dosya), DosyaOzelligi(sahip: 0, izinler: 0o775, tur: .dizin)),
        (DosyaOzelligi(sahip: 0, izinler: 0o644, tur: .dosya), DosyaOzelligi(sahip: 0, izinler: 0o1777, tur: .dizin)),
        (DosyaOzelligi(sahip: 0, izinler: 0o644, tur: .dosya), DosyaOzelligi(sahip: 0, izinler: 0o755, tur: .dosya)),
    ])
    func isaretReddi(dosya: DosyaOzelligi, dizin: DosyaOzelligi) {
        #expect(!DenemeAyari.isaretGuvenilir(dosya: dosya, dizin: dizin))
    }

    @Test("işaret ya da dizini yoksa reddedilir")
    func isaretYok() {
        let dizin = DosyaOzelligi(sahip: 0, izinler: 0o755, tur: .dizin)
        #expect(!DenemeAyari.isaretGuvenilir(dosya: nil, dizin: dizin))
        #expect(!DenemeAyari.isaretGuvenilir(dosya: DosyaOzelligi(sahip: 0, izinler: 0o644, tur: .dosya), dizin: nil))
    }

    @Test("işaret yolu sabit, kullanıcı dizini ve Homebrew öneki dışında")
    func isaretYolu() {
        #expect(DenemeAyari.isaretYolu == "/Library/Application Support/Bakkal/duman-testi-izni")
    }
}
