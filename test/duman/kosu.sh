#!/usr/bin/env bash
# Bakkal duman testi: gerçek bir HTTP tap'iyle (hazirla.sh) uygulamanın kendisini uçtan uca koşar,
# tanı satırlarını (BAKKAL_TANI=1) doğrular ve ekran görüntüleri alır. /Applications'a kurar,
# Homebrew tap'leri ekler ve güvenir: yalnızca CI'da çalıştırın.
#
# Kullanım: test/duman/kosu.sh <Bakkal.app> [çıktı-dizini]   (varsayılan: yapi)
#   <çıktı>/ekran/*.png   ekran görüntüleri
#   <çıktı>/duman/        her açılışın tanı çıktısı (*.log), sunucu günlüğü, lsof örnekleri (ag-*.txt),
#                         pktap yakalaması (yakalama.txt: her açılışta, bütün senaryolar)
# Senaryolardan biri bile başarısızsa çıkış 1.
#
# Deneme kancaları: BAKKAL_EYLEM ve BAKKAL_BREW_ADAYLARI uygulamada yalnız root sahipli işaret
# dosyası ($ISARET) varken etkilidir; betik onu sudo ile kurar ve sonda siler.
set -uo pipefail

BURASI=$(cd "$(dirname "$0")" && pwd)
DEPO=$(cd "$BURASI/../.." && pwd)
APP=$(cd "$(dirname "${1:?Bakkal.app yolu}")" && pwd)/$(basename "$1")
CIKTI=${2:-$DEPO/yapi}
mkdir -p "$CIKTI"
CIKTI=$(cd "$CIKTI" && pwd)
EKRAN=$CIKTI/ekran
GUNLUK=$CIKTI/duman
mkdir -p "$EKRAN" "$GUNLUK"
EXE="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
# pktap süreç adı: çalıştırılabilir dosyanın adı (çekirdek p_comm'u 16 baytta keser; 15 ile eşlenir).
UYGULAMA_ADI=$(basename "$EXE")
ISARET="/Library/Application Support/Bakkal/duman-testi-izni"
KARADELIK=192.0.2.1   # TEST-NET-1: hiçbir yere yönlenmez, bağlantı yanıtsız kalır
FIKSTUR=$(mktemp -d "${TMPDIR:-/tmp}/bakkal-duman.XXXXXX")
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_NO_INSTALL_CLEANUP=1

TAP=keceli/magaza
TAM=keceli/magaza/ornek
BASKA=baska/dukkan/ornek
hata=0
PID=""
LOG=""
BASLANGIC=$(date +%s)

iyi() { printf '  \033[32m✓\033[0m %s\n' "$1"; }
kotu() { printf '  \033[31m✗\033[0m %s\n' "$1"; echo "::error::duman: $1"; hata=1; }
bilgi() { printf '    %s\n' "$1"; }
baslik() { echo; echo "=== $1  [+$(($(date +%s) - BASLANGIC)) sn]"; }
dogrula() { # <açıklama> <komut...>
    local aciklama=$1
    shift
    if "$@"; then iyi "$aciklama"; else kotu "$aciklama"; fi
}

# --- Uygulama --------------------------------------------------------------------------------

# ac <ad> [DEĞİŞKEN=değer ...]: uygulamayı tanı açık başlatır; çıktı $GUNLUK/<ad>.log.
# Her açılış pktap ile yakalanır ve lsof ile örneklenir (kapat durdurur): ağ denetimi (senaryo 9)
# bütün senaryoları kapsar.
# ACILIS=dogrudan: ikili doğrudan çalıştırılır; ACILIS=open: LaunchServices (open -n -F --env).
ACILIS=dogrudan
ac() {
    local ad=$1 kv
    shift
    LOG="$GUNLUK/$ad.log"
    : >"$LOG"
    yakala_baslat "$ad"
    if [[ $ACILIS == open ]]; then
        local ortam=()
        for kv in BAKKAL_TANI=1 "$@"; do ortam+=(--env "$kv"); done
        open -n -F --stdout "$LOG" --stderr "$GUNLUK/$ad.stderr" "${ortam[@]}" "$APP"
        PID=""
        for _ in $(seq 1 40); do
            PID=$(pgrep -n -f "^$EXE" || true)
            [[ -n $PID ]] && break
            sleep 0.25
        done
    else
        env BAKKAL_TANI=1 "$@" "$EXE" >"$LOG" 2>"$GUNLUK/$ad.stderr" &
        PID=$!
    fi
    bilgi "açıldı: $ad (pid ${PID:-?}, $ACILIS) $*"
    [[ -n $PID ]] && ag_baslat "$ad"
}

# teshis <ad>: asılı kalan sürecin dökümü (sample, os_log, LaunchServices kaydı).
teshis() {
    local ad=$1
    [[ -n $PID ]] || return 0
    bilgi "teşhis: $ad (pid $PID)"
    echo "      --- süreç ağacı"
    ps -o pid,ppid,stat,etime,command -p "$(torunlar "$PID" | paste -sd, -)" | cut -c1-220 | sed 's/^/      /'
    lsappinfo info "$(lsappinfo find pid="$PID" 2>/dev/null)" 2>&1 | head -20 | sed 's/^/      /'
    sample "$PID" 3 -file "$GUNLUK/$ad-sample.txt" >/dev/null 2>&1 &&
        { echo "      --- sample (ana iş parçacığı, ilk 70 satır)"; grep -A70 '^Call graph' "$GUNLUK/$ad-sample.txt" | head -70 | sed 's/^/      /'; }
    log show --last 3m --style compact --predicate "processID == $PID" >"$GUNLUK/$ad-oslog.txt" 2>&1
    echo "      --- os_log (son 40 satır)"
    tail -40 "$GUNLUK/$ad-oslog.txt" | sed 's/^/      /'
}

