// Duman testi: bir sürecin ekrandaki en büyük olağan (katman 0) penceresinin numarası,
// `screencapture -l<numara>` için. Pencere yoksa çıkış 1.
// Kullanım: pencere <pid>
import CoreGraphics
import Foundation

guard CommandLine.arguments.count == 2, let pid = Int(CommandLine.arguments[1]) else {
    FileHandle.standardError.write(Data("kullanım: pencere <pid>\n".utf8))
    exit(2)
}

let pencereler = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                             kCGNullWindowID) as? [[String: Any]]) ?? []
var secilen: (numara: Int, alan: Double)?
for pencere in pencereler {
    guard (pencere[kCGWindowOwnerPID as String] as? Int) == pid,
          (pencere[kCGWindowLayer as String] as? Int) == 0,
          let numara = pencere[kCGWindowNumber as String] as? Int,
          let sinirlar = pencere[kCGWindowBounds as String] as? NSDictionary,
          let dortgen = CGRect(dictionaryRepresentation: sinirlar as CFDictionary)
    else { continue }
    let alan = Double(dortgen.width * dortgen.height)
    if alan > (secilen?.alan ?? 0) { secilen = (numara, alan) }
}
guard let secilen else { exit(1) }
print(secilen.numara)
