#!/usr/bin/env python3
"""Bakkal'ın arayüzü yalnız Türkçedir: Localizable.xcstrings'i (ve isteğe bağlı olarak Xcode'un
dışa aktardığı xliff'i) denetler.

    python3 -I betikler/ceviri-denetle.py [Localizable.xcstrings] [--xcloc <tr.xcloc>]

Katalog için kurallar:
  - sourceLanguage = tr ve katalogdaki tek dil tr;
  - her girdide tr çevirisi var, state = translated, değeri boş değil (çoğul/aygıt
    biçimlerinde her dal);
  - extractionState = stale olan (koddan silinmiş) girdi yok;
  - değerlerde ve anahtarlarda "Applite" yok (istisnalar: Hakkında'daki lisans notu ve
    Info.plist telif satırı).

--xcloc verilirse (`xcodebuild -exportLocalizations -exportLanguage tr` çıktısı):
  - Localized Contents/tr.xliff'teki her trans-unit'in boş olmayan bir <target>'ı var;
  - Localizable.xcstrings'ten gelen her trans-unit kataloğun bir anahtarı ve hedefi kataloğun
    tr değeri (koddan çıkarılıp kataloğa girmemiş dize yok);
  - xcloc'taki eşitlenmiş katalog (Source Contents) da yukarıdaki kurallardan geçer.

Çıkış: 0 temiz, 1 bulgu var. Bulgular tek tek yazılır.
"""
import json
import pathlib
import sys
import xml.etree.ElementTree as ET

# "Applite" adının geçebileceği iki yer: Hakkında'daki yukarı akış notu ve Info.plist'teki
# telif satırı (NSHumanReadableCopyright, xliff'te Applite-InfoPlist.strings).
LISANS_NOTU = "Applite (Milán Várady, MIT) üzerine kurulmuştur."
TELIF = "© 2026 Keceli; Applite © Milán Várady"
YASAK = "Applite"


def yasak_var(metin):
    return YASAK in metin.replace(LISANS_NOTU, "").replace(TELIF, "")


def birimler(dugum, yol=""):
    """Bir yerelleştirme düğümündeki bütün stringUnit'ler (çoğul/aygıt dalları dahil)."""
    if "stringUnit" in dugum:
        yield yol or "stringUnit", dugum["stringUnit"]
    for tur in ("variations",):
        for eksen, dallar in dugum.get(tur, {}).items():
            for ad, alt in dallar.items():
                yield from birimler(alt, f"{yol}{eksen}.{ad}/")
    for ad, alt in dugum.get("substitutions", {}).items():
        yield from birimler(alt, f"{yol}subst.{ad}/")


def katalog_denetle(yol, etiket):
    bulgular = []
    veri = json.loads(pathlib.Path(yol).read_text(encoding="utf-8"))
    if veri.get("sourceLanguage") != "tr":
        bulgular.append(f"{etiket}: sourceLanguage = {veri.get('sourceLanguage')!r}, 'tr' olmalı")
    diller = set()
    girdiler = veri.get("strings", {})
    for anahtar, girdi in girdiler.items():
        yerel = girdi.get("localizations", {})
        diller.update(yerel)
        ad = repr(anahtar)[:90]
        if girdi.get("extractionState") == "stale":
            bulgular.append(f"{etiket}: kullanılmayan (stale) girdi: {ad}")
        if yasak_var(anahtar):
            bulgular.append(f"{etiket}: anahtarda {YASAK}: {ad}")
        if "tr" not in yerel:
            bulgular.append(f"{etiket}: tr çevirisi yok: {ad}")
            continue
        sayi = 0
        for dal, birim in birimler(yerel["tr"]):
            sayi += 1
            deger = birim.get("value", "")
            if birim.get("state") != "translated":
                bulgular.append(f"{etiket}: tr {dal} state = {birim.get('state')!r}: {ad}")
            if not deger.strip():
                bulgular.append(f"{etiket}: tr {dal} değeri boş: {ad}")
            if yasak_var(deger):
                bulgular.append(f"{etiket}: tr değerinde {YASAK}: {ad} → {deger[:60]!r}")
        if sayi == 0:
            bulgular.append(f"{etiket}: tr çevirisinde stringUnit yok: {ad}")
    fazla = sorted(diller - {"tr"})
    if fazla:
        bulgular.append(f"{etiket}: tr dışında diller var: {', '.join(fazla)}")
    return veri, bulgular


