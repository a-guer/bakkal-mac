import Foundation
import Testing
@testable import BakkalCekirdek

/// Tap kurulu değilken `brew install --cask keceli/magaza/x`, Homebrew'a
/// `github.com/keceli/homebrew-magaza`'yı kendiliğinden tap'letir (üçüncü kişi
/// deposu). Bakkal adı geçen her brew komutundan önce bu izni denetler.
@Suite("Komut izni")
struct KomutIzniTests {
    @Test("tap kurulu ve remote mağaza adresi → izinli", arguments: [
        "http://10.0.0.5:8800/homebrew-magaza.git",
        "https://ornek.test/a/homebrew-magaza",
        "http://ali:gizli@10.0.0.5:8800/homebrew-magaza.git",
    ])
    func izinli(remote: String) {
        #expect(komutIzinli(TapDurumu(kurulu: true, remote: remote, guvenilir: nil)))
        #expect(komutIzinli(TapDurumu(kurulu: true, remote: remote, guvenilir: false)))
    }

    @Test("tap kurulu değil → izin yok (brew kendiliğinden GitHub'dan tap'lerdi)")
    func kuruluDegil() {
        #expect(!komutIzinli(.kuruluDegil))
        #expect(!komutIzinli(TapDurumu(kurulu: false,
                                       remote: "http://10.0.0.5:8800/homebrew-magaza.git",
                                       guvenilir: true)))
    }

    @Test("remote yok → izin yok")
    func remoteYok() {
        #expect(!komutIzinli(TapDurumu(kurulu: true, remote: nil, guvenilir: true)))
    }

    @Test("GitHub https remote'u → izin yok", arguments: [
        "https://github.com/keceli/homebrew-magaza",
        "https://github.com/keceli/homebrew-magaza.git",
    ])
    func github(remote: String) {
        #expect(!komutIzinli(TapDurumu(kurulu: true, remote: remote, guvenilir: true)))
    }

    @Test("ssh remote'u → izin yok", arguments: [
        "ssh://git@10.0.0.5/homebrew-magaza.git",
        "git@10.0.0.5:homebrew-magaza.git",
    ])
    func ssh(remote: String) {
        #expect(!komutIzinli(TapDurumu(kurulu: true, remote: remote, guvenilir: true)))
    }

    @Test("örnek tap-info çıktısı → izinli; kurulu-değil çıktısı → izin yok")
    func ornekCikti() throws {
        #expect(komutIzinli(TapDurumu.coz(try ornekVeri("tap-info-kurulu"))))
        #expect(!komutIzinli(TapDurumu.coz(try ornekVeri("tap-info-kurulu-degil"))))
    }

    @Test("kök yalnız izinli tap'te, kimlik bilgisiz")
    func kok() throws {
        let izinli = TapDurumu(kurulu: true, remote: "http://ali:gizli@10.0.0.5:8800/homebrew-magaza.git", guvenilir: nil)
        #expect(izinli.kok == URL(string: "http://10.0.0.5:8800"))
        #expect(TapDurumu.kuruluDegil.kok == nil)
        #expect(TapDurumu(kurulu: true, remote: "https://github.com/keceli/homebrew-magaza", guvenilir: true).kok == nil)
        #expect(TapDurumu(kurulu: false, remote: "http://10.0.0.5:8800/homebrew-magaza.git", guvenilir: nil).kok == nil)
        #expect(TapDurumu.coz(try ornekVeri("tap-info-kurulu")).kok == URL(string: "http://10.0.0.5:8800"))
    }
}
