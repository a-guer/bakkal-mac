//
//  IconAndDescriptionView.swift
//  Applite
//
//  Created by Milán Várady on 2024.12.26.
//

import SwiftUI

struct IconAndDescriptionView: View {
    var cask: CaskViewModel
    @AppStorage("showToken") var showToken: Bool = false
    @Environment(\.openURL) private var openURL
    
    var body: some View {
        HStack {
            AppIconView(cask: cask)
                .padding(.leading, 5)

            // Name and description
            VStack(alignment: .leading, spacing: 1) {
                Button {
                    // Cmd+click is reserved for opening the homepage (handled
                    // by the outer simultaneousGesture); don't also toggle the token.
                    guard !NSEvent.modifierFlags.contains(.command) else { return }
                    showToken.toggle()
                } label: {
                    Text(showToken ? cask.token : cask.name)
                        .font(.system(size: 16, weight: .bold))
                        .lineLimit(1)
                }
                .buttonStyle(.plain)

                Text(cask.descriptionText)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(cask.descriptionText)
            }

            Spacer()
        }
        .contentShape(Rectangle())
        .simultaneousGesture(
            TapGesture()
                .modifiers(.command)
                .onEnded {
                    if let url = cask.homepage {
                        openURL(url)
                    }
                }
        )
    }
}
