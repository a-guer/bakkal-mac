// Bakkal'ın bu Mac'teki veri yolları. Applite ile yan yana çalışır: hiçbir yol Applite'ın
// klasörüne düşmez. Tercihler bundle kimliğinden (com.kecelikelam.bakkal) ayrılır.
import Foundation

/// `~/Library/Application Support/Bakkal/` altındaki dosyalar (GRDB kataloğu, parola penceresinin
/// simgesi). Uygulama `URL.applicationSupportDirectory`'yi verir; askpass.js aynı yolu kendisi
/// hesaplar (`'/Bakkal/prompt-icon.png'`).
enum VeriYolu {
    /// Application Support altındaki klasörün adı.
    static let klasorAdi = "Bakkal"
    /// GRDB kataloğu.
    static let veritabaniAdi = "casks.sqlite"
    /// askpass penceresinde gösterilen simge.
    static let parolaSimgesiAdi = "prompt-icon.png"

    static func klasor(applicationSupport: URL) -> URL {
        applicationSupport.appending(path: klasorAdi, directoryHint: .isDirectory)
    }

    static func veritabani(applicationSupport: URL) -> URL {
        klasor(applicationSupport: applicationSupport).appending(path: veritabaniAdi, directoryHint: .notDirectory)
    }

    static func parolaSimgesi(applicationSupport: URL) -> URL {
        klasor(applicationSupport: applicationSupport).appending(path: parolaSimgesiAdi, directoryHint: .notDirectory)
    }
}

/// "Yeniden başlat": yeni kopya, eski süreç tamamen çıktıktan sonra açılır. Ayrık bir `sh`
/// eski sürecin kimliğini yoklar (en çok ~60 sn); süreç çıkmazsa (sonlandırma iptal edildiyse)
/// ikinci bir kopya açmadan biter. Yol ve kimlik betiğe gömülmez, konumsal argüman olarak geçer.
enum YenidenBaslatma {
    static func komut(pid: Int32, uygulama: String) -> (yol: String, argumanlar: [String]) {
        let betik = """
            i=0
            while kill -0 "$1" 2>/dev/null; do
                i=$((i + 1))
                [ "$i" -gt 300 ] && exit 0
                sleep 0.2
            done
            exec /usr/bin/open -n "$2"
            """
        return ("/bin/sh", ["-c", betik, "bakkal-yeniden-baslat", String(pid), uygulama])
    }
}
