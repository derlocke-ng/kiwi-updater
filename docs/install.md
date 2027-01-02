# Install

## Supported systems

Every push to kiwi-updater runs the full test suite and a real install over
the network on these systems.

| System | kiwi and CLI apps | GUIs (GTK 4, libadwaita 1.5+) | Updates of root apps without a password |
|---|---|---|---|
| Fedora Silverblue, Bluefin, Fedora | yes | yes | yes, for the `wheel` group |
| Debian 13, Ubuntu 24.04 and 26.04 | yes | yes | yes, for the `sudo` group |
| Arch, openSUSE Tumbleweed | yes | yes | yes, for the `wheel` group |
| Alpine | yes, with the GNU tools (see below) | yes | yes, with polkit installed |

Also tested, but not on every push:

| System | kiwi and CLI apps | GUIs | Updates of root apps without a password |
|---|---|---|---|
| Debian 12 | yes | no — libadwaita 1.2 is too old | yes, for the `sudo` group |
| openSUSE Leap 16.1 Immutable | yes | not tested yet | no — the image has no `wheel` or `sudo` group; kiwi uses manual mode |
| Ubuntu 22.04 | yes | no — libadwaita 1.1 is too old | no — polkit 0.105 is too old; kiwi uses manual mode |
| WSL2 | not tested yet | through WSLg, not tested yet | not tested yet |

kiwi 2.5.3 was also installed and used on desktop VMs (GNOME or KDE, a user
in the admin group) of Ubuntu 24.04 and 26.04, Debian 12 and 13, Fedora 45,
Arch, openSUSE Tumbleweed and openSUSE Leap 16.1 Immutable: installing kiwi,
setting up the root part, installing an app with a root part and an app that
needs a package.

When a GUI cannot run, kiwi installs the command-line part of an app and says
why. When a tool is missing, kiwi names the package for your distribution.

## Install kiwi

**Recommended.** The user part plus the root part, with one password prompt:

```bash
curl -fsSL https://raw.githubusercontent.com/derlocke-ng/kiwi-updater/main/get-kiwi.sh | bash
```

