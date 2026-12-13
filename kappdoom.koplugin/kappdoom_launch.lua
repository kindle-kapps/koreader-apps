-- The Apps store ships Lua files. Pass this script to the detached shell.
return [=[
data=$1
wad=$2
reader_pid=$3
binary=$data/kindle-doom-armel
boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)
lock=$data/launch${boot_id:+-$boot_id}.lock
pidfile=$data/doom.pid
job=koreader_autostart
game_pid=
restart_reader=
clear_screen=

log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }

ko_pids() {
    for pid in $reader_pid $(pidof reader.lua luajit 2>/dev/null); do
        case "$(readlink "/proc/$pid/exe" 2>/dev/null)" in
            /mnt/us/koreader/luajit|/mnt/us/koreader/luajit-*|/mnt/us/koreader/luajit\ \(deleted\))
                printf '%s\n' "$pid" ;;
        esac
    done
}

restore_reader() {
    for attempt in 1 2 3; do
        if start "$job"; then
            log "KOReader Upstart job started"
            return
        fi
        case "$(status "$job" 2>/dev/null)" in
            *"start/"*) log "KOReader Upstart job is already starting or running"; return ;;
        esac
        sleep 1
    done
    if [ -z "$(ko_pids)" ] && [ -f /mnt/us/koreader/koreader.sh ]; then
        log "Upstart failed; starting koreader.sh directly"
        nohup sh /mnt/us/koreader/koreader.sh --kual </dev/null &
    fi
}

cleanup() {
    trap - EXIT
    trap '' TERM INT
    if [ -n "$game_pid" ]; then
        kill -KILL "$game_pid" 2>/dev/null
        wait "$game_pid" 2>/dev/null
        clear_screen=yes
    fi
    rm -f "$pidfile"
    if [ "$clear_screen" = yes ]; then
        "$binary" --clear-screen &
        refresh_pid=$!
        (sleep 3; kill -KILL "$refresh_pid" 2>/dev/null) &
        watchdog=$!
        wait "$refresh_pid" || log "The recovery refresh failed"
        kill "$watchdog" 2>/dev/null
        wait "$watchdog" 2>/dev/null
    fi
    if [ "$restart_reader" = yes ]; then
        restore_reader
    fi
    rmdir "$lock"
}

if ! mkdir "$lock" 2>/dev/null; then
    log "A DOOM session already holds the launch lock"
    exit 1
fi
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

if [ ! -x "$binary" ] || [ ! -r "$wad" ] || ! status "$job"; then
    log "Preflight failed: expected an executable, a readable IWAD, and the Upstart job"
    exit 1
fi
cd "$data" || exit 1
mkdir -p games/"${wad##*/}" || exit 1
cd games/"${wad##*/}" || exit 1

restart_reader=yes
if ! stop "$job"; then
    case "$(status "$job" 2>/dev/null)" in
        *"stop/waiting"*) ;;
        *) log "Could not stop KOReader"; exit 1 ;;
    esac
fi

pids=$(ko_pids)
if [ -n "$pids" ]; then
    kill -TERM $pids 2>/dev/null
    sleep 1
    pids=$(ko_pids)
    if [ -n "$pids" ]; then
        kill -KILL $pids 2>/dev/null
        sleep 1
    fi
fi
if [ -n "$(ko_pids)" ]; then
    log "KOReader still has active processes; cancelling launch"
    exit 1
fi

log "Starting DOOM with ${wad##*/}"
"$binary" -iwad "$wad" &
game_pid=$!
printf '%s\n' "$game_pid" >"$pidfile"
wait "$game_pid"
result=$?
game_pid=
log "DOOM exited with status $result"
[ "$result" -ge 128 ] && clear_screen=yes
exit "$result"
]=]
