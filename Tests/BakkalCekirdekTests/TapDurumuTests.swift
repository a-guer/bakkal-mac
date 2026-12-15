import Foundation
import Testing
@testable import BakkalCekirdek

@Suite("Tap durumu")
struct TapDurumuTests {
    @Test("kurulu tap: remote dolu")
    func kurulu() throws {
        let durum = TapDurumu.coz(try ornekVeri("tap-info-kurulu"))
        #expect(durum.kurulu)
        #expect(durum.remote == "http://10.0.0.5:8800/homebrew-magaza.git")
        #expect(durum.guvenilir == true) // örnek veride "trusted": true
    }

    /// `trusted` = `Homebrew::Trust.trusted_tap?` (`Tap#to_hash`); CI keşfinde (Homebrew 7.0.20)
    /// `brew trust --tap` öncesi false, sonrası true.
    @Test("trusted alanı → guvenilir", arguments: [
        ("true", true as Bool?),
        ("false", false as Bool?),
    ])
    func guven(deger: String, beklenen: Bool?) {
        let json = """
        [{"name": "keceli/magaza", "installed": true, "trusted": \(deger),
          "remote": "http://10.0.0.5:8800/homebrew-magaza.git"}]
        """
        let durum = TapDurumu.coz(Data(json.utf8))
        #expect(durum.kurulu)
        #expect(durum.guvenilir == beklenen)
    }

    @Test("trusted alanı yok (eski Homebrew) → guvenilir nil")
    func guvenYok() {
        let json = """
        [{"name": "keceli/magaza", "installed": true,
          "remote": "http://10.0.0.5:8800/homebrew-magaza.git"}]
        """
        let durum = TapDurumu.coz(Data(json.utf8))
        #expect(durum.kurulu)
        #expect(durum.remote == "http://10.0.0.5:8800/homebrew-magaza.git")
        #expect(durum.guvenilir == nil)
    }

    @Test("[] → kurulu değil")
    func bosDizi() {
        let durum = TapDurumu.coz(Data("[]".utf8))
        #expect(!durum.kurulu)
        #expect(durum.remote == nil)
        #expect(durum.guvenilir == nil)
    }

    @Test("installed: false girdisi → kurulu değil")
    func kuruluDegil() throws {
        let durum = TapDurumu.coz(try ornekVeri("tap-info-kurulu-degil"))
        #expect(!durum.kurulu)
        #expect(durum.remote == nil)
    }

    @Test("bozuk ya da boş çıktı → kurulu değil", arguments: [
        "Error: Invalid tap name",
        "",
        "{\"name\": \"keceli/magaza\", \"installed\": true}",
        "[{\"name\": \"baska/dukkan\", \"installed\": true, \"remote\": \"http://h/homebrew-dukkan.git\"}]",
    ])
    func bozuk(metin: String) {
        let durum = TapDurumu.coz(Data(metin.utf8))
        #expect(!durum.kurulu)
        #expect(durum.remote == nil)
    }

    // MARK: - Okunamayan tap-info "tanımlı değil" değildir (Task 3 incelemesi)

    @Test("komut çıktısı yok ya da JSON yok/bozuk → okunamadı", arguments: [
        nil, "", "Error: Another active Homebrew process is already in progress.", "[{bozuk", "{\"a\": 1}",
    ] as [String?])
    func okunamadi(cikti: String?) {
        #expect(TapDurumu.oku(brewCiktisi: cikti) == .okunamadi)
    }

    @Test("geçerli JSON → okundu (kurulu değil de bir okumadır)")
    func okundu() {
        #expect(TapDurumu.oku(brewCiktisi: "[]") == .okundu(.kuruluDegil))
        #expect(TapDurumu.oku(brewCiktisi: """
            Warning: bir uyarı
            [{"name": "keceli/magaza", "installed": false}]
            """) == .okundu(.kuruluDegil))
        let kurulu = TapDurumu.oku(brewCiktisi: """
            [{"name": "keceli/magaza", "installed": true, "trusted": false,
              "remote": "http://10.0.0.5:8800/homebrew-magaza.git"}]
            """)
        #expect(kurulu == .okundu(TapDurumu(kurulu: true, remote: "http://10.0.0.5:8800/homebrew-magaza.git",
                                            guvenilir: false)))
    }
}
