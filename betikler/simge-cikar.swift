// Derlenmiş .app'in simgesini PNG olarak yazar (CI'da göz denetimi için):
//   swift betikler/simge-cikar.swift <Bakkal.app> <çıktı.png> [boyut]
// Simge, paketin Assets.car'ından adıyla (CFBundleIconName) okunur; LaunchServices ya da simge
// servisi kullanılmaz (koşucuda yanıt vermeyebiliyor). Bulunamazsa çıkış 1.
import AppKit

let argumanlar = CommandLine.arguments
guard argumanlar.count >= 3, let paket = Bundle(url: URL(fileURLWithPath: argumanlar[1])) else {
    FileHandle.standardError.write("kullanım: simge-cikar.swift <app> <png> [boyut]\n".data(using: .utf8)!)
    exit(2)
}
let boyut = argumanlar.count > 3 ? Int(argumanlar[3]) ?? 1024 : 1024
let ad = paket.object(forInfoDictionaryKey: "CFBundleIconName") as? String ?? "AppIcon"
guard let simge = paket.image(forResource: ad) else {
    FileHandle.standardError.write("Assets.car'da \(ad) bulunamadı\n".data(using: .utf8)!)
    exit(1)
}
print("\(ad): temsiller \(simge.representations.map { "\(Int($0.pixelsWide))x\(Int($0.pixelsHigh))" })")
guard let bit = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: boyut, pixelsHigh: boyut, bitsPerSample: 8,
                                 samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
bit.size = NSSize(width: boyut, height: boyut)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bit)
simge.draw(in: NSRect(x: 0, y: 0, width: boyut, height: boyut))
NSGraphicsContext.restoreGraphicsState()
guard let png = bit.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: argumanlar[2]))
print("yazıldı: \(argumanlar[2]) (\(boyut) px)")
