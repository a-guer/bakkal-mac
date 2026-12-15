#!/usr/bin/env bash
# Cask uçtan uca: CI'nin ürettiği Bakkal-<sürüm>.dmg mağaza biçimindeki `bakkal` cask'ıyla
# (hazirla.sh bakkal) koşucunun HTTP tap'inde yayımlanır ve Homebrew ile kurulur; ardından
# kendini güncelleme turu: daha yüksek sürümlü ikinci dmg yayımlanır, /Applications'taki Bakkal
# kendi cask'ını günceller, yeniden başlatma çubuğu görünür, "Yeniden başlat" yolu eski süreci
# kapatır ve /Applications'tan yeni sürüm açılır. Sonda `brew uninstall --cask`.
# /Applications'a kurar, tap ekler ve güvenir: yalnızca CI'da çalıştırın.
#
# Kullanım: test/duman/uctan-uca.sh <Bakkal-<sürüm>.dmg> [çıktı-dizini]   (varsayılan: yapi)
#   <çıktı>/ekran/uctan-uca-*.png   ekran görüntüleri
#   <çıktı>/uctan-uca/              tanı çıktıları (*.log), brew çıktıları, B sürümünün dmg'si
# Bir denetim bile başarısızsa çıkış 1.
set -uo pipefail

BURASI=$(cd "$(dirname "$0")" && pwd)
DEPO=$(cd "$BURASI/../.." && pwd)
DMG_A=$(cd "$(dirname "${1:?Bakkal-<sürüm>.dmg}")" && pwd)/$(basename "$1")
CIKTI=${2:-$DEPO/yapi}
mkdir -p "$CIKTI"
CIKTI=$(cd "$CIKTI" && pwd)
EKRAN=$CIKTI/ekran
GUNLUK=$CIKTI/uctan-uca
mkdir -p "$EKRAN" "$GUNLUK"
ISARET="/Library/Application Support/Bakkal/duman-testi-izni"
FIKSTUR=$(mktemp -d "${TMPDIR:-/tmp}/bakkal-uctan-uca.XXXXXX")
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_INSTALL_CLEANUP=1

TAP=keceli/magaza
TAM=keceli/magaza/bakkal
KURULU=/Applications/Bakkal.app
KURULU_EXE=$KURULU/Contents/MacOS/Bakkal
# Kapalı kapı: bağlantı hemen reddedilir. (Yanıtsız adres, 192.0.2.1, koşu 49532963650'da brew'un
# curl yeniden denemeleriyle 400 sn'yi aştı; aynı "Failed to connect" izi birim testlerde de var.)
KAPALI_KAPI=1
IKINCI=baska/ikinci   # aynı token'lı `ornek`'i gerçekten kurulabilen ikinci bir tap
hata=0
PID=""
LOG=""
BASLANGIC=$(date +%s)

iyi() { printf '  \033[32m✓\033[0m %s\n' "$1"; }
kotu() { printf '  \033[31m✗\033[0m %s\n' "$1"; echo "::error::uçtan uca: $1"; hata=1; }
bilgi() { printf '    %s\n' "$1"; }
baslik() { echo; echo "=== $1  [+$(($(date +%s) - BASLANGIC)) sn]"; }
dogrula() { # <açıklama> <komut...>
    local aciklama=$1
    shift
    if "$@"; then iyi "$aciklama"; else kotu "$aciklama"; fi
}

PENCERE="$GUNLUK/pencere"
swiftc -O "$BURASI/pencere.swift" -o "$PENCERE" 2>"$GUNLUK/pencere-derleme.txt" ||
    { echo "pencere aracı derlenemedi; tüm ekran görüntüsü alınacak"; PENCERE=""; }

# ekran <ad> [pid]: uygulama penceresinin (yoksa tüm ekranın) görüntüsü → $EKRAN/uctan-uca-<ad>.png
ekran() {
    sleep "${EKRAN_BEKLE:-2.5}"
    local wid="" dosya="$EKRAN/uctan-uca-$1.png"
    [[ -n $PENCERE ]] && wid=$("$PENCERE" "${2:-$PID}" 2>/dev/null)
    if [[ -n $wid ]] && screencapture -x -o -l"$wid" "$dosya" 2>/dev/null && [[ -s $dosya ]]; then
        bilgi "ekran: $(basename "$dosya") (pencere $wid)"
    else
        screencapture -x "$dosya" && bilgi "ekran: $(basename "$dosya") (tüm ekran)"
    fi
}

