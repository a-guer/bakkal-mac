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
2. `swift test`.
3. `Applite/Bakkal` klasörünün yalnız Foundation kullandığının denetimi
   (`betikler/yalniz-foundation.sh`).
4. `xcodebuild` ile Release derlemesi (`generic/platform=macOS`, universal). İmza ad-hoc'tur
   (`CODE_SIGN_IDENTITY=-`, `DEVELOPMENT_TEAM=` boş) ve türetilmiş veri
   `yapi/` altına yazılır.
5. Info.plist ve `codesign` dökümü. `lipo -archs` çıktısında arm64 ile
   x86_64'ün ikisi de bulunmazsa adım kırmızı olur.
6. Zipli `.app`, `bakkal-app` adlı artifact olarak yüklenir.

Uygulama yalnız CI'de derlenir. Bu depoda Xcode projesi gerektiren yerel bir
adım yoktur.
