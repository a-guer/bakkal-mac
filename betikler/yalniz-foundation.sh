#!/usr/bin/env bash
# Applite/Bakkal yalnız Foundation kullanır (izin listesi). Klasördeki her
# .swift dosyasında, modülü Foundation olmayan her import satırı hatadır:
#   import X, @preconcurrency import X, @_spi(A) import X, public import X,
#   import struct X.Y, aynı satırda `;` ile ikinci import ...
# `import struct Foundation.URL` gibi Foundation alt bildirimleri serbesttir.
# Kullanım: betikler/yalniz-foundation.sh [klasör]   (varsayılan Applite/Bakkal)
set -euo pipefail
klasor=${1:-Applite/Bakkal}
dosyalar=()
while IFS= read -r -d '' f; do dosyalar+=("$f"); done < <(find "$klasor" -type f -name '*.swift' -print0)
if [ "${#dosyalar[@]}" -eq 0 ]; then
    echo "::error::$klasor altında Swift dosyası yok"
    exit 1
fi
perl -e '
    my $hata = 0;
    for my $dosya (@ARGV) {
        open(my $fh, "<", $dosya) or die "$dosya: $!";
        while (my $satir = <$fh>) {
            for my $parca (split /;/, $satir) {
                next unless $parca =~ /^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|internal|fileprivate|private|open)\s+)?import\s+(?:(?:typealias|struct|class|enum|protocol|let|var|func)\s+)?`?(\w+)/;
                next if $1 eq "Foundation";
                chomp(my $s = $satir);
                print "::error file=$dosya,line=$.::$1 içe aktarılamaz (Applite/Bakkal yalnız Foundation): $s\n";
                $hata = 1;
            }
        }
        close $fh;
    }
    exit $hata;
' "${dosyalar[@]}"
echo "tamam: ${#dosyalar[@]} dosya yalnız Foundation içe aktarıyor"