# ac <ad> [DEĞİŞKEN=değer ...]: /Applications'taki Bakkal'ı tanı açık, doğrudan başlatır.
ac() {
    local ad=$1
    shift
    LOG="$GUNLUK/$ad.log"
    : >"$LOG"
    env BAKKAL_TANI=1 "$@" "$KURULU_EXE" >"$LOG" 2>"$GUNLUK/$ad.stderr" &
    PID=$!
    bilgi "açıldı: $ad (pid $PID) $*"
}
bekle_satir() { # <saniye> <ERE>
    local sure=$1 desen=$2 i
    for ((i = 0; i < sure * 4; i++)); do
        grep -qE "$desen" "$LOG" && return 0
        kill -0 "$PID" 2>/dev/null || break
        sleep 0.25
    done
    grep -qE "$desen" "$LOG"
}
bekle_dogrula() { # <saniye> <ERE> <açıklama>
    if bekle_satir "$1" "$2"; then iyi "$3"; else kotu "$3 ($1 sn içinde gelmedi)"; fi
}
oldur() { # <pid>
    [[ -n ${1:-} ]] || return 0
    kill "$1" 2>/dev/null
    for _ in $(seq 1 20); do kill -0 "$1" 2>/dev/null || break; sleep 0.25; done
    kill -9 "$1" 2>/dev/null
    wait "$1" 2>/dev/null
    sleep 1
}
kapat() { oldur "$PID"; PID=""; }
tani_goster() { sed 's/^/      | /' "$LOG"; }
katalog() { grep '^katalog: ' "$LOG" | sort -u | paste -sd' ' -; }

kurulu_surum() { # brew'un kaydı (kurulu değilse boş)
    brew info --json=v2 --cask "$TAM" 2>/dev/null |
        python3 -I -c 'import json, sys; print(json.load(sys.stdin)["casks"][0].get("installed") or "")' 2>/dev/null
}
plist_oku() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null; }
cdhash() { codesign -dvvv "$1" 2>&1 | awk -F= '/^CDHash=/ { print $2; exit }'; }  # .app ya da pid
karantinasiz() { ! xattr -r "$KURULU" 2>/dev/null | grep -q 'com.apple.quarantine'; }
bakkal_surecleri() { pgrep -f "^$KURULU_EXE" 2>/dev/null | sort -n | paste -sd' ' -; }

temizle() {
    kapat
    for p in $(bakkal_surecleri); do oldur "$p"; done
    brew uninstall --cask "$TAM" >/dev/null 2>&1 || true
    brew uninstall --cask "$IKINCI/ornek" >/dev/null 2>&1 || true
    brew untap "$IKINCI" >/dev/null 2>&1 || true
    [[ -f $FIKSTUR/ortam ]] && "$BURASI/hazirla.sh" durdur "$FIKSTUR" >/dev/null 2>&1
    brew untap "$TAP" >/dev/null 2>&1 || true
    brew untap baska/dukkan >/dev/null 2>&1 || true
    sudo -n rm -f "$ISARET"
    sudo -n rmdir "$(dirname "$ISARET")" 2>/dev/null || true
    rm -rf "$FIKSTUR"
}

# --- Hazırlık --------------------------------------------------------------------------------

baslik "Hazırlık"
brew --version | head -1
sw_vers -productVersion
brew developer off >/dev/null 2>&1 || true
brew untap "$TAP" >/dev/null 2>&1 || true
brew untap baska/dukkan >/dev/null 2>&1 || true
if [[ -e $KURULU ]]; then echo "::error::$KURULU zaten var (önceki adımdan kalıntı)"; exit 1; fi
"$BURASI/hazirla.sh" kur "$FIKSTUR" >"$GUNLUK/fikstur.txt" 2>&1 ||
    { cat "$GUNLUK/fikstur.txt"; echo "::error::fikstür kurulamadı"; exit 1; }