def tr_degeri(girdi):
    birim = girdi.get("localizations", {}).get("tr", {}).get("stringUnit")
    return birim.get("value") if birim else None


def xliff_denetle(xliff, katalog):
    bulgular = []
    agac = ET.parse(xliff)
    ns = {"x": "urn:oasis:names:tc:xliff:document:1.2"}
    toplam = 0
    for dosya in agac.getroot().iterfind("x:file", ns):
        kaynak = dosya.get("original", "?")
        katalogdan = kaynak.endswith("Localizable.xcstrings")
        sayi = 0
        for birim in dosya.iterfind(".//x:trans-unit", ns):
            sayi += 1
            kimlik = birim.get("id", "")
            hedef = birim.find("x:target", ns)
            metin = "".join(hedef.itertext()) if hedef is not None else ""
            ad = f"{kaynak}: {kimlik!r}"[:120]
            if hedef is None or not metin.strip():
                bulgular.append(f"xliff: hedefsiz trans-unit: {ad}")
            elif yasak_var(metin):
                bulgular.append(f"xliff: hedefte {YASAK}: {ad} → {metin[:60]!r}")
            if katalogdan and katalog is not None:
                anahtar = kimlik.split("|==|")[0]  # çoğul dalları: <anahtar>|==|plural.one
                if anahtar not in katalog["strings"]:
                    bulgular.append(f"xliff: kodda var, katalogda yok: {ad}")
                elif "|==|" not in kimlik and hedef is not None and metin != tr_degeri(katalog["strings"][anahtar]):
                    bulgular.append(f"xliff: hedef kataloğun tr değerinden farklı: {ad}")
        print(f"  xliff dosyası {kaynak}: {sayi} trans-unit")
        toplam += sayi
    print(f"  xliff toplam: {toplam} trans-unit")
    return bulgular


def main(argv):
    katalog_yolu = "Localizable.xcstrings"
    xcloc = None
    i = 0
    while i < len(argv):
        if argv[i] == "--xcloc":
            xcloc = pathlib.Path(argv[i + 1])
            i += 2
        else:
            katalog_yolu = argv[i]
            i += 1

    katalog, bulgular = katalog_denetle(katalog_yolu, "katalog")
    girdi = len(katalog.get("strings", {}))
    cevrili = sum(1 for g in katalog.get("strings", {}).values()
                  if g.get("localizations", {}).get("tr", {}).get("stringUnit", {}).get("state") == "translated")
    print(f"katalog {katalog_yolu}: {girdi} girdi, {cevrili} tr çevrili, diller: "
          f"{', '.join(sorted({d for g in katalog.get('strings', {}).values() for d in g.get('localizations', {})})) or '(yok)'}")

    if xcloc is not None:
        xliff = xcloc / "Localized Contents" / "tr.xliff"
        if not xliff.is_file():
            bulgular.append(f"xliff bulunamadı: {xliff}")
        else:
            bulgular += xliff_denetle(xliff, katalog)
        for esit in sorted((xcloc / "Source Contents").rglob("Localizable.xcstrings")):
            print(f"  eşitlenmiş katalog: {esit}")
            _, b = katalog_denetle(esit, "xcloc kataloğu")
            bulgular += b

    for b in bulgular:
        print(f"  ✗ {b}")
    if bulgular:
        print(f"ÇEVİRİ DENETİMİ: {len(bulgular)} bulgu")
        return 1
    print("ÇEVİRİ DENETİMİ: temiz")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
