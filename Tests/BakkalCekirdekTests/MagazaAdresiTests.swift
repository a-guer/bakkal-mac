import Foundation
import Testing
@testable import BakkalCekirdek

@Suite("Mağaza adresi")
struct MagazaAdresiTests {
    @Test("tap remote'undan mağaza kökü", arguments: [
        ("http://10.0.0.5:8800/homebrew-magaza.git", "http://10.0.0.5:8800"),
        ("https://ornek.test/a/homebrew-magaza", "https://ornek.test/a"),
    ])
    func kok(remote: String, beklenen: String) {
        #expect(magazaKoku(tapRemote: remote) == URL(string: beklenen))
    }

    @Test("http/https olmayan ya da eki tutmayan remote reddedilir", arguments: [
        "file:///x/homebrew-magaza.git",
        "http://h/baska.git",
        "",
    ])
    func reddedilir(remote: String) {
        #expect(magazaKoku(tapRemote: remote) == nil)
    }

    @Test("simge adresi: <kök>/simgeler/mac/<token>.png")
    func simge() throws {
        let kok = try #require(magazaKoku(tapRemote: "http://10.0.0.5:8800/homebrew-magaza.git"))
        #expect(simgeAdresi(kok: kok, token: "plaatje").absoluteString
                == "http://10.0.0.5:8800/simgeler/mac/plaatje.png")

        let altKok = try #require(magazaKoku(tapRemote: "https://ornek.test/a/homebrew-magaza"))
        #expect(simgeAdresi(kok: altKok, token: "foo@2").absoluteString
                == "https://ornek.test/a/simgeler/mac/foo@2.png")
    }
}
