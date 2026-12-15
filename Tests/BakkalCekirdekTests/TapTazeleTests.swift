import Foundation
import Testing
@testable import BakkalCekirdek

/// Bakkal açılışta ve ⌘R'de yalnız `keceli/magaza` tap'ini tazeler
/// (`HOMEBREW_NO_AUTO_UPDATE` yüzünden brew bunu kendisi yapmaz).
@Suite("Tap tazeleme")
struct TapTazeleTests {
    let dizin = "/opt/homebrew/Library/Taps/keceli/homebrew-magaza"

    @Test("git pull --ff-only --quiet, yalnız tap dizininde")
    func argumanlar() {
        #expect(TapTazele.argumanlar(tapDizini: dizin)
                == ["-C", dizin, "pull", "--ff-only", "--quiet"])
    }

    @Test("değişti mi diye HEAD okunur")
    func surum() {
        #expect(TapTazele.surumArgumanlari(tapDizini: dizin) == ["-C", dizin, "rev-parse", "HEAD"])
    }

    @Test("tap dizini brew --repository keceli/magaza ile sorulur")
    func depoKomutu() {
        #expect(TapTazele.depoKomutu() == ["--repository", "keceli/magaza"])
    }

    @Test("git /usr/bin/git")
    func git() {
        #expect(TapTazele.git == "/usr/bin/git")
    }

    @Test("brew --repository çıktısından tap dizini", arguments: [
        ("/opt/homebrew/Library/Taps/keceli/homebrew-magaza\n",
         "/opt/homebrew/Library/Taps/keceli/homebrew-magaza"),
        ("/usr/local/Homebrew/Library/Taps/keceli/homebrew-magaza",
         "/usr/local/Homebrew/Library/Taps/keceli/homebrew-magaza"),
        ("Warning: bir şey\n/usr/local/Homebrew/Library/Taps/keceli/homebrew-magaza\n\n",
         "/usr/local/Homebrew/Library/Taps/keceli/homebrew-magaza"),
    ])
    func tapDizini(cikti: String, beklenen: String) {
        #expect(TapTazele.tapDizini(brewCiktisi: cikti) == beklenen)
    }

    @Test("başka tap, göreli yol, .. ya da boş çıktı reddedilir", arguments: [
        "",
        "\n",
        "/opt/homebrew/Library/Taps/baska/homebrew-dukkan",
        "Library/Taps/keceli/homebrew-magaza",
        "/opt/homebrew/Library/Taps/keceli/homebrew-magaza/..",
        "/x/../Library/Taps/keceli/homebrew-magaza",
        "/opt/homebrew/Library/Taps/keceli/homebrew-magaza-baska",
        "/opt/homebrew/Library/Taps/keceli/homebrew-magaza\n/opt/homebrew/Library/Taps/baska/homebrew-dukkan",
    ])
    func tapDizini(reddedilir cikti: String) {
        #expect(TapTazele.tapDizini(brewCiktisi: cikti) == nil)
    }
}
