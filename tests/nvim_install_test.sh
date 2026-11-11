#!/usr/bin/env bash
# nvim/install-nvim.sh testi: sahte release arsivi (file:// URL) ve gecici HOME ile; ag ve sudo gerektirmez.
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "${tmp:?}" 2>/dev/null || true' EXIT

failed=0
ok() { local msg="$1"; shift; if "$@"; then echo "PASS $msg"; else echo "FAIL $msg"; failed=$((failed + 1)); fi; }
not() { ! "$@"; }
has() { grep -qF -- "$2" <<<"$1"; }

S="$REPO/nvim/install-nvim.sh"
export HOME="$tmp/home"; mkdir -p "$HOME"
ver="$(sed -n 's/^NVIM_VERSION="\(.*\)"$/\1/p' "$S")"
dest="$HOME/.local/opt/nvim-$ver"
link="$HOME/.local/bin/nvim"

# Sahte release arsivi: nvim-linux-x86_64/bin/nvim
mkdir -p "$tmp/pkg/nvim-linux-x86_64/bin"
printf '#!/bin/sh\necho "NVIM %s"\n' "$ver" > "$tmp/pkg/nvim-linux-x86_64/bin/nvim"
chmod +x "$tmp/pkg/nvim-linux-x86_64/bin/nvim"
tar -czf "$tmp/nvim.tar.gz" -C "$tmp/pkg" nvim-linux-x86_64
good_sha="$(sha256sum "$tmp/nvim.tar.gz" | cut -d' ' -f1)"
export NVIM_URL="file://$tmp/nvim.tar.gz"

# 1. sha256 tutmazsa kurmaz, bag olusmaz
out="$(NVIM_SHA256=0000000000000000000000000000000000000000000000000000000000000000 bash "$S" 2>&1 || true)"
ok "yanlis sha256: hata mesaji" has "$out" "sha256'si tutmuyor"
quiet() { "$@" >/dev/null 2>&1; }
ok "yanlis sha256: cikis kodu 1" not quiet env NVIM_SHA256=00 bash "$S"
ok "yanlis sha256: bag olusmadi" not test -e "$link"
ok "yanlis sha256: hedef dizin olusmadi" not test -e "$dest"

# 2. sha256 tutarsa kurar ve baglar
out="$(NVIM_SHA256="$good_sha" bash "$S" 2>&1)"
ok "dogru sha256: kuruldu mesaji" has "$out" "kuruldu: nvim $ver"
ok "dogru sha256: bag surum dizinine gider" test "$(readlink "$link")" = "$dest/bin/nvim"
ok "dogru sha256: bagli nvim calisir" test "$("$link")" = "NVIM $ver"

# 3. ikinci calisma indirmeden cikar (URL bozuk olsa bile)
out="$(NVIM_URL="file://$tmp/yok.tar.gz" NVIM_SHA256="$good_sha" bash "$S" 2>&1)"
ok "tekrar calisma: mevcut der, indirmez" has "$out" "mevcut: nvim $ver"

# 4. bag baska yere gidiyorsa (eski apt nvim gibi) yeniden kurar
ln -sfn /usr/bin/true "$link"
out="$(NVIM_SHA256="$good_sha" bash "$S" 2>&1)"
ok "bag baska yerde: yeniden baglar" test "$(readlink "$link")" = "$dest/bin/nvim"

# 5. arsivde bin/nvim yoksa kurmaz
rm -rf -- "${HOME:?}/.local"
mkdir -p "$tmp/bos/nvim-linux-x86_64"
tar -czf "$tmp/bos.tar.gz" -C "$tmp/bos" nvim-linux-x86_64
bos_sha="$(sha256sum "$tmp/bos.tar.gz" | cut -d' ' -f1)"
out="$(NVIM_URL="file://$tmp/bos.tar.gz" NVIM_SHA256="$bos_sha" bash "$S" 2>&1 || true)"
ok "bin/nvim yok: hata verir" has "$out" "arsivde bin/nvim yok"
ok "bin/nvim yok: bag olusmadi" not test -e "$link"

# 6. sabit sha256 degerleri 64 hex karakter
for a in x86_64 arm64; do
    s="$(sed -n "s/^ *\[$a\]=\([0-9a-f]*\)$/\1/p" "$S")"
    ok "sabit sha256 bicimi: $a" test "${#s}" -eq 64
done

echo
if [ "$failed" -eq 0 ]; then echo "nvim kurulum testi: hepsi gecti"; else echo "nvim kurulum testi: $failed hata"; exit 1; fi
