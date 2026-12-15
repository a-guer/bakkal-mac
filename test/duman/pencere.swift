// Duman testi yardımcısı.
//   pencere <pid>        sürecin ekrandaki en büyük olağan (katman 0) penceresinin numarası
//                        (`screencapture -l<numara>` için); pencere yoksa çıkış 1.
//   pencere <pid> --on   aynı, ama en öndeki pencere (Ayarlar gibi sonradan açılanlar için).
//   pencere --liste      ekrandaki bütün pencereler, önden arkaya (teşhis).
//   pencere --ikon [yol] simge servisini yoklar: bir .app simgesi (varsayılan Hesap Makinesi)
//                        ister ve boyutunu yazar. Simge servisi (iconservicesd) yanıt vermezse
//                        asılı kalır; çağıran zaman aşımı koyar.
//   pencere --ciz <çıktı.png> <RRGGBB> <harf>
//                        256×256 fikstür simgesi çizer (yuvarlak köşeli renk geçişi ve harf).
//                        Pencere sunucusu ve simge servisi gerekmez (yalnız bitmap bağlamı).
import AppKit
import CoreGraphics
import Foundation

let argumanlar = CommandLine.arguments

if argumanlar.count >= 2, argumanlar[1] == "--ikon" {
    let yol = argumanlar.count > 2 ? argumanlar[2] : "/System/Applications/Calculator.app"
    let simge = NSWorkspace.shared.icon(forFile: yol)
    print("simge: \(Int(simge.size.width))x\(Int(simge.size.height)), \(simge.representations.count) temsil")
    exit(0)
}

if argumanlar.count == 5, argumanlar[1] == "--ciz" {
    let cikti = argumanlar[2]
    guard let deger = UInt32(argumanlar[3], radix: 16) else { exit(2) }
    let renk = NSColor(srgbRed: CGFloat((deger >> 16) & 0xFF) / 255,
                       green: CGFloat((deger >> 8) & 0xFF) / 255,
                       blue: CGFloat(deger & 0xFF) / 255, alpha: 1)
    let boyut = 256
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: boyut, pixelsHigh: boyut,
                                        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                        isPlanar: false, colorSpaceName: .deviceRGB,
                                        bytesPerRow: 0, bitsPerPixel: 0),
          let baglam = NSGraphicsContext(bitmapImageRep: bitmap)
    else { exit(1) }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = baglam
    let alan = NSRect(x: 16, y: 16, width: boyut - 32, height: boyut - 32)
    let yol = NSBezierPath(roundedRect: alan, xRadius: 50, yRadius: 50)
    NSGradient(starting: renk.blended(withFraction: 0.35, of: .white) ?? renk, ending: renk)?
        .draw(in: yol, angle: -90)
    let yazi = NSAttributedString(string: argumanlar[4], attributes: [
        .font: NSFont.systemFont(ofSize: 132, weight: .bold),
        .foregroundColor: NSColor.white,
    ])
    let olcu = yazi.size()
    yazi.draw(at: NSPoint(x: (CGFloat(boyut) - olcu.width) / 2, y: (CGFloat(boyut) - olcu.height) / 2))
    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
    do { try png.write(to: URL(fileURLWithPath: cikti)) } catch { exit(1) }
    exit(0)
}

if argumanlar.count == 2, argumanlar[1] == "--liste" {
    // Teşhis: ekrandaki bütün pencereler, önden arkaya (sahip, pid, katman, alan, numara, durum).
    let hepsi = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                            kCGNullWindowID) as? [[String: Any]]) ?? []
    for pencere in hepsi {
        let sahip = pencere[kCGWindowOwnerName as String] as? String ?? "?"
        let pid = pencere[kCGWindowOwnerPID as String] as? Int ?? -1
        let katman = pencere[kCGWindowLayer as String] as? Int ?? -1
        let numara = pencere[kCGWindowNumber as String] as? Int ?? -1
        let ad = pencere[kCGWindowName as String] as? String ?? ""
        let saydamlik = pencere[kCGWindowAlpha as String] as? Double ?? -1
        let sinirlar = (pencere[kCGWindowBounds as String] as? NSDictionary)
            .flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) } ?? .zero
        print("\(numara)\t\(sahip)[\(pid)]\tkatman=\(katman)\talfa=\(saydamlik)\t"
              + "\(Int(sinirlar.minX)),\(Int(sinirlar.minY)) \(Int(sinirlar.width))x\(Int(sinirlar.height))\t\(ad)")
    }
    exit(0)
}

guard (2...3).contains(argumanlar.count), let pid = Int(argumanlar[1]),
      argumanlar.count == 2 || argumanlar[2] == "--on"
else {
    FileHandle.standardError.write(Data("kullanım: pencere <pid> [--on]\n".utf8))
    exit(2)
}
let ondeki = argumanlar.count == 3

// Liste önden arkaya sıralıdır.
let pencereler = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                             kCGNullWindowID) as? [[String: Any]]) ?? []
var secilen: (numara: Int, alan: Double)?
for pencere in pencereler {
    guard (pencere[kCGWindowOwnerPID as String] as? Int) == pid,
          (pencere[kCGWindowLayer as String] as? Int) == 0,
          let numara = pencere[kCGWindowNumber as String] as? Int,
          let sinirlar = pencere[kCGWindowBounds as String] as? NSDictionary,
          let dortgen = CGRect(dictionaryRepresentation: sinirlar as CFDictionary),
          dortgen.width > 50, dortgen.height > 50
    else { continue }
    let alan = Double(dortgen.width * dortgen.height)
    if ondeki {
        secilen = (numara, alan)
        break
    }
    if alan > (secilen?.alan ?? 0) { secilen = (numara, alan) }
}
guard let secilen else { exit(1) }
print(secilen.numara)
