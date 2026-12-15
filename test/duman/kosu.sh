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
baslik() { echo; echo "=== $1"; }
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
    ps -o pid,stat,etime,command -p "$PID" | sed 's/^/      /'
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
            sleep 0.2
        done
    ) >>"$GUNLUK/ag-ornekleri.txt" &
    ORNEKLEYICI=$!
}
ag_bitir() { [[ -n $ORNEKLEYICI ]] && { wait "$ORNEKLEYICI" 2>/dev/null; ORNEKLEYICI=""; }; }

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
surum() { brew list --cask --versions "$TAM" 2>/dev/null | awk '{ print $2 }'; }
katalog() { grep '^katalog: ' "$LOG" | sort -u; }

# --- Simge servisi --------------------------------------------------------------------------
# İlk koşu (49439840594): uygulama ilk pencere düzeninde `NSApplication.applicationIconImage` →
# `ISIconManager` içinde, iconservices'e eşzamanlı XPC'de sonsuza dek bekledi (sample). Koşucunun
# simge servisi yanıt vermiyorsa yeniden başlatılır (launchd hemen yeniden açar).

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
baslik "Simge servisi"
pgrep -lf iconservices | sed 's/^/    /'
if ikon_yokla 15; then
    iyi "simge servisi yanıt veriyor: $(cat "$GUNLUK/ikon-yoklama.txt")"
else
    bilgi "simge servisi 15 sn'de yanıt vermedi; yeniden başlatılıyor"
    log show --last 10m --style compact --predicate 'process BEGINSWITH "iconservices"' \
        >"$GUNLUK/iconservices-log.txt" 2>&1 || true
    tail -15 "$GUNLUK/iconservices-log.txt" | sed 's/^/      /'
    sudo -n killall -9 iconservicesd iconservicesagent 2>&1 | sed 's/^/      /'
    killall -9 iconservicesagent 2>/dev/null
    sleep 3
    pgrep -lf iconservices | sed 's/^/    /'
    if ikon_yokla 30; then
        iyi "yeniden başlatmadan sonra simge servisi yanıt veriyor: $(cat "$GUNLUK/ikon-yoklama.txt")"
    else
        kotu "simge servisi yeniden başlatmadan sonra da yanıt vermiyor"
    fi
fi

if ikon_yokla 20 "$APP"; then
    iyi "uygulamanın kendi simgesi alınabiliyor: $(cat "$GUNLUK/ikon-yoklama.txt")"
else
    kotu "uygulamanın kendi simgesi 20 sn'de alınamadı ($APP)"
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
if bekle_satir 60 '^yukleme-bitti'; then iyi "yükleme bitti"; else kotu "yükleme bitmedi (90 sn)"; fi
ekran tanimli-degil
kapat
tani_goster
dogrula "tap: kurulu=false" grep -q '^tap: kurulu=false izinli=false' "$LOG"
dogrula "tanıda katalog: satırı yok" bash -c "! grep -q '^katalog: ' '$LOG'"
dogrula "tazeleme denenmedi" bash -c "! grep -q '^tazele:' '$LOG'"

# --- 2. Homebrew yok -------------------------------------------------------------------------

baslik "2. Homebrew yok (BAKKAL_BREW_ADAYLARI=/yok)"
ac s2-brew-yok BAKKAL_BREW_ADAYLARI=/yok
if bekle_satir 60 '^brew: yok'; then iyi "brew: yok"; else kotu "brew: yok satırı gelmedi"; fi
ekran brew-yok
kapat
tani_goster
dogrula "hiçbir brew komutu çalışmadı (tap: satırı yok)" bash -c "! grep -qE '^(tap|katalog):' '$LOG'"

# --- 3. Mağaza -------------------------------------------------------------------------------

baslik "3. Mağaza: brew tap $TAP <fikstür>"
brew tap "$TAP" "$REMOTE"
brew tap-info --json "$TAP" | grep -E '"(remote|trusted)"' | sed 's/^/    /'

ac s3a-magaza-guvensiz BAKKAL_SAYFA=magaza
if bekle_satir 120 '^yukleme-bitti'; then iyi "yükleme bitti"; else kotu "yükleme bitmedi"; fi
ekran magaza-guvensiz
kapat
tani_goster
dogrula "güvenmeden önce: tap izinli, guvenilir=false" grep -q '^tap: kurulu=true izinli=true guvenilir=false' "$LOG"
dogrula "katalog tam olarak $TAM (güvensiz)" test "$(katalog)" = "katalog: $TAM"

