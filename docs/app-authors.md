# Writing an app

A kiwi app is a git repository with two files in its root:

- [`kiwi.manifest`](https://github.com/derlocke-ng/kiwi-updater/blob/main/templates/kiwi.manifest) — what the app is;
- [`install.sh`](https://github.com/derlocke-ng/kiwi-updater/blob/main/templates/install.sh) — how to install, update and uninstall it.

Copy both templates and edit them. Then add the repository to a catalog
([Catalogs](catalogs.md)), or try it locally with `kiwi add <url>`.

## `kiwi.manifest`

```ini
NAME=my-tool
DESCRIPTION=Short description of my tool
VERSION=0.1.0
COMPONENTS=cli
CATEGORY=System
SCOPES=user
INSTALLER=install.sh
```

One `KEY=value` per line. A value runs to the end of the line, so put
comments on their own line, never after a value.

| Key | Meaning |
|---|---|
| `NAME` | What users type in `kiwi install <name>`. Letters, digits, `.`, `_`, `-`; must start with a letter or digit. |
| `DESCRIPTION` | One line. Shown in listings; `kiwi search` matches it. |
| `VERSION` | Your version. The release tag must be `v<VERSION>`. |
| `AUTHOR`, `HOMEPAGE`, `LICENSE` | Shown in the detail view. `HOMEPAGE` is clickable only if it is `https://`. |
| `COMPONENTS` | What the app installs, e.g. `cli gui daemon service gnome-extension config module`. Shown in listings and used to pick icons. |
| `CATEGORY` | One word for grouping: `Security`, `Network`, `Media`, `Development`, `Office`, `Files`, `Desktop`, `System`, or your own. |
| `TAGS` | Extra search words. |
| `SCOPES` | `user`, `system`, or `user system`. Default `user`. |
| `ROOT_REASON` | One sentence, shown before kiwi asks for a password. Write one whenever `SCOPES` includes `system`. |
| `DEPENDS` | Commands your installer needs (see below). |
| `ICON` | Repo-relative SVG or PNG, at most 1 MiB. |
| `SCREENSHOTS` | Repo-relative PNG, JPEG or WebP files, at most 4 MiB and 4096 px a side each. |
| `TITLE` | The name people see in Kiwi Apps, e.g. `My Tool`. Without it, Kiwi Apps makes one from `NAME`. |
| `HOST` | The kiwi app this one is an add-on of. Kiwi Apps shows it on that app's page. For `COMPONENTS=module` the first word of `DEPENDS` is used when there is no `HOST`. |
| `DESKTOP_ID` | The desktop entry Kiwi Apps' **Open** button starts, without `.desktop`, e.g. `org.example.MyTool`. Only for apps with `gui` in `COMPONENTS`, and only an entry your installer put in `~/.local/share/applications` or `/usr/local/share/applications`. Kiwi Network apps can leave it out: `eu.kiwinetwork.<Name>` is found by itself. |
| `ABOUT` | Repo-relative file shown as the long description. Default `README.md`; the first 64 KiB are shown. |
| `INSTALLER` | The installer, relative to the repository root. Default `install.sh`. Must be a regular file inside the repository (no `..`, no symlink). |

## `install.sh`

kiwi runs your installer from the repository root:

```bash
./install.sh install      # or update, or uninstall
```

once **per scope** your manifest declares, with these variables:

| Variable | Value |
|---|---|
| `KIWI_SCOPE` | `user` or `system` |
| `KIWI_PREFIX` | `~/.local` (user) or `/usr/local` (system) |
| `KIWI_APP_DIR` | absolute path of the clone |
| `KIWI_ACTION` | `install`, `update` or `uninstall` (same as `$1`) |
| `KIWI_GUI` | `1` or `0` — see below |
| `KIWI_PURGE` | `1` when the user asked for `--purge` (uninstall only) |
| `PATH` | starts with `$KIWI_PREFIX/bin`, so you can call what you just installed by name. For the system scope it is fixed: `/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin`. |

Rules of thumb:

- **Two scopes, two runs.** With `SCOPES=user system`, kiwi runs the script
  once as you with `KIWI_SCOPE=user` and once as root with
  `KIWI_SCOPE=system`. Do only that half each time. kiwi-killswitch's
  installer is a worked example.
- **Desktop parts.** When `KIWI_GUI=0`, skip your GUI: the machine has no
  GTK 4 / libadwaita 1.5+, or the user asked for `--cli-only`. kiwi does not
  skip anything for you.
- **Purge.** On `uninstall --purge` your script is also called as
  `./install.sh uninstall --purge`. Without `--purge`, leave the user's
  settings and data alone.
- **Fail loudly.** A non-zero exit means "not installed": kiwi keeps the
  previous version recorded and tries again next time.
- **A failed update.** Your script may have replaced some files and not
  others when it fails. kiwi then runs the `update` of the release that was
  installed, from that release's own checkout, to put its files back. If that
  fails too, the app is marked "repair required" in `kiwi list` (as partly
  installed) and `kiwi doctor`, and the next `kiwi update` runs the installer
  again.
- **Replace files in one step.** Better than being repaired is not breaking:
  write the new file or folder next to the old one, then rename it into
  place. The template's `put` and `put_dir` do that. If a failed run of your
  script leaves the installed version complete and working, services
  included, say `INSTALLER_STAGED=yes` in `kiwi.manifest`, and kiwi does not
  run the old installer again.
- **Root.** For the system scope your script already runs as root; don't call
  `sudo`.
- **Missing packages.** `kiwi pkg-hint <need>` prints the install command
  for the user's distribution (`git`, `ssh-keygen`, `gui`, `gnu-tools`, or
  any package name).

## Dependencies

`DEPENDS` lists commands your installer needs, e.g. `DEPENDS=podman git`.
kiwi checks each with `command -v`, in the `PATH` your installer will get,
and says what is missing before it runs anything.

When a command is missing, kiwi shows the command that installs its package
and asks whether to run it (the user's `auto-deps` setting, see
[Settings](usage.md#settings)). kiwi knows the package names of common
commands. For anything else, or to install more than the missing command
(a Python module, say), name the packages per package manager:

```ini
DEPENDS=nft ip nmcli python3
PACKAGES_DNF=nftables iproute NetworkManager python3 python3-gobject
PACKAGES_APT=nftables iproute2 network-manager python3 python3-gi
PACKAGES_PACMAN=nftables iproute2 networkmanager python python-gobject
PACKAGES_ZYPPER=nftables iproute2 NetworkManager python3 python3-gobject
PACKAGES_APK=nftables iproute2 networkmanager python3 py3-gobject3
```

If one `DEPENDS` command is missing, kiwi offers the packages of that list
that are not installed yet, for the user's package manager. `PACKAGES=` without a suffix is used when there is no
line for that manager. Fedora Atomic systems use `PACKAGES_DNF`, openSUSE Leap
Immutable uses `PACKAGES_ZYPPER`. Your installer can print the same hint
itself with `kiwi pkg-hint <command or package>…`.

When a missing word is the name of a **kiwi app**, kiwi installs that app
first. The kiwi-proxy plugins say `DEPENDS=kiwi-proxy podman`, so
`kiwi install kiwi-plugin-tor` brings kiwi-proxy along. `--dry-run`,
`kiwi info` and Kiwi Apps show which apps an install would bring.

This only happens where it is safe:

- **From your own catalog, or a list on the user's machine.** Another
  catalog cannot claim a name your app depends on.
- **In the same scope.** A user app never pulls in a root install, and root
  never installs a user app. kiwi prints the `kiwi install` command instead.
- **At install time.** An update does not add a dependency that a new version
  started to declare, and nothing removes a dependency later.

## Icons and screenshots

Ship your icon in your repository and name it in `ICON=`. Kiwi Apps draws it
from the clone; nothing is downloaded. Without one, the app gets a themed
icon for its category.

Kiwi Network apps take their icons from
[kiwi-icons](https://github.com/derlocke-ng/kiwi-icons): copy
`svg/classic/<app-id>.svg` into the repository and point `ICON=` at it. If the
app installs a desktop entry, use the same file there too.

## Releases

kiwi installs your newest **version tag**:

- a tag counts as a release if it matches `^v?[0-9]+(\.[0-9]+){0,3}$` —
  `v1`, `v1.2`, `1.2.3`, `v1.2.3.4`;
- `v2.0.0-rc1`, `nightly` or `wip` never count, so a pre-release never
  overtakes a release. Users can still ask for one with `ref=v2.0.0-rc1`;
- tags are compared by their numbers: `2.10` is newer than `2.9`, and `3.0`
  is newer than `v2.0`. You may change between the two spellings. Do not
  put the same number on two commits (`1.0` and `v1.0`): kiwi then takes
  the `v` one and tells the user;
- a repository without any version tag is followed at its default branch.

**Sign your release tags.** Root updates an app's root part without a password
only to tags signed by the key it pinned. Two commands, explained in
[Signed releases](signing.md):

```bash
kiwi-release setup --key ~/.ssh/my-tool-release    # once
kiwi-release tag --push                            # per release
```

## Moving your app to another address

A repository can move, for example to an organisation, and take another name.
Installations follow by themselves when three things are true:

1. the last release at the old address is signed, so that kiwi has your key
   pinned;
2. the first release at the new address is signed with the same key, and its
   version is not lower;
3. the catalog's entry names the old address:

   ```
   https://github.com/new-home/my-tool.git was=https://github.com/you/tool.git
   ```

With the next update, kiwi clones the new repository, checks the release
against the pinned key and runs its `install.sh update`. The user's settings
stay where they are. If your app has a new name, that script finds the files
of the old name in place: move the settings and remove the rest. If it fails,
the old release stays installed.

An app whose releases were never signed is not followed by the background
updates; `kiwi update <app>` does it when the user asks. A version the user
pinned stays at the old address, and so does an entry in a user's own list or
in another catalog for an app that is not installed yet: there is no key to
compare then.

Leave the old repository readable (GitHub's archive mode is fine).

## Check your app

```bash
kiwi add https://github.com/you/my-tool.git
kiwi info my-tool
kiwi info --installer my-tool
kiwi install my-tool --dry-run
kiwi install my-tool
```
