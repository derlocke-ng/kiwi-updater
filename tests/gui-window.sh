#!/usr/bin/env bash
# tests/gui-window.sh — Kiwi Apps' real window on a virtual display (Xvfb),
# with a stand-in for `kiwi`: search and "Update All", the catalogs dialog
# while kiwi is slow, Preferences when kiwi's setting cannot be read or saved,
# and the dialog before a root install. SHOTS=<dir> also saves pictures.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
t="$(mktemp -d)"; trap 'kill "${xpid:-}" 2>/dev/null || true; rm -rf "$t"' EXIT
export HOME="$t/home" XDG_RUNTIME_DIR="$t/run" KT="$t"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME WAYLAND_DISPLAY
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$t/bin"; chmod 700 "$XDG_RUNTIME_DIR"

A=$(printf 'a%.0s' {1..40}); B=$(printf 'b%.0s' {1..40})
row() { # name scopes status version url desc newer category tags installed
    printf '%s\t%s\tcli gui\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t\t%s\t%s\t\t\tcatalog\t1\n' \
        "$1" "$2" "$3" "$4" "$5" "$6" "$7" "$8" "$9" "${11:-}" "${10}"
}
{
    row kiwi-fox user update-available 1.0.0 https://k.test/a/kiwi-fox.git "Browser profiles" v1.1.0 Security "browser" user
    row kiwi-proxy user update-available 0.9.0 https://k.test/a/kiwi-proxy.git "Proxy exits" v1.0.0 Network "tor vpn" user
    row kiwi-killswitch "user system" not-installed 0.4.3 https://k.test/a/kiwi-killswitch.git "Blocks traffic without a VPN" "" "security " "vpn" "" "writes firewall rules"
    row gnome-monitor user installed 0.3.2 https://k.test/b/gnome-monitor.git "Display layouts" "" Desktop "screen" user
} > "$t/list"
echo ask > "$t/deps"
cat > "$t/bin/kiwi" <<SH
#!/usr/bin/env bash
echo "\$*" >> "$t/calls"
case "\$*" in
    "list --porcelain"*)      cat "$t/list" ;;
    "catalog list"*)          sleep "\$(cat "$t/slow" 2>/dev/null || echo 0)"
                              [[ ! -e "$t/catfail" ]] || { echo "error: no lists" >&2; exit 1; }
                              printf 'Kiwi catalog\thttps://k.test/a/kiwi-catalog.git\t4\tKiwi Network apps\n' ;;
    "config auto-deps")       [[ ! -e "$t/depsfail" ]] || exit 1; cat "$t/deps" ;;
    "config auto-deps "*)     exit 1 ;;
    "info --porcelain"*)      printf 'depends_installs_system=\ntarget_user=%s\ntarget_ref_user=v0.4.3\ntarget_system=%s\ntarget_ref_system=v0.4.3\n' $A $B ;;
esac
SH
chmod +x "$t/bin/kiwi"; export PATH="$t/bin:$PATH"

Xvfb :97 -screen 0 1100x820x24 -nolisten tcp >/dev/null 2>&1 & xpid=$!
export DISPLAY=:97 GDK_BACKEND=x11 GSK_RENDERER=cairo LIBGL_ALWAYS_SOFTWARE=1 NO_AT_BRIDGE=1 GTK_A11Y=none
for _ in {1..50}; do [[ -S /tmp/.X11-unix/X97 ]] && break; sleep 0.1; done
cat > "$t/drive.py" <<'PY'
import os
import subprocess
import sys
import time
from kiwi_apps.ui import main
from gi.repository import Adw, GLib, Gtk

T, SHOTS = os.environ["KT"], os.environ.get("SHOTS")
bad = 0


def check(name, cond, got=""):
    global bad
    print(("ok   " if cond else "BUG  ") + name + ("" if cond else "   [%s]" % (got,)))
    bad += not cond


def spin(until=lambda: False, most=8.0):
    """Run the window's own loop; the longest time it stood still."""
    end, last, worst = time.time() + most, time.time(), 0.0
    while time.time() < end and not until():
        GLib.MainContext.default().iteration(False)
        time.sleep(0.005)
        now = time.time(); worst = max(worst, now - last); last = now
    return worst


def shot(name):
    if SHOTS:
        spin(most=0.8)
        subprocess.run(["import", "-window", "root", os.path.join(SHOTS, name + ".png")], check=False)


def texts(w, kind=Gtk.Label):
    out, c = [], w.get_first_child()
    while c:
        if isinstance(c, kind) and c.get_mapped():
            out.append(c.get_label() or "")
        out += texts(c, kind)
        c = c.get_next_sibling()
    return out


def labels(w):
    c = w.get_first_child()
    while c:
        if isinstance(c, Gtk.Label):
            yield c
        yield from labels(c)
        c = c.get_next_sibling()


