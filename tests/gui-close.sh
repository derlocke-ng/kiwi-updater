#!/usr/bin/env bash
# tests/gui-close.sh — closing Kiwi Apps while it works: the running job and the
# queued ones are finished, then the app ends; after a failure the window comes
# back. kiwi is a stand-in. Needs GTK 4, libadwaita, xvfb-run, dbus-run-session.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
W="$(mktemp -d)"; trap 'rm -rf "${W:?}"' EXIT
cat > "$W/kiwi" <<'K'
#!/bin/bash
[[ $1 == job ]] || exit 0
for i in 1 2 3; do echo "line $i"; sleep 0.4; done
echo whole >> "$(dirname "$0")/done"
exit "$2"
K
chmod +x "$W/kiwi"
cat > "$W/t.py" <<'P'
import sys
from kiwi_apps.ui import main
from gi.repository import GLib
W, rcs = sys.argv[1], sys.argv[2:]
main.find_kiwi = lambda: W + "/kiwi"
app, seen = main.Application(), []


def go():
    w = app.get_active_window()
    if w is None or w.refreshing:
        return True
    for rc in rcs:
        w._enqueue({"kind": "cli", "args": ["job", rc], "after": w._after_cli}, "job")
    GLib.timeout_add(500, lambda: (w.close(), seen.append(w.get_visible()), False)[-1])
    GLib.timeout_add(500 + 2500 * len(rcs) + 1500, late, w)
    return False


def late(w):
    seen.append(w.get_visible())
    app.quit()
    return False


GLib.timeout_add(200, go)
app.run([])
print("seen", *seen)
P
fails=0
t() { # name, windows seen, jobs finished, exit codes of the jobs
    local name="$1" want="$2" jobs="$3" out n; shift 3
    rm -f "$W/done"
    out="$(HOME="$W/h" XDG_CONFIG_HOME="$W/h/.config" XDG_DATA_HOME="$W/h/.local/share" XDG_STATE_HOME="$W/h/.local/state" \
        GTK_A11Y=none PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=src timeout 60 xvfb-run -a dbus-run-session -- python3 "$W/t.py" "$W" "$@" 2>"$W/err" | grep '^seen')"
    sleep 1; n="$(grep -c whole "$W/done" 2>/dev/null)"
    if [[ "$out" == "$want" && "${n:-0}" == "$jobs" ]]; then echo "ok   $name"
    else echo "BUG  $name: $out, ${n:-0} of $jobs jobs finished"; grep -A9 Traceback "$W/err"; fails=$((fails + 1)); fi
}
mkdir -p "$W/h"
t "closed during a job: it is finished, then the app ends" "seen False" 1 0
t "closed with another job waiting: both are finished" "seen False" 2 0 0
t "closed, and the job fails: the window comes back" "seen False True" 1 1
t "closed, the first job fails, the second does not: it comes back" "seen False True" 2 1 0
(( fails == 0 )) && echo "all passed"
exit "$fails"