# bekle_satir <saniye> <ERE>: tanıda desen görünene kadar bekler.
bekle_satir() {
    local sure=$1 desen=$2 i
    for ((i = 0; i < sure * 4; i++)); do
        grep -qE "$desen" "$LOG" && return 0
        kill -0 "$PID" 2>/dev/null || break
        sleep 0.25
    done
    grep -qE "$desen" "$LOG"
}

kapat() {
    [[ -n $PID ]] || return 0
    if [[ ! -s $LOG ]] || ! grep -q . "$LOG"; then teshis "$(basename "$LOG" .log)"; fi
    kill "$PID" 2>/dev/null
    for _ in $(seq 1 20); do kill -0 "$PID" 2>/dev/null || break; sleep 0.25; done
    kill -9 "$PID" 2>/dev/null
    wait "$PID" 2>/dev/null
    PID=""
    ag_bitir
    sleep 1
}

tani_goster() { sed 's/^/      | /' "$LOG"; }

# bekle_dogrula <saniye> <ERE> <açıklama>: bekler; gelmezse kırmızı ve teşhis (alt süreçler, sample).
bekle_dogrula() {
    if bekle_satir "$1" "$2"; then
        iyi "$3"
    else
        kotu "$3 ($1 sn içinde gelmedi)"
        teshis "$(basename "$LOG" .log)-asili"
    fi
}

PENCERE="$GUNLUK/pencere"
swiftc -O "$BURASI/pencere.swift" -o "$PENCERE" 2>"$GUNLUK/pencere-derleme.txt" ||
    { echo "pencere aracı derlenemedi; tüm ekran görüntüsü alınacak"; PENCERE=""; }

# ekran <ad>: uygulama penceresinin (yoksa tüm ekranın) görüntüsü → $EKRAN/<ad>.png
# PENCERE_SECIM=--on: en büyük değil en öndeki pencere (Ayarlar).
ekran() {
    sleep "${EKRAN_BEKLE:-2.5}"
    local wid=""
    [[ -n $PENCERE ]] && wid=$("$PENCERE" "$PID" ${PENCERE_SECIM:+"$PENCERE_SECIM"} 2>/dev/null)
    if [[ -n $wid ]] && screencapture -x -o -l"$wid" "$EKRAN/$1.png" 2>/dev/null && [[ -s "$EKRAN/$1.png" ]]; then
        bilgi "ekran: $1.png (pencere $wid)"
    else
        screencapture -x "$EKRAN/$1.png" && bilgi "ekran: $1.png (tüm ekran)"
    fi
    # Teşhis (EKRAN_GEC=<sn>): aynı pencerenin bir de geç görüntüsü ve o anki ana iş parçacığı
    # örneği; erken görüntü eksik çizilmişse çizimin gecikmesi mi, takılma mı ayrılır.
    if [[ -n ${EKRAN_GEC:-} ]]; then
        sample "$PID" 1 -file "$GUNLUK/ekran-$1-sample.txt" >/dev/null 2>&1 || true
        [[ -n $PENCERE ]] && "$PENCERE" --liste >"$GUNLUK/ekran-$1-pencereler.txt" 2>&1
        screencapture -x "$EKRAN/$1-tum.png" 2>/dev/null || true
        sleep "$EKRAN_GEC"
        if [[ -n $wid ]] && screencapture -x -o -l"$wid" "$EKRAN/$1-gec.png" 2>/dev/null; then
            bilgi "ekran: $1-gec.png (+$EKRAN_GEC sn)"
        fi
    fi
}

# --- Ağ örnekleri (senaryo 6) ----------------------------------------------------------------

torunlar() { # <pid>: kendisi ve bütün alt süreçleri
    local c
    echo "$1"
    for c in $(pgrep -P "$1" 2>/dev/null); do torunlar "$c"; done
}

# ag_baslat <ad>: $PID ve alt süreçlerinin internet soketlerini uygulama yaşadıkça örnekler.
# Satır biçimi: <uygulama|alt> <pid> <komut> <lsof NAME>
ORNEKLEYICI=""
ag_baslat() {
    local ad=$1 kok=$PID
    (
        while kill -0 "$kok" 2>/dev/null; do
            liste=$(torunlar "$kok" | paste -sd, -)
            lsof -nP -i -a -p "$liste" -F pcn 2>/dev/null |
                awk -v kok="$kok" -v ad="$ad" '
                    /^p/ { pid = substr($0, 2) }
                    /^c/ { komut = substr($0, 2) }
                    /^n/ { print ad, (pid == kok ? "uygulama" : "alt"), pid, komut, substr($0, 2) }'
            sleep 0.05
        done
    ) >>"$GUNLUK/ag-ornekleri.txt" &
    ORNEKLEYICI=$!
}
ag_bitir() {
    [[ -n $ORNEKLEYICI ]] && { wait "$ORNEKLEYICI" 2>/dev/null; ORNEKLEYICI=""; }
    yakala_bitir
}

# lsof yalnız o an açık soketleri görür; git/curl'ün kısa bağlantıları örnekler arasında kaçabilir.
# Tamamlayıcı olarak pktap yakalaması: her yeni TCP bağlantısının ilk paketi (SYN) ve her DNS
# paketi, gönderen sürecin adıyla (-k NP) kaydedilir. Koşucu sudo'ya şifresiz izin verir.
YAKALAMA=$GUNLUK/yakalama.txt
yakala_baslat() {
    local ad=$1
    echo "### $ad" >>"$YAKALAMA"
    sudo -n tcpdump -i pktap,all -k NP -n -l -tttt 2>>"$GUNLUK/yakalama.err" |
        grep --line-buffered -E 'Flags \[S\],|\.53: |\.53 > ' |
        sed -u "s/^/$ad /" >>"$YAKALAMA" &
    sleep 2
}
yakala_bitir() {
    sudo -n pkill -INT -f 'tcpdump -i pktap,all' 2>/dev/null || true
    sleep 1
}

# --- Hazırlık --------------------------------------------------------------------------------

