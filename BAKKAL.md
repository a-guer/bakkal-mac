# Bakkal (Mac)

Bakkal, [Applite](https://github.com/milanvarady/Applite) üzerine kurulmuş bir
Homebrew Cask arayüzüdür. Applite'tan farkı, yalnız `keceli/magaza` tap'indeki
cask'ları gösterip yüklemesi, güncellemesi ve kaldırmasıdır. Arayüzü yalnız
Türkçedir.

- Yukarı akış: `ust` uzak deposu (milanvarady/Applite). Çatallanılan sürüm
  `UST_SURUM` dosyasındadır (`v1.4.2`).
- Bakkal'ın çalışma dalı `bakkal`'dır.
- Lisans: MIT (`LICENSE.txt`, `LICENSE-3RD-PARTY.txt` korunur).

## Çekirdek: `Applite/Bakkal/`

Keceli'ye kilitli mantık `Applite/Bakkal/` klasöründe durur. Kural şudur: bu
klasördeki dosyalar Foundation dışında bir şey içe aktarmaz. CI bunu izin
listesiyle denetler: `betikler/yalniz-foundation.sh`, modülü Foundation olmayan
her import satırında (`@preconcurrency import X`, `import struct X.Y` dahil)
hata verir. Yerelde de aynı komut çalıştırılabilir.

Aynı klasör iki yerde derlenir:

- Xcode uygulama hedefi onu klasör eşitlemesiyle derler. Bu yüzden pbxproj
  düzenlemek gerekmez.
- Kök dizindeki `Package.swift` onu `BakkalCekirdek` modülü olarak derler.
  Testleri `Tests/BakkalCekirdekTests/` altındadır.

## Kimlik, simge, dil

- Ad `Bakkal` (`Bakkal.app`, çalıştırılabilir `Bakkal`), bundle kimliği
  `com.kecelikelam.bakkal`. Xcode hedefi ve şeması `Applite` adını korur; ürün adı
  pbxproj'daki `PRODUCT_NAME = Bakkal` ayarından gelir.
- Sürüm: `MARKETING_VERSION = 1.4.2.1`, `CURRENT_PROJECT_VERSION = 1`; Hakkında'da
  `1.4.2-bakkal.1` yazar.
- Veri: `~/Library/Application Support/Bakkal/` (`VeriYolu`, çekirdekte testli): GRDB
  kataloğu `casks.sqlite` ve parola penceresinin simgesi `prompt-icon.png`. Tercihler
  bundle kimliğinden ayrılır. Applite ile yan yana çalışır, onun dosyalarına dokunmaz.
- Simge: Android Bakkal'ın çizimi (yeşil zemin, çizgili tenteli dükkân).
  `python3 -I betikler/simge-uret.py [--onizleme <dizin>]` Icon Composer biçiminde
  `Applite/AppIcon.icon`'u yazar: düz `#1F5C44` zemin dolgusu ve şeffaf dükkân katmanı
  (`Assets/dukkan.png`). macOS 26 simgeyi kendisi biçimlendirir; eski sürümler için Xcode
  `AppIcon.icns` üretir. CI derlenen simgeyi `bakkal-kimlik` artifact'ına koyar.
- Dil: yalnız Türkçe. Geliştirme bölgesi `tr`, `Localizable.xcstrings`
  `sourceLanguage = tr` ve tek dil `tr`; kod anahtarları Türkçe yazılır, her girdinin
  `tr` değeri çevrili işaretlidir. `python3 -I betikler/ceviri-denetle.py` kataloğu
  yerelde denetler; CI ayrıca `xcodebuild -exportLocalizations -exportLanguage tr` ile
  Xcode'un koddan çıkardığı dizeleri alır ve hedefsiz ya da katalogda olmayan dize
  bırakmaz.

## Mağaza adresi IP olmalı

Bakkal mağaza kök adresini `brew tap-info --json keceli/magaza` → `remote`'tan çıkarır
ve simgeleri oradan düz HTTP ile alır. Info.plist'te ATS istisnası yoktur. ATS, düz
HTTP'yi IP adresinde engellemez, ana bilgisayar adında engeller. Tap bir adla
(ör. MagicDNS) eklenmişse simgeler sessizce genel simgeye düşer. Kurma, güncelleme ve
kaldırma bozulmaz. Bu yüzden tap'in adresi IP olmalıdır. Adres depoda ve dmg'de
geçmez.

## Yerel Swift (Linux, sudo'suz)

Testler Mac olmadan, Linux'ta da koşar. Araç zinciri
[swiftly](https://www.swift.org/install/linux/) ile kullanıcı dizinine kurulur:

```sh
curl -O "https://download.swift.org/swiftly/linux/swiftly-$(uname -m).tar.gz"
tar zxf "swiftly-$(uname -m).tar.gz"
./swiftly init --quiet-shell-followup
. ~/.local/share/swiftly/env.sh
swift --version
```

`swiftly init` en güncel kararlı Swift 6 sürümünü kurar. Kurulum
`~/.local/share/swiftly` altına gider. Eksik sistem kitaplığı varsa
swiftly bunu söyler.

## Testler

```sh
swift test
```

## CI

`.github/workflows/derle.yml` dosyası `bakkal` dalına her itmede ve elle
tetiklemede (`workflow_dispatch`) çalışır. Koşucu `macos-26-intel`'dir.

Koşucu başta `xcode-27` (macOS 27, Xcode 27, arm64) idi. Ancak GitHub'ın arm64
macOS koşucularında kapasite sıkıntısı vardı. İş hiç makine bulamadı ve 15
dakika sonra şu notla iptal edildi: "The job was not acquired by Runner of type
hosted even after multiple attempts". Aynı saatte başka depolardaki `macos-26`
(arm64) işleri de aynı notla düştü: "Due to capacity constraints, jobs
targeting macOS arm64 runners may experience longer queue times". Intel işleri
ise çalıştı. Bu yüzden derleme Intel koşucusuna alındı. Uygulama yine universal
(arm64 + x86_64) derlenir ve CI bunu `lipo -archs` ile denetler.

Adımları şunlardır:

1. Ortam dökümü.
2. brew trust keşfi (`betikler/guven-kesfi.sh`). Yalnız bilgi verir, hiç başarısız olmaz.
   Koşucuda geçici iki tap açar ve `brew tap-info --json`, `brew trust --help`,
   güvenilmemiş tap'ten `info`/`install` çıktılarını günlüğe döker.
3. `swift test`.
4. `Applite/Bakkal` klasörünün yalnız Foundation kullandığının denetimi
   (`betikler/yalniz-foundation.sh`).
5. Kilit. `"--cask"` dizesi yalnız `Applite/Bakkal/` altında geçebilir: bütün cask
   komutları `BrewKomutu`'ndan kurulur. `Applite` altında `formulae.brew.sh`,
   `jsdelivr`, `applite.app`, `discord`, `github.io`, `SUFeedURL` ve `Sparkle`
   geçmez.
6. `xcodebuild` ile Release derlemesi (`generic/platform=macOS`, universal). İmza ad-hoc'tur
   (`CODE_SIGN_IDENTITY=-`, `DEVELOPMENT_TEAM=` boş) ve türetilmiş veri
   `yapi/` altına yazılır.
7. Info.plist ve `codesign` dökümü. `lipo -archs` çıktısında arm64 ile
   x86_64'ün ikisi de bulunmazsa adım kırmızı olur.
8. `.app` içinde `Sparkle.framework` yoktur; ikilide ve paket dosyalarında
   `formulae.brew.sh` ile `jsdelivr` geçmez.
9. Kimlik: `Bakkal.app`, bundle kimliği, sürüm, `CFBundleDevelopmentRegion = tr`,
   `LSMinimumSystemVersion = 14.0` (mağaza cask'ındaki `sonoma`), `.lproj` olarak yalnız
   `tr.lproj`, imzada `get-task-allow` yok; derlenen simge `yapi/simge` altına çıkarılır.
10. Zipli `.app`, `bakkal-app` adlı artifact olarak yüklenir.
11. dmg: `betikler/dmg.sh` → `yapi/Bakkal-<sürüm>.dmg` (içinde `Bakkal.app` ve
    `/Applications` kısayolu; HFS+ UDZO, mağazanın simge adımı 7z ile okur). `bakkal-dmg`
    artifact'ı olarak yüklenir; mağazaya giden dosya budur.
12. Duman testi (`test/duman/kosu.sh`).
13. Cask uçtan uca (`test/duman/uctan-uca.sh`). dmg, mağaza biçimindeki `bakkal`
    cask'ıyla (`hazirla.sh bakkal`, `uninstall quit:` yok) koşucunun HTTP tap'inde
    yayımlanır. Ardından `brew install --cask keceli/magaza/bakkal` çalışır ve
    `/Applications/Bakkal.app` açılır (`katalog:` satırları). Kendini güncelleme turu:
    sürümü bir artırılmış ikinci dmg yayımlanır. Bakkal tap'i kendisi tazeler ve kendi
    cask'ını günceller. Yeniden başlatma çubuğu görünür. "Yeniden başlat" yolu eski
    süreci kapatır, yeni sürüm `/Applications`'tan açılır (LaunchServices'in `Version`'ı B'nin
    `CFBundleVersion`'ı). Ardından iki senaryo daha koşar. Birinde indirme adresi
    bağlantıyı reddeder (kapalı kapı). Yükle'ye basılınca kullanıcı iletisi Türkçe "mağazaya
    ulaşılamıyor" olmalı, içinde adres ya da URL olmamalı. Ötekinde aynı token
    (`ornek`) başka bir tap'ten kuruludur. Kartta Yükle yerine "Başka bir kaynaktan
    kurulu" notu görünür ve kurma reddedilir, öbür uygulamaya dokunulmaz. Sonda
    `brew uninstall --cask`.
14. Çeviri: xliff dışa aktarımı ve `ceviri-denetle.py --xcloc`; simge ve xcloc
    `bakkal-kimlik` artifact'ına, ekran görüntüleri ve günlükler `bakkal-duman`
    artifact'ına gider.

Duman testinin davranışı değiştiren kancaları (`BAKKAL_EYLEM`, `BAKKAL_BREW_ADAYLARI`,
`BAKKAL_YENIDEN_BASLAT=<saniye>`) yalnız root sahipli işaret dosyası
(`/Library/Application Support/Bakkal/duman-testi-izni`) varken dinlenir.
`BAKKAL_YENIDEN_BASLAT`, eylem Bakkal'ın kendi cask'ını güncellediyse o kadar
saniye bekler (çubuğun ekran görüntüsü için). Sonra "Yeniden başlat" düğmesinin
yolunu çalıştırır.

Swift kaynaklarında tırnak içinde `Applite` geçen dize kalmaz (tek istisna Hakkında'daki
lisans notu); katalog da her itmede `ceviri-denetle.py` ile denetlenir.

Kilit adımı kırmızı olsa da derleme ve derleme sonrası denetimler koşar; iş yine
kırmızı biter.

Uygulama yalnız CI'de derlenir. Bu depoda Xcode projesi gerektiren yerel bir
adım yoktur.
