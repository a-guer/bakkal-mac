import Testing
@testable import BakkalCekirdek

@Suite("İskelet")
struct IskeletTests {
    @Test("Keceli Mağaza tap adı ve tam ad öneki")
    func sabitler() {
        #expect(KeceliMagaza.tap == "keceli/magaza")
        #expect(KeceliMagaza.onek == "keceli/magaza/")
        #expect(KeceliMagaza.onek == KeceliMagaza.tap + "/")
    }
}