baslik "Hazırlık"
brew --version | head -1
sw_vers -productVersion
# Önceki adımlardan kalanlar (güven keşfi geliştirici modunu açabiliyordu).
brew developer off >/dev/null 2>&1 || true
brew untap "$TAP" >/dev/null 2>&1 || true
# Deneme kancalarının işareti başta yok (senaryo 2a, kancaların onsuz çalışmadığını gösterir).
sudo -n rm -f "$ISARET"
SIMGE_CIZICI=$PENCERE "$BURASI/hazirla.sh" kur "$FIKSTUR" || { echo "::error::fikstür kurulamadı"; exit 1; }
# shellcheck source=/dev/null
source "$FIKSTUR/ortam"
bilgi "uygulama: $APP ($BUNDLE_ID)"
bilgi "mağaza (fikstür): $KOK"
bilgi "pktap süreç adı: $UYGULAMA_ADI"
# Bilgi: düz HTTP simge isteği için ATS teşhisi (hangi istisnanın yettiğini gösterir).
/usr/bin/nscurl --ats-diagnostics "$KOK/simgeler/mac/ornek.png" >"$GUNLUK/ats-teshisi.txt" 2>&1 || true
bilgi "nscurl --ats-diagnostics: $(grep -cE 'Result *: *PASS' "$GUNLUK/ats-teshisi.txt") PASS, $(grep -cE 'Result *: *FAIL' "$GUNLUK/ats-teshisi.txt") FAIL (ayrıntı ats-teshisi.txt)"
BASKA_DIZIN=$(brew --repository baska/dukkan)
baska_izi() { echo "$(git -C "$BASKA_DIZIN" rev-parse HEAD) $(shasum -a 256 "$BASKA_DIZIN/Casks/ornek.rb" | cut -d' ' -f1)"; }
BASKA_IZI=$(baska_izi)
baska_kurulu_degil() { ! brew list --cask --full-name 2>/dev/null | grep -qx "$BASKA"; }
baska_dokunulmamis() { [[ $(baska_izi) == "$BASKA_IZI" ]]; }
# Kurulu sürüm, Homebrew'un kaydından (`brew info --json=v2` → installed; kurulu değilse boş).
# Koşu 49461502237: tam adla `brew list --cask --versions` hiçbir şey yazmadı, o yüzden bu yol.
surum() {
    brew info --json=v2 --cask "$TAM" 2>/dev/null |
        python3 -I -c 'import json, sys; print(json.load(sys.stdin)["casks"][0].get("installed") or "")' 2>/dev/null
}
# /Applications'a gerçekten konan uygulamanın kendi sürümü (Info.plist).
uygulama_surumu() { defaults read /Applications/Ornek.app/Contents/Info.plist CFBundleShortVersionString 2>/dev/null; }
katalog() { grep '^katalog: ' "$LOG" | sort -u; }

# --- Simge servisi (bilgi) -------------------------------------------------------------------
# Koşu 49439840594/49442145313: macos-26-intel koşucusunda simge servisi (iconservicesd/agent)
# yanıt vermiyor ("On-demand launch of the Window Server is allowed for root user only", Metal
# hatası); yeniden başlatmak da düzeltmedi. Uygulama bu yüzden simgesini ana iş parçacığı dışında
# okur (UygulamaSimgesi). Burada yalnız koşucunun durumu kayda geçer.

ikon_yokla() { # <saniye> [.app]: simge servisi yanıt veriyor mu
    [[ -n $PENCERE ]] || return 0
    "$PENCERE" --ikon "${2:-/System/Applications/Calculator.app}" >"$GUNLUK/ikon-yoklama.txt" 2>&1 &
    local p=$! i
    for ((i = 0; i < $1 * 4; i++)); do
        if ! kill -0 "$p" 2>/dev/null; then wait "$p"; return $?; fi
        sleep 0.25
    done
    kill -9 "$p" 2>/dev/null
    wait "$p" 2>/dev/null
    return 1
}
baslik "Simge servisi (bilgi)"
pgrep -lf iconservices | sed 's/^/    /'
if ikon_yokla 15; then
    iyi "simge servisi yanıt veriyor: $(cat "$GUNLUK/ikon-yoklama.txt")"
else
    bilgi "UYARI: simge servisi 15 sn'de yanıt vermedi (koşucu); uygulama simgesiz açılmalı"
    echo "::warning::duman: koşucunun simge servisi yanıt vermiyor; simgeler görünmeyecek"
fi

# --- 0. Açılış yoklaması --------------------------------------------------------------------
# Uygulama koşucuda gerçekten pencere açıyor mu, hangi yolla? Açmıyorsa teşhis dökülür ve
# senaryolar boşuna beklenmez.

baslik "0. Açılış yoklaması"
bilgi "launchctl managername: $(launchctl managername 2>&1)"
pencere_bekle() { # <saniye>
    local i
    for ((i = 0; i < $1 * 2; i++)); do
        [[ -n $PENCERE ]] && "$PENCERE" "$PID" >/dev/null 2>&1 && return 0
        kill -0 "$PID" 2>/dev/null || return 1
        sleep 0.5
    done
    return 1
}
acildi=""
for kip in dogrudan open; do
    ACILIS=$kip
    ac "s0-yoklama-$kip"
    if pencere_bekle 45; then
        iyi "pencere açıldı ($kip)"
        acildi=$kip
        kapat
        break
    fi
    kotu "pencere açılmadı ($kip)"
    ekran "yoklama-$kip"
    kapat
done
if [[ -z $acildi ]]; then
    echo "::error::duman: uygulama hiçbir yolla pencere açmadı; senaryolar atlandı"
    log show --style compact --last 10m --predicate "subsystem == \"$BUNDLE_ID\"" >"$GUNLUK/uygulama-os-log.txt" 2>&1 || true
    exit 1
fi
ACILIS=$acildi
hata=0   # yoklamada ilk yolun başarısızlığı senaryoları kırmızı yapmaz

# --- Yardımcılar (senaryolar) ----------------------------------------------------------------

