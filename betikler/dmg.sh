#!/usr/bin/env bash
# Bakkal.app'ten Bakkal-<sürüm>.dmg üretir: içinde Bakkal.app ve /Applications kısayolu.
# Sürüm .app'in CFBundleShortVersionString'idir (CI bunun MARKETING_VERSION olduğunu denetler).
#
# Kullanım: betikler/dmg.sh [<Bakkal.app>] [<çıktı-dizini>]
#   varsayılan .app: yapi/Build/Products/Release/Bakkal.app, varsayılan çıktı: yapi
# Biçim HFS+ ve UDZO: mağazanın simge adımı (magaza/simge.py, 7z) dmg'yi bu biçimde okur.
# Yalnız macOS'ta (hdiutil) çalışır. Çıktının son satırı dmg'nin yoludur.
set -euo pipefail
DEPO=$(cd "$(dirname "$0")/.." && pwd)
app=${1:-$DEPO/yapi/Build/Products/Release/Bakkal.app}
cikti=${2:-$DEPO/yapi}
[[ -d $app && -f $app/Contents/Info.plist ]] || { echo "Bakkal.app bulunamadı: $app" >&2; exit 1; }
[[ $(basename "$app") == Bakkal.app ]] || { echo "uygulamanın adı Bakkal.app olmalı: $app" >&2; exit 1; }
surum=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
[[ $surum =~ ^[0-9]+(\.[0-9]+)+$ ]] || { echo "geçersiz sürüm: '$surum'" >&2; exit 1; }
mkdir -p "$cikti"
dmg="$(cd "$cikti" && pwd)/Bakkal-$surum.dmg"

gecici=$(mktemp -d "${TMPDIR:-/tmp}/bakkal-dmg.XXXXXX")
trap 'rm -rf "$gecici"' EXIT
mkdir "$gecici/Bakkal"
# ditto: imza, genişletilmiş öznitelikler ve bağlar olduğu gibi kopyalanır.
ditto "$app" "$gecici/Bakkal/Bakkal.app"
ln -s /Applications "$gecici/Bakkal/Applications"
codesign --verify --deep --strict "$gecici/Bakkal/Bakkal.app"

# hdiutil koşucuda ara sıra "Resource busy" ile düşer: birkaç kez dene.
for deneme in 1 2 3 4 5; do
    if hdiutil create -quiet -ov -volname "Bakkal" -srcfolder "$gecici/Bakkal" \
        -fs HFS+ -format UDZO "$dmg"; then
        break
    fi
    ((deneme < 5)) || { echo "hdiutil başarısız: $dmg" >&2; exit 1; }
    sleep 2
done
hdiutil verify -quiet "$dmg"
echo "$dmg"
