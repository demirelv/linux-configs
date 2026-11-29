#!/usr/bin/env bash
# Kabuk tarafi testleri: lib/link.sh, .bashrc.local yukleme, tm/tmw/tmj tamamlamasi.
# Gecici HOME ve gecici tmux soketi kullanir; gercek HOME'a ve acik tmux oturumlarina dokunmaz.
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
cleanup() {
    TMUX_TMPDIR="$tmp/tmux" tmux kill-server 2>/dev/null || true
    rm -rf -- "${tmp:?}" 2>/dev/null || true
}
trap cleanup EXIT

failed=0
check() { # check <kosul-basarili-mi:0/1> <mesaj>
    if [ "$1" -eq 0 ]; then echo "PASS $2"; else echo "FAIL $2"; failed=$((failed + 1)); fi
}
eq() { [ "$1" = "$2" ]; echo $?; } # eq <bulunan> <beklenen> -> 0/1

# shellcheck source=../lib/link.sh
source "$REPO/lib/link.sh"

# ---- link_file ----
mkdir -p "$tmp/src" "$tmp/home"
echo "kaynak" > "$tmp/src/a"
link_file "$tmp/src/a" "$tmp/home/.a" >/dev/null
if [ -L "$tmp/home/.a" ] && [ "$(readlink "$tmp/home/.a")" = "$tmp/src/a" ]; then r=0; else r=1; fi
check "$r" "link_file: temiz hedefe sembolik bag kurar"

out="$(link_file "$tmp/src/a" "$tmp/home/.a")"
check "$([[ "$out" == *"bagli:"* ]] && ! ls "$tmp"/home/.a.bak.* >/dev/null 2>&1; echo $?)" "link_file: ikinci calistirma yedek olusturmaz (idempotent)"

echo "eski icerik" > "$tmp/home/.b"
link_file "$tmp/src/a" "$tmp/home/.b" >/dev/null
bak="$(ls "$tmp"/home/.b.bak.* 2>/dev/null | head -n1 || true)"
if [ -L "$tmp/home/.b" ] && [ -n "$bak" ] && [ "$(cat "$bak")" = "eski icerik" ]; then r=0; else r=1; fi
check "$r" "link_file: var olan dosyayi silmez, .bak olarak yana tasir"

ln -s "$tmp/src/baska" "$tmp/home/.c"
link_file "$tmp/src/a" "$tmp/home/.c" >/dev/null
check "$([ "$(readlink "$tmp/home/.c")" = "$tmp/src/a" ] && ls "$tmp"/home/.c.bak.* >/dev/null 2>&1; echo $?)" "link_file: yanlis bagi duzeltir ve eskisini yedekler"

# ---- clone_pinned (yerel depo, ag gerekmez) ----
git init -q "$tmp/up"
git -C "$tmp/up" -c user.name=t -c user.email=t@t commit -q --allow-empty -m bir
sha1="$(git -C "$tmp/up" rev-parse HEAD)"
git -C "$tmp/up" -c user.name=t -c user.email=t@t commit -q --allow-empty -m iki
sha2="$(git -C "$tmp/up" rev-parse HEAD)"
clone_pinned "$tmp/up" "$tmp/plug" "$sha1" >/dev/null
check "$(eq "$(git -C "$tmp/plug" rev-parse HEAD)" "$sha1")" "clone_pinned: istenen commit'e sabitler"
out="$(clone_pinned "$tmp/up" "$tmp/plug" "$sha1")"
if [[ "$out" == *"mevcut:"* ]]; then r=0; else r=1; fi
check "$r" "clone_pinned: ayni commit ise dokunmaz"
clone_pinned "$tmp/up" "$tmp/plug" "$sha2" >/dev/null
check "$(eq "$(git -C "$tmp/plug" rev-parse HEAD)" "$sha2")" "clone_pinned: commit degisince gunceller"

