#!/usr/bin/env bash
# install.sh — template installer for kiwi-managed tools
#
# kiwi runs this from the repo root as:  ./install.sh install|update|uninstall
# with these environment variables set:
#   KIWI_SCOPE    user | system   — ONCE PER SCOPE your manifest declares
#   KIWI_PREFIX   ~/.local (user)  or  /usr/local (system)
#   KIWI_APP_DIR  absolute path of this repo's clone
#   KIWI_ACTION   same as $1
#   KIWI_GUI      0 without GTK 4 / libadwaita 1.5+, or with --cli-only
#   KIWI_PURGE    1 when the user asked for --purge (uninstall only); your
#                 script is also called as `./install.sh uninstall --purge`
#   PATH          begins with $KIWI_PREFIX/bin, so you can call what you just
#                 installed by name — even on the passwordless route, where
#                 pkexec's own PATH has no /usr/local/bin
#
# If your manifest says SCOPES=user system, this script is invoked TWICE — once
# with KIWI_SCOPE=user (as the user) and once with KIWI_SCOPE=system (as root).
# Branch on it and do only that half each time; see the kiwi-killswitch
# installer for a worked example.
#
# For SCOPE=system apps this script already runs as root — no sudo needed.
set -euo pipefail

# fallbacks so the script also works standalone (without kiwi)
KIWI_SCOPE="${KIWI_SCOPE:-user}"
if [[ $KIWI_SCOPE == system ]]; then
    KIWI_PREFIX="${KIWI_PREFIX:-/usr/local}"
else
    KIWI_PREFIX="${KIWI_PREFIX:-$HOME/.local}"
fi
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

APP=my-tool   # keep in sync with NAME in kiwi.manifest

# Copy next to the target, then rename: a full disk or a kill in between
# leaves the old file or folder as it was, never half of the new one.
put() { # mode source target
    mkdir -p "$(dirname "$3")"
    install -m "$1" "$2" "$3.new" && mv -fT "$3.new" "$3"
}
put_dir() { # source target
    [[ -e $2 || ! -d $2.old ]] || mv -T "$2.old" "$2"      # stopped between the two renames below
    mkdir -p "$(dirname "$2")"; rm -rf "$2.new"
    cp -r "$1" "$2.new"
    rm -rf "$2.old"; [[ ! -e $2 ]] || mv -T "$2" "$2.old"
    mv -T "$2.new" "$2"; rm -rf "$2.old"
}

do_install() {
    # --- CLI tool example -------------------------------------------------
    put 755 "$SRC/bin/$APP" "$KIWI_PREFIX/bin/$APP"
    # put_dir "$SRC/lib" "$KIWI_PREFIX/lib/$APP"      # a whole folder

    # --- GTK GUI example (uncomment) ---------------------------------------
    # kiwi exports KIWI_GUI=0 where the GUI cannot run — skip GUI parts then:
    # if [[ "${KIWI_GUI:-1}" == 1 ]]; then
    #     put 755 "$SRC/gui/$APP-gui" "$KIWI_PREFIX/bin/$APP-gui"
    #     put 644 "$SRC/data/$APP.desktop" "$KIWI_PREFIX/share/applications/$APP.desktop"
    # fi

    # --- GNOME extension example (SCOPE=user, TYPE=gnome-extension) --------
    # UUID="my-ext@kiwi-network"
    # EXT_DIR="$HOME/.local/share/gnome-shell/extensions/$UUID"
    # put_dir "$SRC/src" "$EXT_DIR"
    # gnome-extensions enable "$UUID" || true   # takes effect after re-login

    # --- system config / services example (SCOPE=system) --------------------
    # put 600 "$SRC/conf/wg0.conf" /etc/wireguard/wg0.conf
    # put 644 "$SRC/systemd/$APP.service" /etc/systemd/system/$APP.service
    # systemctl daemon-reload && systemctl enable --now "$APP.service"
    :
}

do_update() {
    # most tools can simply reinstall; add migrations here if needed
    do_install
}

do_uninstall() {
    rm -f "$KIWI_PREFIX/bin/$APP"
    # rm -f "$KIWI_PREFIX/bin/$APP-gui" "$KIWI_PREFIX/share/applications/$APP.desktop"
    # gnome-extensions disable "$UUID" || true; rm -rf "$EXT_DIR"
    # systemctl disable --now "$APP.service" || true; rm -f /etc/systemd/system/$APP.service

    # Only on --purge: an ordinary uninstall leaves the user's configuration
    # alone, so reinstalling later picks up where they left off.
    if [[ "${KIWI_PURGE:-0}" == 1 ]]; then
        : # rm -rf "$HOME/.config/$APP"   (or /etc/$APP for KIWI_SCOPE=system)
    fi
    :
}

case "${1:-install}" in
    install)   do_install ;;
    update)    do_update ;;
    uninstall) do_uninstall ;;
    *) echo "usage: $0 install|update|uninstall [--purge]" >&2; exit 1 ;;
esac