# shellcheck source=/dev/null
source "$FIKSTUR/ortam"
bilgi "mağaza (fikstür): $KOK"
sudo -n mkdir -p "$(dirname "$ISARET")" && sudo -n touch "$ISARET" && sudo -n chmod 644 "$ISARET" &&
    sudo -n chmod 755 "$(dirname "$ISARET")"
bilgi "işaret: $(ls -ld "$ISARET" 2>&1)"

# --- 1. dmg ----------------------------------------------------------------------------------

baslik "1. dmg: $(basename "$DMG_A")"
BAG="$FIKSTUR/bag-a"
mkdir -p "$BAG"
if hdiutil attach -quiet -nobrowse -readonly -mountpoint "$BAG" "$DMG_A"; then
    ls -la "$BAG" | sed 's/^/      /'
    dogrula "dmg'de Bakkal.app var" test -d "$BAG/Bakkal.app"
    dogrula "dmg'de /Applications kısayolu var ($(readlink "$BAG/Applications"))" \
        test "$(readlink "$BAG/Applications")" = /Applications
    SURUM_A=$(plist_oku "$BAG/Bakkal.app" CFBundleShortVersionString)
    dogrula "dmg adı sürümle aynı (Bakkal-$SURUM_A.dmg)" test "$(basename "$DMG_A")" = "Bakkal-$SURUM_A.dmg"
    dogrula "dmg'deki imza geçerli" codesign --verify --deep --strict "$BAG/Bakkal.app"
    # B sürümü bu .app'ten türetilir: yalnız CFBundleShortVersionString/CFBundleVersion değişir,
    # imza ad-hoc yeniden atılır (yetkiler, bayraklar ve hardened runtime korunur).
    mkdir -p "$FIKSTUR/b"
    ditto "$BAG/Bakkal.app" "$FIKSTUR/b/Bakkal.app"
    hdiutil detach -quiet "$BAG" || hdiutil detach -quiet -force "$BAG"
else
    kotu "dmg bağlanamadı"
    temizle
    exit 1
fi
SURUM_B="${SURUM_A%.*}.$((${SURUM_A##*.} + 1))"
APP_B=$FIKSTUR/b/Bakkal.app
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $SURUM_B" "$APP_B/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(($(plist_oku "$APP_B" CFBundleVersion) + 1))" "$APP_B/Contents/Info.plist"
codesign --force --sign - --preserve-metadata=identifier,entitlements,flags,runtime "$APP_B" 2>&1 | sed 's/^/      /'
DMG_B=$("$DEPO/betikler/dmg.sh" "$APP_B" "$GUNLUK" | tail -1)
bilgi "B: $DMG_B ($(plist_oku "$APP_B" CFBundleShortVersionString) / $(plist_oku "$APP_B" CFBundleVersion))"
dogrula "B dmg'si üretildi: Bakkal-$SURUM_B.dmg" test "$(basename "${DMG_B:-yok}")" = "Bakkal-$SURUM_B.dmg"
CDHASH_B=$(cdhash "$APP_B")
YAPI_B=$(plist_oku "$APP_B" CFBundleVersion)
codesign -d --entitlements - --xml "$APP_B" >"$GUNLUK/b-yetkiler.plist" 2>/dev/null || true

# --- 2. Kurulum: brew install --cask keceli/magaza/bakkal ------------------------------------

baslik "2. Yayın ($SURUM_A) ve brew install --cask $TAM"
"$BURASI/hazirla.sh" bakkal "$FIKSTUR" "$DMG_A"
CASK="$FIKSTUR/kaynak/Casks/bakkal.rb"
sed -e "s#$KOK#<fikstür>#g" "$CASK" | sed 's/^/      /'
dogrula "cask'ta uninstall/quit yok (kendi yükseltmesini iptal etmez)" bash -c "! grep -qE 'uninstall|quit' '$CASK'"
dogrula "cask'ta postflight xattr var" grep -qF '"-dr", "com.apple.quarantine", "{{appdir}}/Bakkal.app"' "$CASK"
brew tap "$TAP" "$REMOTE"
brew trust --tap "$TAP" >/dev/null 2>&1 || true
brew tap-info --json "$TAP" | grep -E '"(remote|trusted)"' | sed -e "s#$KOK#<fikstür>#g" -e 's/^/    /'
if brew install --cask "$TAM" >"$GUNLUK/brew-install.txt" 2>&1; then
    iyi "brew install --cask $TAM"