ilk_satir() { grep -nE "$1" "$LOG" | head -1 | cut -d: -f1; }  # <ERE>: ilk eşleşen satırın numarası
# Yüklü sayfası, ekran görüntüsü anındaki hâli: sayfanın son `yuklu:` satırı (alt başlık sayısı
# ve tam sayfa durum) ile ızgaranın son `izgara: yuklu` satırı (gerçekten dizilen kartlar).
yuklu_dogrula() { # <beklenen yuklu: satırı> <beklenen kart sayısı>
    local sayfa izgara
    sayfa=$(grep '^yuklu: ' "$LOG" | tail -1)
    izgara=$(grep '^izgara: yuklu ' "$LOG" | tail -1)
    bilgi "ekrandaki Yüklü: ${sayfa:-(yok)} | ${izgara:-(yok)}"
    dogrula "Yüklü sayfası: $1" test "$sayfa" = "$1"
    dogrula "alt başlık sayısı = ızgaradaki kart sayısı = $2" test "$izgara" = "izgara: yuklu kart=$2"
    dogrula "tam sayfa boş durum yok (Bakkal kartı görünürken)" test -z "$(printf '%s\n' "$sayfa" | grep -v 'bakkal=evet .*tam-sayfa=yok$')"
}
tap_guvenilir() {
    brew tap-info --json "$TAP" 2>/dev/null |
        python3 -I -c 'import json, sys; print(json.load(sys.stdin)[0].get("trusted"))' 2>/dev/null
}
# Simge mağazadan gelmediyse: uygulamanın os_log'unda ATS reddi var mı (teşhis).
ats_teshisi() {
    log show --last 5m --style compact \
        --predicate "process == \"$UYGULAMA_ADI\" AND eventMessage CONTAINS[c] \"App Transport Security\"" 2>/dev/null |
        tail -5 | sed 's/^/      ATS: /'
}

# --- 1. Tap yok ------------------------------------------------------------------------------

baslik "1. Tap tanımlı değil"
ac s1-tanimli-degil
bekle_dogrula 60 '^yukleme-bitti' "yükleme bitti"
bekle_satir 5 '^durum: magaza-tanimsiz'
ekran tanimli-degil
kapat
tani_goster
dogrula "tap: kurulu=false" grep -q '^tap: kurulu=false izinli=false' "$LOG"
dogrula "durum ekranı: magaza-tanimsiz" grep -qx 'durum: magaza-tanimsiz' "$LOG"
dogrula "tanıda katalog: satırı yok" bash -c "! grep -q '^katalog: ' '$LOG'"
dogrula "tazeleme denenmedi" bash -c "! grep -q '^tazele:' '$LOG'"

# --- 2. Homebrew yok ve deneme kancalarının işareti -------------------------------------------

baslik "2a. Deneme kancaları işaretsiz yok sayılır (BAKKAL_BREW_ADAYLARI=/yok, BAKKAL_EYLEM=kur:ornek)"
dogrula "işaret dosyası yok" test ! -e "$ISARET"
ac s2a-isaretsiz BAKKAL_BREW_ADAYLARI=/yok BAKKAL_EYLEM=kur:ornek
bekle_dogrula 60 '^yukleme-bitti' "yükleme bitti"
kapat
tani_goster
dogrula "deneme: kancalar kapalı" grep -qx 'deneme: kancalar kapali' "$LOG"
dogrula "brew aday listesi yok sayıldı (brew: yok yok, tap: okundu)" \
    bash -c "! grep -q '^brew: yok' '$LOG' && grep -q '^tap: ' '$LOG'"
dogrula "eylem yok sayıldı (eylem-bitti yok)" bash -c "! grep -q '^eylem-bitti:' '$LOG'"

# İşaret: root sahipli, başkasınca yazılamaz. Uygulama BAKKAL_EYLEM/BAKKAL_BREW_ADAYLARI'nı yalnız
# bu varken dinler.
sudo -n mkdir -p "$(dirname "$ISARET")" && sudo -n touch "$ISARET" && sudo -n chmod 644 "$ISARET" &&
    sudo -n chmod 755 "$(dirname "$ISARET")"
bilgi "işaret: $(ls -ld "$ISARET" 2>&1)"

baslik "2. Homebrew yok (BAKKAL_BREW_ADAYLARI=/yok)"
ac s2-brew-yok BAKKAL_BREW_ADAYLARI=/yok
bekle_dogrula 60 '^brew: yok' "brew: yok"
bekle_satir 5 '^durum: brew-yok'
ekran brew-yok
kapat
tani_goster
dogrula "deneme: kancalar açık (işaretle)" grep -qx 'deneme: kancalar acik' "$LOG"
dogrula "durum ekranı: brew-yok" grep -qx 'durum: brew-yok' "$LOG"
dogrula "hiçbir brew komutu çalışmadı (tap: satırı yok)" bash -c "! grep -qE '^(tap|katalog):' '$LOG'"

# --- 3. Mağaza -------------------------------------------------------------------------------

baslik "3. Mağaza: brew tap $TAP <fikstür>"
brew tap "$TAP" "$REMOTE"
brew tap-info --json "$TAP" | grep -E '"(remote|trusted)"' | sed 's/^/    /'

