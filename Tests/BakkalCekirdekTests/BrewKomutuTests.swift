import Testing
@testable import BakkalCekirdek

@Suite("Keceli adı")
struct KeceliAdiTests {
    @Test("kabul", arguments: [
        "keceli/magaza/plaatje",
        "keceli/magaza/collabora-office",
        "keceli/magaza/foo@2",
    ])
    func kabul(ad: String) {
        #expect(keceliMi(ad))
    }

    @Test("ret", arguments: [
        "homebrew/cask/firefox",
        "keceli/magaza/",
        "keceli/magaza/../x",
        "keceli/magaza/x y",
        "keceli/magaza/-x",
        "KECELI/magaza/x",
        "keceli/magaza/a/b",
        "baska/dukkan/ornek",
        // ek: bayrak gibi görünen, çıplak, Unicode ve satır sonlu adlar
        "--appdir=/tmp",
        "plaatje",
        "keceli/magaza/plaatj\u{E9}",
        "keceli/magaza/x\n",
        "keceli/magaza/a..b",
    ])
    func ret(ad: String) {
        #expect(!keceliMi(ad))
    }

    @Test("kendisi yalnız keceli/magaza/bakkal")
    func kendisi() {
        #expect(kendisiMi("keceli/magaza/bakkal"))
        #expect(!kendisiMi("homebrew/cask/bakkal"))
        #expect(!kendisiMi("bakkal"))
        #expect(!kendisiMi("keceli/magaza/plaatje"))
    }
}

@Suite("Brew komutu")
struct BrewKomutuTests {
    @Test("kur: yukarı akış gibi --force")
    func kur() throws {
        #expect(try BrewKomutu.kur(["keceli/magaza/plaatje"])
                == ["install", "--cask", "keceli/magaza/plaatje", "--force"])
        #expect(try BrewKomutu.kur(["keceli/magaza/a", "keceli/magaza/b"])
                == ["install", "--cask", "keceli/magaza/a", "keceli/magaza/b", "--force"])
    }

    @Test("kur: tek bir Keceli dışı ad bütün komutu reddeder")
    func kurKeceliDisi() {
        #expect(throws: KomutHatasi.keceliDisi("homebrew/cask/b")) {
            try BrewKomutu.kur(["keceli/magaza/a", "homebrew/cask/b"])
        }
    }

    @Test("kur: boş liste")
    func kurBos() {
        #expect(throws: KomutHatasi.bos) { try BrewKomutu.kur([]) }
    }

    @Test("kaldır: --force, zap'ta --zap")
    func kaldir() throws {
        #expect(try BrewKomutu.kaldir("keceli/magaza/a", zap: true)
                == ["uninstall", "--cask", "keceli/magaza/a", "--force", "--zap"])
        #expect(try BrewKomutu.kaldir("keceli/magaza/a", zap: false)
                == ["uninstall", "--cask", "keceli/magaza/a", "--force"])
        #expect(throws: KomutHatasi.keceliDisi("homebrew/cask/a")) {
            try BrewKomutu.kaldir("homebrew/cask/a", zap: true)
        }
    }

    @Test("güncelle, yeniden kur, bilgi: yukarı akış sırası")
    func digerleri() throws {
        #expect(try BrewKomutu.guncelle(["keceli/magaza/a", "keceli/magaza/b"])
                == ["upgrade", "--cask", "keceli/magaza/a", "keceli/magaza/b"])
        #expect(try BrewKomutu.yenidenKur("keceli/magaza/a")
                == ["reinstall", "--cask", "keceli/magaza/a"])
        #expect(try BrewKomutu.bilgi("keceli/magaza/a")
                == ["info", "--json=v2", "--cask", "keceli/magaza/a"])
    }

    @Test("Keceli dışı ya da boş ad her komutta reddedilir")
    func hepsiReddeder() {
        #expect(throws: KomutHatasi.bos) { try BrewKomutu.guncelle([]) }
        #expect(throws: KomutHatasi.keceliDisi("firefox")) { try BrewKomutu.guncelle(["firefox"]) }
        #expect(throws: KomutHatasi.keceliDisi("--appdir=/tmp")) {
            try BrewKomutu.yenidenKur("--appdir=/tmp")
        }
        #expect(throws: KomutHatasi.keceliDisi("homebrew/cask/firefox")) {
            try BrewKomutu.bilgi("homebrew/cask/firefox")
        }
    }

    @Test("liste, güven")
    func sabitler() {
        #expect(BrewKomutu.liste() == ["list", "--cask", "--full-name"])
        // CI keşfi (Homebrew 7.0.20): `brew trust --help` → "--tap, --taps  Trust the named tap."
        #expect(BrewKomutu.guven() == ["trust", "--tap", "keceli/magaza"])
        #expect(BrewKomutu.tapBilgisi() == ["tap-info", "--json", "keceli/magaza"])
    }

    @Test("komut hatalarının açıklaması Türkçe ve boş değil")
    func hataAciklamasi() {
        let izinsiz = KomutHatasi.tapIzinsiz.localizedDescription
        #expect(izinsiz.contains("Keceli Mağaza"))
        #expect(izinsiz.contains("tanımlı"))
        #expect(KomutHatasi.keceliDisi("baska/dukkan/ornek").localizedDescription.contains("baska/dukkan/ornek"))
        #expect(KomutHatasi.keceliDisi("x").localizedDescription.contains("Keceli Mağaza"))
        #expect(!KomutHatasi.bos.localizedDescription.isEmpty)
        #expect(!KomutHatasi.bos.localizedDescription.contains("operation couldn"))
    }

    @Test("eskiler: --json=v2 ve yalnız Keceli adları")
    func eskiler() throws {
        #expect(try BrewKomutu.eskiler(kurulu: ["keceli/magaza/a", "keceli/magaza/b"])
                == ["outdated", "--cask", "--json=v2", "keceli/magaza/a", "keceli/magaza/b"])
        // Adsız `brew outdated --cask` bütün cask'ları listeler; bu yüzden boş liste reddedilir.
        #expect(throws: KomutHatasi.bos) { try BrewKomutu.eskiler(kurulu: []) }
        #expect(throws: KomutHatasi.keceliDisi("homebrew/cask/b")) {
            try BrewKomutu.eskiler(kurulu: ["keceli/magaza/a", "homebrew/cask/b"])
        }
    }
}
