#!/usr/bin/env bash
# tmux durum cubugu testi: iki satirli status, alt satir ~/.claude/tmux-statusline.sh'i cagirir ve
# ciktisi gercek bir istemci ekraninda gorunur. Gecici HOME + gecici tmux soketi; ag gerekmez.
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
cleanup() {
    tmux -L cwstatus kill-server 2>/dev/null || true
    rm -rf -- "${tmp:?}" 2>/dev/null || true
}
trap cleanup EXIT

failed=0
ok() { local msg="$1"; shift; if "$@"; then echo "PASS $msg"; else echo "FAIL $msg"; failed=$((failed + 1)); fi; }
has() { grep -qF -- "$2" <<<"$1"; }

export HOME="$tmp/home" TMUX_TMPDIR="$tmp/sock"
mkdir -p "$HOME/.claude" "$TMUX_TMPDIR" "$tmp/work"
unset TMUX
conf="$REPO/tmux/.tmux.conf"

# Sahte cubuk: gercek statusline.sh'e bagimli olmadan kablolamayi olcer.
cat >"$HOME/.claude/tmux-statusline.sh" <<'STUB'
#!/bin/bash
printf 'STATUS-MARKER %s SESSION=%s\n' "$1" "$2"
STUB
chmod +x "$HOME/.claude/tmux-statusline.sh"

# 1) Ayarlar yukleniyor mu: iki satirli status ve alt satirin komutu.
tmux -L cwstatus -f "$conf" new-session -d -s t -c "$tmp/work"
ok "status iki satir" test "$(tmux -L cwstatus show -g status | awk '{print $2}')" = 2
fmt="$(tmux -L cwstatus show -g 'status-format[1]')"
ok "alt satir tmux-statusline.sh'i cagirir" has "$fmt" 'tmux-statusline.sh'
ok "alt satir pane dizinini gecirir" has "$fmt" 'pane_current_path'
ok "alt satir pane oturumunu gecirir" has "$fmt" '@cw_session'
ok "terminal basligi tmux session adini gosterir" test "$(tmux -L cwstatus show -g set-titles | awk '{print $2}')" = on
ok "baslik: session adi + host" has "$(tmux -L cwstatus show -g set-titles-string)" '#S'
ok "status-interval ayarli" test "$(tmux -L cwstatus show -g status-interval | awk '{print $2}')" = 10

# 2) Gercek render: istemci ekraninda alt satirda sahte cubugun ciktisi gorunuyor, pane oturumu da geciyor.
tmux -L cwstatus set-option -p -t "$(tmux -L cwstatus list-panes -t t -F '#{pane_id}' | head -n1)" @cw_session RENDER-SID
log="$tmp/attach.log"
(timeout 10 script -q -c "stty cols 180 rows 40; tmux -L cwstatus attach -t t" "$log" >/dev/null 2>&1 &)
sleep 5
tmux -L cwstatus detach-client -s t 2>/dev/null || true
sleep 1
ok "render: alt satirda cubuk ciktisi var" grep -aq 'STATUS-MARKER' "$log"
ok "render: pane oturumu ikinci arguman olarak gidiyor" grep -aq 'SESSION=RENDER-SID' "$log"

tmux -L cwstatus kill-server 2>/dev/null || true

# 3) Script yoksa conf yine yuklenir (alt satir bos kalir), hata vermez.
rm -f "$HOME/.claude/tmux-statusline.sh"
out="$(tmux -L cwstatus -f "$conf" start-server \; show -g status 2>&1 || true)"
ok "script yokken conf hatasiz yuklenir" has "$out" "status 2"
tmux -L cwstatus kill-server 2>/dev/null || true

if [ "$failed" -gt 0 ]; then
    echo "tmux durum cubugu testi: $failed hata"
    exit 1
fi
echo "tmux durum cubugu testi: tumu gecti"
