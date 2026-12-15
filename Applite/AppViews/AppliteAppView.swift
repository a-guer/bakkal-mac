//
//  AppliteAppView.swift
//  Applite
//
//  Created by Milán Várady on 2023. 07. 29..
//

import SwiftUI

/// This view is included in the installed section. Bakkal updates itself through its own cask
/// (`keceli/magaza/bakkal`), so the card has no updater or self-uninstall action.
struct AppliteAppView: View {
    var body: some View {
        HStack {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 54, height: 54)
                .padding(.leading, 5)
            
            // Name and description
            VStack(alignment: .leading) {
                Text("Applite", comment: "Applite app card title")
                    .font(.system(size: 16, weight: .bold))
                
                Text("This app", comment: "Applite app card description")
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .frame(width: AppView.dimensions.width, height: AppView.dimensions.height)
    }
}

#Preview {
    AppliteAppView()
}
