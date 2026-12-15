#!/usr/bin/env bash
# Bakkal duman testi: gerçek bir HTTP tap'iyle (hazirla.sh) uygulamanın kendisini uçtan uca koşar,
# tanı satırlarını (BAKKAL_TANI=1) doğrular ve ekran görüntüleri alır. /Applications'a kurar,
# Homebrew tap'leri ekler ve güvenir: yalnızca CI'da çalıştırın.
#
# Kullanım: test/duman/kosu.sh <Bakkal.app> [çıktı-dizini]   (varsayılan: yapi)
#   <çıktı>/ekran/*.png   ekran görüntüleri
#   <çıktı>/duman/        her açılışın tanı çıktısı (*.log), sunucu günlüğü, lsof örnekleri (ag-*.txt)
# Senaryolardan biri bile başarısızsa çıkış 1.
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
# ACILIS=dogrudan: ikili doğrudan çalıştırılır; ACILIS=open: LaunchServices (open -n -F --env).
ACILIS=dogrudan
ac() {
    local ad=$1 kv
    shift
    LOG="$GUNLUK/$ad.log"
    : >"$LOG"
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
ekran() {
    sleep "${EKRAN_BEKLE:-2.5}"
    local wid=""
    [[ -n $PENCERE ]] && wid=$("$PENCERE" "$PID" 2>/dev/null)
    if [[ -n $wid ]] && screencapture -x -o -l"$wid" "$EKRAN/$1.png" 2>/dev/null && [[ -s "$EKRAN/$1.png" ]]; then
        bilgi "ekran: $1.png (pencere $wid)"
    else
        screencapture -x "$EKRAN/$1.png" && bilgi "ekran: $1.png (tüm ekran)"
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
"$BURASI/hazirla.sh" kur "$FIKSTUR" || { echo "::error::fikstür kurulamadı"; exit 1; }
# shellcheck source=/dev/null
source "$FIKSTUR/ortam"
bilgi "uygulama: $APP ($BUNDLE_ID)"
bilgi "mağaza (fikstür): $KOK"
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

# --- 1. Tap yok ------------------------------------------------------------------------------

baslik "1. Tap tanımlı değil"
ac s1-tanimli-degil
bekle_dogrula 60 '^yukleme-bitti' "yükleme bitti"
ekran tanimli-degil
kapat
tani_goster
dogrula "tap: kurulu=false" grep -q '^tap: kurulu=false izinli=false' "$LOG"
dogrula "tanıda katalog: satırı yok" bash -c "! grep -q '^katalog: ' '$LOG'"
dogrula "tazeleme denenmedi" bash -c "! grep -q '^tazele:' '$LOG'"

# --- 2. Homebrew yok -------------------------------------------------------------------------

baslik "2. Homebrew yok (BAKKAL_BREW_ADAYLARI=/yok)"
ac s2-brew-yok BAKKAL_BREW_ADAYLARI=/yok
bekle_dogrula 60 '^brew: yok' "brew: yok"
ekran brew-yok
kapat
tani_goster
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
SECONDS=0
bakkal_ortami "$BREW" list --cask --full-name >"$GUNLUK/brew-list.txt" 2>&1
bilgi "brew list --cask --full-name (Bakkal ortamı): çıkış $?, $SECONDS sn, $(wc -l <"$GUNLUK/brew-list.txt" | tr -d ' ') satır"

ac s3a-magaza-guvensiz BAKKAL_SAYFA=magaza
bekle_dogrula 120 '^yukleme-bitti' "yükleme bitti"
ekran magaza-guvensiz
kapat
tani_goster
dogrula "güvenmeden önce: tap izinli, guvenilir=false" grep -q '^tap: kurulu=true izinli=true guvenilir=false' "$LOG"
dogrula "katalog tam olarak $TAM (güvensiz)" test "$(katalog)" = "katalog: $TAM"

brew trust --tap "$TAP"
yakala_baslat s3b
ac s3b-magaza BAKKAL_SAYFA=magaza
ag_baslat s3b
bekle_dogrula 120 '^yukleme-bitti' "yükleme bitti"
ekran magaza
kapat
ag_bitir
tani_goster
dogrula "güvendikten sonra: guvenilir=true" grep -q '^tap: kurulu=true izinli=true guvenilir=true' "$LOG"
dogrula "katalog tam olarak $TAM" test "$(katalog)" = "katalog: $TAM"
dogrula "$BASKA katalogda yok" bash -c "! grep -q '$BASKA' '$LOG'"
dogrula "tazeleme koştu (değişiklik yok)" grep -q '^tazele: degismedi' "$LOG"

# --- 4. Kur ----------------------------------------------------------------------------------

baslik "4. Kur (BAKKAL_EYLEM=kur:ornek)"
yakala_baslat s4
ac s4-kur BAKKAL_SAYFA=yuklu BAKKAL_EYLEM=kur:ornek
ag_baslat s4
bekle_dogrula 300 '^eylem-bitti:' "eylem bitti"
EKRAN_BEKLE=3 ekran yuklu
kapat
ag_bitir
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

yakala_baslat s5a
ac s5a-guncellemeler BAKKAL_SAYFA=guncellemeler
ag_baslat s5a
bekle_dogrula 120 '^yukleme-bitti' "yükleme bitti"
ekran guncellemeler
kapat
ag_bitir
tani_goster
bilgi "yerel tap kopyası Bakkal'dan sonra: $(git -C "$TAP_DIZIN" log -1 --format='%h %s')"
dogrula "tazele: guncellendi" grep -q '^tazele: guncellendi' "$LOG"
dogrula "yerel tap 1.1'e çekildi" test "$(git -C "$TAP_DIZIN" log -1 --format=%s)" = "ornek 1.1"
dogrula "kurulu: $TAM" grep -qx "kurulu: $TAM" "$LOG"
dogrula "eski: $TAM" grep -qx "eski: $TAM" "$LOG"
dogrula "eski listesinde başka bir şey yok" test "$(grep '^eski: ' "$LOG" | sort -u)" = "eski: $TAM"

yakala_baslat s5b
ac s5b-guncelle BAKKAL_SAYFA=guncellemeler BAKKAL_EYLEM=guncelle:ornek
ag_baslat s5b
bekle_dogrula 300 '^eylem-bitti:' "eylem bitti"
EKRAN_BEKLE=3 ekran guncellendi
kapat
ag_bitir
tani_goster
dogrula "eylem-bitti: guncelle:ornek basarili" grep -q '^eylem-bitti: guncelle:ornek basarili' "$LOG"
dogrula "brew info: $TAM kurulu sürüm = 1.1 ($(surum))" test "$(surum)" = "1.1"
dogrula "/Applications/Ornek.app sürümü = 1.1 ($(uygulama_surumu))" test "$(uygulama_surumu)" = "1.1"
dogrula "$BASKA kurulu değil" baska_kurulu_degil
dogrula "$BASKA tap'i ve cask dosyası dokunulmamış" baska_dokunulmamis

# --- 6. Ağ (lsof) ----------------------------------------------------------------------------

baslik "6. Ağ bağlantıları (lsof -nP -i, uygulama ve alt süreçleri)"
ORNEK=$GUNLUK/ag-ornekleri.txt
touch "$ORNEK"
# Olumlu denetim: örnekleyici gerçekten görüyor mu? Yavaşlatılmış bir indirme (yaklaşık 5 sn)
# aynı işlevle örneklenir ve fikstürün ucu görünmelidir.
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
uygulama_yerel=$(awk '$2 == "uygulama" && $NF !~ /->/ { print $NF }' "$ORNEK" | sort -u)
alt_uzak=$(awk '$2 == "alt" && $NF ~ /->/ { u = $NF; sub(/.*->/, "", u); print $4, u }' "$ORNEK" | sort -u)
bilgi "Bakkal sürecinin uzak uçları: ${uygulama_uzak:-(hiç)}"
bilgi "Bakkal sürecinin bağlanmamış soketleri: ${uygulama_yerel:-(hiç)}"
bilgi "alt süreçlerin (git, brew, curl) uzak uçları:"
printf '%s\n' "${alt_uzak:-(hiç örneklenmedi)}" | sed 's/^/      /'
yabanci=$(printf '%s\n' "$uygulama_uzak" | grep -v '^$' | grep -vx "$IP:$PORT" || true)
dogrula "Bakkal süreci fikstür dışında hiçbir yere bağlanmadı" test -z "$yabanci"
alt_yabanci=$(printf '%s\n' "$alt_uzak" | grep -v '^$' | awk -v u="$IP:$PORT" '$2 != u' || true)
if [[ -n $alt_yabanci ]]; then
    bilgi "UYARI: alt süreçlerde fikstür dışı uç: $alt_yabanci"
    echo "::warning::duman: alt süreçlerde fikstür dışı uç: $(echo "$alt_yabanci" | paste -sd';' -)"
else
    iyi "alt süreçler yalnız $IP:$PORT ile konuştu (örneklenenler)"
fi

# pktap yakalaması: yeni bağlantılar (SYN) ve DNS, süreç adıyla.
bilgi "pktap yakalaması: $(grep -vc '^###' "$YAKALAMA" || true) satır ($(head -c 300 "$GUNLUK/yakalama.err" 2>/dev/null | tr '\n' ' '))"
yakalama_uclari() {  # <aşama-deseni> → "süreç hedef" satırları (hedef: a.b.c.d.port ya da v6)
    awk -v desen="$1" '$1 ~ desen && $1 != "###" {
        sur = "?"; if (match($0, /proc [^,)]+/)) sur = substr($0, RSTART + 5, RLENGTH - 5)
        sub(/:[0-9]+$/, "", sur)
        hedef = "?"; if (match($0, / > [^ ]+:/)) hedef = substr($0, RSTART + 3, RLENGTH - 4)
        print sur, hedef }' "$YAKALAMA" | sort | uniq -c | sort -rn
}
kontrol_uclari=$(yakalama_uclari '^kontrol$')
if printf '%s\n' "$kontrol_uclari" | grep -q "curl $IP.$PORT\$"; then
    iyi "yakalama olumlu denetimi: curl → $IP.$PORT süreç adıyla görüldü"
    uygulama_uclari=$(yakalama_uclari '^s(3b|4|5a|5b)$')
    bilgi "uygulama açılışları sırasında yeni bağlantılar / DNS (adet süreç hedef):"
    printf '%s\n' "${uygulama_uclari:-(hiç)}" | sed 's/^/      /'
    # Bakkal'ın süreç ağacındaki adlar; koşucunun kendi trafiği (Runner.Worker vb.) bilgi olarak kalır.
    agac='^(Applite|git|git-remote-http|git-remote-https|curl|ruby|brew|bash|sh|zsh|env|hdiutil|ditto|xattr|mdls|codesign)$'
    agac_yabanci=$(printf '%s\n' "$uygulama_uclari" | awk -v a="$agac" -v u="$IP.$PORT" 'NF == 3 && $2 ~ a && $3 != u' || true)
    dogrula "Bakkal ve alt süreçleri (git, brew, curl, ruby) yalnız $IP.$PORT'a bağlandı, DNS sorgusu yok" \
        test -z "$agac_yabanci"
    [[ -n $agac_yabanci ]] && printf '%s\n' "$agac_yabanci" | sed 's/^/      YABANCI: /'
    if printf '%s\n' "$uygulama_uclari" | awk -v u="$IP.$PORT" 'NF == 3 && $3 == u' | grep -q .; then
        iyi "alt süreçlerin fikstür bağlantıları yakalandı (yakalama gerçekten görüyor)"
    fi
