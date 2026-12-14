import Foundation
import Testing

/// `Veri/` altındaki örnek brew çıktısını okur.
func ornekVeri(_ ad: String) throws -> Data {
    let url = try #require(
        Bundle.module.url(forResource: ad, withExtension: "json", subdirectory: "Veri"),
        "örnek veri yok: Veri/\(ad).json"
    )
    return try Data(contentsOf: url)
}
