# ~/.bashrc: executed by bash(1) for non-login shells.
# see /usr/share/doc/bash/examples/startup-files (in the package bash-doc)
# for examples
# set -o vi

# If not running interactively, don't do anything
case $- in
    *i*) ;;
      *) return;;
esac

# don't put duplicate lines or lines starting with space in the history.
# See bash(1) for more options
HISTCONTROL=ignoreboth

# append to the history file, don't overwrite it
shopt -s histappend

# for setting history length see HISTSIZE and HISTFILESIZE in bash(1)
HISTSIZE=
HISTFILESIZE=
HISTTIMEFORMAT="%d/%m/%y %T  "
# Her komuttan sonra gecmisi dosyaya ekle: tmux pane'leri arasinda Ctrl-r gecmisi paylasilir.
# (.bashrc iki kez okunursa tekrar eklenmez.)
case "${PROMPT_COMMAND:-}" in
    *"history -a"*) ;;
    *) PROMPT_COMMAND="history -a${PROMPT_COMMAND:+; $PROMPT_COMMAND}" ;;
esac

# Varsayilan editor: nvim varsa o (git commit, crontab -e, vimt/vimj ...). Baska bir editor bilerek
# ayarlanmissa (bos / vi / vim disinda bir deger) ezilmez.
if command -v nvim >/dev/null 2>&1; then
    case "${EDITOR:-}" in ''|vi|vim) export EDITOR=nvim ;; esac
    case "${VISUAL:-}" in ''|vi|vim) export VISUAL=nvim ;; esac
fi

# check the window size after each command and, if necessary,
# update the values of LINES and COLUMNS.
shopt -s checkwinsize

# If set, the pattern "**" used in a pathname expansion context will
# match all files and zero or more directories and subdirectories.
#shopt -s globstar

# make less more friendly for non-text input files, see lesspipe(1)
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"

# set variable identifying the chroot you work in (used in the prompt below)
if [ -z "${debian_chroot:-}" ] && [ -r /etc/debian_chroot ]; then
    debian_chroot=$(cat /etc/debian_chroot)
fi

# set a fancy prompt (non-color, unless we know we "want" color)
case "$TERM" in
    xterm-color|*-256color) color_prompt=yes;;
esac

# uncomment for a colored prompt, if the terminal has the capability; turned
# off by default to not distract the user: the focus in a terminal window
# should be on the output of commands, not on the prompt
#force_color_prompt=yes

if [ -n "$force_color_prompt" ]; then
    if [ -x /usr/bin/tput ] && tput setaf 1 >&/dev/null; then
	# We have color support; assume it's compliant with Ecma-48
	# (ISO/IEC-6429). (Lack of such support is extremely rare, and such
	# a case would tend to support setf rather than setaf.)
	color_prompt=yes
    else
	color_prompt=
    fi
fi

if [ "$color_prompt" = yes ]; then
	PS1='${debian_chroot:+($debian_chroot)}\[\033[01;34m\]\W \[\033[01;36m\]'$'\u2192 '' \[\033[00m\]'
else
    PS1='${debian_chroot:+($debian_chroot)}\u@\h:\w\$ '
fi
unset color_prompt force_color_prompt

# If this is an xterm set the title to user@host:dir
case "$TERM" in
xterm*|rxvt*)
    PS1="\[\e]0;${debian_chroot:+($debian_chroot)}\u@\h: \w\a\]$PS1"
    ;;
*)
    ;;
esac

# enable color support of ls and also add handy aliases
if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
    alias ls='ls --color=auto'
    #alias dir='dir --color=auto'
    #alias vdir='vdir --color=auto'

    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
fi

# colored GCC warnings and errors
#export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

# some more ls aliases
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'

# Add an "alert" alias for long running commands.  Use like so:
#   sleep 10; alert
alias alert='notify-send --urgency=low -i "$([ $? = 0 ] && echo terminal || echo error)" "$(history|tail -n1|sed -e '\''s/^\s*[0-9]\+\s*//;s/[;&|]\s*alert$//'\'')"'