# Katalog betiği uygulamanın dışında: olağan ortamda ve Bakkal'ın ortamında (env -i, Shell.swift),
# stderr'i açık kopyasıyla. Yalnız teşhis; doğrulama uygulamanın tanısından.
BETIK="$APP/Contents/Resources/brew-tap-cask-info.rb"
BREW=$(command -v brew)
sed '/\$stderr.reopen/d' "$BETIK" >"$FIKSTUR/betik-stderr-acik.rb"
katalog_betigi() { # <ad> <komut...>
    local ad=$1 kod
    shift
    "$@" >"$GUNLUK/katalog-betigi-$ad.txt" 2>&1
    kod=$?
    bilgi "katalog betiği ($ad): çıkış $kod, $(wc -c <"$GUNLUK/katalog-betigi-$ad.txt" | tr -d ' ') bayt"
    tail -12 "$GUNLUK/katalog-betigi-$ad.txt" | cut -c1-200 | sed 's/^/      /'
}
bakkal_ortami() {
    env -i HOME="$HOME" TERM=xterm-256color SUDO_ASKPASS="$APP/Contents/Resources/askpass.js" \
        HOMEBREW_NO_ASK=1 HOMEBREW_NO_ENV_HINTS=1 HOMEBREW_NO_AUTO_UPDATE=1 \
        HOMEBREW_NO_ANALYTICS=1 GIT_TERMINAL_PROMPT=0 HOMEBREW_CURL_PATH=/usr/bin/curl "$@"
}
katalog_betigi olagan "$BREW" ruby "$BETIK"
katalog_betigi bakkal-ortami bakkal_ortami "$BREW" ruby "$BETIK"
katalog_betigi stderr-acik bakkal_ortami "$BREW" ruby "$FIKSTUR/betik-stderr-acik.rb"

ac s3a-magaza-guvensiz BAKKAL_SAYFA=magaza
bekle_dogrula 120 '^yukleme-bitti' "yükleme bitti"
bekle_satir 10 '^guven-dugmesi: gorunur'
ekran magaza-guvensiz
kapat
tani_goster
dogrula "güvenmeden önce: tap izinli, guvenilir=false" grep -q '^tap: kurulu=true izinli=true guvenilir=false' "$LOG"
dogrula "katalog tam olarak $TAM (güvensiz)" test "$(katalog)" = "katalog: $TAM"
dogrula "\"Mağazaya güven\" düğmesi görünür" grep -qx 'guven-dugmesi: gorunur' "$LOG"

baslik "3g. Mağazaya güven (uygulamanın düğmesiyle aynı yol: BAKKAL_EYLEM=guven)"
ac s3g-guven BAKKAL_SAYFA=magaza BAKKAL_EYLEM=guven
bekle_dogrula 120 '^eylem-bitti:' "eylem bitti"
kapat
tani_goster
dogrula "eylem-bitti: guven basarili" grep -qx 'eylem-bitti: guven basarili' "$LOG"
dogrula "brew tap-info: trusted = True ($(tap_guvenilir))" test "$(tap_guvenilir)" = "True"

baslik "3b. Mağaza (güvenilir): mağaza simgesi ve indirme boyutu yoklaması (BAKKAL_EYLEM=bilgi:ornek)"
ac s3b-magaza BAKKAL_SAYFA=magaza BAKKAL_EYLEM=bilgi:ornek
bekle_dogrula 120 '^yukleme-bitti' "yükleme bitti"
bekle_dogrula 30 '^simge: ornek ' "simge: satırı geldi"
bekle_dogrula 60 '^eylem-bitti:' "eylem bitti"
ekran magaza
kapat
tani_goster
dogrula "güvendikten sonra: guvenilir=true" grep -q '^tap: kurulu=true izinli=true guvenilir=true' "$LOG"
dogrula "güven düğmesi artık yok" bash -c "! grep -q '^guven-dugmesi: gorunur' '$LOG'"
dogrula "katalog tam olarak $TAM" test "$(katalog)" = "katalog: $TAM"
dogrula "$BASKA katalogda yok" bash -c "! grep -q '$BASKA' '$LOG'"
dogrula "git seçildi (CLT penceresi açmayan yol): $(grep '^git: ' "$LOG" | head -1)" grep -qE '^git: /' "$LOG"
dogrula "tazeleme koştu (değişiklik yok)" grep -q '^tazele: degismedi' "$LOG"
dogrula "simge kaynağı mağaza (simge: ornek magaza)" grep -qx 'simge: ornek magaza' "$LOG"
grep -qx 'simge: ornek magaza' "$LOG" || ats_teshisi
BOYUT=$(stat -f%z "$FIKSTUR/sunucu/mac/ornek/Ornek-1.0.dmg")
dogrula "indirme boyutu mağazadan: $(grep '^boyut: ' "$LOG" | head -1) = $BOYUT" grep -qx "boyut: $BOYUT" "$LOG"
dogrula "eylem-bitti: bilgi:ornek basarili" grep -qx 'eylem-bitti: bilgi:ornek basarili' "$LOG"

baslik "3c. Sayfalar: Görevler, Ayarlar, Hakkında"
for sayfa in gorevler ayarlar hakkinda; do
    ac "s3c-$sayfa" BAKKAL_SAYFA=$sayfa
    bekle_dogrula 120 '^yukleme-bitti' "$sayfa: yükleme bitti"
    bekle_dogrula 15 "^sayfa: $sayfa\$" "$sayfa: sayfa açıldı"
    if [[ $sayfa == gorevler ]]; then ekran "$sayfa"; else PENCERE_SECIM=--on ekran "$sayfa"; fi
    kapat
done

# --- 4. Kur ----------------------------------------------------------------------------------

baslik "4. Kur (BAKKAL_EYLEM=kur:ornek)"
ac s4-kur BAKKAL_SAYFA=yuklu BAKKAL_EYLEM=kur:ornek
bekle_dogrula 300 '^eylem-bitti:' "eylem bitti"
EKRAN_BEKLE=3 ekran yuklu
yuklu_dogrula "yuklu: kart=2 bakkal=evet ipucu=hayir tam-sayfa=yok" 2
kapat
tani_goster
dogrula "eylem-bitti: kur:ornek basarili" grep -q '^eylem-bitti: kur:ornek basarili' "$LOG"
dogrula "brew info: $TAM kurulu sürüm = 1.0 ($(surum))" test "$(surum)" = "1.0"
dogrula "/Applications/Ornek.app sürümü = 1.0 ($(uygulama_surumu))" test "$(uygulama_surumu)" = "1.0"
dogrula "/Applications/Ornek.app var" test -d /Applications/Ornek.app
dogrula "$BASKA kurulu değil" baska_kurulu_degil

