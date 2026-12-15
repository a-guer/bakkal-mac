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
        "ssh://git@10.0.0.5/homebrew-magaza.git",
        "git@10.0.0.5:homebrew-magaza.git",
    ])
    func reddedilir(remote: String) {
        #expect(magazaKoku(tapRemote: remote) == nil)
    }

    @Test("remote'taki kullanıcı:parola köke taşınmaz", arguments: [
        ("http://ali:gizli@10.0.0.5:8800/homebrew-magaza.git", "http://10.0.0.5:8800"),
        ("https://ali@ornek.test/a/homebrew-magaza", "https://ornek.test/a"),
        ("https://ali:@ornek.test/homebrew-magaza.git", "https://ornek.test"),
    ])
    func kimlikAtilir(remote: String, beklenen: String) throws {
        let kok = try #require(magazaKoku(tapRemote: remote))
        #expect(kok == URL(string: beklenen))
        #expect(kok.user == nil)
        #expect(kok.password == nil)
        #expect(!kok.absoluteString.contains("@"))
    }

    @Test("GitHub remote'u mağaza değildir (brew'un kendiliğinden tap'lediği adres)", arguments: [
        "https://github.com/keceli/homebrew-magaza",
        "https://github.com/keceli/homebrew-magaza.git",
        "https://GitHub.com/keceli/homebrew-magaza",
        "http://www.github.com/keceli/homebrew-magaza.git",
        "https://ali:gizli@github.com/keceli/homebrew-magaza.git",
    ])
    func githubReddedilir(remote: String) {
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
