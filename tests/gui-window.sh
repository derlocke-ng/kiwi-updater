#!/usr/bin/env bash
# tests/gui-window.sh — Kiwi Apps' real window on a virtual display (Xvfb),
# with a stand-in for `kiwi`: the list and the search, an app's page with its
# add-ons and the questions in it, what Update All updates, Activity,
# Preferences with Sources while kiwi is slow or fails, the dialog before a
# root install, and a narrow window. SHOTS=<dir> also saves pictures;
# ADW_DEBUG_COLOR_SCHEME=prefer-dark makes it dark.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
t="$(mktemp -d)"; trap 'kill "${xpid:-}" 2>/dev/null || true; rm -rf "$t"' EXIT
export HOME="$t/home" XDG_RUNTIME_DIR="$t/run" KT="$t"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME WAYLAND_DISPLAY
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$t/bin"; chmod 700 "$XDG_RUNTIME_DIR"

A=$(printf 'a%.0s' {1..40}); B=$(printf 'b%.0s' {1..40})
row() { # name scopes status version url desc newer category tags installed root_reason title host pinned
    printf '%s\t%s\tcli gui\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t\t%s\t%s\t%s\t\tcatalog\t1\t%s\t%s\n' \
        "$1" "$2" "$3" "$4" "$5" "$6" "$7" "$8" "$9" "${11:-}" "${10}" "${14:-}" "${12:-}" "${13:-}"
}
{
    row kiwi-fox user update-available 1.0.0 https://k.test/a/kiwi-fox.git "Browser profiles" v1.1.0 Security "browser" user
    row kiwi-proxy user update-available 0.9.0 https://k.test/a/kiwi-proxy.git "Manage proxy exits" v1.0.0 Network "socks5" user "" "Kiwi Proxy"
    row kiwi-plugin-tor user installed 0.7.0 https://k.test/a/kiwi-plugin-tor.git "Use the Tor network" "" Network "provider tor" user "" Tor kiwi-proxy
    row kiwi-plugin-vpn user not-installed 0.9.0 https://k.test/a/kiwi-plugin-vpn.git "Use WireGuard or OpenVPN" "" Network "provider vpn" "" "" VPN kiwi-proxy
    row kiwi-killswitch "user system" not-installed 0.4.3 https://k.test/a/kiwi-killswitch.git "Blocks traffic without a VPN" "" "security " "vpn" "" "writes firewall rules"
    row gnome-monitor user installed 0.3.2 https://k.test/b/gnome-monitor.git "Display layouts" "" Desktop "screen" user
    row syncman user unreachable 0.7.0 https://k.test/b/syncman.git "Sync folders" "" Files "sync" user
} > "$t/list"
mkdir -p "$HOME/.local/share/kiwi-updater"
now=$(date +%s)
printf '%s\t%s\n' "$((now-90000))" "install	gnome-monitor	ok	0.3.2	you	" "$((now-7200))" "update	kiwi-fox	failed	1.0.0	timer	kiwi-fox: the update step failed" \
    "$((now-3600))" "uninstall	old-tool	ok	1.0	you	" > "$HOME/.local/share/kiwi-updater/activity"
echo ask > "$t/deps"
mkdir "$t/shots"
python3 - "$t" <<'PNG'
import struct, sys, zlib
def png(path, w, h, rgb):
    raw = b"".join(b"\0" + bytes(rgb) * w for _ in range(h))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
png(sys.argv[1] + "/shots/one.png", 800, 500, (90, 150, 220)); png(sys.argv[1] + "/shots/two.png", 800, 500, (220, 150, 90))
png(sys.argv[1] + "/out.png", 80, 50, (0, 0, 0))
PNG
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
    "info --porcelain -- gnome-monitor") printf 'repo_dir=%s\nscreenshots=one.png two.png ../out.png\n' "$t/shots" ;;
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


def listed(win):
    return [r.key for r in win._rows()]


def calls(prefix):
    return [c for c in open(T + "/calls").read().splitlines() if c.startswith(prefix)]


def page_text(win):
    return " | ".join(l.get_text() for l in labels(win.content) if l.get_mapped())


def press(win, text, nth=0):
    """Click a button of the page on the right by what it says."""
    found = []

    def look(w):
        c = w.get_first_child()
        while c is not None:
            if isinstance(c, Gtk.Button) and c.get_mapped() and c.get_label() == text:
                found.append(c)
            look(c)
            c = c.get_next_sibling()
    look(win.content)
    if len(found) > nth:
        found[nth].emit("clicked")
        return True
    return False


