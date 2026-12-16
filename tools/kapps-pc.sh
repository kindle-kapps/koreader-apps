#!/usr/bin/env bash
set -euo pipefail
umask 077
lang=${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}
die() {
    if [[ $lang == es* ]]; then echo "$2" >&2; else echo "$1" >&2; fi
    exit 1
}
need() { command -v "$1" >/dev/null || die "Install $2 ($1)." "Instala $2 ($1)."; }
usage() {
    die "Usage: $0 --mode dashboard|send|receive|remote --kindle HOST [--key FILE] [--port N] [--status TEXT] [--interval N] [--once] [--dry-run]" \
        "Uso: $0 --mode dashboard|send|receive|remote --kindle IP [--key ARCHIVO] [--port N] [--status TEXTO] [--interval N] [--once] [--dry-run]"
}
mode='' host='' key=$HOME/.ssh/kindle_ed25519 port=2222 interval=30 status='' once=0 dry=0
while (( $# )); do
    case $1 in
        --once) once=1; shift; continue ;;
        --dry-run) dry=1; shift; continue ;;
    esac
    (( $# >= 2 )) || usage
    case $1 in
        --mode) mode=$2 ;;
        --kindle) host=$2 ;;
        --key) key=$2 ;;
        --port) port=$2 ;;
        --status) status=$2 ;;
        --interval) interval=$2 ;;
        *) usage ;;
    esac
    shift 2
done
[[ $host =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ && $port =~ ^[1-9][0-9]{0,4}$ && $interval =~ ^[1-9][0-9]{1,3}$ ]] || usage
(( port <= 65535 && interval <= 3600 )) || usage
[[ $mode =~ ^(send|receive|dashboard|remote)$ ]] || usage
need ssh 'openssh-client / openssh-clients / openssh'
[[ -r $key ]] || die "Cannot read $key" "No se puede leer $key"
opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=10 -i "$key")
folder=/mnt/us/koreader/settings
tmp=$(mktemp -d)
# One stable slot per client and mode. Retry an interrupted receive before
# claiming newer text, and reclaim our own upload after a network outage.
slot() {
    need flock util-linux
    local dir=${XDG_STATE_HOME:-$HOME/.local/state}/kapps-pc
    mkdir -p "$dir"
    exec 9>"$dir/$mode.lock"
    flock -n 9 || die "Transfer already running." "Ya hay una transferencia en curso."
    if [[ ! -s $dir/$mode.id ]]; then
        cat /proc/sys/kernel/random/uuid > "$dir/$mode.new"
        mv "$dir/$mode.new" "$dir/$mode.id"
    fi
    id=$(<"$dir/$mode.id")
    [[ $id =~ ^[0-9a-f-]{36}$ ]] || die "Invalid transfer ID." "Identificador de transferencia no válido."
}
part=''
cleanup() {
    if [[ $part ]]; then reader "rm -f $part" </dev/null || true; fi
    rm -f "$tmp/data"
    rmdir "$tmp"
}
trap cleanup EXIT
wayland=0
if [[ -n ${WAYLAND_DISPLAY:-} || ${XDG_SESSION_TYPE:-} == wayland ]]; then wayland=1; fi