# --- 5. Güncelleme ---------------------------------------------------------------------------

baslik "5. Güncelleme: 1.1 yayımlanır, brew update YOK, Bakkal kendisi tazeler"
"$BURASI/hazirla.sh" yayinla "$FIKSTUR" 1.1
TAP_DIZIN=$(brew --repository "$TAP")
bilgi "yerel tap kopyası Bakkal'dan önce: $(git -C "$TAP_DIZIN" log -1 --format='%h %s')"
dogrula "yerel tap hâlâ 1.0'da (brew update yapılmadı)" test "$(git -C "$TAP_DIZIN" log -1 --format=%s)" = "ornek 1.0"

ac s5a-guncellemeler BAKKAL_SAYFA=guncellemeler
bekle_dogrula 120 '^yukleme-bitti' "yükleme bitti"
ekran guncellemeler
kapat
tani_goster
bilgi "yerel tap kopyası Bakkal'dan sonra: $(git -C "$TAP_DIZIN" log -1 --format='%h %s')"
dogrula "tazele: guncellendi" grep -q '^tazele: guncellendi' "$LOG"
dogrula "yerel tap 1.1'e çekildi" test "$(git -C "$TAP_DIZIN" log -1 --format=%s)" = "ornek 1.1"
dogrula "kurulu: $TAM" grep -qx "kurulu: $TAM" "$LOG"
dogrula "eski: $TAM" grep -qx "eski: $TAM" "$LOG"
dogrula "eski listesinde başka bir şey yok" test "$(grep '^eski: ' "$LOG" | sort -u)" = "eski: $TAM"
dogrula "kurulu durum tazelemeden önce okundu" test "$(ilk_satir '^kurulu: ')" -lt "$(ilk_satir '^tazele: ')"

ac s5b-guncelle BAKKAL_SAYFA=guncellemeler BAKKAL_EYLEM=guncelle:ornek
bekle_dogrula 300 '^eylem-bitti:' "eylem bitti"
EKRAN_BEKLE=3 ekran guncellendi
kapat
tani_goster
dogrula "eylem-bitti: guncelle:ornek basarili" grep -q '^eylem-bitti: guncelle:ornek basarili' "$LOG"
dogrula "brew info: $TAM kurulu sürüm = 1.1 ($(surum))" test "$(surum)" = "1.1"
dogrula "/Applications/Ornek.app sürümü = 1.1 ($(uygulama_surumu))" test "$(uygulama_surumu)" = "1.1"
dogrula "$BASKA kurulu değil" baska_kurulu_degil
dogrula "$BASKA tap'i ve cask dosyası dokunulmamış" baska_dokunulmamis

# --- 6. Ağ: olumlu denetimler ve lsof örnekleri -----------------------------------------------

baslik "6. Ağ: örnekleyici ve yakalamanın olumlu denetimi; lsof örnekleri"
ORNEK=$GUNLUK/ag-ornekleri.txt
touch "$ORNEK"
# Olumlu denetim: örnekleyici ve yakalama gerçekten görüyor mu? Yavaşlatılmış bir indirme
# (yaklaşık 5 sn) aynı işlevlerle izlenir ve fikstürün ucu görünmelidir.
head -c 1000000 /dev/urandom >"$FIKSTUR/sunucu/kontrol.bin"
yakala_baslat kontrol
(curl -s --limit-rate 200k -o /dev/null "$KOK/kontrol.bin"; true) &
PID=$!
ag_baslat kontrol
wait "$PID" 2>/dev/null
ag_bitir
PID=""
dogrula "örnekleyici olumlu denetimi: yavaş curl'ün $IP:$PORT bağlantısı görüldü" \
    grep -q "^kontrol .*->$IP:$PORT" "$ORNEK"
grep -v '^kontrol ' "$ORNEK" >"$ORNEK.uygulama"
ORNEK=$ORNEK.uygulama
bilgi "uygulama açılışlarından örnek satırı: $(wc -l <"$ORNEK" | tr -d ' ')"
# NAME: yerel->uzak (bağlı) ya da yalnız yerel (dinleyen / bağlanmamış soket).
uygulama_uzak=$(awk '$2 == "uygulama" && $NF ~ /->/ { u = $NF; sub(/.*->/, "", u); print u }' "$ORNEK" | sort -u)
alt_uzak=$(awk '$2 == "alt" && $NF ~ /->/ { u = $NF; sub(/.*->/, "", u); print $4, u }' "$ORNEK" | sort -u)
bilgi "Bakkal sürecinin uzak uçları (o ana kadar): ${uygulama_uzak:-(hiç)}"
printf '%s\n' "${alt_uzak:-(alt süreç örneklenmedi)}" | sed 's/^/      alt: /'

