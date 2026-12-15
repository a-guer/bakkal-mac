# Bakkal (Mac)

Bakkal, Keceli Mağaza'nın Mac uygulamasıdır. Mağazadaki uygulamaları bir pencereden
kurar, günceller ve kaldırır. Arka planda Homebrew Cask kullanır, arayüzü Türkçedir.

## Yalnız Keceli Mağaza

Bakkal yalnız `keceli/magaza` tap'indeki cask'ları gösterir. Komut da yalnız onlara
çalıştırır. Resmî Homebrew kataloğu ya da başka bir tap'teki aynı adlı cask listede
görünmez, Bakkal onlara dokunmaz. Mağazanın adresi uygulamaya gömülü değildir.
Çalışırken `brew tap-info keceli/magaza`'dan okunur.

Bakkal ağda yalnız mağaza sunucusuyla konuşur: simgeleri oradan alır, indirmeleri
Homebrew yapar. Güncelleme denetimi, analitik ve başka bir sunucuya istek yoktur.

## Kurulum

Önce Mac'te Keceli Mağaza tanımlı olmalı: Homebrew, `keceli/magaza` tap'i ve
`brew trust`. Adımlar mağaza deposundaki `KURULUM.md` dosyasındadır. Sonra:

```sh
brew install --cask keceli/magaza/bakkal
```

Mağaza adresi tap'e IP adresiyle verilmiş olmalıdır. Bakkal simgeleri düz HTTP ile
alır. macOS'un ATS kuralı düz HTTP isteğini IP adresinde engellemez, ad ile verilen
adreste engeller. Bakkal'da ATS istisnası yoktur. Bu yüzden ad ile verilmiş bir
adreste simgeler sessizce genel simgeye düşer. Kurma, güncelleme ve kaldırma yine
çalışır.

Bakkal kendini de günceller. Yeni sürümü kurulunca pencerenin üstünde "Bakkal
güncellendi" çubuğu çıkar. "Yeniden başlat" düğmesi eski kopyayı kapatır ve yenisini
açar.

Kaldırma: `brew uninstall --cask keceli/magaza/bakkal`. Ayarlarla birlikte silmek
için `--zap` eklenir.

## Derleme

Uygulama yalnız CI'de derlenir (`.github/workflows/derle.yml`, macOS koşucusu).
Universal ve ad-hoc imzalı `Bakkal.app` üretir, ardından `Bakkal-<sürüm>.dmg`'yi
(`betikler/dmg.sh`). Duman testi ve cask uçtan uca testi de CI'de koşar. dmg,
`bakkal-dmg` artifact'ı olarak yüklenir.

Keceli'ye kilitli çekirdek (`Applite/Bakkal/`) yalnız Foundation kullanır. Testleri
Mac olmadan da koşar:

```sh
swift test
```

Ayrıntılar (yerel Swift kurulumu, CI adımları, duman testi) `BAKKAL.md` dosyasındadır.

## Yukarı akış ve lisans

Bakkal, Milán Várady'nin [Applite](https://github.com/milanvarady/Applite) uygulamasının
1.4.2 sürümünden çatallanmıştır (`UST_SURUM`). Applite MIT lisanslıdır. Lisans metni
`LICENSE.txt`'te, üçüncü kişi lisansları `LICENSE-3RD-PARTY.txt`'tedir. Bakkal da aynı
lisansla dağıtılır. Bakkal'daki hatalar için Applite'a değil bu depoya yazın.
