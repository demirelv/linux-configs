#!/usr/bin/env bash
# Neovim'i resmi GitHub release arsivinden kurar (sudo yok): ~/.local/opt/nvim-<surum>, ~/.local/bin/nvim bagi.
# Neden apt degil: Ubuntu deposundaki neovim 0.11; nvim-treesitter (main dali) 0.12 ister
# ("feat!: drop support for Nvim 0.11"), 0.11'de parser kurulumu "attempt to index field 'list'" ile duser.
# Surum ve sha256 sabit: indirilen arsiv sha256sum -c ile dogrulanmadan acilmaz, bag degismez.
# Surum yukseltmek: NVIM_VERSION ve iki sha256'yi releases sayfasindaki "digest" degerleriyle degistir.
# Kullanim: bash nvim/install-nvim.sh
# Testler URL'yi/sha256'yi NVIM_URL / NVIM_SHA256 ile degistirir (ag yok).
set -Eeuo pipefail

NVIM_VERSION="v0.12.6"
declare -A NVIM_SHA256_BY_ARCH=(
    [x86_64]=474430d53e6264f6d6dd18db42d6dc9df3a1b56ca9e88a325bbf860e1a811d87
    [arm64]=8f1f64a0bdb97247034038c3823c6cbad5bdf9ecd5751b85494b71c3ee04c815
)

arch="$(uname -m)"
case "$arch" in
    x86_64) ;;
    aarch64|arm64) arch=arm64 ;;
    *) echo "HATA: desteklenmeyen mimari: $arch (yalniz x86_64, arm64)" >&2; exit 1 ;;
esac

url="${NVIM_URL:-https://github.com/neovim/neovim/releases/download/$NVIM_VERSION/nvim-linux-$arch.tar.gz}"
sha="${NVIM_SHA256:-${NVIM_SHA256_BY_ARCH[$arch]}}"
dest="$HOME/.local/opt/nvim-$NVIM_VERSION"
link="$HOME/.local/bin/nvim"

# Zaten bu surum kuruluysa ve bag ona gidiyorsa dokunma
if [ -x "$dest/bin/nvim" ] && [ "$(readlink -- "$link" 2>/dev/null)" = "$dest/bin/nvim" ]; then
    echo "    mevcut: nvim $NVIM_VERSION ($dest)"
    exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf -- "${tmp:?}"' EXIT

echo "    indiriliyor: $url"
curl -fsSL --retry 3 -o "$tmp/nvim.tar.gz" -- "$url"
if ! echo "$sha  $tmp/nvim.tar.gz" | sha256sum -c --status; then
    echo "HATA: nvim arsivinin sha256'si tutmuyor (beklenen $sha); kurulmadi." >&2
    exit 1
fi

mkdir -p "$tmp/x"
tar -xzf "$tmp/nvim.tar.gz" -C "$tmp/x"
src="$(find "$tmp/x" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
if [ -z "$src" ] || [ ! -x "$src/bin/nvim" ]; then
    echo "HATA: arsivde bin/nvim yok; kurulmadi." >&2
    exit 1
fi

mkdir -p "$HOME/.local/opt" "$HOME/.local/bin"
rm -rf -- "$dest"
mv -- "$src" "$dest"
ln -sfn -- "$dest/bin/nvim" "$link"
echo "    kuruldu: nvim $NVIM_VERSION -> $link"

case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) echo "    NOT: ~/.local/bin PATH'te degil; .bashrc ekler, yeni terminal ac." ;;
esac