# ---- .bashrc: ~/.bashrc.local yukleme (repo .bashrc'si sembolik bagla, gercek bash -i ile) ----
fakehome="$tmp/fh"; mkdir -p "$fakehome"
ln -s "$REPO/bash/.bashrc" "$fakehome/.bashrc"
got="$(HOME="$fakehome" bash -ic 'echo "LOCAL=${LOCAL_TEST:-yok}"' 2>/dev/null | grep -o 'LOCAL=.*' || true)"
check "$(eq "$got" "LOCAL=yok")" ".bashrc: .bashrc.local yokken hatasiz acilir"
echo 'export LOCAL_TEST=var' > "$fakehome/.bashrc.local"
got="$(HOME="$fakehome" bash -ic 'echo "LOCAL=${LOCAL_TEST:-yok}"' 2>/dev/null | grep -o 'LOCAL=.*' || true)"
check "$(eq "$got" "LOCAL=var")" ".bashrc: ~/.bashrc.local okunuyor"
got="$(HOME="$fakehome" bash -ic 'type -t tm tmw tmj | tr "\n" " "' 2>/dev/null | tail -n1)"
check "$(eq "$got" "function function function ")" ".bashrc: tm/tmw/tmj fonksiyonlari yuklu"

# ---- tamamlama: izole tmux sunucusu ----
export TMUX_TMPDIR="$tmp/tmux"; mkdir -p "$TMUX_TMPDIR"
unset TMUX
tmux new-session -d -s alpha
tmux new-window -d -t alpha:
tmux new-session -d -s beta

# .bashrc'deki tamamlama blogunu ayiklayip yukle (tum .bashrc interaktif korumali)
comp_src="$tmp/comp.bash"
sed -n '/^_tm_words() {/,/^complete -F _tmj_complete tmj/p' "$REPO/bash/.bashrc" > "$comp_src"
run_comp() { # run_comp <fonksiyon> <cword> <kelimeler...> -> COMPREPLY (bosluklu)
    local fn="$1" cword="$2"; shift 2
    # shellcheck disable=SC2016
    bash -c 'source "$1"; fn="$2"; COMP_CWORD="$3"; shift 3; COMP_WORDS=("$@"); COMPREPLY=(); "$fn"; echo "${COMPREPLY[*]}"' _ "$comp_src" "$fn" "$cword" "$@"
}
check "$(eq "$(run_comp _tm_complete 1 tm al)" "alpha")" "tamamlama: tm al -> alpha"
check "$(eq "$(run_comp _tm_complete 1 tm '')" "alpha beta")" "tamamlama: tm <Tab> tum session'lari verir"
check "$(eq "$(run_comp _tmw_complete 1 tmw alpha:)" "alpha:1 alpha:2")" "tamamlama: tmw alpha: -> alpha:1 alpha:2"
check "$(eq "$(run_comp _tmw_complete 2 tmw alpha:1 be)" "beta")" "tamamlama: tmw ikinci arguman session adi"
check "$(eq "$(run_comp _tmj_complete 2 tmj alpha:1 b)" "beta:1")" "tamamlama: tmj ikinci arguman pencere"
check "$(eq "$(run_comp _tmw_complete 3 tmw alpha:1 beta x)" "")" "tamamlama: fazla arguman icin oneri yok"

