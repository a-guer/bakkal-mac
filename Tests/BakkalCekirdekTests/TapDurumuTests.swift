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
        #expect(durum.guvenilir == nil) // Task 3'e kadar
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
}
