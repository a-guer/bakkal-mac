//
//  AppPaths.swift
//  Applite
//
//  Created by Milán Várady on 2026. 02. 09..
//

import Foundation

enum AppPaths {
    /// `~/Library/Application Support/Bakkal` (`VeriYolu`): Applite's own folder is never touched.
    static let applicationSupport: URL = VeriYolu.klasor(applicationSupport: .applicationSupportDirectory)

    static let database = VeriYolu.veritabani(applicationSupport: .applicationSupportDirectory)

    /// The askpass dialog's icon; `askpass.js` computes the same path.
    static let parolaSimgesi = VeriYolu.parolaSimgesi(applicationSupport: .applicationSupportDirectory)

    static func createApplicationSupportIfNeeded() throws {
        try FileManager.default.createDirectory(
            at: Self.applicationSupport,
            withIntermediateDirectories: true
        )
    }
}
