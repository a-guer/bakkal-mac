import Foundation
import Testing
@testable import BakkalCekirdek

/// Hakkında'daki sürüm: paket sürümü `1.4.2.<n>` → `1.4.2-bakkal.<n>`.
@Suite("Görünen sürüm")
struct SurumTests {
    @Test("dört parçalı paket sürümü", arguments: [
        ("1.4.2.1", "1.4.2-bakkal.1"),
        ("1.4.2.12", "1.4.2-bakkal.12"),
        ("2.0.0.3", "2.0.0-bakkal.3"),
    ])
    func donusum(paket: String, gorunen: String) {
        #expect(gorunenSurum(paket) == gorunen)
    }

    @Test("başka biçimler olduğu gibi kalır", arguments: ["1.4.2", "", "1.4.2.x", "1.4.2.1.5", "a.b.c.d"])
    func oldugu(paket: String) {
        #expect(gorunenSurum(paket) == paket)
    }

    @Test("Applite lisans notu")
    func lisans() {
        #expect(KeceliMagaza.lisansNotu == "Applite (Milán Várady, MIT) üzerine kurulmuştur.")
    }
}