else
    kotu "brew install --cask $TAM başarısız"
fi
tail -15 "$GUNLUK/brew-install.txt" | sed -e "s#$KOK#<fikstür>#g" -e 's/^/      /'
dogrula "$KURULU var" test -d "$KURULU"
dogrula "brew kaydı: kurulu sürüm $SURUM_A ($(kurulu_surum))" test "$(kurulu_surum)" = "$SURUM_A"
dogrula "$KURULU sürümü $SURUM_A ($(plist_oku "$KURULU" CFBundleShortVersionString))" \
    test "$(plist_oku "$KURULU" CFBundleShortVersionString)" = "$SURUM_A"
dogrula "karantina işareti kaldırıldı (postflight)" karantinasiz
dogrula "kurulu imza geçerli" codesign --verify --deep --strict "$KURULU"
CDHASH_A=$(cdhash "$KURULU")
YAPI_A=$(plist_oku "$KURULU" CFBundleVersion)
dogrula "A ve B'nin CFBundleVersion'ı farklı ($YAPI_A / $YAPI_B)" test -n "$YAPI_A" -a "$YAPI_A" != "$YAPI_B"
bilgi "CDHash A: $CDHASH_A  B: $CDHASH_B"
dogrula "A ve B'nin kod özeti farklı" test -n "$CDHASH_A" -a -n "$CDHASH_B" -a "$CDHASH_A" != "$CDHASH_B"
bilgi "spctl (bilgi; ad-hoc imza Gatekeeper'dan geçmez, karantina olmadığı için sorulmaz): $(spctl --assess --type execute -vv "$KURULU" 2>&1 | head -2 | paste -sd' ' -)"

# --- 3. Açılış: /Applications/Bakkal.app ------------------------------------------------------

baslik "3. /Applications/Bakkal.app açılır: katalog"
ac a3-magaza BAKKAL_SAYFA=magaza
bekle_dogrula 120 '^yukleme-bitti' "yükleme bitti"
bekle_satir 20 '^simge: bakkal '
ekran magaza
kapat
tani_goster
dogrula "katalog: $TAM ve keceli/magaza/ornek ($(katalog))" \
    test "$(katalog)" = "katalog: $TAM katalog: keceli/magaza/ornek"
dogrula "kurulu: $TAM" grep -qx "kurulu: $TAM" "$LOG"
dogrula "güncel (eski: yok)" bash -c "! grep -q '^eski: ' '$LOG'"
dogrula "Bakkal'ın mağaza simgesi istendi: $(grep '^simge: bakkal ' "$LOG" | head -1)" grep -q '^simge: bakkal ' "$LOG"

# --- 4. Kendini güncelleme --------------------------------------------------------------------

