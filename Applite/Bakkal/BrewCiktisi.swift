// brew çıktılarının Keceli'ye süzülmesi. Yalnız Foundation.
import Foundation

/// `brew list --cask --full-name` çıktısından yalnız Keceli cask'ları.
/// Başka tap'lerin cask'ları (çekirdek cask'lar çıplak adla görünür) atılır.
func keceliKurulular(listeCiktisi: String) -> [String] {
    listeCiktisi
        .split(whereSeparator: \.isNewline)
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter(keceliMi)
}
