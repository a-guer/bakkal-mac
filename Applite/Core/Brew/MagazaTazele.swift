//
//  MagazaTazele.swift
//  Bakkal
//

import Foundation
import OSLog

/// Yalnız `keceli/magaza` tap'inin git kopyasını çeker (`TapTazele`). Bakkal'ın brew çağrıları
/// `HOMEBREW_NO_AUTO_UPDATE=1` ile koşar; bu adım olmadan yeni mağaza sürümleri ve Bakkal'ın kendi
/// güncellemesi hiç görünmez. Brew kuyruğunda, tap yeniden denetlendikten sonra
/// (`MagazaIzni.denetle`) çağrılır. Başarısızlık (mağazaya ulaşılamıyor) ölümcül değildir: liste
/// yerel kopyadan gelir, pencerenin altında nedenine göre ayrı bir not çıkar.
enum MagazaTazele {
    enum Sonuc: Sendable, Equatable {
        /// Yeni commit'ler geldi; katalog yeniden eşitlenmeli.
        case guncellendi
        case degismedi
        case hata(TazelemeHatasi, ayrinti: String)
    }

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "MagazaTazele")

    /// Ulaşılamayan bir mağaza (tailnet kapalı) tazelemeyi bundan uzun sürdürmez. Liste ve yüklü
    /// durum bunu beklemez (tazeleme ikinci aşamadan sonra koşar).
    private static let zamanAsimi: Duration = .seconds(20)

    /// Tazelemede kullanılacak git (`TapTazele.gitSec`); bir kez seçilir. Komut Satırı Araçları
    /// yoksa `/usr/bin/git` hiç çağrılmaz (kurulum penceresi açılmasın).
    static func gitBul() async -> String? {
        let xcodeSelect = try? await Shell.run(URL(fileURLWithPath: TapTazele.xcodeSelect),
                                               TapTazele.xcodeSelectArgumanlari, timeout: .seconds(5))
        let onek = BrewPaths.currentBrewDirectory.path(percentEncoded: false)
        let git = TapTazele.gitSec(brewOneki: onek, xcodeSelectCiktisi: xcodeSelect) {
            FileManager.default.isExecutableFile(atPath: $0)
        }
        DenemeModu.tani("git: \(git ?? "yok")")
        return git
    }

    static func calistir() async -> Sonuc {
        guard let gitYolu = await gitBul() else {
            logger.error("git bulunamadı; mağaza tazelenmedi")
            return .hata(.gitYok, ayrinti: "git yok")
        }

        let dizin: String
        do {
            let cikti = try await Shell.runBrewCommand(TapTazele.depoKomutu(), timeout: .seconds(15))
            guard let bulunan = TapTazele.tapDizini(brewCiktisi: cikti) else {
                logger.error("brew --repository çıktısı tap dizini değil: \(cikti)")
                return .hata(.diger, ayrinti: "tap dizini bulunamadı")
            }
            dizin = bulunan
        } catch {
            logger.error("brew --repository başarısız: \(error.localizedDescription)")
            return .hata(.diger, ayrinti: error.localizedDescription)
        }

        let git = URL(fileURLWithPath: gitYolu)
        let once = try? await Shell.run(git, TapTazele.surumArgumanlari(tapDizini: dizin), timeout: .seconds(10))

        do {
            try await Shell.run(git, TapTazele.argumanlar(tapDizini: dizin), timeout: zamanAsimi)
        } catch {
            let sinif: TazelemeHatasi
            let ayrinti: String
            switch error as? ShellError {
            case .nonZeroExit(_, let kod, let cikti)?:
                sinif = TazelemeHatasi.sinifla(gitCiktisi: cikti)
                ayrinti = "git çıkış \(kod): " + (cikti.split(whereSeparator: \.isNewline).first.map(String.init) ?? "")
            case .timedOut?:
                sinif = .ulasilamadi
                ayrinti = "zaman aşımı (\(zamanAsimi))"
            default:
                sinif = .diger
                ayrinti = error.localizedDescription
            }
            logger.error("Mağaza tazelenemedi (\(sinif.rawValue)): \(ayrinti)")
            return .hata(sinif, ayrinti: ayrinti)
        }

        let sonra = try? await Shell.run(git, TapTazele.surumArgumanlari(tapDizini: dizin), timeout: .seconds(10))
        guard let once, let sonra else { return .guncellendi }  // bilinmiyor: yeniden eşitle
        return once == sonra ? .degismedi : .guncellendi
    }
}
