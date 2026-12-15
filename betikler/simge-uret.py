#!/usr/bin/env python3
"""Bakkal simgesini üretir: yeşil zemin, çizgili tenteli küçük dükkân.

    python3 -I betikler/simge-uret.py [--onizleme <dizin>]

Android Bakkal'ın simgesiyle aynı çizim (a-guer/bakkal, betikler/simge-uret.py; şekil listesi
oradan değiştirilmeden alındı). Icon Composer biçiminde `Applite/AppIcon.icon` yazar:
  icon.json            zemin: düz #1F5C44 dolgu (macOS 26 simgeyi kendisi biçimlendirir;
                       gri kare içinde eski usul simge olmaz)
  Assets/dukkan.png    ön katman: şeffaf zeminde dükkân, 1024 pt tuval
Xcode (actool) bundan Assets.car ve eski macOS sürümleri için AppIcon.icns üretir.

--onizleme: 16, 32, 128 ve 1024 piksellik önizlemeler (zemin + ön katman, yuvarlak kare) ve
hepsini yan yana gösteren bir sayfa yazar.
"""
import json
import pathlib
import shutil
import sys

from PIL import Image, ImageDraw

ZEMIN = "#1F5C44"
KREM = "#E6D3AE"
BEYAZ = "#FBF8F1"
KIRMIZI = "#C8423B"
KAHVE = "#7A4A2A"
CAM = "#9CC7D9"

# 108x108 ızgara; güvenli bölge ~21..87.
TENTE_Y0, TENTE_Y1 = 32, 44
SERIT = [(30 + 8 * i, 30 + 8 * (i + 1)) for i in range(6)]  # 30..78, 6 şerit

TUVAL = 1024  # Icon Composer tuvali (pt); ön katman PNG'si 1 px = 1 pt
# macOS 26 simgeyi kendi yuvarlak karesinde çizer; dükkân Android'deki orandan biraz küçük durur
# (genişliği karenin ~%60'ı), kenarlara yapışmaz. Merkez: (54, 53), dükkânın görsel ortası.
OLCEK = 0.9
MERKEZ = (54, 53)
KOK = pathlib.Path(__file__).resolve().parent.parent
SIMGE = KOK / "Applite/AppIcon.icon"


def sekiller():
    """(tür, renk, koordinatlar) listesi. tür: rect | circle"""
    s = []
    # dükkân gövdesi
    s.append(("rect", KREM, (33, 44, 75, 78)))
    # kapı ve vitrinler
    s.append(("rect", KAHVE, (48, 58, 60, 78)))
    s.append(("rect", CAM, (37, 52, 45, 62)))
    s.append(("rect", CAM, (63, 52, 71, 62)))
    # tente: şeritler + alt kenarda yarım daire saçaklar
    for i, (x0, x1) in enumerate(SERIT):
        renk = KIRMIZI if i % 2 == 0 else BEYAZ
        s.append(("rect", renk, (x0, TENTE_Y0, x1, TENTE_Y1)))
        s.append(("circle", renk, ((x0 + x1) / 2, TENTE_Y1, 4)))
    # tabela çubuğu
    s.append(("rect", KAHVE, (30, 28, 78, 32)))
    return s


def dukkan(boyut=TUVAL):
    """Şeffaf zeminde dükkân. 108 ızgarasının ortadaki 72'lik kısmı (18..90) tuvali doldurur
    (Android'in uyarlanabilir simgesinde görünen alan); dükkân OLCEK ile ortada küçültülür."""
    o = 4  # örnekleme çarpanı
    n = boyut * o
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    olc = n / 72

    def p(x, y):
        x = MERKEZ[0] + (x - MERKEZ[0]) * OLCEK
        y = MERKEZ[1] + (y - MERKEZ[1]) * OLCEK + (54 - MERKEZ[1])  # tuvalin ortasına
        # örnekleme ızgarasında tam sayı: tente şeritleriyle saçakları arasında boşluk kalmaz
        return (round((x - 18) * olc), round((y - 18) * olc))

    for tur, renk, k in sekiller():
        if tur == "rect":
            x0, y0 = p(*k[:2])
            x1, y1 = p(*k[2:])
            # ImageDraw.rectangle sağ/alt kenarı da boyar
            d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=renk)
        else:
            cx, cy, r = k
            (cx, cy), r = p(cx, cy), r * olc * OLCEK
            d.pieslice((cx - r, cy - r, cx + r, cy + r), 0, 180, fill=renk)
    return im.resize((boyut, boyut), Image.LANCZOS)


