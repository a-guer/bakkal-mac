//
//  CaskAdditionalInfo.swift
//  Applite
//
//  Created by Milán Várady on 2025.01.02.
//

import Foundation

struct CaskAdditionalInfoResponse: Decodable {
    let casks: [CaskAdditionalInfo]
}

struct CaskAdditionalInfo: Codable, Hashable {
    let token: String
    let full_token: String
    let tap: String
    let homepage: URL
    let url: URL
    /// Installed version
    let installed: String?
    let bundle_version: String?
    let installed_time: Date?
    let outdated: Bool?
    let auto_updates: Bool?
    let deprecated: Bool
    let deprecation_date: String?
    let deprecation_reason: String?
    let deprecation_replacement: String?
    let disabled: Bool
    let disable_date: String?
    let disable_reason: String?
    let disable_replacement: String?
}
