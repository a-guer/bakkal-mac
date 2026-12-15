#!/usr/bin/env bash
# Duman testi fikstürü: koşucunun loopback olmayan IPv4 adresinde, düz HTTP ile Keceli Mağaza
# biçiminde bir Homebrew tap'i sunar. Gerçek mağaza adresi hiçbir yerde geçmez; adres çalışma
# anında bulunur.
#
#   hazirla.sh kur <dizin>              fikstürü kurar, sunucuyu başlatır, <dizin>/ortam'ı yazar
#   hazirla.sh yayinla <dizin> <sürüm>  Casks/ornek.rb'yi <sürüm>'e çeker, commit'ler, sunucuya iter
#   hazirla.sh bakkal <dizin> <Bakkal-<sürüm>.dmg>
#                                       dmg'yi sunucuya koyar, Casks/bakkal.rb'yi mağaza biçiminde
#                                       (keceli-magaza uygulamalar/bakkal.toml → magaza/cask.py)
#                                       yazar, commit'ler, sunucuya iter
#   hazirla.sh durdur <dizin>           HTTP sunucusunu durdurur
#
# Sunucu kökü <dizin>/sunucu:
#   homebrew-magaza.git/          çıplak depo (git update-server-info: aptal HTTP ile klonlanır)
#   mac/ornek/Ornek-<sürüm>.dmg   ornek-dmg.sh'in ürettikleri
#   simgeler/mac/ornek.png
# Ayrıca yerel baska/dukkan tap'ine (file:// remote) aynı adlı `ornek` cask'ı konur: Bakkal onu
# hiç listelememeli ve ona hiç komut çalıştırmamalı.
set -euo pipefail
BURASI=$(cd "$(dirname "$0")" && pwd)
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_INSTALL_CLEANUP=1

komut=${1:?kur|yayinla|durdur}
D=${2:?dizin}
mkdir -p "$D"
D=$(cd "$D" && pwd)

gitk() { git -c user.name=bakkal-duman -c user.email=bakkal-duman@example.invalid "$@"; }

ip_bul() {
    local arayuz ip
    for arayuz in en0 en1 en2 en3 en4 en5 en6 en7 en8; do
        ip=$(ipconfig getifaddr "$arayuz" 2>/dev/null || true)
        [[ -n $ip ]] && { echo "$ip"; return 0; }
    done
    ifconfig | awk '/inet / && $2 !~ /^127\./ { print $2; exit }'
}

# Mağazanın cask biçimi (keceli-magaza magaza/cask.py: cask_yaz).
cask_yaz() { # <sürüm> <sha256> <kök>
    cat <<CASK
cask "ornek" do
  version "$1"
  sha256 "$2"

  url "$3/mac/ornek/Ornek-$1.dmg"
  name "Ornek"
  desc "Bakkal duman testi uygulaması"
  homepage "$3/"

  depends_on macos: :sonoma

  app "Ornek.app"

  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/Ornek.app"],
        writable_paths: ["Ornek.app"],
        writable_base:  :appdir
  end

  zap trash: "~/Library/Preferences/test.bakkal.ornek.plist"
end
CASK
}

# Mağazanın bakkal cask'ı, harfi harfine (keceli-magaza: cask_yaz(bakkal.toml)). `uninstall quit:`
# yok: Bakkal kendini günceller, brew onu kapatırsa yükseltmeyi başlatan süreç işini yarıda keser.
bakkal_cask_yaz() { # <sürüm> <sha256> <kök>
    cat <<CASK
cask "bakkal" do
  version "$1"
  sha256 "$2"

  url "$3/mac/bakkal/Bakkal-$1.dmg"
  name "Bakkal"
  desc "Keceli Mağaza uygulamalarını yönetir"
  homepage "$3/"

  depends_on macos: :sonoma

  app "Bakkal.app"

  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/Bakkal.app"],
        writable_paths: ["Bakkal.app"],
        writable_base:  :appdir
  end

  zap trash: [
    "~/Library/Application Support/Bakkal",
    "~/Library/Preferences/com.kecelikelam.bakkal.plist",
    "~/Library/Caches/com.kecelikelam.bakkal",
  ]
end
CASK
}

bakkal_yayinla() { # <Bakkal-<sürüm>.dmg>
    # shellcheck source=/dev/null
    source "$D/ortam"
    local dmg=$1 ad surum sha
    ad=$(basename "$dmg")
    [[ $ad =~ ^Bakkal-([0-9]+(\.[0-9]+)+)\.dmg$ ]] || { echo "dmg adı Bakkal-<sürüm>.dmg değil: $ad" >&2; exit 2; }
    surum=${BASH_REMATCH[1]}
    mkdir -p "$D/sunucu/mac/bakkal"
    cp "$dmg" "$D/sunucu/mac/bakkal/$ad"
    sha=$(shasum -a 256 "$D/sunucu/mac/bakkal/$ad" | cut -d' ' -f1)
    bakkal_cask_yaz "$surum" "$sha" "$KOK" >"$D/kaynak/Casks/bakkal.rb"
    gitk -C "$D/kaynak" add -A
    gitk -C "$D/kaynak" commit -qm "bakkal $surum"
    gitk -C "$D/kaynak" push -q "$D/sunucu/homebrew-magaza.git" main
    git -C "$D/sunucu/homebrew-magaza.git" update-server-info
    echo "yayınlandı: bakkal $surum ($(git -C "$D/kaynak" rev-parse --short HEAD))"
}