# Alias definitions.
# You may want to put all your additions into a separate file like
# ~/.bash_aliases, instead of adding them here directly.
# See /usr/share/doc/bash-doc/examples in the bash-doc package.

if [ -f ~/.bash_aliases ]; then
    # shellcheck source=/dev/null
    . ~/.bash_aliases
fi

# enable programmable completion features (you don't need to enable
# this, if it's already enabled in /etc/bash.bashrc and /etc/profile
# sources /etc/bash.bashrc).
if ! shopt -oq posix; then
  if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  elif [ -f /etc/bash_completion ]; then
    . /etc/bash_completion
  fi
fi

# shellcheck source=/dev/null
[ -f ~/.fzf.bash ] && source ~/.fzf.bash

# cd-ticket-dir
# help: cdt <ticket> -- cd into ~/Documents/FixedIssues/<ticket> (created if missing)
cdt() {
    if [ $# -ne 1 ]; then
	echo "Usage: ${FUNCNAME[0]} <ticket-name>"
	return 1
    fi
    mkdir -p ~/Documents/FixedIssues/"$1"
    cd ~/Documents/FixedIssues/"$1" || return
}
# vim-ticket
# help: vimt <ticket> -- Open notes.md of the ticket in $EDITOR
vimt() {
    if [ $# -ne 1 ]; then
	echo "Usage: ${FUNCNAME[0]} <ticket-name>"
	return 1
    fi
    mkdir -p ~/Documents/FixedIssues/"$1"
    "${EDITOR:-vim}" ~/Documents/FixedIssues/"$1"/notes.md
}

# vim-jira
# help: vimj <ticket> -- Open notes.jira of the ticket in $EDITOR
vimj() {
    if [ $# -ne 1 ]; then
	echo "Usage: ${FUNCNAME[0]} <ticket-name>"
	return 1
    fi
    mkdir -p ~/Documents/FixedIssues/"$1"
    "${EDITOR:-vim}" ~/Documents/FixedIssues/"$1"/notes.jira
}

# --- tmux-ticket: bilet icin tek komutla calisma ortami ---
# Ayarlar (makineye gore ~/.bashrc.local'da degistirilir):
#   TMUXT_SERIAL  seri port (varsayilan: /dev/serial/by-id altindaki ilk aygit, yoksa /dev/ttyUSB0)
#   TMUXT_ETH     ag arayuzu (varsayilan: eth0)
# /dev/serial/by-id adi aygit yeniden baslayinca ttyUSB0 -> ttyUSB1 kaysa da degismez.
# help-env: TMUXT_SERIAL -- Serial port tmuxt uses (default: first device in /dev/serial/by-id, else /dev/ttyUSB0)
# help-env: TMUXT_ETH -- Network interface tmuxt configures (default: eth0)
_tmuxt_serial() {
    if [ -n "${TMUXT_SERIAL:-}" ]; then printf '%s\n' "$TMUXT_SERIAL"; return; fi
    local first
    first="$(find "${TMUXT_SERIAL_DIR:-/dev/serial/by-id}" -mindepth 1 -maxdepth 1 2>/dev/null | sort | head -n1)"
    printf '%s\n' "${first:-/dev/ttyUSB0}"
}
# tio kuruluysa (cihaz yeniden baslayinca otomatik yeniden baglanir) onu, yoksa minicom'u kullan
_tmuxt_console() {
    if command -v tio >/dev/null 2>&1; then echo "sudo tio $1"; else echo "sudo minicom -w -D $1 -c on"; fi
}
# help: tmuxt <ticket> -- tmux workspace for a ticket: serial console, notes and network setup
tmuxt() {
    if [ $# -ne 1 ]; then
        echo "Usage: ${FUNCNAME[0]} <ticket-name>"
        return 1
    fi
    local ticket="$1" ip_byte=2 eth="${TMUXT_ETH:-eth0}" port
    [ "${ticket:0:3}" = "RTS" ] && ip_byte=111
    port="$(_tmuxt_serial)"
    tmux a -t "$ticket" || tmux new -s "$ticket" \; \
        send-keys "$(_tmuxt_console "$port")" C-m \; \
        split-window -v -p 40 \; \
        send-keys "vimt $ticket" C-m \; \
        split-window -h -p 30 \; \
        send-keys "sudo ifconfig $eth 192.168.$ip_byte.200" C-m
}

# tmux: session'a baglan ya da olustur. tmux icindeyse ic ice acmaz, switch-client ile gecer.
# _tm_open <isim> [dizin]: yeni session ise dizinde baslar.
_tm_open() {
    local name="$1" dir="${2:-}" args=()
    [ -n "$dir" ] && args=(-c "$dir")
    if [ -n "$TMUX" ]; then
        tmux has-session -t "=$name" 2>/dev/null || tmux new -d -s "$name" "${args[@]}"
        tmux switch-client -t "=$name"
    else
        tmux new -A -s "$name" "${args[@]}"
    fi
}
# Kullanim: tm [isim]  (varsayilan: main)
# help: tm [name] -- Attach to or create a tmux session (switches when already inside tmux)
tm() { _tm_open "${1:-main}"; }

# tp [filtre]: TP_ROOT (varsayilan $HOME) altindaki klasorlerden birini sectir, o isimle tmux session'i ac.
# Session adi klasor adidir ("." ve ":" tmux'ta yasak oldugu icin "_" olur). Tek eslesme varsa sormadan acar.
# help-env: TP_ROOT -- Directory whose subdirectories tp lists (default: $HOME)
# help: tp [filter] -- Pick a project directory with fzf and open a tmux session named after it
tp() {
    local root="${TP_ROOT:-$HOME}" list pick
    [ -d "$root" ] || { echo "tp: $root yok (TP_ROOT ayarla)" >&2; return 1; }
    list="$(find "$root" -mindepth 1 -maxdepth 1 -type d -not -name '.*' -printf '%f\n' | sort)"
    [ -n "$list" ] || { echo "tp: $root icinde klasor yok" >&2; return 1; }
    if command -v fzf >/dev/null 2>&1; then
        pick="$(printf '%s\n' "$list" | fzf --prompt='proje> ' --height=40% --reverse --query="${1:-}" --select-1)" || return 0
    else
        # shellcheck disable=SC2086  # klasor adlarinda bosluk yok varsayimi (select icin kelime listesi)
        select pick in $list; do break; done
    fi
    [ -n "$pick" ] || return 0
    _tm_open "${pick//[.:]/_}" "$root/$pick"
}

# tmux: baska session'daki pencereyi tasi. Kullanim: tmw kaynak [hedef]
#   kaynak: session:pencere (ornek main:2)   hedef: session: (varsayilan: simdiki session)
# help: tmw <session:window> [session] -- Move a window from another session into this one
tmw() {
    [ -n "$1" ] || { echo "kullanim: tmw session:pencere [hedef_session]" >&2; return 1; }
    local dst="${2:-$(tmux display-message -p '#S')}"
    tmux move-window -s "$1" -t "${dst%:}:"
}

# tmux: baska session'daki pencereyi simdiki pencereye pane olarak birlestir.
# Kullanim: tmj [kaynak] [hedef]   kaynak/hedef: session:pencere (hedef varsayilan: simdiki pencere)
#   Parametresiz: tum session/pencereler arasindan sectirir (fzf varsa fzf, yoksa numarali menu).
# help: tmj [session:window] [target] -- Join a window into the current window as a pane (menu when no argument)
tmj() {
    local src="$1" cur
    cur="$(tmux display-message -p '#S:#I')" || return 1
    if [ -z "$src" ]; then
        local list
        list="$(tmux list-windows -a -F '#{session_name}:#{window_index}  #{window_name}  [#{window_panes} pane]  #{pane_current_command}' \
                | awk -v cur="$cur" '$1 != cur')"
        [ -n "$list" ] || { echo "tmj: baska pencere yok" >&2; return 1; }
        if command -v fzf >/dev/null 2>&1; then
            src="$(printf '%s\n' "$list" | fzf --prompt='pencere> ' --height=40% --reverse | awk '{print $1}')"
        else
            local line
            select line in $(printf '%s\n' "$list" | awk '{print $1}'); do src="$line"; break; done
        fi
        [ -n "$src" ] || return 1
    fi
    tmux join-pane -s "$src" -t "${2:-$cur}"
}

# --- cdt / vimt / vimj / tmuxt icin bilet klasoru tamamlamasi ---
_ticket_complete() {
    [ "$COMP_CWORD" -eq 1 ] || return 0
    mapfile -t COMPREPLY < <(compgen -W "$(find "$HOME/Documents/FixedIssues" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null)" -- "${COMP_WORDS[COMP_CWORD]}")
}
complete -F _ticket_complete cdt vimt vimj tmuxt

# --- tm / tmw / tmj icin Tab tamamlamasi ---
# "main:2" icindeki ":" COMP_WORDBREAKS'te oldugu icin bash gercek terminalde onu uc kelimeye boler
# (COMP_CWORD sismis olur). bash-completion varsa mantiksal kelime/indeks ondan alinir; yoksa duz COMP_WORDS.
# Cagiran fonksiyon `local cur cword` tanimlar; asagidaki yardimcilar dinamik kapsamla onlari doldurur.
_tm_words() {
    if declare -F _get_comp_words_by_ref >/dev/null; then
        _get_comp_words_by_ref -n : cur cword
    else
        cur="${COMP_WORDS[COMP_CWORD]}"
        cword="$COMP_CWORD"
    fi
}
_tm_reply() { # $1: aday listesi
    mapfile -t COMPREPLY < <(compgen -W "$1" -- "$cur")
    declare -F __ltrim_colon_completions >/dev/null && __ltrim_colon_completions "$cur"
    return 0
}
_tm_sessions() { tmux list-sessions -F '#S' 2>/dev/null; }
_tm_windows()  { tmux list-windows -a -F '#S:#I' 2>/dev/null; }
_tm_complete() {
    local cur cword; _tm_words
    [ "$cword" -eq 1 ] && _tm_reply "$(_tm_sessions)"
    return 0
}
_tmw_complete() {
    local cur cword; _tm_words
    case "$cword" in
        1) _tm_reply "$(_tm_windows)" ;;
        2) _tm_reply "$(_tm_sessions)" ;;
    esac
    return 0
}
_tmj_complete() {
    local cur cword; _tm_words
    [ "$cword" -le 2 ] && _tm_reply "$(_tm_windows)"
    return 0
}
complete -F _tm_complete tm
complete -F _tmw_complete tmw
complete -F _tmj_complete tmj

# Makineye ozel ayarlar (PATH, nvm, bun, takma adlar, kayit defteri adresleri, sirlar).
# Bu dosya repo'ya GIRMEZ; her makinede kendi ~/.bashrc.local'i olur.
# shellcheck source=/dev/null
[ -f ~/.bashrc.local ] && source ~/.bashrc.local

# --- Istege bagli gelistirici araclari: KURULUYSA etkinlesir, yoksa sessizce atlanir ---
# Kurulum: tools/install-tools.sh. Ne ise yaradiklari: `yardim araclar`.
# Bu blok ~/.bashrc.local'dan SONRA gelir: ~/.local/bin PATH'e orada eklenir (fd/bat baglari orada).
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) [ -d "$HOME/.local/bin" ] && PATH="$HOME/.local/bin:$PATH" ;; esac
case ":$PATH:" in *":$HOME/.cargo/bin:"*) ;; *) [ -d "$HOME/.cargo/bin" ] && PATH="$HOME/.cargo/bin:$PATH" ;; esac   # cargo install ile kurulanlar
export PATH
if command -v zoxide >/dev/null 2>&1; then eval "$(zoxide init bash)"; fi   # z <klasor>, zi
if command -v mise >/dev/null 2>&1; then eval "$(mise activate bash)"; fi   # dil surumleri (node, python ...)
# atuin bash'ta komut kaydi icin bash-preexec ister (yoksa hicbir komut kaydedilmez, oturum gecmisi bos kalir):
# depodaki kopya (bash/bash-preexec.sh, v0.6.0) atuin init'ten ONCE yuklenir
if command -v atuin >/dev/null 2>&1; then
    # shellcheck source=bash/bash-preexec.sh
    [ -n "${bash_preexec_imported:-}" ] || source "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/bash-preexec.sh"
    eval "$(atuin init bash)"    # Ctrl-r: dizin/cikis kodu ile gecmis arama
    # Atuin "session" filtresi tmux session'ina baglansin: ayni tmux session'indaki tum pane/pencereler ayni
    # ATUIN_SESSION'u paylasir, baska tmux session'i ayri gecmis gorur. tmux disinda atuin'in kabuk basina
    # uuid'si kalir. init'ten SONRA atanir (init kendi uuid'sini yazar); deger session_id+olusma zamanindan turer.
    if [ -n "${TMUX:-}" ] && command -v md5sum >/dev/null 2>&1; then
        _atuin_tmux_key="$(tmux display-message -p ${TMUX_PANE:+-t "$TMUX_PANE"} '#{socket_path}:#{session_id}:#{session_created}' 2>/dev/null)"
        [ -z "$_atuin_tmux_key" ] || ATUIN_SESSION="$(printf '%s' "$_atuin_tmux_key" | md5sum | cut -c1-32)"
        export ATUIN_SESSION
        unset _atuin_tmux_key
    fi