baslik "4. Kendini güncelleme: $SURUM_B yayımlanır, Bakkal kendi cask'ını günceller ve yeniden başlar"
"$BURASI/hazirla.sh" bakkal "$FIKSTUR" "$DMG_B"
ESKILER=$(bakkal_surecleri)
dogrula "başka Bakkal süreci yok (${ESKILER:-yok})" test -z "$ESKILER"
ac a4-kendini-guncelle BAKKAL_SAYFA=guncellemeler BAKKAL_EYLEM=guncelle:bakkal BAKKAL_YENIDEN_BASLAT=10
ESKI_PID=$PID
bekle_dogrula 120 '^tazele: guncellendi' "tazele: guncellendi (Bakkal tap'i kendisi çekti)"
bekle_dogrula 60 "^eski: $TAM\$" "eski: $TAM"
bekle_dogrula 300 '^eylem-bitti:' "eylem bitti"
bekle_dogrula 20 '^yeniden-baslat-cubugu: gorunur' "yeniden başlatma çubuğu göründü (tanı)"
EKRAN_BEKLE=1.5 ekran yeniden-baslat-cubugu
dogrula "eylem-bitti: guncelle:bakkal basarili" grep -qx 'eylem-bitti: guncelle:bakkal basarili' "$LOG"
dogrula "brew kaydı: kurulu sürüm $SURUM_B ($(kurulu_surum))" test "$(kurulu_surum)" = "$SURUM_B"
dogrula "$KURULU sürümü $SURUM_B" test "$(plist_oku "$KURULU" CFBundleShortVersionString)" = "$SURUM_B"
dogrula "diskteki $KURULU kod özeti B ($(cdhash "$KURULU"))" test "$(cdhash "$KURULU")" = "$CDHASH_B"
dogrula "karantina işareti yok (güncellemeden sonra)" karantinasiz
# Bilgi: codesign bir pid için imzayı diskteki yoldan da okuyabilir (o yol artık B); denetim değil.
bilgi "eski sürecin codesign özeti (bilgi): $(cdhash "$ESKI_PID")"
bekle_dogrula 90 "^yeniden-baslat: istendi pid=$ESKI_PID\$" "Yeniden başlat yolu çalıştı (pid $ESKI_PID)"

# Eski süreç çıkar (NSApp.terminate), ayrık yardımcı ancak ondan sonra `open -n` ile açar.
cikti=""
for _ in $(seq 1 120); do kill -0 "$ESKI_PID" 2>/dev/null || { cikti=1; break; }; sleep 0.5; done
if [[ -n $cikti ]]; then
    wait "$ESKI_PID" 2>/dev/null
    iyi "eski süreç $ESKI_PID kendisi çıktı (çıkış kodu $?)"
else
    kotu "eski süreç $ESKI_PID 60 sn içinde çıkmadı"
fi
CIKIS_ANI=$(date +%s)
PID=""
tani_goster
YENI=""
for _ in $(seq 1 120); do
    YENI=$(bakkal_surecleri | tr ' ' '\n' | grep -vx "$ESKI_PID" | tail -1)
    [[ -n $YENI ]] && break
    sleep 0.5
done
if [[ -n $YENI ]]; then
    iyi "yeni Bakkal süreci: $YENI ($(($(date +%s) - CIKIS_ANI)) sn sonra)"
    ps -o pid=,ppid=,lstart=,command= -p "$YENI" | sed 's/^/      /'
    YENI_KOMUT=$(ps -o command= -p "$YENI")
    dogrula "yeni süreç /Applications'tan: $YENI_KOMUT" test "${YENI_KOMUT%% -psn*}" = "$KURULU_EXE"
    dogrula "yeni süreç eski çıktıktan sonra başladı" \
        test "$(LC_ALL=C date -j -f '%a %b %d %T %Y' "$(LC_ALL=C ps -o lstart= -p "$YENI" | sed 's/ *$//')" +%s)" -ge "$((CIKIS_ANI - 1))"
    dogrula "yeni süreci LaunchServices açtı (ppid 1, open -n)" test "$(ps -o ppid= -p "$YENI" | tr -d ' ')" = 1
    # codesign bir pid'in imzasını diskteki yoldan okur (eski süreç için de B'yi yazdı): bilgi.
    bilgi "yeni sürecin codesign özeti (bilgi): $(cdhash "$YENI")"
    lsappinfo info "$(lsappinfo find pid="$YENI" 2>/dev/null)" >"$GUNLUK/yeni-surec-lsappinfo.txt" 2>&1
    sed 's/^/      /' "$GUNLUK/yeni-surec-lsappinfo.txt" | head -14
    # LaunchServices'in açtığı paketin CFBundleVersion'ı: A'da $YAPI_A, B'de $YAPI_B.
    dogrula "LaunchServices yeni süreci B olarak açtı (Version=\"$YAPI_B\", A'da $YAPI_A)" \
        grep -qE "pid = $YENI .*Version=\"$YAPI_B\"" "$GUNLUK/yeni-surec-lsappinfo.txt"
    for _ in $(seq 1 60); do [[ -n $PENCERE ]] && "$PENCERE" "$YENI" >/dev/null 2>&1 && break; sleep 0.5; done
    EKRAN_BEKLE=3 ekran yeni-surum "$YENI"
    dogrula "tek Bakkal süreci çalışıyor ($(bakkal_surecleri))" test "$(bakkal_surecleri)" = "$YENI"
    oldur "$YENI"