# bash-completion yuklu ve ":" ayri kelime sayiliyorsa (gercek terminal davranisi)
if [ -f /usr/share/bash-completion/bash_completion ]; then
    got="$(bash -c '
        source /usr/share/bash-completion/bash_completion
        source "$1"
        COMP_LINE="tmw alpha:"; COMP_POINT=${#COMP_LINE}
        COMP_WORDS=(tmw alpha :); COMP_CWORD=2; COMPREPLY=()
        _tmw_complete; echo "${COMPREPLY[*]}"' _ "$comp_src" 2>/dev/null)"
    check "$(eq "$got" "1 2")" "tamamlama: bash-completion ile 'alpha:' sonrasi 1 2 (onek kirpilir)"
else
    echo "SKIP bash-completion yuklu degil"
fi

# ---- gunluk kullanim yardimcilari: EDITOR, gecmis, bilet tamamlamasi, tp, tmuxt ----
okc() { local msg="$1"; shift; if "$@"; then echo "PASS $msg"; else echo "FAIL $msg"; failed=$((failed + 1)); fi; }
has() { grep -qF -- "$2" <<<"$1"; }
unset TMUX
fh2="$tmp/fh2"; mkdir -p "$fh2" "$tmp/bin" "$tmp/proj/alpha.proj" "$tmp/proj/beta"
ln -s "$REPO/bash/.bashrc" "$fh2/.bashrc"
rcrun() { HOME="$fh2" PATH="$tmp/bin:$PATH" bash -ic "$1" 2>/dev/null; } # gercek interaktif .bashrc ile

# git editoru
okc "git: core.editor nvim" test "$(git config --file "$REPO/git/.gitconfig" core.editor)" = "nvim"

# EDITOR: nvim varsa nvim olur; bilerek ayarlanmis baska editor ezilmez
if command -v nvim >/dev/null 2>&1; then
    okc "EDITOR bossa nvim olur" test "$(env -u EDITOR -u VISUAL HOME="$fh2" bash -ic 'echo "E=$EDITOR V=$VISUAL"' 2>/dev/null | grep -o 'E=.*')" = "E=nvim V=nvim"
    okc "EDITOR=vim ise nvim olur" test "$(EDITOR=vim VISUAL=vi HOME="$fh2" bash -ic 'echo "E=$EDITOR V=$VISUAL"' 2>/dev/null | grep -o 'E=.*')" = "E=nvim V=nvim"
    okc "bilerek ayarlanmis editor ezilmez" test "$(EDITOR=emacs VISUAL=emacs HOME="$fh2" bash -ic 'echo "E=$EDITOR"' 2>/dev/null | grep -o 'E=.*')" = "E=emacs"
else
    echo "SKIP EDITOR testleri (nvim kurulu degil)"
fi

# gecmis: PROMPT_COMMAND'da tek kez, .bashrc iki kez okunsa da
pc="$(rcrun 'source ~/.bashrc; source ~/.bashrc; echo "PC=$PROMPT_COMMAND"' | grep -o 'PC=.*')"
okc "gecmis: 'history -a' PROMPT_COMMAND'da tam bir kez" test "$(grep -o 'history -a' <<<"$pc" | wc -l)" -eq 1

# vimt / vimj $EDITOR kullanir
cat > "$tmp/bin/fakeeditor" <<EOS
#!/usr/bin/env bash
printf '%s\n' "\$*" > "$tmp/editor.args"
EOS
chmod +x "$tmp/bin/fakeeditor"
EDITOR="$tmp/bin/fakeeditor" HOME="$fh2" bash -ic 'vimt RTS-9; vimj RTS-9' >/dev/null 2>&1 || true
okc "vimj de \$EDITOR ile acar (notes.jira)" grep -q 'FixedIssues/RTS-9/notes.jira' "$tmp/editor.args"
okc "vimt klasoru olusturur" test -d "$fh2/Documents/FixedIssues/RTS-9"

# bilet klasoru tamamlamasi
mkdir -p "$fh2/Documents/FixedIssues/RTS-1" "$fh2/Documents/FixedIssues/RTS-22" "$fh2/Documents/FixedIssues/ABC-3"
sed -n '/^_ticket_complete() {/,/^}/p' "$REPO/bash/.bashrc" > "$tmp/tc.bash"
tcomp() { HOME="$fh2" bash -c 'source "$1"; COMP_CWORD="$2"; shift 2; COMP_WORDS=("$@"); COMPREPLY=(); _ticket_complete; echo "${COMPREPLY[*]}"' _ "$tmp/tc.bash" "$@"; }
okc "bilet tamamlama: cdt RTS<Tab> -> RTS-1 RTS-22 (sirali)" test "$(tcomp 1 cdt RTS | tr ' ' '\n' | sort | tr '\n' ' ')" = "RTS-1 RTS-22 RTS-9 "
okc "bilet tamamlama: ikinci arguman icin oneri yok" test -z "$(tcomp 2 cdt RTS-1 x)"

# tp ve tm: tmux'u kayit eden bir taklitle (gercek oturum acmadan) dogru komutlari uretiyor mu
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "${FZF_PICK:-}"\n[ -n "${FZF_PICK:-}" ]\n' > "$tmp/bin/fzf"; chmod +x "$tmp/bin/fzf"
stub='tmux() { printf "%s\n" "$*" >> "$LOG"; return 1; }'
LOG="$tmp/tp.log"; export LOG
: > "$LOG"; FZF_PICK=beta TP_ROOT="$tmp/proj" rcrun "$stub; tp" >/dev/null || true
okc "tp (tmux disinda): klasorde yeni session baslatir" grep -qxF "new -A -s beta -c $tmp/proj/beta" "$LOG"
: > "$LOG"; TMUX=x FZF_PICK=beta TP_ROOT="$tmp/proj" rcrun "$stub; tp" >/dev/null || true
okc "tp (tmux icinde): olusturur ve gecer" bash -c 'grep -qxF "new -d -s beta -c '"$tmp"'/proj/beta" "$1" && grep -qxF "switch-client -t =beta" "$1"' _ "$LOG"
: > "$LOG"; FZF_PICK=alpha.proj TP_ROOT="$tmp/proj" rcrun "$stub; tp" >/dev/null || true
okc "tp: '.' iceren klasor adi '_' olur (tmux yasagi)" grep -qxF "new -A -s alpha_proj -c $tmp/proj/alpha.proj" "$LOG"
: > "$LOG"; FZF_PICK="" TP_ROOT="$tmp/proj" rcrun "$stub; tp" >/dev/null || true
okc "tp: secim iptal edilirse tmux'a hic dokunulmaz" test ! -s "$LOG"
okc "tp: olmayan TP_ROOT hata verir" test "$(TP_ROOT="$tmp/yok" rcrun 'tp >/dev/null 2>&1; echo "rc=$?"' | grep -o 'rc=.*')" = "rc=1"
: > "$LOG"; rcrun "$stub; tm foo" >/dev/null || true
okc "tm: tmux disinda new -A ile baglanir" grep -qxF "new -A -s foo" "$LOG"

# tmuxt: seri port otomatik bulunur, arayuz ve IP ayarlanabilir
mkdir -p "$tmp/serial"; : > "$tmp/serial/usb-A"
: > "$LOG"; TMUXT_SERIAL_DIR="$tmp/serial" TMUXT_ETH=eth9 rcrun "$stub; tmuxt RTS-5" >/dev/null || true
tl="$(cat "$LOG")"
okc "tmuxt: seri port by-id dizininden bulunur" has "$tl" "$tmp/serial/usb-A"
okc "tmuxt: RTS biletinde IP 192.168.111.200, arayuz TMUXT_ETH" has "$tl" "ifconfig eth9 192.168.111.200"
okc "tmuxt: bilet notlari vimt ile acilir" has "$tl" "vimt RTS-5"
: > "$LOG"; TMUXT_SERIAL_DIR="$tmp/serial" rcrun "$stub; tmuxt ABC-1" >/dev/null || true
okc "tmuxt: diger biletlerde IP 192.168.2.200, arayuz eth0" has "$(cat "$LOG")" "ifconfig eth0 192.168.2.200"
: > "$LOG"; TMUXT_SERIAL_DIR="$tmp/bos" rcrun "$stub; tmuxt ABC-1" >/dev/null || true
okc "tmuxt: aygit yoksa /dev/ttyUSB0'a duser" has "$(cat "$LOG")" "/dev/ttyUSB0"
: > "$LOG"; TMUXT_SERIAL=/dev/ttyACM7 TMUXT_SERIAL_DIR="$tmp/serial" rcrun "$stub; tmuxt ABC-1" >/dev/null || true
okc "tmuxt: TMUXT_SERIAL otomatik bulmayi gecersiz kilar" has "$(cat "$LOG")" "/dev/ttyACM7"

# ---- yardim: docs/*.md terminalde ----
expected_topics="$(cd "$REPO/docs" && for f in *.md; do [ "$f" = INDEX.md ] || echo "${f%.md}"; done | sort | tr '\n' ' ')"
okc "yardim -l: konular docs sayfalariyla ayni (INDEX haric)" test "$(rcrun 'yardim -l' | grep -E '^[a-z-]+$' | sort | tr '\n' ' ')" = "$expected_topics"
okc "yardim: konu verilmezse ozet karti" has "$(rcrun 'yardim')" "ozet karti"
okc "yardim kabuk: tmw anlatilmis" has "$(rcrun 'yardim kabuk')" "tmw"
okc "yardim bilinmeyen konuda hata verir" test "$(rcrun 'yardim yok-boyle-bir-konu >/dev/null 2>&1; echo "rc=$?"' | grep -o 'rc=.*')" = "rc=1"
okc "yardim bilinmeyen konuda konulari soyler" has "$(HOME="$fh2" bash -ic 'yardim yok 2>&1' 2>/dev/null)" "Konular:"
okc "yardim ara: kelimeyi docs icinde bulur" has "$(rcrun 'yardim ara tmuxp')" "araclar.md"
okc "yardim ara: kelime verilmezse hata" test "$(rcrun 'yardim ara >/dev/null 2>&1; echo "rc=$?"' | grep -o 'rc=.*')" = "rc=1"
sed -n '/^_yardim_complete() {/,/^}/p' "$REPO/bash/.bashrc" > "$tmp/yc.bash"
okc "yardim Tab: 'ka' -> kabuk" test "$(HOME="$fh2" bash -ic 'source "$1"; COMP_WORDS=(yardim ka); COMP_CWORD=1; COMPREPLY=(); _yardim_complete; echo "R=${COMPREPLY[*]}"' _ "$tmp/yc.bash" 2>/dev/null | grep -o 'R=.*')" = "R=kabuk"

# ---- istege bagli araclar: kuruluysa etkinlesir (PATH ~/.bashrc.local'dan gelir), yoksa sessiz ----
mkdir -p "$fh2/.local/bin"
printf '#!/bin/sh\n[ "$1" = init ] && echo "export ZOXIDE_STUB=1"\n' > "$fh2/.local/bin/zoxide"
printf '#!/bin/sh\n[ "$1" = hook ] && echo "export DIRENV_STUB=1"\n' > "$fh2/.local/bin/direnv"
for t in fd bat eza; do printf '#!/bin/sh\n' > "$fh2/.local/bin/$t"; done
printf '#!/bin/sh\n[ "$1" = activate ] && echo "export MISE_STUB=1"\n' > "$fh2/.local/bin/mise"
printf '#!/bin/sh\n[ "$1" = init ] && echo "export ATUIN_STUB=1"\n' > "$fh2/.local/bin/atuin"
printf '#!/bin/sh\n[ "$1" = init ] && echo "export STARSHIP_STUB=1"\n' > "$fh2/.local/bin/starship"
mkdir -p "$fh2/.cargo/bin"; printf '#!/bin/sh\n' > "$fh2/.cargo/bin/rg-stub"; chmod +x "$fh2/.cargo/bin/rg-stub"
chmod +x "$fh2/.local/bin"/*
echo 'export PATH="$HOME/.local/bin:$PATH"' > "$fh2/.bashrc.local"
integ="$(HOME="$fh2" bash -ic 'echo "Z=${ZOXIDE_STUB:-} D=${DIRENV_STUB:-} F=${FZF_DEFAULT_COMMAND:-} B=${FZF_CTRL_T_OPTS:-} L=$(alias lt 2>/dev/null) M=${MISE_STUB:-} A=${ATUIN_STUB:-} S=${STARSHIP_STUB:-} P=${bash_preexec_imported:-} C=$(command -v rg-stub)"' 2>/dev/null | grep -o 'Z=.*')"
okc "zoxide kuruluysa baslatilir (PATH .bashrc.local'dan)" has "$integ" "Z=1"
okc "direnv kuruluysa baglanir" has "$integ" "D=1"
okc "fd varsa fzf dosya listesi fd ile" has "$integ" "F=fd --type f"
okc "bat varsa Ctrl-T onizlemesi bat ile" has "$integ" "bat --color=always"
okc "eza varsa lt takma adi" has "$integ" "eza --tree"
okc "mise kuruluysa etkinlesir" has "$integ" "M=1"
okc "atuin kuruluysa baslatilir" has "$integ" "A=1"
okc "atuin icin bash-preexec yuklenir (yoksa komut kaydedilmez)" has "$integ" "P=defined"
okc "starship kuruluysa baslatilir" has "$integ" "S=1"
# atuin oturumu tmux session'ina baglanir: ayni session'da pane'ler ortak, farkli session'lar ayri ATUIN_SESSION alir
if command -v tmux >/dev/null 2>&1; then
    sock="shelltest-$$"
    atuin_probe='bash -ic "echo AS=\$ATUIN_SESSION" 2>/dev/null | grep -o "AS=.*" > '
    tmux -L "$sock" -f /dev/null new-session -d -s one "HOME=$fh2 $atuin_probe $tmp/as1; sleep 5"
    tmux -L "$sock" new-session -d -s two "HOME=$fh2 $atuin_probe $tmp/as2; sleep 5"
    tmux -L "$sock" new-window -t one "HOME=$fh2 $atuin_probe $tmp/as1b; sleep 5"
    sleep 1.5
    tmux -L "$sock" kill-server 2>/dev/null
    okc "atuin: tmux session basina ATUIN_SESSION dolu" test "$(cat "$tmp/as1" 2>/dev/null)" != "AS=" -a -s "$tmp/as1"
    okc "atuin: ayni tmux session'inda pencereler ayni ATUIN_SESSION'u paylasir" test "$(cat "$tmp/as1" 2>/dev/null)" = "$(cat "$tmp/as1b" 2>/dev/null)"
    okc "atuin: farkli tmux session'lari farkli ATUIN_SESSION alir" test "$(cat "$tmp/as1" 2>/dev/null)" != "$(cat "$tmp/as2" 2>/dev/null)"
fi
okc "$HOME/.cargo/bin varsa PATH'e girer" has "$integ" ".cargo/bin/rg-stub"
printf '#!/bin/sh\nprintf "AGY=%%s COMPACT=%%s\\n" "$*" "${AGY_CLI_AUTO_COMPACT_OVERRIDE:-}"\n' > "$fh2/.local/bin/agy"; chmod +x "$fh2/.local/bin/agy"
printf '#!/bin/sh\nprintf "CLAUDE=%%s\\n" "$*"\n' > "$fh2/.local/bin/claude"; chmod +x "$fh2/.local/bin/claude"
rm -f "$fh2/.bashrc.local"
agy_out="$(HOME="$fh2" bash -ic 'agy-danger -c; agy-rc -p hi; agy-danger-rc --continue' 2>/dev/null | grep -E '^AGY=' | tr '\n' '|')"
okc "agy-danger --dangerously-skip-permissions ve 200000 auto-compact iletir (+ ~/.local/bin PATH)" has "$agy_out" "AGY=--dangerously-skip-permissions -c COMPACT=200000|"
okc "agy-rc --remote-control iletir" has "$agy_out" "AGY=--remote-control -p hi COMPACT=200000|"
okc "agy-danger-rc her iki bayragi iletir" has "$agy_out" "AGY=--dangerously-skip-permissions --remote-control --continue COMPACT=200000|"
claude_out="$(HOME="$fh2" bash -ic 'claude-danger -c; claude-rc -p hi; claude-danger-rc --continue' 2>/dev/null | grep -E '^CLAUDE=' | tr '\n' '|')"
okc "claude-danger --dangerously-skip-permissions iletir" has "$claude_out" "CLAUDE=--dangerously-skip-permissions -c|"
okc "claude-rc --rc iletir" has "$claude_out" "CLAUDE=--rc -p hi|"
okc "claude-danger-rc her iki bayragi iletir" has "$claude_out" "CLAUDE=--dangerously-skip-permissions --rc --continue|"
rm -rf "$fh2/.local" "$fh2/.cargo"

# araclar hic yokken .bashrc hatasiz acilir (sistemde bunlar kuruluysa test anlamsiz: atla)
fh3="$tmp/fh3"; mkdir -p "$fh3"; ln -s "$REPO/bash/.bashrc" "$fh3/.bashrc"
if PATH=/usr/bin:/bin bash -c 'command -v zoxide direnv fd bat eza mise atuin starship >/dev/null 2>&1'; then
    echo "SKIP arac-yok testi (sistem yollarinda zoxide/direnv/fd/bat/eza/mise/atuin/starship var)"
else
    err="$(HOME="$fh3" PATH=/usr/bin:/bin bash -ic 'true' 2>&1 >/dev/null | grep -iE 'not found|No such file|command' || true)"
    okc "araclar yokken .bashrc sessiz acilir${err:+ ($err)}" test -z "$err"
fi

echo
if [ "$failed" -eq 0 ]; then echo "TUMU GECTI"; else echo "$failed KONTROL BASARISIZ"; exit 1; fi