def renk_srgb(hex_renk):
    r, g, b = (int(hex_renk[i:i + 2], 16) / 255 for i in (1, 3, 5))
    return f"srgb:{r:.5f},{g:.5f},{b:.5f},1.00000"


def icon_json():
    return {
        "fill": {"solid": renk_srgb(ZEMIN)},
        "groups": [
            {
                "layers": [
                    {
                        "image-name": "dukkan.png",
                        "name": "dukkan",
                        "glass": False,
                    }
                ],
                "shadow": {"kind": "neutral", "opacity": 0.5},
                "translucency": {"enabled": False, "value": 0.5},
            }
        ],
        "supported-platforms": {"squares": ["macOS"]},
    }


def yaz():
    if SIMGE.exists():
        shutil.rmtree(SIMGE)
    (SIMGE / "Assets").mkdir(parents=True)
    dukkan().save(SIMGE / "Assets/dukkan.png", optimize=True)
    (SIMGE / "icon.json").write_text(json.dumps(icon_json(), indent=2, ensure_ascii=False) + "\n")
    print("simge yazıldı:", SIMGE)


def onizleme(boyut, on):
    """macOS'un yaptığına yakın: yuvarlak kare zemin, üstünde ön katman; küçük boyutlar
    1024'ten küçültülür."""
    o = 4
    n = TUVAL * o
    taban = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    ImageDraw.Draw(taban).rounded_rectangle((0, 0, n - 1, n - 1), radius=n * 0.225, fill=ZEMIN)
    taban = taban.resize((TUVAL, TUVAL), Image.LANCZOS)
    taban.alpha_composite(on)
    return taban.resize((boyut, boyut), Image.LANCZOS) if boyut != TUVAL else taban


def onizlemeler(dizin):
    dizin = pathlib.Path(dizin)
    dizin.mkdir(parents=True, exist_ok=True)
    on = Image.open(SIMGE / "Assets/dukkan.png").convert("RGBA")
    boyutlar = [16, 32, 128, 1024]
    resimler = {b: onizleme(b, on) for b in boyutlar}
    for b, im in resimler.items():
        im.save(dizin / f"onizleme-{b}.png")
    # Yan yana sayfa: açık ve koyu zeminde, küçükler ayrıca 8 kat büyütülmüş (piksel görünsün).
    kenar = 24
    genislik = kenar + sum(b + kenar for b in (16, 32, 128)) + 2 * (128 + kenar) + 256 + kenar
    sayfa = Image.new("RGBA", (genislik, 2 * (256 + 2 * kenar)), "#ECECEC")
    ImageDraw.Draw(sayfa).rectangle((0, 256 + 2 * kenar, genislik, 2 * (256 + 2 * kenar)), fill="#1E1E1E")
    for satir in range(2):
        y = satir * (256 + 2 * kenar) + kenar
        x = kenar
        for b in (16, 32, 128):
            sayfa.alpha_composite(resimler[b], (x, y))
            x += b + kenar
        for b in (16, 32):
            buyuk = resimler[b].resize((128, 128), Image.NEAREST)
            sayfa.alpha_composite(buyuk, (x, y))
            x += 128 + kenar
        sayfa.alpha_composite(resimler[1024].resize((256, 256), Image.LANCZOS), (x, y))
    sayfa.save(dizin / "onizleme-sayfa.png")
    print("önizlemeler:", dizin)


def main(argv):
    yaz()
    if len(argv) == 2 and argv[0] == "--onizleme":
        onizlemeler(argv[1])
    elif argv:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
