#!/usr/bin/env bash
# Only run in the disposable Ubuntu CI container.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && -f /.dockerenv ]]
dir=/mnt/us/koreader/settings
mkdir -p "$dir" /run/sshd
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
ssh-keygen -q -t ed25519 -N '' -f "$HOME/.ssh/kindle_ed25519"
ssh-keygen -q -t ed25519 -N '' -f /tmp/test_host
printf '[127.0.0.1]:2222 %s\n' "$(cat /tmp/test_host.pub)" > /tmp/test_hosts
/usr/sbin/sshd -f /dev/null -p 2222 -h /tmp/test_host -o ListenAddress=127.0.0.1 \
    -o PasswordAuthentication=no -o PermitRootLogin=prohibit-password \
    -o "AuthorizedKeysFile=$HOME/.ssh/kindle_ed25519.pub" -o StrictModes=no -o UsePAM=yes
printf 'Host 127.0.0.1\n  UserKnownHostsFile /tmp/test_hosts\n' >> /etc/ssh/ssh_config
pc() { tools/kapps-pc.sh --kindle 127.0.0.1 --once --mode "$@"; }
pc dashboard --status 'Prueba "ñ"'
python3 - "$dir/kapps-dashboard.json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
assert data["status"] == 'Prueba "ñ"' and data["interval"] == 30
assert all(0 <= data[k] <= 100 for k in ("cpu", "ram", "disk"))
assert data["processes"] > 0 and data["uptime"] >= 0 and data["at"] > 0
PY
printf 'Texto\n\n' | xclip -selection clipboard
pc send
printf 'Texto\n\n' | cmp - "$dir/kapps-in.txt"
printf 'Reply\n' > "$dir/kapps-out.txt"
pc receive
xclip -selection clipboard -out | grep -qx Reply
test ! -e "$dir/kapps-out.txt"
# Simulate a clipboard failure followed by another message before retry.
printf 'First' > "$dir/kapps-out.txt"
if DISPLAY=:9999 pc receive; then exit 1; fi
printf 'Second' > "$dir/kapps-out.txt"
pc receive
xclip -selection clipboard -out | grep -qx First
grep -qx Second "$dir/kapps-out.txt"
pc receive
xclip -selection clipboard -out | grep -qx Second
# A failed SCP must retire its own partial file.
mkdir /tmp/fail-scp
cat > /tmp/fail-scp/scp <<'SH'
#!/bin/bash
target=${!#}
printf partial > "${target#*:}" 2>/dev/null || exit 1
exit 1
SH
chmod +x /tmp/fail-scp/scp
if PATH="/tmp/fail-scp:$PATH" pc send; then exit 1; fi
if compgen -G "$dir/kapps-in.txt.*.part"; then exit 1; fi
head -c 32769 /dev/zero | tr '\0' a | xclip -selection clipboard
if pc send; then exit 1; fi
printf 'Texto\n\n' | cmp - "$dir/kapps-in.txt"
for action in next invalid start; do
    options=(--dry-run)
    if [[ $action == start ]]; then options=(); fi
    pc remote "${options[@]}" > /tmp/actions &
    pid=$!
    for ((i=0;i<100;i++)); do
        if [[ -s $dir/kapps-remote.session ]]; then break; fi
        sleep 0.1
    done
    token=$(cat "$dir/kapps-remote.session")
    printf '%s\n' "$action" > "$dir/kapps-remote-$token-001"
    wait "$pid"
    if [[ $action == next ]]; then grep -qx next /tmp/actions; else test ! -s /tmp/actions; fi
    test ! -e "$dir/kapps-remote.session"
done
