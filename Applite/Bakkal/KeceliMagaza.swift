// Bakkal'ın tek mağazası. Applite/Bakkal klasörü yalnız Foundation kullanır:
// hem uygulama hedefine hem de `swift test` ile sınanan BakkalCekirdek'e girer.

/// Keceli Mağaza tap'inin adları.
public enum KeceliMagaza {
    /// `brew tap` adı.
    public static let tap = "keceli/magaza"
    /// Bu tap'teki cask'ların tam adlarının öneki (`keceli/magaza/<ad>`).
    public static let onek = "keceli/magaza/"
}