else
    bilgi "UYARI: pktap yakalaması çalışmadı; alt süreçler yalnız lsof örnekleriyle denetlendi"
    echo "::warning::duman: pktap yakalaması çalışmadı"
    printf '%s\n' "$kontrol_uclari" | head -5 | sed 's/^/      /'
fi

bilgi "sunucu günlüğü (fikstüre gelen istekler, ilk 60):"
grep -E '"(GET|HEAD) ' "$FIKSTUR/sunucu.log" | head -60 | sed 's/^/      /'
cp "$FIKSTUR/sunucu.log" "$GUNLUK/sunucu.log"

# --- 7. Mağaza ulaşılamıyor ------------------------------------------------------------------

baslik "7. Mağaza sunucusu durduruldu"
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
ekran ulasilamadi
kapat
tani_goster
dogrula "tazele: hata (ölümcül değil)" grep -q '^tazele: hata' "$LOG"
dogrula "katalog yerel kopyadan: $TAM" test "$(katalog)" = "katalog: $TAM"

# --- 8. Kaldır -------------------------------------------------------------------------------

baslik "8. Kaldır (BAKKAL_EYLEM=kaldir:ornek, sunucu kapalıyken)"
ac s8-kaldir BAKKAL_SAYFA=yuklu BAKKAL_EYLEM=kaldir:ornek
bekle_dogrula 180 '^eylem-bitti:' "eylem bitti"
EKRAN_BEKLE=3 ekran kaldirildi
kapat
tani_goster
dogrula "eylem-bitti: kaldir:ornek basarili" grep -q '^eylem-bitti: kaldir:ornek basarili' "$LOG"
dogrula "$TAM kurulu değil" test -z "$(surum)"
dogrula "/Applications/Ornek.app yok" test ! -e /Applications/Ornek.app
dogrula "$BASKA kurulu değil" baska_kurulu_degil
dogrula "$BASKA tap'i ve cask dosyası dokunulmamış" baska_dokunulmamis

# --- Son -------------------------------------------------------------------------------------

baslik "Günlükler"
log show --style compact --start "$(date -r "$BASLANGIC" '+%Y-%m-%d %H:%M:%S')" \
    --predicate "subsystem == \"$BUNDLE_ID\"" >"$GUNLUK/uygulama-os-log.txt" 2>&1 || true
bilgi "os_log: $(wc -l <"$GUNLUK/uygulama-os-log.txt" | tr -d ' ') satır"
ls -1 "$EKRAN" | sed 's/^/    /'
brew untap "$TAP" >/dev/null 2>&1 || true
brew untap baska/dukkan >/dev/null 2>&1 || true
rm -rf "$FIKSTUR"

echo
if ((hata)); then echo "DUMAN BAŞARISIZ"; exit 1; else echo "Duman: hepsi geçti."; fi
