//
//  YukluSayfasi.swift
//  Bakkal
//

import Foundation

/// What the Yüklü page shows. Without a search Bakkal's own card leads the grid; when it is the
/// only card, a short line under it (not a full-page empty state) says where store apps appear.
/// The subtitle count is `kartSayisi`, i.e. exactly the cards on screen.
struct YukluSayfasi: Equatable {
    /// Cards in the grid (Bakkal's own card included).
    let kartSayisi: Int
    /// Bakkal's own card leads the grid (not while searching).
    let bakkalKarti: Bool
    /// Inline line under Bakkal's card: no other app is installed.
    let ipucu: Bool
    /// A search matched nothing: the full-page "Sonuç yok".
    let sonucYok: Bool

    /// - Parameters:
    ///   - digerleri: installed store apps other than Bakkal
    ///   - eslesen: of those, the ones the search matches (all of them without a search)
    ///   - aramaVar: a search is typed
    init(digerleri: Int, eslesen: Int, aramaVar: Bool) {
        if aramaVar {
            bakkalKarti = false
            kartSayisi = eslesen
            ipucu = false
            sonucYok = eslesen == 0
        } else {
            bakkalKarti = true
            kartSayisi = 1 + digerleri
            ipucu = digerleri == 0
            sonucYok = false
        }
    }

    /// Smoke-test line (`BAKKAL_TANI=1`).
    var tani: String {
        "yuklu: kart=\(kartSayisi) bakkal=\(bakkalKarti ? "evet" : "hayir") ipucu=\(ipucu ? "evet" : "hayir")"
            + " tam-sayfa=\(sonucYok ? "sonuc-yok" : "yok")"
    }

    /// Smoke-test line from the grid itself: the cards it actually lays out.
    static func izgaraTanisi(bakkalKarti: Bool, digerKart: Int) -> String {
        "izgara: yuklu kart=\((bakkalKarti ? 1 : 0) + digerKart)"
    }
}