brew trust --tap "$TAP"
ac s3b-magaza BAKKAL_SAYFA=magaza
ag_baslat s3b
if bekle_satir 120 '^yukleme-bitti'; then iyi "yükleme bitti"; else kotu "yükleme bitmedi"; fi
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
ac s4-kur BAKKAL_SAYFA=yuklu BAKKAL_EYLEM=kur:ornek
ag_baslat s4
if bekle_satir 300 '^eylem-bitti:'; then iyi "eylem bitti"; else kotu "eylem bitmedi (300 sn)"; fi
EKRAN_BEKLE=3 ekran yuklu
kapat
ag_bitir
tani_goster
dogrula "eylem-bitti: kur:ornek basarili" grep -q '^eylem-bitti: kur:ornek basarili' "$LOG"
dogrula "brew list --cask --versions $TAM = 1.0 ($(surum))" test "$(surum)" = "1.0"
dogrula "/Applications/Ornek.app var" test -d /Applications/Ornek.app
dogrula "$BASKA kurulu değil" baska_kurulu_degil

# --- 5. Güncelleme ---------------------------------------------------------------------------

baslik "5. Güncelleme: 1.1 yayımlanır, brew update YOK, Bakkal kendisi tazeler"
"$BURASI/hazirla.sh" yayinla "$FIKSTUR" 1.1
TAP_DIZIN=$(brew --repository "$TAP")
bilgi "yerel tap kopyası Bakkal'dan önce: $(git -C "$TAP_DIZIN" log -1 --format='%h %s')"
dogrula "yerel tap hâlâ 1.0'da (brew update yapılmadı)" test "$(git -C "$TAP_DIZIN" log -1 --format=%s)" = "ornek 1.0"

ac s5a-guncellemeler BAKKAL_SAYFA=guncellemeler
ag_baslat s5a
if bekle_satir 120 '^yukleme-bitti'; then iyi "yükleme bitti"; else kotu "yükleme bitmedi"; fi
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

ac s5b-guncelle BAKKAL_SAYFA=guncellemeler BAKKAL_EYLEM=guncelle:ornek
ag_baslat s5b
if bekle_satir 300 '^eylem-bitti:'; then iyi "eylem bitti"; else kotu "eylem bitmedi (300 sn)"; fi
EKRAN_BEKLE=3 ekran guncellendi
kapat
ag_bitir
tani_goster
dogrula "eylem-bitti: guncelle:ornek basarili" grep -q '^eylem-bitti: guncelle:ornek basarili' "$LOG"
dogrula "brew list --cask --versions $TAM = 1.1 ($(surum))" test "$(surum)" = "1.1"
dogrula "$BASKA kurulu değil" baska_kurulu_degil
dogrula "$BASKA tap'i ve cask dosyası dokunulmamış" baska_dokunulmamis

# --- 6. Ağ (lsof) ----------------------------------------------------------------------------

baslik "6. Ağ bağlantıları (lsof -nP -i, uygulama ve alt süreçleri)"
ORNEK=$GUNLUK/ag-ornekleri.txt
touch "$ORNEK"
bilgi "örnek satırı: $(wc -l <"$ORNEK" | tr -d ' ')"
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
if bekle_satir 60 '^yukleme-bitti'; then iyi "yükleme bitti ($(($(date +%s) - t0)) sn)"; else kotu "yükleme bitmedi"; fi
ekran ulasilamadi
kapat
tani_goster
dogrula "tazele: hata (ölümcül değil)" grep -q '^tazele: hata' "$LOG"
dogrula "katalog yerel kopyadan: $TAM" test "$(katalog)" = "katalog: $TAM"

# --- 8. Kaldır -------------------------------------------------------------------------------

baslik "8. Kaldır (BAKKAL_EYLEM=kaldir:ornek, sunucu kapalıyken)"
ac s8-kaldir BAKKAL_SAYFA=yuklu BAKKAL_EYLEM=kaldir:ornek
if bekle_satir 180 '^eylem-bitti:'; then iyi "eylem bitti"; else kotu "eylem bitmedi (180 sn)"; fi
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
