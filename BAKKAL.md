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
klasördeki dosyalar Foundation dışında bir şey içe aktarmaz. SwiftUI, AppKit,
Combine ve GRDB yasaktır; CI bunu denetler.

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
tetiklemede (`workflow_dispatch`) çalışır. Koşucu `xcode-27`'dir (macOS 27,
Xcode 27, arm64). Adımları şunlardır:

1. Ortam dökümü.
2. `swift test`.
3. `Applite/Bakkal` klasörünün yalnız Foundation kullandığının denetimi.
4. `xcodebuild` ile Release derlemesi. İmza ad-hoc'tur
   (`CODE_SIGN_IDENTITY=-`, `DEVELOPMENT_TEAM=` boş) ve türetilmiş veri
   `yapi/` altına yazılır.
5. Info.plist ve `codesign` dökümü.
6. Zipli `.app`, `bakkal-app` adlı artifact olarak yüklenir.

Uygulama yalnız CI'de derlenir. Bu depoda Xcode projesi gerektiren yerel bir
adım yoktur.
