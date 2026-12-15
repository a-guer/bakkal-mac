import Foundation
import Testing
@testable import BakkalCekirdek

/// İndirme boyutu yoklaması (Bilgi penceresi) yalnız mağaza köküne istek atar;
/// başka her adres istek yapılmadan reddedilir.
@Suite("Mağazadan mı")
struct MagazadanMiTests {
    let kok = URL(string: "http://10.0.0.5:8800")!

    @Test("aynı şema, sunucu ve kapı → mağazadan", arguments: [
        "http://10.0.0.5:8800/mac/ornek/Ornek-1.0.dmg",
        "http://10.0.0.5:8800/",
        "HTTP://10.0.0.5:8800/mac/x.dmg",
    ])
    func magazadan(adres: String) {
        #expect(magazadanMi(URL(string: adres)!, kok: kok))
    }

    @Test("başka sunucu, kapı, şema ya da kimlikli adres → değil", arguments: [
        "http://10.0.0.6:8800/mac/ornek/Ornek-1.0.dmg",
        "http://10.0.0.5:8801/mac/ornek/Ornek-1.0.dmg",
        "http://10.0.0.5/mac/ornek/Ornek-1.0.dmg",
        "https://10.0.0.5:8800/mac/ornek/Ornek-1.0.dmg",
        "https://github.com/keceli/x/releases/download/1.0/x.dmg",
        "http://ali:gizli@10.0.0.5:8800/mac/x.dmg",
        "file:///10.0.0.5:8800/mac/x.dmg",
        "http://10.0.0.5.ornek.test:8800/mac/x.dmg",
    ])
    func degil(adres: String) {
        #expect(!magazadanMi(URL(string: adres)!, kok: kok))
    }

    @Test("varsayılan kapı yazılı ya da yazısız aynıdır")
    func varsayilanKapi() {
        let kok80 = URL(string: "http://ornek.test")!
        #expect(magazadanMi(URL(string: "http://ornek.test:80/a.dmg")!, kok: kok80))
        let kok443 = URL(string: "https://ornek.test:443/a")!
        #expect(magazadanMi(URL(string: "https://ornek.test/a/b.dmg")!, kok: kok443))
        #expect(!magazadanMi(URL(string: "https://ornek.test/a/b.dmg")!, kok: kok80))
    }

    @Test("mağaza kökü yoksa (tap izinsiz) hiçbir adres mağazadan değil")
    func kokYok() {
        #expect(!magazadanMi(URL(string: "http://10.0.0.5:8800/mac/x.dmg")!, kok: nil))
    }
}
