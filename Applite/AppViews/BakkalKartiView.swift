//
//  BakkalKartiView.swift
//  Bakkal
//

import SwiftUI

/// Bakkal's own card at the head of the installed list. Bakkal updates itself through its own
/// cask (`keceli/magaza/bakkal`, in Güncellemeler), so the card has no actions.
struct BakkalKartiView: View {
    var body: some View {
        HStack {
            BakkalSimgesi(boyut: 54)
                .padding(.leading, 5)

            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "Bakkal")
                    .font(.system(size: 16, weight: .bold))
                    .lineLimit(1)

                Text("Bu uygulama · \(gorunenSurum(Bundle.main.version))")
                    .foregroundStyle(.secondary)
                    // Same two-line slot as the store cards, so the titles share a baseline.
                    .lineLimit(2, reservesSpace: true)
            }

            Spacer(minLength: 0)
        }
        .frame(width: AppView.dimensions.width, height: AppView.dimensions.height)
    }
}

/// Bakkal's icon, read once off the main thread (`UygulamaSimgesi`). Until it arrives — or for
/// good, where the system icon service doesn't answer — a tile in Bakkal's colours stands in.
struct BakkalSimgesi: View {
    var boyut: CGFloat
    @State private var simge: NSImage?

    var body: some View {
        Group {
            if let simge {
                Image(nsImage: simge)
                    .resizable()
                    .interpolation(.high)
            } else {
                RoundedRectangle(cornerRadius: boyut * 0.225, style: .continuous)
                    .fill(Color(red: 0x1F / 255, green: 0x5C / 255, blue: 0x44 / 255).gradient)
                    .overlay {
                        Image(systemName: "storefront.fill")
                            .font(.system(size: boyut * 0.46, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .padding(boyut * 0.08)
            }
        }
        .frame(width: boyut, height: boyut)
        .task {
            if simge == nil, let veri = await UygulamaSimgesi.veri() {
                simge = NSImage(data: veri)
            }
        }
    }
}

#Preview {
    BakkalKartiView()
}
