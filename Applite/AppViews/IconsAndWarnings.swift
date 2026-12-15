//
//  IconsAndWarnings.swift
//  Applite
//
//  Created by Milán Várady on 2025.01.13.
//

import SwiftUI

struct IconsAndWarnings: View {
    var cask: CaskViewModel

    var body: some View {
        if let warning = cask.warning {
            Group {
                switch warning {
                case .hasCaveat(let caveat):
                    InfoPopup(
                        text: LocalizedStringKey(caveat.cleanTerminalOutput()),
                        sfSymbol: "exclamationmark.circle",
                        extraPaddingForLines: caveat.numberOfLines
                    )

                case .deprecated(let date, let reason):
                    InfoPopup(
                        text: "**Bu uygulama artık desteklenmiyor**\n**Neden:** \(reason)\n**Tarih:** \(date)",
                        sfSymbol: "exclamationmark.triangle.fill",
                        color: .orange
                    )

                case .disabled(let date, let reason):
                    InfoPopup(
                        text: "**Bu uygulama devre dışı**\n**Neden:** \(reason)\n**Tarih:** \(date)",
                        sfSymbol: "exclamationmark.triangle.fill",
                        color: .red
                    )
                }
            }
            .imageScale(.large)
        }
    }
}