else
    kotu "yeni Bakkal süreci 60 sn içinde açılmadı"
    log show --last 3m --style compact --predicate 'process == "open" OR eventMessage CONTAINS[c] "Bakkal"' \
        >"$GUNLUK/acilmadi-oslog.txt" 2>&1 || true
    tail -30 "$GUNLUK/acilmadi-oslog.txt" | sed 's/^/      /'
fi

# --- 4b. Mağazaya ulaşılamıyorken Yükle: Türkçe ileti, adres ve URL yok ---------------------

baslik "4b. Yükle, indirme adresi bağlantıyı reddediyor (kapı $KAPALI_KAPI): Türkçe 'ulaşılamıyor', adres/URL yok"
dogrula "kapı $KAPALI_KAPI gerçekten kapalı" bash -c "! curl -s -m 5 -o /dev/null 'http://$IP:$KAPALI_KAPI/'"
ORNEK_KOK="http://$IP:$KAPALI_KAPI" "$BURASI/hazirla.sh" yayinla "$FIKSTUR" 1.0
dogrula "keceli ornek kurulu değil" bash -c "! brew list --cask --full-name | grep -qx keceli/magaza/ornek"
ac a4b-ulasilamadi-kur BAKKAL_SAYFA=magaza BAKKAL_EYLEM=kur:ornek
bekle_dogrula 120 '^tazele: guncellendi' "tazele: guncellendi (kapalı adresli ornek çekildi)"
bekle_dogrula 240 '^eylem-bitti:' "eylem bitti"
bekle_satir 5 '^hata-iletisi: '
EKRAN_BEKLE=1.5 ekran ulasilamadi-kur
kapat
tani_goster
ILETI=$(grep '^hata-iletisi: keceli/magaza/ornek ' "$LOG" | head -1)
dogrula "eylem-bitti: kur:ornek basarisiz" grep -qx 'eylem-bitti: kur:ornek basarisiz' "$LOG"
dogrula "brew'un çıktısında bağlantı hatası var (gerçek durum)" grep -qiE '^eylem-cikti: .*(failed to connect|timed out|timeout was reached|couldn.t connect)' "$LOG"
dogrula "kullanıcı iletisi Türkçe 'ulaşılamıyor': ${ILETI#hata-iletisi: keceli/magaza/ornek }" \
    test "$ILETI" = "hata-iletisi: keceli/magaza/ornek Uygulama indirilemedi: mağazaya ulaşılamıyor."
dogrula "iletide URL ya da adres yok" bash -c "! printf '%s' \"\$1\" | grep -qE '://|$IP'" _ "$ILETI"
"$BURASI/hazirla.sh" yayinla "$FIKSTUR" 1.0 >/dev/null   # ornek yine fikstür adresinde

# --- 4c. Aynı token başka bir tap'ten kurulu: Yükle yok, Bakkal üstüne yazmaz ------------------

baslik "4c. $IKINCI/ornek kurulu: keceli/magaza/ornek kartında Yükle yok, kur reddedilir"
git init -q -b main "$FIKSTUR/ikinci-kaynak"
mkdir -p "$FIKSTUR/ikinci-kaynak/Casks"
ORNEK_SHA=$(shasum -a 256 "$FIKSTUR/sunucu/mac/ornek/Ornek-1.0.dmg" | cut -d' ' -f1)
cat >"$FIKSTUR/ikinci-kaynak/Casks/ornek.rb" <<CASK
cask "ornek" do
  version "1.0"
  sha256 "$ORNEK_SHA"

  url "$KOK/mac/ornek/Ornek-1.0.dmg"
  name "Ornek (ikinci tap)"
  desc "Aynı adlı cask, başka bir tap'ten"
  homepage "https://example.invalid/"

  app "Ornek.app"
