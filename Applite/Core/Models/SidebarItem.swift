//
//  SidebarItem.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.30.
//

import Foundation

/// The sidebar's four tabs. Settings (with About) is its own window.
enum SidebarItem: String, Hashable, CaseIterable {
    /// Keceli Mağaza: the single list of the store's casks.
    case magaza
    case yuklu
    case guncellemeler
    case gorevler
}