fi
if command -v starship >/dev/null 2>&1; then eval "$(starship init bash)"; fi   # prompt (en sonda: PROMPT_COMMAND'i sarar)
if command -v direnv >/dev/null 2>&1; then eval "$(direnv hook bash)"; fi   # klasore girince .envrc yukler
if command -v fd >/dev/null 2>&1; then                                       # fzf dosya listesi: hizli, .gitignore'a uyar
    export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi
if command -v bat >/dev/null 2>&1; then                                      # Ctrl-T dosya secerken renkli onizleme
    export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
fi
if command -v eza >/dev/null 2>&1; then alias lt='eza --tree --level=2'; fi  # ls agaci (2 seviye)

# Antigravity CLI (agy): 200K token dolunca otomatik /compact calissin (~/.bashrc.local ezebilir)
# help-env: AGY_CLI_AUTO_COMPACT_OVERRIDE -- Auto-compact token threshold for Antigravity CLI (default: 200000)
export AGY_CLI_AUTO_COMPACT_OVERRIDE="${AGY_CLI_AUTO_COMPACT_OVERRIDE:-200000}"
# help: agy-danger [args...] -- Run Antigravity CLI with all permission prompts auto-approved (--dangerously-skip-permissions)
alias agy-danger='agy --dangerously-skip-permissions'
# help: agy-rc [args...] -- Run Antigravity CLI with remote control enabled (--remote-control)
alias agy-rc='agy --remote-control'
# help: agy-danger-rc [args...] -- Run Antigravity CLI with permissions auto-approved and remote control enabled
alias agy-danger-rc='agy --dangerously-skip-permissions --remote-control'

