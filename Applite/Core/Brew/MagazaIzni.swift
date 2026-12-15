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
/// cask adı geçen her brew komutundan (kur, güncelle, yeniden kur, kaldır, bilgi, eskiler, toplu)
/// hemen önce ``denetle()`` çağrılır: tap yeniden okunur, `komutIzinli` değilse komut çalışmaz.
enum MagazaIzni {
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier!, category: "MagazaIzni")

    /// `brew tap-info --json keceli/magaza`. Okunamayan ya da çözülemeyen çıktı
    /// `TapDurumu.kuruluDegil` verir (kapalı başarısız).
    static func tapDurumuOku() async -> TapDurumu {
        do {
            let cikti = try await Shell.runBrewCommand(BrewKomutu.tapBilgisi())
            guard let json = jsonKesiti(cikti) else {
                logger.error("tap-info çıktısında JSON yok")
                return .kuruluDegil
            }
            return TapDurumu.coz(json)
        } catch {
            logger.error("tap-info okunamadı: \(error.localizedDescription)")
            return .kuruluDegil
        }
    }

    /// Cask adı geçen bir brew komutundan hemen önce: tap'i yeniden okur, izin yoksa
    /// `KomutHatasi.tapIzinsiz` fırlatır (Türkçe açıklamalı).
    static func denetle() async throws {
        let durum = await tapDurumuOku()
        guard komutIzinli(durum) else {
            logger.error("brew komutu reddedildi: tap kurulu=\(durum.kurulu), remote mağaza adresi değil ya da yok")
            throw KomutHatasi.tapIzinsiz
        }
    }
}
