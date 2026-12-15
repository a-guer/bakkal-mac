//
//  MagazaIzni.swift
//  Bakkal
//

import Foundation
import OSLog

/// Keceli Mağaza tap'inin durumu ve brew komut izni: kilidin uygulama tarafı.
///
/// Tap kurulu değilken `brew install --cask keceli/magaza/x`, Homebrew'a
/// `github.com/keceli/homebrew-magaza`'yı (üçüncü kişi deposu) kendiliğinden tap'letir. Bu yüzden
/// cask adı geçen her brew komutundan (kur, güncelle, yeniden kur, kaldır, bilgi, eskiler, toplu,
/// güven, tazeleme) hemen önce ``denetle()`` çağrılır: tap yeniden okunur, `komutIzinli` değilse
/// komut çalışmaz.
enum MagazaIzni {
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "MagazaIzni")

    /// `brew tap-info --json keceli/magaza`. Komut başarısız olsa da çıktısında JSON varsa o
    /// okunur; JSON yoksa `okunamadi` (geçici hata: Homebrew kilidi, zaman aşımı).
    static func tapOku() async -> TapOkuma {
        let cikti: String?
        do {
            cikti = try await Shell.runBrewCommand(BrewKomutu.tapBilgisi(), timeout: .seconds(30))
        } catch ShellError.nonZeroExit(_, _, let ciktisi) {
            cikti = ciktisi
        } catch {
            logger.error("tap-info okunamadı: \(error.localizedDescription)")
            cikti = nil
        }
        let okuma = TapDurumu.oku(brewCiktisi: cikti)
        if okuma == .okunamadi {
            logger.error("tap-info çıktısı çözülemedi")
        }
        return okuma
    }

    /// Cask adı geçen bir brew komutundan hemen önce: tap'i yeniden okur, izin yoksa (okunamadıysa
    /// da) `KomutHatasi.tapIzinsiz` fırlatır (Türkçe açıklamalı). Kapalı başarısız.
    static func denetle() async throws {
        guard case .okundu(let durum) = await tapOku(), komutIzinli(durum) else {
            logger.error("brew komutu reddedildi: tap okunamadı, kurulu değil ya da remote mağaza adresi değil")
            throw KomutHatasi.tapIzinsiz
        }
    }
}
