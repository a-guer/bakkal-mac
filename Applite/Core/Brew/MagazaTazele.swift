//
//  MagazaTazele.swift
//  Bakkal
//

import Foundation
import OSLog

/// Yalnız `keceli/magaza` tap'inin git kopyasını çeker (`TapTazele`). Bakkal'ın brew çağrıları
/// `HOMEBREW_NO_AUTO_UPDATE=1` ile koşar; bu adım olmadan yeni mağaza sürümleri ve Bakkal'ın kendi
/// güncellemesi hiç görünmez. Yalnız `komutIzinli` geçtikten sonra çağrılır. Başarısızlık
/// (mağazaya ulaşılamıyor) ölümcül değildir: liste yerel kopyadan gelir.
enum MagazaTazele {
    enum Sonuc: Sendable, Equatable {
        /// Yeni commit'ler geldi; katalog yeniden eşitlenmeli.
        case guncellendi
        case degismedi
        case hata(String)
    }

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "MagazaTazele")

    /// Ulaşılamayan bir mağaza (tailnet kapalı) arayüzü bundan uzun bekletmez.
    private static let zamanAsimi: Duration = .seconds(20)

    static func calistir() async -> Sonuc {
        let dizin: String
        do {
            let cikti = try await Shell.runBrewCommand(TapTazele.depoKomutu(), timeout: .seconds(15))
            guard let bulunan = TapTazele.tapDizini(brewCiktisi: cikti) else {
                logger.error("brew --repository çıktısı tap dizini değil: \(cikti)")
                return .hata("tap dizini bulunamadı")
            }
            dizin = bulunan
        } catch {
            logger.error("brew --repository başarısız: \(error.localizedDescription)")
            return .hata(error.localizedDescription)
        }

        let git = URL(fileURLWithPath: TapTazele.git)
        let once = try? await Shell.run(git, TapTazele.surumArgumanlari(tapDizini: dizin), timeout: .seconds(10))

        do {
            try await Shell.run(git, TapTazele.argumanlar(tapDizini: dizin), timeout: zamanAsimi)
        } catch {
            let ayrinti: String
            if let kabukHatasi = error as? ShellError, case .nonZeroExit(_, let kod, let cikti) = kabukHatasi {
                ayrinti = "git çıkış \(kod): " + (cikti.split(whereSeparator: \.isNewline).first.map(String.init) ?? "")
            } else {
                ayrinti = error.localizedDescription
            }
            logger.error("Mağaza tazelenemedi: \(ayrinti)")
            return .hata(ayrinti)
        }

        let sonra = try? await Shell.run(git, TapTazele.surumArgumanlari(tapDizini: dizin), timeout: .seconds(10))
        guard let once, let sonra else { return .guncellendi }  // bilinmiyor: yeniden eşitle
        return once == sonra ? .degismedi : .guncellendi
    }
}