def go(app):
    win = app.get_active_window()
    spin(lambda: win.store.get_n_items() == 4 and not win.refreshing)
    spin(most=0.5)
    check("the window lists the apps", win.store.get_n_items() == 4)
    check("two updates, one button for all", win.hero_btn.get_label() == "Update All" and win.hero_btn.get_visible())
    check("'Security' and 'security ' are one category",
          sorted(c.get_label() for c in win._chips) == ["All  4", "Desktop  1", "Network  1", "Security  2"],
          [c.get_label() for c in win._chips])
    shot("1-main")

    win.search.set_text("Kiwi Fox"); spin(most=0.6)
    names = [win.sorted.get_item(i)["name"] for i in range(win.sorted.get_n_items())]
    check("searching 'Kiwi Fox' finds kiwi-fox", names == ["kiwi-fox"], names)
    check("the button names what it will update", win.hero_btn.get_label() == "Update 1 Shown", win.hero_btn.get_label())
    shot("2-search")
    done = []
    real, win.run_action = win.run_action, lambda verb, names, **k: done.append((verb, names))
    win.hero_btn.emit("clicked")
    win.run_action = real
    check("and updates only that", done == [("update", ["kiwi-fox"])], done)
    win.search.set_text(""); spin(most=0.4)

    # the catalogs dialog while kiwi takes three seconds
    open(T + "/slow", "w").write("3")
    t0 = time.time()
    d = main.CatalogDialog(win); d.present(win)
    opened = time.time() - t0
    worst = spin(most=1.0)
    check("a slow catalog list does not stop the window", opened < 1.0 and worst < 1.0, (opened, worst))
    spin(lambda: any(r.get_title() == "Kiwi catalog" for r in d._rows))
    check("then the catalog is there", [r.get_title() for r in d._rows] == ["Kiwi catalog"])
    shot("3-catalogs")
    open(T + "/slow", "w").write("0"); open(T + "/catfail", "w").close()
    d.reload(); spin(lambda: len(d._rows) == 2, 4)
    check("a failed reload keeps the list and offers Retry",
          [r.get_title() for r in d._rows] == ["Kiwi catalog", "The list could not be read"]
          and "Retry" in texts(d, Gtk.Button), [r.get_title() for r in d._rows])
    shot("4-catalogs-failed")
    os.remove(T + "/catfail"); d.reload(); spin(lambda: len(d._rows) == 1, 4)
    check("and recovers", [r.get_title() for r in d._rows] == ["Kiwi catalog"])
    d.force_close(); spin(most=0.5)

    # Preferences: a write that fails without a word, then a read that fails
    p = main.PreferencesDialog(win); p.present(win)
    spin(lambda: p.deps_row.get_sensitive())
    check("the setting shows what kiwi answered", p.deps_row.get_selected() == 0 and p._deps_value == "ask")
    p.deps_row.set_selected(2)
    said = []
    toast, p.toast = p.toast, lambda t: said.append(t)
    spin(lambda: said, 4)
    check("a failed save says so and goes back", said and said[0].startswith("Not saved") and p.deps_row.get_selected() == 0, said)
    p.toast = toast
    shot("5-preferences")
    open(T + "/depsfail", "w").close(); p._deps_load(); spin(lambda: p.deps_retry.get_visible(), 4)
    check("an unreadable setting shows no value, and Retry",
          p.deps_retry.get_visible() and p.deps_row.get_selected_item().get_string() == "Unknown")
    shot("6-preferences-unread")
    os.remove(T + "/depsfail"); p.deps_retry.emit("clicked"); spin(lambda: p._deps_value == "ask", 4)
    check("Retry reads it again", p.deps_row.get_selected() == 0 and not p.deps_retry.get_visible())
    p.force_close(); spin(most=0.5)

    # the dialog before a root install names the release root will run
    win.run_action("install", ["kiwi-killswitch"])
    win.run_action("install", ["kiwi-killswitch"])          # a double click
    spin(lambda: win.get_visible_dialog() is not None, 6); spin(most=0.5)
    dlg = win.get_visible_dialog()
    said = " ".join(texts(dlg)) if dlg else ""
    asked = sum(c.startswith("info --porcelain") for c in open(T + "/calls").read().splitlines())
    check("a double click asks once", asked == 1, asked)
    win.toast("a & b"); spin(most=0.3)
    check("a message with an & is shown", "a & b" in [l.get_text() for l in labels(win)])
    check("the root dialog names the release and its commit", "v0.4.3" in said and "b" * 12 in said, said[:300])
    shot("7-root")
    if dlg:
        dlg.emit("response", "install"); dlg.force_close()
    spin(lambda: any(c.startswith("install ") for c in open(T + "/calls").read().splitlines()), 6)
    calls = [c for c in open(T + "/calls").read().splitlines() if c.startswith("install ")]
    check("and the install carries that commit",
          calls and "--expect kiwi-killswitch:system=" + "b" * 40 in calls[0] and calls[0].endswith("-- kiwi-killswitch"), calls)
    app.quit()


app = main.Application()
app.set_flags(app.get_flags() | main.Gio.ApplicationFlags.NON_UNIQUE)
failed = []


def start():
    try:
        go(app)
    except Exception as e:  # noqa: BLE001
        failed.append(e); import traceback; traceback.print_exc(); app.quit()
    return False


GLib.timeout_add(300, start)
GLib.timeout_add_seconds(75, lambda: (print("BUG  timed out"), os._exit(1)))
app.run(None)
sys.exit(1 if bad or failed else 0)
PY
PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=src python3 -I -c "
import sys; sys.path.insert(0, 'src'); exec(compile(open('$t/drive.py').read(), 'drive.py', 'exec'))" 2> "$t/err" && rc=0 || rc=$?
grep -vE 'dconf|Vulkan|portal|settings daemon|^$|WARNING.*(Theme|theme|gsettings)' "$t/err" | head -20 >&2 || true
exit "$rc"