# help: claude-danger [args...] -- Run Claude Code with all permission prompts auto-approved (--dangerously-skip-permissions)
alias claude-danger='claude --dangerously-skip-permissions'
# help: claude-rc [args...] -- Run Claude Code with remote control enabled (--rc)
alias claude-rc='claude --rc'
# help: claude-danger-rc [args...] -- Run Claude Code with permissions auto-approved and remote control enabled
alias claude-danger-rc='claude --dangerously-skip-permissions --rc'
# help: claude-mix-danger [args...] -- Run claude-mix with all permission prompts auto-approved (--dangerously-skip-permissions)
alias claude-mix-danger='claude-mix --dangerously-skip-permissions'
# help: claude-mix-danger-rc [args...] -- Run claude-mix with permissions auto-approved and remote control enabled
alias claude-mix-danger-rc='claude-mix --dangerously-skip-permissions --rc'

# --- yardim: bu reponun dokumanlari (docs/*.md) terminalde ---
# .bashrc repo'ya sembolik bagliysa dokumanlar bulunur (install.sh boyle kurar).
_LC_DIR="$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/.." 2>/dev/null && pwd)"
# Kullanim: yardim [konu] | yardim -l (konular) | yardim ara <kelime>   (varsayilan konu: ozet)
# help: yardim [topic] -- Page the Turkish docs of this repo (yardim -l lists topics, yardim ara <word> greps them)
yardim() {
    local docs="$_LC_DIR/docs" topic="${1:-ozet}" f
    if [ ! -d "$docs" ]; then echo "yardim: $docs yok (.bashrc repo'ya sembolik bagli degil)" >&2; return 1; fi
    case "$topic" in
        -l|--list|liste)
            for f in "$docs"/*.md; do f="${f##*/}"; [ "$f" = INDEX.md ] || echo "${f%.md}"; done
            return 0 ;;
        ara)
            shift
            [ $# -gt 0 ] || { echo "kullanim: yardim ara <kelime>" >&2; return 1; }
            grep -rniF --color=auto -- "$*" "$docs"
            return 0 ;;
    esac
    f="$docs/$topic.md"
    if [ ! -f "$f" ]; then echo "yardim: bilinmeyen konu '$topic'. Konular: $(yardim -l | tr '\n' ' ')" >&2; return 1; fi
    if command -v bat >/dev/null 2>&1; then bat --style=plain --paging=auto -l md -- "$f"; else "${PAGER:-less}" -R -- "$f"; fi
}
_yardim_complete() {
    [ "$COMP_CWORD" -eq 1 ] || return 0
    mapfile -t COMPREPLY < <(compgen -W "$(yardim -l 2>/dev/null) ara" -- "${COMP_WORDS[COMP_CWORD]}")
}
complete -F _yardim_complete yardim

