import Testing
@testable import BakkalCekirdek

/// Yüklü sayfası: Bakkal'ın kendi kartı aramasızken listenin başında; alt başlıktaki sayı ekrandaki
/// kart sayısına eşit; Bakkal tek başınaysa tam sayfa boş durum yerine kartın altında kısa bir not.
@Suite("Yüklü sayfası")
struct YukluSayfasiTests {
    @Test("yalnız Bakkal: bir kart, satır içi not, tam sayfa boş durum yok")
    func yalnizBakkal() {
        let s = YukluSayfasi(digerleri: 0, eslesen: 0, aramaVar: false)
        #expect(s.bakkalKarti)
        #expect(s.kartSayisi == 1)
        #expect(s.ipucu)
        #expect(!s.sonucYok)
        #expect(s.tani == "yuklu: kart=1 bakkal=evet ipucu=evet tam-sayfa=yok")
    }

    @Test("Bakkal ve bir uygulama: iki kart, not yok")
    func ikiKart() {
        let s = YukluSayfasi(digerleri: 1, eslesen: 1, aramaVar: false)
        #expect(s.kartSayisi == 2)
        #expect(!s.ipucu)
        #expect(!s.sonucYok)
        #expect(s.tani == "yuklu: kart=2 bakkal=evet ipucu=hayir tam-sayfa=yok")
    }

    @Test("aramada Bakkal kartı yok; sayı eşleşenler")
    func arama() {
        let s = YukluSayfasi(digerleri: 3, eslesen: 2, aramaVar: true)
        #expect(!s.bakkalKarti)
        #expect(s.kartSayisi == 2)
        #expect(!s.ipucu)
        #expect(!s.sonucYok)
    }

    @Test("eşleşmeyen arama: tam sayfa 'Sonuç yok', kart yok")
    func sonucYok() {
        let s = YukluSayfasi(digerleri: 3, eslesen: 0, aramaVar: true)
        #expect(s.kartSayisi == 0)
        #expect(s.sonucYok)
        #expect(!s.ipucu)
        #expect(s.tani == "yuklu: kart=0 bakkal=hayir ipucu=hayir tam-sayfa=sonuc-yok")
    }

    @Test("ızgara tanısı ekrandaki kartları sayar")
    func izgara() {
        #expect(YukluSayfasi.izgaraTanisi(bakkalKarti: true, digerKart: 1) == "izgara: yuklu kart=2")
        #expect(YukluSayfasi.izgaraTanisi(bakkalKarti: false, digerKart: 0) == "izgara: yuklu kart=0")
    }
}
