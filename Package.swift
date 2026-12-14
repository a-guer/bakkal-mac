// swift-tools-version: 6.0
// Bakkal çekirdeği: Applite/Bakkal klasörü yalnız Foundation'a dayanır.
// Uygulama hedefi aynı klasörü Xcode klasör eşitlemesiyle derler; bu paket
// onu `swift test` ile Linux'ta ve CI'de sınar.
import PackageDescription

let package = Package(
    name: "BakkalCekirdek",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "BakkalCekirdek", targets: ["BakkalCekirdek"]),
    ],
    targets: [
        .target(name: "BakkalCekirdek", path: "Applite/Bakkal"),
        .testTarget(
            name: "BakkalCekirdekTests",
            dependencies: ["BakkalCekirdek"],
            path: "Tests/BakkalCekirdekTests",
            // brew çıktısı örnekleri (biçimler Homebrew kaynağından; bkz. Veri/KAYNAK.txt).
            resources: [.copy("Veri")]
        ),
    ]
)