# help: lc-help [words] -- Search all commands, keys and tools of this repo (Ctrl-x h picks one and types it for you; -k keys only; tmux Prefix F1)
_lc_help_pick() {
    local text
    text="$(lc-help --pick </dev/tty)" || return 0
    [ -n "$text" ] || return 0
    READLINE_LINE="${READLINE_LINE:0:READLINE_POINT}${text}${READLINE_LINE:READLINE_POINT}"
    READLINE_POINT=$((READLINE_POINT + ${#text}))
}
if command -v lc-help >/dev/null 2>&1; then
    bind -x '"\C-xh": _lc_help_pick'
    complete -W 'cmd env git local tmux nvim tool -k --keys -l --list --pick --tsv --popup --rebuild -h --help' lc-help
fi

# --- auto-tmux: her yeni terminal kendi tmux session'ini acar ---
# Terminal basina AYRI session (numarali: 0, 1, 2 ...); `new-session` hic `-A` kullanmaz, bu yuzden baska
# terminalin session'ina baglanmaz. Terminalden cikinca (exit) session de kapanir; `Prefix d` ile ayrilirsan
# session yasar ve `tm <ad>` / `tmux attach` ile donulur.
# Atlanir: tmux icinde, etkilesimsiz kabuk, TTY yok, IDE/ajan terminali (VSCODE_*, CLAUDECODE), tmux yok.
# Kapatmak icin ~/.bashrc.local'a: export LC_AUTO_TMUX=0
# help-env: LC_AUTO_TMUX -- Set to 0 to stop every new terminal from starting its own tmux session (default: 1)
if [ "${LC_AUTO_TMUX:-1}" != "0" ] && [ -z "${TMUX:-}" ] && [[ $- == *i* ]] \
    && [ -t 0 ] && [ -t 1 ] && [ -z "${VSCODE_INJECTION:-}${TERM_PROGRAM_VSCODE:-}${CLAUDECODE:-}" ] \
    && [ "${TERM_PROGRAM:-}" != "vscode" ] && command -v tmux >/dev/null 2>&1; then
    exec tmux new-session
fi