end
CASK
git -C "$FIKSTUR/ikinci-kaynak" add -A
git -c user.name=bakkal-duman -c user.email=bakkal-duman@example.invalid -C "$FIKSTUR/ikinci-kaynak" commit -qm "ikinci ornek"
git clone -q --bare "$FIKSTUR/ikinci-kaynak" "$FIKSTUR/homebrew-ikinci.git"
brew tap "$IKINCI" "file://$FIKSTUR/homebrew-ikinci.git" >/dev/null 2>&1
brew trust --tap "$IKINCI" >/dev/null 2>&1 || true
if brew install --cask "$IKINCI/ornek" >"$GUNLUK/ikinci-install.txt" 2>&1; then
    iyi "brew install --cask $IKINCI/ornek"
else
    kotu "brew install --cask $IKINCI/ornek başarısız"
    tail -12 "$GUNLUK/ikinci-install.txt" | sed -e "s#$KOK#<fikstür>#g" -e 's/^/      /'
fi
ORNEK_IZI=$(shasum -a 256 /Applications/Ornek.app/Contents/Info.plist 2>/dev/null | cut -d' ' -f1)
# Önce yalnız açılış: kartta Yükle yerine not (ekran görüntüsü). Sonra kanca ile kurma denenir.
ac a4c-baska-kaynak-kart BAKKAL_SAYFA=magaza
bekle_dogrula 120 '^yukleme-bitti' "yükleme bitti"
bekle_dogrula 15 '^baska-kaynak-notu: keceli/magaza/ornek$' "kartta not göründü (Yükle yerine)"
EKRAN_BEKLE=1.5 ekran baska-kaynak
kapat
tani_goster
dogrula "baska-kaynak: keceli/magaza/ornek" grep -qx 'baska-kaynak: keceli/magaza/ornek' "$LOG"
dogrula "kurulu: listesinde keceli ornek yok" bash -c "! grep -qx 'kurulu: keceli/magaza/ornek' '$LOG'"
ac a4c-baska-kaynak-kur BAKKAL_SAYFA=magaza BAKKAL_EYLEM=kur:ornek
bekle_dogrula 120 '^eylem-bitti:' "eylem bitti"
kapat
tani_goster
dogrula "eylem-bitti: kur:ornek basarisiz (reddedildi)" grep -qx 'eylem-bitti: kur:ornek basarisiz' "$LOG"
dogrula "Türkçe ret iletisi" grep -qx "hata-iletisi: keceli/magaza/ornek Ornek bu Mac'e başka bir kaynaktan kurulmuş. Bakkal onun üstüne yüklemez." "$LOG"
dogrula "$IKINCI/ornek hâlâ kurulu, keceli ornek kurulmadı" \
    bash -c "brew list --cask --full-name | grep -qx '$IKINCI/ornek' && ! brew list --cask --full-name | grep -qx keceli/magaza/ornek"
dogrula "/Applications/Ornek.app'e dokunulmadı" test "$(shasum -a 256 /Applications/Ornek.app/Contents/Info.plist 2>/dev/null | cut -d' ' -f1)" = "$ORNEK_IZI"
brew uninstall --cask "$IKINCI/ornek" >/dev/null 2>&1 || true
brew untap "$IKINCI" >/dev/null 2>&1 || true

# --- 5. Kaldır -------------------------------------------------------------------------------

baslik "5. brew uninstall --cask $TAM"
if brew uninstall --cask "$TAM" >"$GUNLUK/brew-uninstall.txt" 2>&1; then
    iyi "brew uninstall --cask $TAM"
else
    kotu "brew uninstall --cask $TAM başarısız"
fi
tail -8 "$GUNLUK/brew-uninstall.txt" | sed 's/^/      /'
dogrula "$KURULU yok" test ! -e "$KURULU"
dogrula "brew kaydında kurulu değil" test -z "$(kurulu_surum)"

baslik "Son"
for f in "$EKRAN"/uctan-uca-*.png; do bilgi "$(basename "$f")"; done
temizle
echo
if ((hata)); then echo "UÇTAN UCA BAŞARISIZ"; exit 1; else echo "Uçtan uca: hepsi geçti."; fi
