import Foundation
import Testing
@testable import BakkalCekirdek

/// Duman testi ayarları: yalnız `BAKKAL_*` ortam değişkenleri verildiğinde etkilidir.
@Suite("Deneme ayarı")
struct DenemeTests {
    @Test("boş ortam → hiçbir ayar etkin değil")
    func bos() {
        let ayar = DenemeAyari.ortamdan([:])
        #expect(ayar == DenemeAyari(sayfa: nil, eylem: nil, tani: false, brewAdaylari: nil))
        #expect(!ayar.etkin)
        #expect(ayar.eylemHedefi == nil)
    }

    @Test("ilgisiz değişkenler yok sayılır")
    func ilgisiz() {
        let ayar = DenemeAyari.ortamdan(["HOME": "/Users/x", "PATH": "/usr/bin", "BAKKAL": "1"])
        #expect(!ayar.etkin)
    }

    @Test("BAKKAL_SAYFA: yalnız bilinen sayfalar", arguments: [
        "magaza", "yuklu", "guncellemeler", "gorevler", "ayarlar", "hakkinda",
    ])
    func sayfa(ad: String) {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_SAYFA": ad])
        #expect(ayar.sayfa == ad)
        #expect(ayar.etkin)
    }

    @Test("BAKKAL_SAYFA: bilinmeyen değer yok sayılır", arguments: [
        "", "Magaza", "magaza ", "kesfet", "taps",
    ])
    func sayfaReddi(deger: String) {
        #expect(DenemeAyari.ortamdan(["BAKKAL_SAYFA": deger]).sayfa == nil)
    }

    @Test("BAKKAL_EYLEM: tür ve Keceli tam adı", arguments: [
        ("kur:ornek", "kur", "keceli/magaza/ornek"),
        ("guncelle:ornek", "guncelle", "keceli/magaza/ornek"),
        ("kaldir:foo@2", "kaldir", "keceli/magaza/foo@2"),
        ("kur:collabora-office", "kur", "keceli/magaza/collabora-office"),
    ])
    func eylem(deger: String, tur: String, tamAd: String) throws {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_EYLEM": deger])
        #expect(ayar.eylem == deger)
        let hedef = try #require(ayar.eylemHedefi)
        #expect(hedef.tur == tur)
        #expect(hedef.tamAd == tamAd)
        #expect(ayar.etkin)
    }

    @Test("BAKKAL_EYLEM: token keceliMi'den geçmezse ya da tür bilinmiyorsa yok sayılır", arguments: [
        "", "ornek", "kur:", "kur", ":ornek", "sil:ornek", "KUR:ornek",
        "kur:../x", "kur:Ornek", "kur:a b", "kur:-x", "kur:a/b",
        "kur:keceli/magaza/ornek", "kur:baska/dukkan/ornek", "kur:ornek:fazla",
    ])
    func eylemReddi(deger: String) {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_EYLEM": deger])
        #expect(ayar.eylem == nil)
        #expect(ayar.eylemHedefi == nil)
    }

    @Test("BAKKAL_TANI: yalnız 1 açar", arguments: [
        ("1", true), ("0", false), ("", false), ("evet", false), ("true", false),
    ])
    func tani(deger: String, beklenen: Bool) {
        #expect(DenemeAyari.ortamdan(["BAKKAL_TANI": deger]).tani == beklenen)
    }

    @Test("BAKKAL_BREW_ADAYLARI: iki nokta ile ayrık yollar", arguments: [
        ("/yok", ["/yok"]),
        ("/opt/homebrew/bin/brew:/usr/local/bin/brew", ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]),
        ("::/x/brew:", ["/x/brew"]),
        ("", []),
    ])
    func brewAdaylari(deger: String, beklenen: [String]) {
        let ayar = DenemeAyari.ortamdan(["BAKKAL_BREW_ADAYLARI": deger])
        #expect(ayar.brewAdaylari == beklenen)
        #expect(ayar.etkin)
    }

    @Test("BAKKAL_BREW_ADAYLARI verilmezse nil (olağan algılama)")
    func brewAdaylariYok() {
        #expect(DenemeAyari.ortamdan(["BAKKAL_TANI": "1"]).brewAdaylari == nil)
    }

    @Test("hepsi birlikte")
    func hepsi() {
        let ayar = DenemeAyari.ortamdan([
            "BAKKAL_SAYFA": "guncellemeler",
            "BAKKAL_EYLEM": "guncelle:ornek",
            "BAKKAL_TANI": "1",
            "BAKKAL_BREW_ADAYLARI": "/a/brew",
        ])
        #expect(ayar == DenemeAyari(sayfa: "guncellemeler", eylem: "guncelle:ornek",
                                    tani: true, brewAdaylari: ["/a/brew"]))
    }
}
