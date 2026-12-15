import Foundation
import Testing
@testable import BakkalCekirdek

/// Bakkal'ın veri yolları Applite'ınkiyle çakışmaz: `Application Support/Bakkal/`.
@Suite("Veri yolları")
struct VeriYoluTests {
    let destek = URL(fileURLWithPath: "/Users/deneme/Library/Application Support", isDirectory: true)

    @Test("veri klasörü Application Support/Bakkal")
    func klasor() {
        #expect(VeriYolu.klasorAdi == "Bakkal")
        #expect(VeriYolu.klasor(applicationSupport: destek).path == "/Users/deneme/Library/Application Support/Bakkal")
    }

    @Test("veritabanı ve parola simgesi Bakkal klasöründe")
    func dosyalar() {
        #expect(VeriYolu.veritabani(applicationSupport: destek).path
            == "/Users/deneme/Library/Application Support/Bakkal/casks.sqlite")
        #expect(VeriYolu.parolaSimgesi(applicationSupport: destek).path
            == "/Users/deneme/Library/Application Support/Bakkal/prompt-icon.png")
    }

    @Test("hiçbir yol Applite adını taşımaz")
    func applitesiz() {
        for url in [VeriYolu.klasor(applicationSupport: destek),
                    VeriYolu.veritabani(applicationSupport: destek),
                    VeriYolu.parolaSimgesi(applicationSupport: destek)] {
            #expect(!url.path.contains("Applite"))
        }
    }

    /// askpass.js (ayrı bir osascript süreci) simgenin yolunu kendisi hesaplar; aynı yolu okumalı.
    @Test("askpass.js aynı simge yolunu okur, metni Türkçe")
    func askpass() throws {
        let kok = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let betik = try String(contentsOf: kok.appending(path: "Applite/Resources/askpass.js"), encoding: .utf8)
        #expect(betik.contains("'/\(VeriYolu.klasorAdi)/\(VeriYolu.parolaSimgesiAdi)'"))
        #expect(!betik.contains("Applite"))
        #expect(betik.contains("yönetici"))
        #expect(betik.contains("cancelButton: 'Vazgeç'"))
    }
}

/// "Yeniden başlat": yeni kopya eski süreç çıktıktan sonra açılır (ayrık `sh`).
@Suite("Yeniden başlatma")
struct YenidenBaslatmaTests {
    @Test("sh, eski süreç bitene kadar bekler, sonra open -n")
    func komut() {
        let k = YenidenBaslatma.komut(pid: 4321, uygulama: "/Applications/Bakkal.app")
        #expect(k.yol == "/bin/sh")
        #expect(k.argumanlar.count == 5)
        #expect(k.argumanlar[0] == "-c")
        #expect(k.argumanlar[2] == "bakkal-yeniden-baslat")
        #expect(k.argumanlar[3] == "4321")
        #expect(k.argumanlar[4] == "/Applications/Bakkal.app")
        let betik = k.argumanlar[1]
        #expect(betik.contains("kill -0 \"$1\""))
        #expect(betik.contains("/usr/bin/open -n \"$2\""))
        // Bekleme sınırlı: süreç çıkmazsa (sonlandırma iptal edildi) ikinci kopya açılmaz.
        #expect(betik.contains("exit 0"))
    }

    @Test("yol betiğe gömülmez, ayrı argüman kalır", arguments: [
        "/Applications/Bakkal.app",
        "/Users/a b/Uygulamalar/Bakkal $(rm -rf ~).app",
        "/tmp/it's \"Bakkal\".app",
    ])
    func yolAyriKalir(yol: String) {
        let k = YenidenBaslatma.komut(pid: 1, uygulama: yol)
        #expect(k.argumanlar.last == yol)
        #expect(!k.argumanlar[1].contains(yol))
    }
}