# yakalama_uclari <aşama-deseni>: "aşama süreç hedef" satırları. Süreç: eproc varsa o (mDNSResponder
# DNS'i kimin adına sorduysa o sayılır), yoksa proc; uygulamanın kendisi "UYGULAMA" yazılır
# (ad $UYGULAMA_ADI'ndan, pktap'ın kestiği 15 karakterle eşlenir). Hedef: a.b.c.d.kapı.
# DNS yanıtları (kaynak :53) sayılmaz, sorgusu zaten sayılır. Sistem çözücüsünün "local."
# bölgesi için SOA yoklaması da sayılmaz: brew her açılışta `curl --version` çalıştırır
# (utils/curl.sh) ve mDNSResponder bu curl adına arada bir "SOA? local." sorar; ad içermez,
# hiçbir yeri çözmez. Bunlar ayrıca listelenir (yakalama_local_soa).
yakalama_uclari() {
    awk -v desen="$1" -v uyg="${UYGULAMA_ADI:0:15}" '$1 ~ desen && $1 != "###" && $0 !~ /\.53 > / && $0 !~ / SOA\? local\. / {
        sur = "?"; e = ""
        if (match($0, /\(proc [^,)]+/)) sur = substr($0, RSTART + 6, RLENGTH - 6)
        if (match($0, /eproc [^,)]+/)) e = substr($0, RSTART + 6, RLENGTH - 6)
        if (e != "") sur = e
        sub(/:[0-9]+$/, "", sur)
        if (sur != "?" && substr(sur, 1, 15) == uyg) sur = "UYGULAMA"
        hedef = "?"; if (match($0, / > [^ ]+:/)) hedef = substr($0, RSTART + 3, RLENGTH - 4)
        print $1, sur, hedef }' "$YAKALAMA"
}
yakalama_local_soa() {
    grep -E '^s[0-9]' "$YAKALAMA" | grep -E ' SOA\? local\. ' |
        sed -E 's/^([^ ]+) .*eproc ([^:,)]+).*/\1 \2/' | sort | uniq -c
}
bilgi "pktap: $(head -c 300 "$GUNLUK/yakalama.err" 2>/dev/null | tr '\n' ' ')"
YAKALAMA_CALISIYOR=0
if yakalama_uclari '^kontrol$' | awk '{ print $2, $3 }' | grep -qx "curl $IP.$PORT"; then
    iyi "yakalama olumlu denetimi: curl → $IP.$PORT süreç adıyla görüldü"
    YAKALAMA_CALISIYOR=1
else
    kotu "pktap yakalaması çalışmadı (olumlu denetim curl'ü görmedi)"
    yakalama_uclari '^kontrol$' | head -5 | sed 's/^/      /'
fi

# --- 7. Mağaza ulaşılamıyor ------------------------------------------------------------------

baslik "7. Mağaza sunucusu durduruldu"
cp "$FIKSTUR/sunucu.log" "$GUNLUK/sunucu.log"
"$BURASI/hazirla.sh" durdur "$FIKSTUR"
dogrula "sunucu gerçekten kapalı" bash -c "! curl -s -m 5 -o /dev/null '$KOK/'"
ac s7-ulasilamadi BAKKAL_SAYFA=magaza
t0=$(date +%s)
if bekle_satir 15 '^katalog: '; then
    iyi "katalog $(($(date +%s) - t0)) sn içinde geldi (≤ 15 sn)"
else
    kotu "katalog 15 sn içinde gelmedi"
fi
bekle_dogrula 60 '^yukleme-bitti' "yükleme bitti"
bekle_dogrula 30 '^simge: ornek ' "simge: satırı geldi"
ekran ulasilamadi
kapat
tani_goster
dogrula "tazele: hata ulasilamadi (ölümcül değil, ayrı Türkçe metin)" grep -q '^tazele: hata ulasilamadi' "$LOG"
dogrula "katalog yerel kopyadan: $TAM" test "$(katalog)" = "katalog: $TAM"
# Ornek burada kurulu (4'te kuruldu, 5'te güncellendi): mağaza simgesi gelmeyince kurulu .app'in
# kendi simgesi beklenir; "genel", kurulu durumu okunmadan yedeğe karar verildiği anlamına gelir.
dogrula "simge yedeğe düştü: $(grep '^simge: ornek ' "$LOG" | head -1)" grep -qE '^simge: ornek (genel|uygulama)$' "$LOG"
dogrula "kurulu uygulamanın simgesi (simge: ornek uygulama)" grep -qx 'simge: ornek uygulama' "$LOG"

# --- 7b. Yanıt vermeyen adres (karadelik) ----------------------------------------------------
# Tailnet kapalıyken mağaza adresi yanıt vermez (bağlantı reddedilmez, sessizce düşer). Yüklü
# ve güncel durum tazelemeyi (20 sn zaman aşımı) beklememeli.

baslik "7b. Yanıt vermeyen mağaza adresi ($KARADELIK)"
git -C "$TAP_DIZIN" remote set-url origin "http://$KARADELIK:$PORT/homebrew-magaza.git"
brew trust --tap "$TAP" >/dev/null 2>&1 || true   # güven remote'a bağlı; bu senaryo güveni sınamaz
ac s7b-karadelik BAKKAL_SAYFA=yuklu
t0=$(date +%s)
if bekle_satir 15 '^katalog: '; then iyi "katalog $(($(date +%s) - t0)) sn içinde geldi"; else kotu "katalog 15 sn içinde gelmedi"; fi
if bekle_satir 15 '^kurulu: '; then
    iyi "yüklü durumu $(($(date +%s) - t0)) sn içinde geldi (tazelemenin 20 sn'sini beklemedi)"
else
    kotu "yüklü durumu 15 sn içinde gelmedi (tazelemeyi mi bekliyor?)"
fi
bekle_dogrula 60 '^yukleme-bitti' "yükleme bitti"
bilgi "yükleme $(($(date +%s) - t0)) sn sürdü (tazeleme zaman aşımı dahil)"
ekran karadelik
kapat
tani_goster
dogrula "kurulu: $TAM" grep -qx "kurulu: $TAM" "$LOG"
dogrula "yüklü durum tazelemeden önce (satır $(ilk_satir '^kurulu: ') < $(ilk_satir '^tazele: '))" \
    test "$(ilk_satir '^kurulu: ')" -lt "$(ilk_satir '^tazele: ')"
dogrula "tazele: hata ulasilamadi" grep -q '^tazele: hata ulasilamadi' "$LOG"
git -C "$TAP_DIZIN" remote set-url origin "$REMOTE"
bilgi "remote geri alındı: $(git -C "$TAP_DIZIN" remote get-url origin), trusted=$(tap_guvenilir)"

# --- 8. Kaldır -------------------------------------------------------------------------------

