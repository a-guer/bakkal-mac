//
//  CaskLoadError.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.31.
//

import Foundation

enum CaskLoadError: LocalizedError {
    case failedToLoadCatalog
    case failedToLoadAdditionalInfo

    /// Reaches the user as an alert body (catalog-load failures are surfaced through
    /// `AlertManager`), so every case is localized.
    var errorDescription: String? {
        switch self {
        case .failedToLoadCatalog:
            return String(localized: "Keceli Mağaza uygulama listesi okunamadı",
                          comment: "Mağaza tap'inden uygulama listesi okunamadığında gösterilen hata")
        case .failedToLoadAdditionalInfo:
            return String(localized: "Uygulamanın ayrıntıları alınamadı",
                          comment: "Error shown when an app's extra details couldn't be fetched")
        }
    }
}
