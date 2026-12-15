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

    // MARK: - git seçimi (inceleme M3): Komut Satırı Araçları penceresini açmadan

    @Test("Homebrew'un kendi git'i önce gelir")
    func gitBrew() {
        let git = TapTazele.gitSec(brewOneki: "/opt/homebrew", xcodeSelectCiktisi: "/Library/Developer/CommandLineTools\n",
                                   varMi: { _ in true })
        #expect(git == "/opt/homebrew/bin/git")
    }

    @Test("brew'un git'i yoksa: xcode-select dizini seçili ve içinde git varsa /usr/bin/git", arguments: [
        "/Library/Developer/CommandLineTools\n",
        "/Applications/Xcode.app/Contents/Developer",
    ])
    func gitSistem(cikti: String) {
        let dizin = cikti.trimmingCharacters(in: .whitespacesAndNewlines)
        let git = TapTazele.gitSec(brewOneki: "/usr/local", xcodeSelectCiktisi: cikti,
                                   varMi: { $0 == dizin + "/usr/bin/git" })
        #expect(git == "/usr/bin/git")
    }

    @Test("git yok: xcode-select başarısız, boş, göreli ya da dizinde git yok → nil (shim çağrılmaz)", arguments: [
        nil, "", "\n", "CommandLineTools", "/Library/Developer/CommandLineTools",
    ] as [String?])
    func gitYok(cikti: String?) {
        let git = TapTazele.gitSec(brewOneki: "/usr/local", xcodeSelectCiktisi: cikti,
                                   varMi: { $0 == "/usr/bin/git" })
        #expect(git == nil)
    }

    @Test("brew öneki sondaki / ile de olur")
    func gitBrewEgik() {
        #expect(TapTazele.gitSec(brewOneki: "/usr/local/", xcodeSelectCiktisi: nil,
                                 varMi: { $0 == "/usr/local/bin/git" }) == "/usr/local/bin/git")
    }

    @Test("xcode-select -p komutu")
    func xcodeSelect() {
        #expect(TapTazele.xcodeSelect == "/usr/bin/xcode-select")
        #expect(TapTazele.xcodeSelectArgumanlari == ["-p"])
    }

    // MARK: - Tazeleme hatalarının ayrımı (inceleme M4)

    @Test("ulaşılamadı", arguments: [
        "fatal: unable to access 'http://192.168.64.7:18765/homebrew-magaza.git/': Failed to connect to 192.168.64.7 port 18765 after 0 ms: Couldn't connect to server",
        "fatal: unable to access 'http://magaza/homebrew-magaza.git/': Could not resolve host: magaza",
        "fatal: unable to access 'http://x/homebrew-magaza.git/': Connection timed out after 300001 milliseconds",
        "fatal: unable to access 'http://x/': The requested URL returned error: 502",
        "error: RPC failed; curl 7 Failed to connect",
        "fatal: repository 'http://x/homebrew-magaza.git/' not found",
    ])
    func ulasilamadi(cikti: String) {
        #expect(TazelemeHatasi.sinifla(gitCiktisi: cikti) == .ulasilamadi)
    }

    @Test("yerel değişiklik ya da ayrışma", arguments: [
        "fatal: Not possible to fast-forward, aborting.",
        "hint: Diverging branches can't be fast-forwarded, you need to either:",
        "error: Your local changes to the following files would be overwritten by merge:\n\tCasks/ornek.rb",
        "error: The following untracked working tree files would be overwritten by merge:",
        "error: Pulling is not possible because you have unmerged files.",
        "fatal: You have not concluded your merge (MERGE_HEAD exists).",
        "fatal: refusing to merge unrelated histories",
    ])
    func yerelDegisiklik(cikti: String) {
        #expect(TazelemeHatasi.sinifla(gitCiktisi: cikti) == .yerelDegisiklik)
    }

    @Test("git yok (Komut Satırı Araçları)", arguments: [
        "xcrun: error: invalid active developer path (/Library/Developer/CommandLineTools), missing xcrun at: /Library/Developer/CommandLineTools/usr/bin/xcrun",
        "No developer tools were found, requesting install.",
    ])
    func gitYokCiktisi(cikti: String) {
        #expect(TazelemeHatasi.sinifla(gitCiktisi: cikti) == .gitYok)
    }

    @Test("bilinmeyen → diğer", arguments: [
        "", "fatal: Unable to create '/x/.git/index.lock': File exists.",
    ])
    func diger(cikti: String) {
        #expect(TazelemeHatasi.sinifla(gitCiktisi: cikti) == .diger)
    }

    @Test("her hatanın ayrı, boş olmayan Türkçe metni ve tanı adı var")
    func metinler() {
        let hepsi: [TazelemeHatasi] = [.ulasilamadi, .yerelDegisiklik, .gitYok, .izinsiz, .diger]
        #expect(Set(hepsi.map(\.aciklama)).count == hepsi.count)
        #expect(Set(hepsi.map(\.rawValue)).count == hepsi.count)
        #expect(hepsi.allSatisfy { !$0.aciklama.isEmpty })
        #expect(TazelemeHatasi.ulasilamadi.rawValue == "ulasilamadi")
        #expect(TazelemeHatasi.ulasilamadi.aciklama == "Mağazaya ulaşılamadı; liste bu Mac'teki kopyadan gösteriliyor.")
        #expect(TazelemeHatasi.gitYok.aciklama.contains("git"))
    }

    /// Arayüzde tek fiil: "Yenile" (araç çubuğu, menü, notlar).
    @Test("notlarda fiil yenile, tazele değil")
    func tekFiil() {
        let hepsi: [TazelemeHatasi] = [.ulasilamadi, .yerelDegisiklik, .gitYok, .izinsiz, .diger]
        #expect(hepsi.allSatisfy { !$0.aciklama.lowercased().contains("tazele") })
        #expect(TazelemeHatasi.diger.aciklama == "Mağaza yenilenemedi; liste bu Mac'teki kopyadan gösteriliyor.")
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