These lines download `get-kiwi.sh` from the `main` branch and run it. The
script then installs the latest release and refuses it unless it is signed by
kiwi-updater's release key, but nothing checks the script itself: you trust
GitHub and the `main` branch at that moment. To check first, use
[Install from a checked release](#install-from-a-checked-release).

**Minimal.** Only your home directory (`~/.local`). No root and no password,
ever:

```bash
curl -fsSL https://raw.githubusercontent.com/derlocke-ng/kiwi-updater/main/get-kiwi.sh | bash -s -- --minimal
```

**Manual mode.** The root part without the passwordless updates. Every change
to a root app then asks for your password:

```bash
curl -fsSL https://raw.githubusercontent.com/derlocke-ng/kiwi-updater/main/get-kiwi.sh | bash -s -- --with-system=manual
```

**Timer mode.** For a machine where no admin is logged in, such as a box you
only reach over SSH. In auto mode, root parts are updated from your own timer
through a helper that polkit lets an admin run only from an active session;
here there is none. Timer mode is manual mode plus one timer that root runs
itself:

```bash
curl -fsSL https://raw.githubusercontent.com/derlocke-ng/kiwi-updater/main/get-kiwi.sh | bash -s -- --with-system=timer
```

Root's timer, `kiwi-updater-root.timer`, updates the root parts every six
hours, to releases signed by the key it pinned for each app and nothing else.
There is no passwordless helper and no polkit rule in this mode, so nothing a
user process starts can make root run kiwi. Your own `kiwi update` asks for
your password, as in manual mode. For an app with both parts, your timer
updates the user part once root's timer has updated the root part.

`--with-system=auto` switches back, and `--with-system=manual` or
`--with-system=timer` switch again. Each is one command and can be run at any
time.

**Only as root.** On a machine where you work as root and have no other
account, run the same line as root (logged in as root, not through `sudo`):

```bash
curl -fsSL https://raw.githubusercontent.com/derlocke-ng/kiwi-updater/main/get-kiwi.sh | bash
```

Root then gets kiwi like any user does: the tool in `/root/.local/bin`, root's
own apps in `/root/.local`, root's lists in `/root/.config/kiwi-updater`.
Root's part is installed with it, in manual mode, because root needs no
password and so no passwordless helper. `kiwi` on root's command line starts
root's own kiwi, also when `/root/.local/bin` is not on the PATH, and every
command works: `kiwi search`, `kiwi info`, `kiwi install <app>`. Apps with a
root part are installed by root's part, without a prompt.

This is the unusual case. On a desktop, install kiwi as yourself; `sudo kiwi`
is then root's part alone, which installs, updates, removes and lists.

`get-kiwi.sh` clones kiwi-updater, checks that the newest release is signed by
kiwi-updater's release key, and runs that release's `install.sh`. It refuses a
release that is not signed by that key. See [Security](security.md).

Running the same line again is also the way out when kiwi no longer updates
itself. Your apps and lists stay as they are.

The [Kiwi Network catalog](https://github.com/derlocke-ng/kiwi-catalog) is
registered during the install. Try:

```bash
kiwi list
kiwi-gui
```

### What goes where

| Part | Location |
|---|---|
| `kiwi`, `kiwi-release`, `kiwi-gui` | `~/.local/bin` |
| Your lists and catalogs | `~/.config/kiwi-updater/` |
| Clones of your apps | `~/.local/share/kiwi-updater/repos/` |
| Background updates | `~/.config/systemd/user/kiwi-updater.timer` |
| Root's part of kiwi (root part only) | `/usr/local/libexec/kiwi-system`; `/usr/local/bin/kiwi` hands over to it |
| What root's part tells your kiwi | `/var/lib/kiwi-updater/state` |
| Root's lists, catalogs and pinned keys | `/etc/kiwi-updater/` |
| Clones of root apps | `/var/lib/kiwi-updater/repos/` |
| The passwordless update helper (auto mode) | `/usr/local/libexec/kiwi-system-update` and `/etc/polkit-1/rules.d/50-kiwi-updater.rules` |
| Root's update timer (timer mode) | `/etc/systemd/system/kiwi-updater-root.timer` and `.service` |
| Your pinned signing keys | `~/.config/kiwi-updater/signers/` |

Without the root part, nothing outside your home directory is written. On
Fedora Atomic systems `/usr` stays untouched; `/usr/local`, `/etc` and
`/var/lib` are writable there.

### Apps with a root part

Some apps have a root part, for example kiwi-killswitch (a firewall daemon
plus a desktop app). On a minimal install, `kiwi install kiwi-killswitch` sets
up the root part of kiwi first, with one password prompt.

## Install from a checked release

This route runs nothing before you have checked a signature. It needs `git`
and `ssh-keygen`.

```bash
git clone https://github.com/derlocke-ng/kiwi-updater.git
```

```bash
cd kiwi-updater
```

Check out the release you want, for example the latest one:

```bash
git checkout v3.2.2
```

Let git check the tag's signature against the key in the repository:

```bash
git -c gpg.format=ssh -c gpg.ssh.allowedSignersFile=.github/allowed_signers verify-tag v3.2.2
```

git answers with the key that signed the tag. For a release of kiwi-updater
it has to be this one:

```
Good "git" signature for derlocke-ng with ED25519 key SHA256:P0t8dY6NvQK097aDkh7jpZEJO7dqmx+vDnfwtNcdDTs
```

The key file and this page come from the same repository. The check is
independent only if you compare the fingerprint with one you got another way,
for example from an earlier installation (`kiwi info kiwi-updater` prints the
key its release is signed with).

Then run the script of that release. It takes the same options as above:

```bash
bash get-kiwi.sh
```

## From a copy, without a network

A system image can carry kiwi and set it up at the first start, without a
network. The copy is a git clone of kiwi-updater with the signed release tag
in it, for example:

```bash
git clone --depth 1 --branch v3.3.0 https://github.com/derlocke-ng/kiwi-updater.git /usr/share/kiwi-updater
```

Root has to own the folder and every folder above it, and nobody else may be
able to write there. Then, as root, for the root part:

```bash
bash /usr/share/kiwi-updater/install.sh install --with-system=timer --from-copy
```

`--with-system=auto` and `--with-system=manual` work the same way. And as the
user, for the user part:

```bash
bash /usr/share/kiwi-updater/install.sh install --from-copy
```

The root part checks the release's signature against kiwi's key, as it does
for a release from the network, and refuses a copy that fails. Later updates
come from kiwi's own address on GitHub.

## Packages per distribution

kiwi needs bash, git, GNU coreutils, util-linux (for `flock`), findutils and
awk. To check signatures it needs `ssh-keygen`: `get-kiwi.sh` and the root
setup stop without it, because they refuse to install a release of kiwi they
cannot check. For
passwordless updates of root apps it needs `pkexec`. Kiwi Apps, the desktop
app, needs GTK 4 and libadwaita for Python. Most desktops have almost all of
this already.

Copy the line for your system, then run the install command from
[Install kiwi](#install-kiwi). Each line installs everything above, including
Kiwi Apps.

**Fedora Silverblue, Bluefin, other Fedora Atomic systems:** everything is in
the base image. Nothing to install.

**Fedora:**

```bash
sudo dnf install git curl openssh-clients polkit python3-gobject libadwaita gtk4
```

**Debian 13, Ubuntu 24.04 and 26.04:**

```bash
sudo apt install git curl openssh-client pkexec python3-gi python3-gi-cairo gir1.2-adw-1 gir1.2-gtk-4.0
```

**Debian 12, Ubuntu 22.04** (no Kiwi Apps; their libadwaita is too old):

```bash
sudo apt install git curl openssh-client pkexec
```

**Arch:**

```bash
sudo pacman -S --needed git curl openssh polkit python-gobject libadwaita gtk4
```

**openSUSE Tumbleweed and Leap:** `pkexec` is a package of its own there and
is not installed by default. Without it, every change to a root app asks for
your password.

```bash
sudo zypper install git-core curl openssh-clients pkexec python3-gobject typelib-1_0-Adw-1 typelib-1_0-Gtk-4_0
```

**openSUSE Leap Immutable, Aeon, Kalpa:** the system is read-only and changes
with `transactional-update`. Restart afterwards.

```bash
sudo transactional-update pkg install git-core curl openssh-clients pkexec python3-gobject typelib-1_0-Adw-1 typelib-1_0-Gtk-4_0
```

**Alpine:** see [Alpine](#alpine) below.

`kiwi pkg-hint <need>…` prints the install command for the system you are on.
A need is `git`, `ssh-keygen`, `pkexec`, `gui`, `gnu-tools`, a command, or a
package name.

### Packages that apps need

An app names the commands it needs (`DEPENDS` in its manifest). When one is
missing, kiwi shows the install command for your system and asks before it
installs anything:

```text
kiwi-killswitch needs nft, which is not installed:
  sudo zypper install nftables iproute2 NetworkManager python3 python3-gobject
Install them now? [y/N]
```

To install such packages without being asked, turn on the setting
`auto-deps` (see [Settings](usage.md#settings)). kiwi never installs packages
during a background update. On read-only systems (Fedora Atomic with
`rpm-ostree`, openSUSE Leap Immutable with `transactional-update`) it always
asks, because the packages are only there after a restart.

### Alpine

Alpine uses BusyBox, which lacks options kiwi needs (`realpath -e`,
`flock -w`, `find -uid`). Install the GNU tools first:

```bash
doas apk add bash git coreutils util-linux findutils sed grep openssh-keygen
```

Without them, kiwi stops at once and prints this line.

### `~/.local/bin` on your PATH

Arch and Alpine do not put `~/.local/bin` on your `PATH`. Debian does it from
your next login. The installer tells you when it is missing. To add it:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
```

### Without systemd

On systems without a systemd user session (Alpine with OpenRC, WSL without
systemd, containers), kiwi installs normally but cannot run its background
updates. Run `kiwi update` yourself, or from cron.

## Uninstall

```bash
bash ~/.local/share/kiwi-updater/repos/kiwi-updater/install.sh uninstall
```

This removes kiwi from your home directory. Run from a terminal on a machine
with the root part, it removes that too, with your password. Your lists and the clones stay; add
`--purge` to remove them too. Apps you installed stay installed — uninstall
them first with `kiwi uninstall <app>` if you want them gone.
