import Foundation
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

@Suite("Eski cask'lar")
struct EskiCasklarTests {
    @Test("çıplak token yalnız kurulu Keceli tam adına eşlenir")
    func keceliEslenir() throws {
        let json = try ornekVeri("outdated-v2")
        let kurulu = ["keceli/magaza/plaatje", "keceli/magaza/collabora-office"]
        // firefox (homebrew/cask) ve ornek kurulu Keceli listesinde yok → atılır.
        #expect(eskiCasklar(json: json, kurulu: kurulu) == [
            EskiCask(tamAd: "keceli/magaza/plaatje", kurulu: "0.2.0", guncel: "0.3.0"),
        ])
    }

    @Test("homebrew/cask ile aynı adlı cask: yalnız Keceli kuruluysa Keceli tam adı")
    func ayniAd() throws {
        let json = try ornekVeri("outdated-v2")
        let kurulu = ["keceli/magaza/plaatje", "keceli/magaza/ornek"]
        #expect(eskiCasklar(json: json, kurulu: kurulu) == [
            EskiCask(tamAd: "keceli/magaza/plaatje", kurulu: "0.2.0", guncel: "0.3.0"),
            EskiCask(tamAd: "keceli/magaza/ornek", kurulu: "1.0", guncel: "1.1"),
        ])
    }

    @Test("kurulu listede olmayan girdi atılır")
    func kuruluDegil() throws {
        let json = try ornekVeri("outdated-v2")
        #expect(eskiCasklar(json: json, kurulu: ["keceli/magaza/collabora-office"]) == [])
    }

    @Test("boş kurulu listesi → []")
    func bosKurulu() throws {
        #expect(eskiCasklar(json: try ornekVeri("outdated-v2"), kurulu: []) == [])
    }

    @Test("kurulu listesindeki Keceli dışı adlar eşlemeye katılmaz")
    func keceliDisiKurulu() throws {
        let json = try ornekVeri("outdated-v2")
        #expect(eskiCasklar(json: json, kurulu: ["firefox", "homebrew/cask/firefox", "baska/dukkan/ornek"]) == [])
    }

    @Test("tam adlı girdi (brew ileride değişirse) yalnız kuruluysa döner")
    func tamAdliGirdi() {
        let json = Data("""
        {"formulae": [], "casks": [
          {"name": "keceli/magaza/plaatje", "installed_versions": ["0.2.0"], "current_version": "0.3.0", "pinned": false, "pinned_version": null},
          {"name": "homebrew/cask/firefox", "installed_versions": ["133.0"], "current_version": "134.0", "pinned": false, "pinned_version": null},
          {"name": "keceli/magaza/../x", "installed_versions": ["1"], "current_version": "2", "pinned": false, "pinned_version": null}
        ]}
        """.utf8)
        #expect(eskiCasklar(json: json, kurulu: ["keceli/magaza/plaatje", "keceli/magaza/../x"]) == [
            EskiCask(tamAd: "keceli/magaza/plaatje", kurulu: "0.2.0", guncel: "0.3.0"),
        ])
    }

    @Test("bozuk JSON → []", arguments: [
        "",
        "Error: Unknown command",
        "[]",
        "{\"casks\": [{\"name\": 1}]}",
    ])
    func bozuk(metin: String) {
        #expect(eskiCasklar(json: Data(metin.utf8), kurulu: ["keceli/magaza/plaatje"]) == [])
    }
}

@Suite("JSON kesiti")
struct JsonKesitiTests {
    @Test("öncesi ve sonrası uyarılı çıktıdan JSON gövdesi", arguments: [
        ("[{\"a\":1}]", "[{\"a\":1}]"),
        ("Warning: x\n[{\"a\":1}]\n", "[{\"a\":1}]"),
        ("Warning: y\n{\"casks\":[]}\nWarning: z", "{\"casks\":[]}"),
        ("  {\"formulae\":[],\"casks\":[{\"name\":\"a\"}]}  ", "{\"formulae\":[],\"casks\":[{\"name\":\"a\"}]}"),
    ])
    func kesit(metin: String, beklenen: String) throws {
        let veri = try #require(jsonKesiti(metin))
        #expect(String(decoding: veri, as: UTF8.self) == beklenen)
    }

    @Test("JSON yoksa nil", arguments: [
        "",
        "Error: No available tap keceli/magaza.",
        "]x[",
    ])
    func yok(metin: String) {
        #expect(jsonKesiti(metin) == nil)
    }
}

/// Keceli'de de bulunan bir token başka bir kaynaktan (resmî depo: çıplak ad; başka tap: tam ad)
/// kuruluysa Bakkal onu kurmayı önermez: `BrewKomutu.kur` `--force` ile öbürünün üstüne yazardı.
@Suite("Başka kaynaktan kurulu")
struct BaskaKaynaktanTests {
    @Test("çıplak ad ve başka tap → aynı token'ın Keceli tam adı")
    func eslenir() {
        let cikti = """
        firefox
        plaatje
        baska/dukkan/ornek
        keceli/magaza/okur
          homebrew/cask/inkpot\u{20}

        """
        #expect(baskaKaynaktanKurulular(listeCiktisi: cikti)
                == ["keceli/magaza/firefox", "keceli/magaza/plaatje", "keceli/magaza/ornek", "keceli/magaza/inkpot"])
    }

    @Test("Keceli'nin kendi kurulumları ve geçersiz adlar dahil edilmez")
    func keceliVeGecersiz() {
        let cikti = """
        keceli/magaza/plaatje
        Plaatje
        baska/dukkan/../x
        a/b/c/d
        baska/dukkan/
        """
        #expect(baskaKaynaktanKurulular(listeCiktisi: cikti) == [])
        #expect(baskaKaynaktanKurulular(listeCiktisi: "") == [])
    }

    @Test("aynı token hem Keceli'den hem başka yerden görünürse Keceli sayılır")
    func ikisiBirden() {
        #expect(baskaKaynaktanKurulular(listeCiktisi: "keceli/magaza/ornek\nbaska/dukkan/ornek") == [])
    }
}

@Suite("Başka kaynak reddi")
struct BaskaKaynakReddiTests {
    @Test("Türkçe, adı söyler, adres içermez")
    func metin() {
        let metin = KomutHatasi.baskaKaynaktan("Plaatje").localizedDescription
        #expect(metin == "Plaatje bu Mac'e başka bir kaynaktan kurulmuş. Bakkal onun üstüne yüklemez.")
    }
}