def widest(w):
    """What keeps the window from getting narrower: the chain of widgets that ask for the most."""
    best, c = None, w.get_first_child()
    while c is not None:
        m = c.measure(Gtk.Orientation.HORIZONTAL, -1)[0] if c.get_visible() else 0
        if best is None or m > best[0]:
            best = (m, c)
        c = c.get_next_sibling()
    if best is None or best[0] < 300:
        return ""
    return "%s %d > %s" % (type(best[1]).__name__, best[0], widest(best[1]))


def go(app):
    win = app.get_active_window()
    spin(lambda: win.store.get_n_items() == 7 and not win.refreshing)
    spin(most=0.6)
    check("the list: Updates, Activity, what is installed, what is available; add-ons are on their app's page",
          listed(win) == ["updates:", "activity:", "gnome-monitor", "kiwi-fox", "kiwi-proxy", "syncman", "kiwi-killswitch"], listed(win))
    side = " | ".join(l.get_text() for l in labels(win.side))
    check("titles for people, sections, and the number of updates",
          all(x in side for x in ("GNOME Monitor", "Kiwi Kill Switch", "Installed", "Available", "Updates | 2")), side)
    check("the first app is open", win.shown == "gnome-monitor" and win.side.get_selected_row().key == "gnome-monitor", win.shown)

    spin(lambda: win.page.shots.get_visible(), 4); spin(most=0.5)
    car = win.page.shots.get_first_child()
    check("its pictures are on the page, none from outside its folder", car is not None and car.get_n_pages() == 2
          and win.page.shots.get_mapped(), car and car.get_n_pages())
    shot("0-pictures")

    # an app with add-ons, as in the design
    win.open_app("kiwi-proxy"); spin(most=1.0)
    text = page_text(win)
    check("an app: publisher and versions, its providers", "a · 0.9.0 → 1.0.0" in text and "Providers" in text
          and "1 installed" in text and "Tor" in text and "VPN" in text, text)
    check("App details are folded", not win.page.details.get_expanded() and "Before you run it" not in text)
    shot("1-app")
    press(win, "Install"); spin(most=0.4)
    text = page_text(win)
    check("Install asks in place: what, from whom, for whom",
          "Install VPN for Kiwi Proxy?" in text and "a · 0.9.0 · My account" in text and not calls("install"), text)
    shot("2-question")
    press(win, "Cancel"); spin(most=0.3)
    check("Cancel closes it", "for Kiwi Proxy?" not in page_text(win))
    press(win, "Installed"); spin(most=0.3)
    check("Installed offers to remove", "Remove Tor from Kiwi Proxy?" in page_text(win), page_text(win))
    press(win, "Details"); spin(most=0.6)
    check("Details opens the add-on's own page, with the way back", win.shown == "kiwi-plugin-tor" and press(win, "‹ Kiwi Proxy"))
    spin(most=0.5)
    check("back at the app, the add-on marked", win.shown == "kiwi-proxy" and win.page.hit == "kiwi-plugin-tor")
    win.page.details.set_expanded(True); spin(most=0.8)
    check("App details: installer, updates, source", all(x in page_text(win) for x in ("Before you run it", "Pin to a tag", "Repository")), page_text(win))
    shot("3-details")

    # search
    win.search.set_text("Kiwi Fox"); spin(most=0.5)
    check("searching 'Kiwi Fox' finds kiwi-fox", listed(win) == ["kiwi-fox"], listed(win))
    win.search.set_text("tor"); spin(most=0.5)
    side = " | ".join(l.get_text() for l in labels(win.side))
    check("searching 'tor' finds the add-on and says for which app", listed(win)[0] == "kiwi-plugin-tor" and "For Kiwi Proxy" in side, side)
    win.open_app("syncman"); win.search.emit("activate"); spin(most=0.6)
    check("Enter opens the app with the add-on marked", win.shown == "kiwi-proxy" and win.page.hit == "kiwi-plugin-tor"
          and win.side.get_selected_row().key == "kiwi-plugin-tor", win.shown)
    shot("4-search")
    win.search.set_text("zzz"); spin(most=0.4)
    check("no match says so and offers to clear", win.none.get_visible() and win.none_text.get_label() == "No results")
    win.none_btn.emit("clicked"); spin(most=0.4)
    check("and clears", len(listed(win)) == 7)

    # category and order, beside the search
    menu = win.filter_btn.get_menu_model().get_item_link(0, "section")
    items = [menu.get_item_attribute_value(i, "label", None).get_string() for i in range(menu.get_n_items())]
    check("the categories, one 'Security', add-ons not counted",
          items == ["All  (5)", "Desktop  (1)", "Files  (1)", "Network  (1)", "Security  (2)"], items)
    win.set_category("security"); spin(most=0.4)
    check("a category shows its apps, and stays in sight", listed(win) == ["kiwi-fox", "kiwi-killswitch"]
          and win.cat_btn.get_visible() and win.cat_btn.get_label().startswith("Security"), listed(win))
    shot("4-category")
    win.search.set_text("tor"); spin(most=0.4)
    check("together with the search", listed(win) == [] and win.none_btn.get_label() == "Show All", listed(win))
    win.none_btn.emit("clicked"); spin(most=0.4)
    check("Show All takes both off", len(listed(win)) == 7 and not win.cat_btn.get_visible(), listed(win))
    sort = win.lookup_action("sort")
    sort.activate(GLib.Variant("s", "category")); spin(most=0.4)
    side = [l.get_text() for l in labels(win.side) if l.has_css_class("kiwi-label")]
    check("by category: one section each", side == ["Desktop", "Files", "Network", "Security"]
          and listed(win)[2:] == ["gnome-monitor", "syncman", "kiwi-proxy", "kiwi-fox", "kiwi-killswitch"], (side, listed(win)))
    shot("4-by-category")
    sort.activate(GLib.Variant("s", "name")); spin(most=0.4)
    check("by name", listed(win)[2:] == ["gnome-monitor", "kiwi-fox", "kiwi-killswitch", "kiwi-proxy", "syncman"], listed(win))
    check("the order is kept for the next time", win.settings["sort"] == "name")
    sort.activate(GLib.Variant("s", "state")); spin(most=0.3)

    # updates: what is ticked is what is updated
    win.show_updates(); spin(most=0.6)
    text = page_text(win)
    check("Updates: versions, and what could not be checked", "1.0.0 → 1.1.0 · My account" in text
          and "Could not be checked" in text and "Syncman" in text, text)
    done = []
    real, win.run_action = win.run_action, lambda verb, names, **k: done.append((verb, names))
    check("two updates, one button for all", win.btn_updateall.get_label() == "Update All", win.btn_updateall.get_label())
    win.btn_updateall.emit("clicked")
    win._skipped.add("kiwi-proxy"); win._fill_updates(); spin(most=0.4)
    check("one unticked: the button says how many", win.btn_updateall.get_label() == "Update 1 Selected", win.btn_updateall.get_label())
    shot("5-updates")
    win.btn_updateall.emit("clicked")
    win.run_action = real
    check("and updates exactly those", done == [("update", ["kiwi-fox", "kiwi-proxy"]), ("update", ["kiwi-fox"])], done)

    win.show_activity(); spin(most=0.6)
    text = page_text(win)
    check("Activity: newest first, the timer's failure with its reason",
          text.index("Uninstalled Old Tool") < text.index("Could not update Kiwi Fox") < text.index("Installed GNOME Monitor 0.3.2")
          and "in the background" in text and "the update step failed" in text, text)
    check("and Retry for it", "Retry" in texts(win.content, Gtk.Button))
    shot("6-activity")

    # Sources, in Preferences, while kiwi takes three seconds
    open(T + "/slow", "w").write("3")
    t0 = time.time()
    win.open_sources()
    opened = time.time() - t0
    worst = spin(most=1.0)
    p = win.get_visible_dialog()
    d = p.sources
    check("a slow catalog list does not stop the window", opened < 1.0 and worst < 1.0, (opened, worst))
    spin(lambda: any(r.get_title() == "Kiwi catalog" for r in d._rows))
    check("then the catalog is there", [r.get_title() for r in d._rows] == ["Kiwi catalog"])
    shot("7-sources")
    open(T + "/slow", "w").write("0"); open(T + "/catfail", "w").close()
    d.reload(); spin(lambda: len(d._rows) == 2, 4)
    check("a failed reload keeps the list and offers Retry",
          [r.get_title() for r in d._rows] == ["Kiwi catalog", "The list could not be read"]
          and "Retry" in texts(d, Gtk.Button), [r.get_title() for r in d._rows])
    os.remove(T + "/catfail"); d.reload(); spin(lambda: len(d._rows) == 1, 4)
    check("and recovers", [r.get_title() for r in d._rows] == ["Kiwi catalog"])

    # General: a write that fails without a word, then a read that fails
    p.set_visible_page(p.general)
    spin(lambda: p.deps_row.get_sensitive())
    check("the setting shows what kiwi answered", p.deps_row.get_selected() == 0 and p._deps_value == "ask")
    p.deps_row.set_selected(2)
    said = []
    toast, p.toast = p.toast, lambda t: said.append(t)
    spin(lambda: said, 4)
    check("a failed save says so and goes back", said and said[0].startswith("Not saved") and p.deps_row.get_selected() == 0, said)
    p.toast = toast
    shot("8-preferences")
    open(T + "/depsfail", "w").close(); p._deps_load(); spin(lambda: p.deps_retry.get_visible(), 4)
    check("an unreadable setting shows no value, and Retry",
          p.deps_retry.get_visible() and p.deps_row.get_selected_item().get_string() == "Unknown")
    os.remove(T + "/depsfail"); p.deps_retry.emit("clicked"); spin(lambda: p._deps_value == "ask", 4)
    check("Retry reads it again", p.deps_row.get_selected() == 0 and not p.deps_retry.get_visible())
    p.force_close(); spin(most=0.5)

    # an app with a system part: its page, and the dialog before root
    before = len(calls("info --porcelain"))
    win.open_app("kiwi-killswitch"); spin(most=1.2)
    check("its page says that it has a system part", "Outside your home directory" in page_text(win) or win.page.app.needs_root)
    shot("9-app-system")
    win.run_action("install", ["kiwi-killswitch"])
    win.run_action("install", ["kiwi-killswitch"])          # a double click
    spin(lambda: win.get_visible_dialog() is not None, 6); spin(most=0.5)
    dlg = win.get_visible_dialog()
    said = " ".join(texts(dlg)) if dlg else ""
    asked = len(calls("info --porcelain")) - before
    check("a double click asks once", asked == 2, asked)    # the page, and the dialog
    win.toast("a & b"); spin(most=0.3)
    check("a message with an & is shown", "a & b" in [l.get_text() for l in labels(win)])
    check("the root dialog names the release and its commit", "v0.4.3" in said and "b" * 12 in said, said[:300])
    shot("10-root")
    if dlg:
        dlg.emit("response", "install"); dlg.force_close()
    spin(lambda: calls("install "), 6)
    got = calls("install ")
    check("and the install carries that commit",
          got and "--expect kiwi-killswitch:system=" + "b" * 40 in got[0] and got[0].endswith("-- kiwi-killswitch"), got)
    spin(lambda: not win.acting and not win.refreshing, 5)
    # it is installed now: the open page follows
    lines = open(T + "/list").read().replace("kiwi-killswitch\tuser system\tcli gui\tnot-installed", "kiwi-killswitch\tuser system\tcli gui\tinstalled")
    lines = "\n".join(l if not l.startswith("kiwi-killswitch\t") else
                      "\t".join(f if i != 12 else "user system" for i, f in enumerate(l.split("\t"))) for l in lines.splitlines())
    open(T + "/list", "w").write(lines + "\n")
    win.refresh(check_only=True); spin(lambda: win._names["kiwi-killswitch"].is_installed, 5); spin(most=0.5)
    page = win.page
    check("after the install the open page offers no Install", page.action_btn is None and page.app.is_installed)

    # narrow: the list, then the page, and the way back
    win.set_default_size(360, 740); spin(most=1.5)
    check("narrow: the list first", win.narrow and win.split.get_collapsed() and not win.split.get_show_content())
    shot("11-narrow-list")
    need = {"list": widest(win.split)} if win.split.measure(Gtk.Orientation.HORIZONTAL, -1)[0] > 360 else {}
    for name, call in (("app", lambda: win.open_app("kiwi-proxy")), ("updates", win.show_updates), ("activity", win.show_activity)):
        call(); spin(most=0.7)
        if win.split.measure(Gtk.Orientation.HORIZONTAL, -1)[0] > 360:
            need[name] = widest(win.split)
        shot("12-narrow-" + name)
    check("narrow: everything fits 360 pixels", not need, need)
    check("narrow: a way back to the list", win.btn_back.get_visible())
    win.btn_back.emit("clicked"); spin(most=0.5)
    check("and it leads there", not win.split.get_show_content() and not win.btn_back.get_visible())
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
