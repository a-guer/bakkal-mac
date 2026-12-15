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
    /// Loaded off the main actor (`UygulamaSimgesi`): a wedged icon service must not freeze the
    /// window. A neutral tile stands in until it arrives.
    @State private var simge: NSImage?

    var body: some View {
        HStack {
            Group {
                if let simge {
                    Image(nsImage: simge)
                        .resizable()
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.quaternary)
                }
            }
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
        .task {
            if let tiff = await UygulamaSimgesi.tiff() {
                simge = NSImage(data: tiff)
            }
        }
    }
}

#Preview {
    AppliteAppView()
}
