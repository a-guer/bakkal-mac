//
//  UygulamaSimgesi.swift
//  Bakkal
//

import AppKit

/// The app's own icon, read off the main actor.
///
/// Icon lookups (`NSApplication.applicationIconImage`, `NSWorkspace.icon(forFile:)`) are
/// synchronous XPC calls to the system icon service with no timeout. On a Mac whose icon service
/// is wedged — seen on CI runners: the first window layout hung forever inside `ISIconManager` —
/// a main-thread lookup freezes the whole app. Off the main actor, a wedged service only means the
/// icon never appears.
enum UygulamaSimgesi {
    /// TIFF data of the app bundle's icon, or `nil`.
    static func tiff() async -> Data? {
        let paket = Bundle.main.bundlePath
        return await Task.detached(priority: .utility) {
            NSWorkspace.shared.icon(forFile: paket).tiffRepresentation
        }.value
    }
}
