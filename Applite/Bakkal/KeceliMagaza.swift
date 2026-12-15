// Bakkal'ın tek mağazası. Applite/Bakkal klasörü yalnız Foundation kullanır:
// hem uygulama hedefine hem de `swift test` ile sınanan BakkalCekirdek'e girer.

/// Keceli Mağaza tap'inin adları.
public enum KeceliMagaza {
    /// `brew tap` adı.
    public static let tap = "keceli/magaza"
    /// Bu tap'teki cask'ların tam adlarının öneki (`keceli/magaza/<ad>`).
    public static let onek = "keceli/magaza/"
    /// Hakkında'daki lisans notu (yukarı akış).
    public static let lisansNotu = "Applite (Milán Várady, MIT) üzerine kurulmuştur."
}

/// Hakkında'da gösterilen sürüm. Paket sürümü yukarı akışın üç parçasına Bakkal'ın sayacını ekler
/// (`1.4.2.1`); metinde `1.4.2-bakkal.1` yazılır. Başka biçimler olduğu gibi döner.
func gorunenSurum(_ paketSurumu: String) -> String {
    let parcalar = paketSurumu.split(separator: ".", omittingEmptySubsequences: false)
    guard parcalar.count == 4, parcalar.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) })
    else { return paketSurumu }
    return parcalar[0..<3].joined(separator: ".") + "-bakkal." + parcalar[3]
}
