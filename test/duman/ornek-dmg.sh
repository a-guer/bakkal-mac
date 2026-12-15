#!/usr/bin/env bash
# Duman testi: içinde en küçük Ornek.app olan Ornek-<sürüm>.dmg dosyalarını üretir.
# Sürümler Info.plist'te farklıdır, bu yüzden her dmg'nin sha256'sı da farklıdır.
# Kullanım: test/duman/ornek-dmg.sh <hedef-dizin> [sürüm ...]   (varsayılan: 1.0 1.1)
# ORNEK_ICNS=<dosya.icns> verilirse uygulamaya kendi simgesi konur (CFBundleIconFile): Bakkal,
# mağaza simgesine ulaşamadığında yüklü uygulamanın simgesini gösterebilmeli.
set -euo pipefail
hedef=${1:?hedef dizin}
shift
(($#)) || set -- 1.0 1.1
mkdir -p "$hedef"

for surum in "$@"; do
    gecici=$(mktemp -d "${TMPDIR:-/tmp}/ornek-dmg.XXXXXX")
    app="$gecici/Ornek/Ornek.app"
    mkdir -p "$app/Contents/MacOS"
    simge_anahtari=""
    if [[ -n ${ORNEK_ICNS:-} && -s $ORNEK_ICNS ]]; then
        mkdir -p "$app/Contents/Resources"
        cp "$ORNEK_ICNS" "$app/Contents/Resources/Ornek.icns"
        simge_anahtari=$'\t<key>CFBundleIconFile</key>\n\t<string>Ornek</string>'
    fi
    cat >"$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key>
	<string>test.bakkal.ornek</string>
	<key>CFBundleName</key>
	<string>Ornek</string>
	<key>CFBundleExecutable</key>
	<string>Ornek</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>$surum</string>
	<key>CFBundleVersion</key>
	<string>$surum</string>
	<key>LSMinimumSystemVersion</key>
	<string>11.0</string>
$simge_anahtari
</dict>
</plist>
PLIST
    printf '#!/bin/sh\nexit 0\n' >"$app/Contents/MacOS/Ornek"
    chmod +x "$app/Contents/MacOS/Ornek"
    # hdiutil koşucuda ara sıra "Resource busy" ile düşer: birkaç kez dene.
    for deneme in 1 2 3 4 5; do
        if hdiutil create -quiet -ov -volname "Ornek" -srcfolder "$gecici/Ornek" \
            -fs HFS+ -format UDZO "$hedef/Ornek-$surum.dmg"; then
            break
        fi
        ((deneme < 5)) || { echo "hdiutil başarısız: Ornek-$surum.dmg" >&2; exit 1; }
        sleep 2
    done
    rm -rf "$gecici"
    echo "dmg: $hedef/Ornek-$surum.dmg"
done