yayinla() { # <sürüm>
    # shellcheck source=/dev/null
    source "$D/ortam"
    local surum=$1 sha
    sha=$(shasum -a 256 "$D/sunucu/mac/ornek/Ornek-$surum.dmg" | cut -d' ' -f1)
    # ORNEK_KOK: indirme adresinin kökü başka olsun (uçtan uca: yanıtsız adres senaryosu).
    cask_yaz "$surum" "$sha" "${ORNEK_KOK:-$KOK}" >"$D/kaynak/Casks/ornek.rb"
    gitk -C "$D/kaynak" add -A
    gitk -C "$D/kaynak" commit -qm "ornek $surum${ORNEK_KOK:+ ($ORNEK_KOK)}"
    gitk -C "$D/kaynak" push -q "$D/sunucu/homebrew-magaza.git" main
    git -C "$D/sunucu/homebrew-magaza.git" update-server-info
    echo "yayınlandı: ornek $surum ($(git -C "$D/kaynak" rev-parse --short HEAD))"
}

case $komut in
kur)
    IP=$(ip_bul)
    [[ -n $IP && $IP != 127.* ]] || { echo "loopback olmayan IPv4 adresi bulunamadı" >&2; exit 1; }
    mkdir -p "$D/sunucu/mac/ornek" "$D/sunucu/simgeler/mac" "$D/simge"

    # İki ayrı görünüşlü simge: mağazanınki (turuncu "M") ve uygulamanın kendi .icns'i (mavi "U"),
    # ekran görüntüsünde hangi kaynağın gösterildiği gözle de ayırt edilsin. Çizici
    # (SIMGE_CIZICI = pencere --ciz) yoksa sistemin genel simgesi kullanılır.
    genel=/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericApplicationIcon.icns
    if [[ -n ${SIMGE_CIZICI:-} ]] && "$SIMGE_CIZICI" --ciz "$D/sunucu/simgeler/mac/ornek.png" E8833A M &&
        "$SIMGE_CIZICI" --ciz "$D/simge/uygulama.png" 3A7BE8 U; then
        sips -s format icns "$D/simge/uygulama.png" --out "$D/simge/Ornek.icns" >/dev/null
    else
        sips -s format png -z 256 256 "$genel" --out "$D/sunucu/simgeler/mac/ornek.png" >/dev/null
        cp "$genel" "$D/simge/Ornek.icns"
    fi
    ORNEK_ICNS="$D/simge/Ornek.icns" "$BURASI/ornek-dmg.sh" "$D/sunucu/mac/ornek" 1.0 1.1

    # Sunucu: boş bir kapı bulunana kadar dene.
    PORT=""
    for aday in 18765 18766 18767 28765 38765; do
        nohup python3 -m http.server --bind "$IP" --directory "$D/sunucu" "$aday" \
            >>"$D/sunucu.log" 2>&1 &
        pid=$!
        for _ in $(seq 1 40); do
            curl -sf -o /dev/null "http://$IP:$aday/simgeler/mac/ornek.png" && { PORT=$aday; break; }
            kill -0 "$pid" 2>/dev/null || break
            sleep 0.25
        done
        [[ -n $PORT ]] && break
        kill "$pid" 2>/dev/null || true
    done
    [[ -n $PORT ]] || { echo "HTTP sunucusu açılamadı" >&2; cat "$D/sunucu.log" >&2; exit 1; }
    KOK="http://$IP:$PORT"
    cat >"$D/ortam" <<ORTAM
IP=$IP
PORT=$PORT
KOK=$KOK
REMOTE=$KOK/homebrew-magaza.git
SUNUCU_PID=$pid
ORTAM

    # Mağaza tap'i: 1.0 yayımlanmış çıplak depo.
    gitk init -q -b main "$D/kaynak"
    mkdir -p "$D/kaynak/Casks"
    printf '# Bakkal duman testi tap fikstürü\n' >"$D/kaynak/README.md"
    gitk -C "$D/kaynak" add -A
    gitk -C "$D/kaynak" commit -qm "fikstür"
    gitk clone -q --bare "$D/kaynak" "$D/sunucu/homebrew-magaza.git"
    yayinla 1.0

    # Başka bir tap'te aynı adlı cask (Keceli değil). İndirme adresi yok: yanlışlıkla
    # kurulmaya kalkılırsa yüksek sesle başarısız olur.
    gitk init -q -b main "$D/baska-kaynak"
    mkdir -p "$D/baska-kaynak/Casks"
    cat >"$D/baska-kaynak/Casks/ornek.rb" <<'CASK'
cask "ornek" do
  version "9.0"
  sha256 :no_check

  url "file:///var/empty/bakkal-duman-yok/Baska-9.0.dmg"
  name "Baska Ornek"
  desc "Başka tap'teki aynı adlı cask: Bakkal ona dokunmamalı"
  homepage "https://example.invalid/"

  app "Baska.app"
end
CASK
    gitk -C "$D/baska-kaynak" add -A
    gitk -C "$D/baska-kaynak" commit -qm "baska ornek"
    gitk clone -q --bare "$D/baska-kaynak" "$D/homebrew-dukkan.git"
    brew untap baska/dukkan >/dev/null 2>&1 || true
    brew tap baska/dukkan "file://$D/homebrew-dukkan.git"

    echo "fikstür hazır: $KOK (sunucu pid $pid)"
    cat "$D/ortam"
    ;;
yayinla)
    yayinla "${3:?sürüm}"
    ;;
bakkal)
    bakkal_yayinla "${3:?Bakkal-<sürüm>.dmg}"
    ;;
durdur)
    # shellcheck source=/dev/null
    source "$D/ortam"
    kill "$SUNUCU_PID" 2>/dev/null || true
    for _ in $(seq 1 20); do kill -0 "$SUNUCU_PID" 2>/dev/null || break; sleep 0.25; done
    echo "sunucu durduruldu ($SUNUCU_PID)"
    ;;
*)
    echo "bilinmeyen komut: $komut" >&2
    exit 2
    ;;
esac
