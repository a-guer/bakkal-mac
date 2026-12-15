#!/usr/bin/env bash
# Yalnız bilgi: Homebrew'un tap güveni (`brew trust`) davranışını CI günlüğüne
# döker. Hiçbir zaman başarısız olmaz (çıkış 0). Koşucuda geçici iki tap açar:
#   deneme/dukkan  `brew tap-new` ile, uzak depo yok;
#   deneme/uzak    yerel çıplak depodan, özel remote ile (Keceli'nin durumu gibi).
# Bulgular `TapDurumu.guvenilir` ve `BrewKomutu.guven()` biçimini kesinleştirir.
set -u
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_INSTALL_CLEANUP=1
gecici=$(mktemp -d /tmp/bakkal-guven.XXXXXX)

git config --global user.name >/dev/null 2>&1 || git config --global user.name "bakkal-ci"
git config --global user.email >/dev/null 2>&1 || git config --global user.email "bakkal-ci@example.invalid"

# Komutu stdin'siz (etkileşimsiz, Bakkal'ın Process'i gibi) koşar, ilk $SATIR satırı yazar.
b() {
    echo
    echo "===== \$ brew $*"
    brew "$@" </dev/null >"$gecici/cikti" 2>&1
    local kod=$?
    head -n "${SATIR:-60}" "$gecici/cikti"
    echo "===== (çıkış kodu: $kod)"
}

b --version
SATIR=80 b trust --help
SATIR=30 b untrust --help

# Deneme uygulaması: en küçük .app, zipli.
mkdir -p "$gecici/Ornek.app/Contents/MacOS"
printf '#!/bin/sh\nexit 0\n' >"$gecici/Ornek.app/Contents/MacOS/Ornek"
chmod +x "$gecici/Ornek.app/Contents/MacOS/Ornek"
(cd "$gecici" && ditto -c -k --keepParent Ornek.app Ornek-1.0.zip)

cask_yaz() {
    mkdir -p "$1/Casks"
    cat >"$1/Casks/ornek.rb" <<EOF
cask "ornek" do
  version "1.0"
  sha256 :no_check

  url "file://$gecici/Ornek-1.0.zip"
  name "Ornek"
  desc "Bakkal güven keşfi denemesi"
  homepage "https://example.invalid/"

  app "Ornek.app"
end
EOF
}

echo
echo "########## 1) deneme/dukkan (tap-new, remote yok)"
b tap-new deneme/dukkan
yer=$(brew --repository deneme/dukkan)
cask_yaz "$yer"
git -C "$yer" add Casks/ornek.rb && git -C "$yer" commit -qm "ornek" && echo "cask commit'lendi: $yer"
b tap-info --json deneme/dukkan
b tap-info deneme/dukkan
SATIR=20 b info --json=v2 --cask deneme/dukkan/ornek
b trust --json=v1
SATIR=40 b install --cask deneme/dukkan/ornek
b trust --json=v1
b tap-info --json deneme/dukkan
SATIR=20 b list --cask --full-name
SATIR=20 b outdated --cask --json=v2 deneme/dukkan/ornek
SATIR=20 b info --json=v2 --cask deneme/dukkan/ornek
SATIR=20 b uninstall --cask deneme/dukkan/ornek --force
b trust --json=v1
b trust --tap deneme/dukkan
b trust deneme/dukkan
b tap-info --json deneme/dukkan
b trust --json=v1

echo
echo "########## 2) deneme/uzak (özel remote, Keceli gibi)"
kaynak="$gecici/kaynak"
mkdir -p "$kaynak" && git -C "$kaynak" init -q -b main
cask_yaz "$kaynak"
git -C "$kaynak" add -A && git -C "$kaynak" commit -qm "ornek"
git clone -q --bare "$kaynak" "$gecici/homebrew-uzak.git"
b tap deneme/uzak "file://$gecici/homebrew-uzak.git"
b tap-info --json deneme/uzak
b tap-info deneme/uzak
SATIR=20 b info --json=v2 --cask deneme/uzak/ornek
SATIR=40 b install --cask deneme/uzak/ornek
b trust --json=v1
b tap-info --json deneme/uzak
SATIR=20 b uninstall --cask deneme/uzak/ornek --force
b trust --json=v1
b trust --tap deneme/uzak
b tap-info --json deneme/uzak
b trust --json=v1
b untrust --tap deneme/uzak
b tap-info --json deneme/uzak

echo
echo "########## temizlik"
b untrust --tap deneme/dukkan
b untap deneme/dukkan
b untap deneme/uzak
b trust --json=v1
# `brew tap-new` geliştirici modunu kendiliğinden açar; sonraki adımlar (duman) etkilenmesin.
b developer off
b developer
rm -rf "$gecici"
exit 0