baslik "8. Kaldır (BAKKAL_EYLEM=kaldir:ornek, sunucu kapalıyken)"
ac s8-kaldir BAKKAL_SAYFA=yuklu BAKKAL_EYLEM=kaldir:ornek
bekle_dogrula 180 '^eylem-bitti:' "eylem bitti"
EKRAN_BEKLE=3 ekran kaldirildi
yuklu_dogrula "yuklu: kart=1 bakkal=evet ipucu=evet tam-sayfa=yok" 1
dogrula "Bakkal'ın altında satır içi not göründü" grep -qx 'yuklu-notu: gorunur' "$LOG"
kapat
tani_goster
dogrula "eylem-bitti: kaldir:ornek basarili" grep -q '^eylem-bitti: kaldir:ornek basarili' "$LOG"
dogrula "$TAM kurulu değil" test -z "$(surum)"
dogrula "/Applications/Ornek.app yok" test ! -e /Applications/Ornek.app
dogrula "$BASKA kurulu değil" baska_kurulu_degil
dogrula "$BASKA tap'i ve cask dosyası dokunulmamış" baska_dokunulmamis

# --- 9. Ağ: bütün açılışların yakalaması -----------------------------------------------------

baslik "9. Ağ: bütün açılışların pktap yakalaması (süreç adı $UYGULAMA_ADI, eproc dahil)"
ORNEK=$GUNLUK/ag-ornekleri.txt
grep -v '^kontrol ' "$ORNEK" >"$ORNEK.uygulama"
uygulama_uzak=$(awk '$2 == "uygulama" && $NF ~ /->/ { u = $NF; sub(/.*->/, "", u); print u }' "$ORNEK.uygulama" | sort -u)
bilgi "lsof: Bakkal sürecinin uzak uçları: ${uygulama_uzak:-(hiç)}"
lsof_yabanci=$(printf '%s\n' "$uygulama_uzak" | grep -v '^$' | grep -vx "$IP:$PORT" | grep -v "^$KARADELIK:$PORT\$" || true)
dogrula "lsof: Bakkal süreci fikstür (ve 7b'de $KARADELIK) dışında hiçbir yere bağlanmadı" test -z "$lsof_yabanci"

bilgi "yakalanan açılışlar: $(grep -c '^### s' "$YAKALAMA") ($(grep '^### s' "$YAKALAMA" | cut -c5- | paste -sd' ' -))"
if ((YAKALAMA_CALISIYOR)); then
    TUM=$(yakalama_uclari '^s[0-9]')
    bilgi "yeni bağlantılar ve DNS (adet süreç hedef; ? = loopback giriş kopyası):"
    printf '%s\n' "$TUM" | awk 'NF == 3 { print $2, $3 }' | sort | uniq -c | sort -rn | sed 's/^/      /'
    bilgi "açılış başına satır:"
    printf '%s\n' "$TUM" | awk 'NF == 3 { print $1 }' | sort | uniq -c | sed 's/^/      /'
    agac='^(UYGULAMA|git|git-remote-http|git-remote-https|curl|ruby|brew|bash|sh|zsh|env|hdiutil|ditto|xattr|mdls|codesign|open|xcode-select)$'
    yabanci=$(printf '%s\n' "$TUM" | awk -v a="$agac" -v u="$IP.$PORT" -v k="$KARADELIK.$PORT" \
        'NF == 3 && $2 ~ a && $3 != u && !($1 ~ /^s7b-/ && $3 == k)' || true)
    dogrula "Bakkal ve alt süreçleri yalnız $IP.$PORT'a bağlandı (7b'de ayrıca $KARADELIK.$PORT), DNS yok" \
        test -z "$yabanci"
    [[ -n $yabanci ]] && printf '%s\n' "$yabanci" | sort | uniq -c | sed 's/^/      YABANCI: /'
    soa=$(yakalama_local_soa)
    bilgi "sayılmayan çözücü yoklaması (SOA? local., ad içermez): $(printf '%s' "${soa:-(hiç)}" | paste -sd';' -)"
    kendi=$(printf '%s\n' "$TUM" | awk -v u="$IP.$PORT" 'NF == 3 && $2 == "UYGULAMA" && $3 == u')
    dogrula "uygulamanın kendi bağlantıları (simge, boyut yoklaması) yakalandı: $(printf '%s\n' "$kendi" | grep -c .) SYN" \
        test -n "$kendi"
    dogrula "3b'de uygulamanın kendisi fikstüre bağlandı" bash -c "printf '%s\n' \"\$1\" | grep -q '^s3b-'" _ "$kendi"
    printf '%s\n' "$kendi" | awk '{ print $1 }' | sort | uniq -c | sed 's/^/      kendi: /'
    karadelik=$(printf '%s\n' "$TUM" | awk -v k="$KARADELIK.$PORT" '$1 ~ /^s7b-/ && $3 == k { print $2 }' | sort | uniq -c)
    bilgi "7b'de $KARADELIK.$PORT'a giden: $(printf '%s' "${karadelik:-(hiç)}" | paste -sd' ' -)"
fi
bilgi "sunucu günlüğü (fikstüre gelen istekler, ilk 80):"
grep -E '"(GET|HEAD) ' "$GUNLUK/sunucu.log" | head -80 | sed 's/^/      /'

# --- Son -------------------------------------------------------------------------------------

baslik "Günlükler"
log show --style compact --start "$(date -r "$BASLANGIC" '+%Y-%m-%d %H:%M:%S')" \
    --predicate "subsystem == \"$BUNDLE_ID\"" >"$GUNLUK/uygulama-os-log.txt" 2>&1 || true
bilgi "os_log: $(wc -l <"$GUNLUK/uygulama-os-log.txt" | tr -d ' ') satır"
ls -1 "$EKRAN" | sed 's/^/    /'
brew untap "$TAP" >/dev/null 2>&1 || true
brew untap baska/dukkan >/dev/null 2>&1 || true
sudo -n rm -f "$ISARET"
sudo -n rmdir "$(dirname "$ISARET")" 2>/dev/null || true
rm -rf "$FIKSTUR"

echo
if ((hata)); then echo "DUMAN BAŞARISIZ"; exit 1; else echo "Duman: hepsi geçti."; fi
