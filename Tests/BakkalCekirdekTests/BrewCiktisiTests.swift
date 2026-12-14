import Testing
@testable import BakkalCekirdek

@Suite("Brew çıktısı")
struct BrewCiktisiTests {
    @Test("list --cask --full-name: yalnız Keceli satırları")
    func kurulular() {
        let cikti = """
        firefox
        keceli/magaza/plaatje
        baska/dukkan/ornek
        keceli/magaza/collabora-office
          keceli/magaza/bakkal\u{20}\u{20}

        keceli/magaza/../x
        """
        #expect(keceliKurulular(listeCiktisi: cikti)
                == ["keceli/magaza/plaatje", "keceli/magaza/collabora-office", "keceli/magaza/bakkal"])
        #expect(keceliKurulular(listeCiktisi: "") == [])
    }
}
