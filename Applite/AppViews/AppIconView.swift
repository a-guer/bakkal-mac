//
//  AppIconView.swift
//  Applite
//
//  Created by Milán Várady on 05/04/2024.
//

import SwiftUI
import Kingfisher
import Shimmer

/// A cask's icon. Sources, in order:
/// 1. the store: `<store root>/simgeler/mac/<token>.png` (`simgeAdresi`, Kingfisher, memory cache
///    only — an unreachable store means no store icon this session, not a stale one);
/// 2. the installed `.app`'s own icon (read off the main thread, `YukluUygulamaSimgesi`);
/// 3. a generic monogram tile.
///
/// Smoke test: prints `simge: <token> magaza|uygulama|genel` once the source is settled.
struct AppIconView: View {
    let cask: CaskViewModel
    var size: CGFloat = 54

    @Environment(CaskManager.self) private var caskManager
    @State private var asama: Asama = .magaza
    /// Set from Kingfisher's callbacks (plain state writes, as upstream); the reactions run in
    /// `onChange`/`task(id:)` on the main actor.
    @State private var magazaSonucu: Bool?

    enum Asama: Equatable {
        case magaza
        case yerelAraniyor
        case uygulama(NSImage)
        case genel
    }

    private var cornerRadius: CGFloat { size * 0.2 }

    var body: some View {
        Group {
            switch asama {
            case .magaza:
                if let kok = caskManager.magazaKoku {
                    KFImage.url(simgeAdresi(kok: kok, token: cask.token))
                        .cacheMemoryOnly()
                        .resizable()
                        .placeholder { yukleniyor }
                        .fade(duration: 0.25)
                        .onSuccess { _ in magazaSonucu = true }
                        .onFailure { hata in
                            // A cell scrolled away cancels its download; that's no failure.
                            if !hata.isTaskCancelled { magazaSonucu = false }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                } else {
                    yukleniyor
                        .onAppear { magazaSonucu = false }
                }
            case .yerelAraniyor:
                yukleniyor
            case .uygulama(let resim):
                Image(nsImage: resim)
                    .resizable()
                    .interpolation(.high)
                    .transition(.opacity)
            case .genel:
                monogram
                    .transition(.opacity)
            }
        }
        .frame(width: size, height: size)
        .animation(.easeInOut(duration: 0.2), value: asama)
        .task(id: Adim(magazaSonucu: magazaSonucu, kuruluDurumHazir: caskManager.kuruluDurumHazir)) {
            switch magazaSonucu {
            case true?:
                SimgeTanisi.bildir(cask.token, .magaza)
            case false?:
                // Whether the app is installed isn't known yet: keep the placeholder; this task
                // runs again when it is.
                guard caskManager.kuruluDurumHazir else {
                    asama = .yerelAraniyor
                    return
                }
                await yereleDus()
            case nil:
                break
            }
        }
        // A new store root (the tap was read, or changed) gets a fresh try from the store.
        .onChange(of: caskManager.magazaKoku) { _, _ in
            magazaSonucu = nil
            asama = .magaza
        }
    }

    /// What the fallback depends on (the `task` re-runs when either changes).
    private struct Adim: Equatable {
        let magazaSonucu: Bool?
        let kuruluDurumHazir: Bool
    }

    /// Steps 2 and 3: the installed app's icon, else the monogram. Settles once.
    private func yereleDus() async {
        switch asama {
        case .uygulama, .genel: return
        case .magaza, .yerelAraniyor: break
        }
        asama = .yerelAraniyor
        if cask.isInstalled,
           let veri = await YukluUygulamaSimgesi.veri(token: cask.token, ad: cask.name),
           let resim = NSImage(data: veri) {
            asama = .uygulama(resim)
            SimgeTanisi.bildir(cask.token, .uygulama)
        } else {
            asama = .genel
            SimgeTanisi.bildir(cask.token, .genel)
        }
    }

    private var yukleniyor: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.quaternary)
            .shimmering()
    }

    /// Deterministic letter-on-colour tile: the generic icon. No network, works offline, and reads
    /// as intentional rather than a broken image.
    private var monogram: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(monogramColor.gradient)
            .overlay {
                Text(monogramLetter)
                    .font(.system(size: size * 0.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white)
            }
    }

    private var monogramLetter: String {
        cask.name.first.map { String($0).uppercased() } ?? "?"
    }

    /// Stable, pleasant colour seeded from the token so a given app always gets the same tile.
    private var monogramColor: Color {
        let hash = cask.token.unicodeScalars.reduce(UInt64(5381)) { ($0 &* 31) &+ UInt64($1.value) }
        let hue = Double(hash % 360) / 360
        return Color(hue: hue, saturation: 0.55, brightness: 0.6)
    }
}

/// Smoke-test diagnostics for icon sources: one line per cask per launch.
@MainActor
enum SimgeTanisi {
    enum Kaynak: String { case magaza, uygulama, genel }
    private static var bildirilen: Set<String> = []

    static func bildir(_ token: String, _ kaynak: Kaynak) {
        guard DenemeModu.ayar.tani, bildirilen.insert(token).inserted else { return }
        DenemeModu.tani("simge: \(token) \(kaynak.rawValue)")
    }
}

#Preview {
    AppIconView(cask: .dummy)
        .padding()
}
