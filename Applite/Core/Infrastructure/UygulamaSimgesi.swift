//
//  UygulamaSimgesi.swift
//  Bakkal
//

import AppKit
import os

/// Reads `.app` icons without ever blocking the main thread or the Swift concurrency pool.
///
/// Icon lookups through the system icon service (`NSWorkspace.icon(forFile:)`,
/// `NSApplication.applicationIconImage`) are synchronous XPC calls with no timeout. On a Mac whose
/// icon service is wedged — seen on CI runners: the first window layout hung forever inside
/// `ISIconManager` — such a call never returns. So:
/// 1. the bundle's own `.icns` (`CFBundleIconFile`) is read straight from disk first (ImageIO, no
///    icon service);
/// 2. only if there is none, the icon service is asked on one private serial queue (not the
///    cooperative pool, which a hung call would starve), with a deadline. A wedged service then
///    costs one parked thread and a fallback icon, never a frozen window.
enum SimgeOkuyucu {
    private static let kuyruk = DispatchQueue(label: "bakkal.simge-servisi", qos: .utility)

    /// TIFF/ICNS data of the icon of the `.app` at `paket`, or `nil` (no icon, or no answer in
    /// `sure`).
    static func paketSimgesi(_ paket: URL, sure: Duration = .seconds(3)) async -> Data? {
        if let icns = await Task.detached(priority: .utility, operation: { icnsVerisi(paket) }).value {
            return icns
        }
        return await sinirli(sure) {
            NSWorkspace.shared.icon(forFile: paket.path(percentEncoded: false)).tiffRepresentation
        }
    }

    /// The bundle's `Contents/Resources/<CFBundleIconFile>[.icns]`, if it decodes as an image.
    static func icnsVerisi(_ paket: URL) -> Data? {
        let icerik = paket.appending(path: "Contents", directoryHint: .isDirectory)
        guard let bilgi = NSDictionary(contentsOf: icerik.appending(path: "Info.plist")),
              var ad = bilgi["CFBundleIconFile"] as? String, !ad.isEmpty,
              !ad.contains("/")
        else { return nil }
        if (ad as NSString).pathExtension.isEmpty { ad += ".icns" }
        let dosya = icerik.appending(path: "Resources", directoryHint: .isDirectory).appending(path: ad)
        guard let veri = try? Data(contentsOf: dosya), !veri.isEmpty,
              let resim = NSImage(data: veri), resim.isValid
        else { return nil }
        return veri
    }

    /// Runs `islem` on the private queue; returns `nil` if it hasn't finished within `sure`.
    private static func sinirli<T: Sendable>(_ sure: Duration, _ islem: @escaping @Sendable () -> T?) async -> T? {
        await withCheckedContinuation { (devam: CheckedContinuation<T?, Never>) in
            let bitti = OSAllocatedUnfairLock(initialState: false)
            let bitir: @Sendable (T?) -> Void = { deger in
                let ilk = bitti.withLock { (b: inout Bool) -> Bool in
                    defer { b = true }
                    return !b
                }
                if ilk { devam.resume(returning: deger) }
            }
            kuyruk.async { bitir(islem()) }
            let (saniye, attosaniye) = sure.components
            let gecikme = Double(saniye) + Double(attosaniye) / 1e18
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + gecikme) { bitir(nil) }
        }
    }
}

/// Bakkal's own icon: read once (one cached task for the whole app — the self card, About and the
/// askpass prompt all share it) and never on the main thread.
@MainActor
enum UygulamaSimgesi {
    private static var gorev: Task<Data?, Never>?

    /// Icon data of the running app bundle, or `nil`.
    static func veri() async -> Data? {
        if let gorev { return await gorev.value }
        let paket = Bundle.main.bundleURL
        let yeni = Task<Data?, Never> { await SimgeOkuyucu.paketSimgesi(paket) }
        gorev = yeni
        return await yeni.value
    }
}

/// Icons of installed apps (the second step of a card's icon chain), one cached task per cask.
@MainActor
enum YukluUygulamaSimgesi {
    private static var gorevler: [String: Task<Data?, Never>] = [:]

    /// The icon of the installed `.app` of `token` (located like the Open button does), or `nil`.
    static func veri(token: String, ad: String) async -> Data? {
        if let gorev = gorevler[token] { return await gorev.value }
        let yeni = Task<Data?, Never> {
            let uygulama = await Task.detached(priority: .utility) {
                InstalledAppLocator.appURL(token: token, displayName: ad)
            }.value
            guard let uygulama else { return nil }
            return await SimgeOkuyucu.paketSimgesi(uygulama)
        }
        gorevler[token] = yeni
        let sonuc = await yeni.value
        if sonuc == nil { gorevler[token] = nil }  // a later install may bring one
        return sonuc
    }
}