reader() { ssh "${opts[@]}" -p "$port" "root@$host" "$@"; }
check_size() {
    size=$(wc -c < "$tmp/data")
    (( size && size <= 32768 )) || die "Use 1–32768 UTF-8 bytes." "Usa entre 1 y 32768 bytes UTF-8."
}
upload() {
    check_size
    need scp 'openssh-client / openssh-clients / openssh'
    slot
    part="$folder/$1.$id.part"
    reader "rm -f $part"
    scp -q -O "${opts[@]}" -P "$port" "$tmp/data" "root@$host:$part"
    reader "test \$(wc -c < $part) -eq $size && mv $part $folder/$1"
    part=
    exec 9>&-
}
clipboard() {
    if (( wayland )); then
        if [[ $mode == send ]]; then need wl-paste wl-clipboard; wl-paste -n --type text
        else need wl-copy wl-clipboard; wl-copy; fi
    elif command -v xclip >/dev/null; then
        if [[ $mode == send ]]; then xclip -selection clipboard -out
        else xclip -selection clipboard -in; fi
    else
        need xsel 'xclip / xsel'
        if [[ $mode == send ]]; then xsel --clipboard --output
        else xsel --clipboard --input; fi
    fi
}
cpu_sample() {
    awk '/^cpu / {for(i=2;i<=9;i++) sum+=$i; printf "%.0f %.0f\n",sum,$5+$6; exit}' /proc/stat
}
dashboard() {
    local a b c d cpu ram disk uptime processes
    read -r a b < <(cpu_sample)
    sleep 0.25
    read -r c d < <(cpu_sample)
    cpu=$((100 - 100 * (d-b) / (c-a)))
    ram=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {f=$2} END {print int(100*(t-f)/t)}' /proc/meminfo)
    disk=$(df -Pk / | awk 'END {print int(100*($2-$4)/$2)}')
    uptime=$(awk '{print int($1/60)}' /proc/uptime)
    processes=(/proc/[0-9]*)
    python3 - "$cpu" "$ram" "$disk" "$uptime" "${#processes[@]}" "$interval" "$status" > "$tmp/data" <<'PY'
import json, sys, time
data = dict(zip("cpu ram disk uptime processes interval".split(), map(int, sys.argv[1:7])))
print(json.dumps(dict(data, at=int(time.time()), status=sys.argv[7]), ensure_ascii=False))
PY
    upload kapps-dashboard.json
}
press() {
    local k mod=''
    case $1 in
        play) k=XF86AudioPlay ;; prev) k=XF86AudioPrev ;; next) k=XF86AudioNext ;;
        down) k=XF86AudioLowerVolume ;; up) k=XF86AudioRaiseVolume ;; mute) k=XF86AudioMute ;;
        start) k=F5 ;; back) k=Page_Up ;; forward) k=Page_Down ;; blank) k=b ;; endshow) k=Escape ;;
        switch) mod=alt; k=Tab ;; left) mod=super; k=Left ;; right) mod=super; k=Right ;; desktop) mod=super; k=d ;;
        *) return 0 ;;
    esac
    if (( dry )); then printf '%s\n' "$1"
    elif (( wayland )); then
        local args=()
        if [[ $mod ]]; then args=(-M "${mod/super/logo}"); fi
        wtype "${args[@]}" -k "$k" || die "Check Wayland virtual keyboard support." "Comprueba el teclado virtual de Wayland."
    else
        xdotool key "${mod:+$mod+}$k" || die "Check X11 access." "Comprueba el acceso a X11."
    fi
}
remote() {
    if (( !dry )); then
        if (( wayland )); then need wtype wtype; else need xdotool xdotool; fi
    fi
    local token
    token=$(tr -d '-' < /proc/sys/kernel/random/uuid)
    reader "sh -s -- $token $once" <<'REMOTE' | while IFS= read -r action; do press "$action"; done
set -eu
cd /mnt/us/koreader/settings
umask 077
session=kapps-remote.session
token=$1
printf %s "$token" > "$session.$token"
mv "$session.$token" "$session"
trap 'if [ "$(cat "$session")" = "$token" ]; then rm -f "$session"; fi' EXIT
round=0
while [ "$(cat "$session")" = "$token" ]; do
    if [ $((round % 15)) = 0 ]; then echo ping; touch "$session"; fi
    round=$((round + 1))
    if [ "$2" = 1 ] && [ "$round" -gt 200 ]; then exit 2; fi
    for file in kapps-remote-"$token"-*; do
        [ -f "$file" ] && [ ! -L "$file" ] || break
        action=$(head -c 16 "$file")
        rm -f "$file"
        printf '%s\n' "$action"
        if [ "$2" = 1 ]; then exit 0; fi
    done
    usleep 200000 2>/dev/null || sleep 1
done
REMOTE
}
case $mode in
    send) clipboard > "$tmp/data"; upload kapps-in.txt ;;
    receive)
        slot
        snapshot="$folder/kapps-out.$id.pending"
        reader "cd $folder && {
            if [ ! -e $snapshot ]; then
                test -f kapps-out.txt && test ! -L kapps-out.txt && mv kapps-out.txt $snapshot || exit 1
            fi
            test -f $snapshot && test ! -L $snapshot && head -c 32769 $snapshot
        }" > "$tmp/data"
        check_size
        clipboard 9>&- < "$tmp/data"
        reader "rm $snapshot" || die "Check pending text on the reader." "Revisa el texto pendiente en el lector."
        ;;
    dashboard)
        need python3 python3
        while true; do dashboard; if (( once )); then break; fi; sleep "$interval"; done ;;
    remote) remote ;;
esac
