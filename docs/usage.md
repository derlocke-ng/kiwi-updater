# Using kiwi

## Everyday commands

```bash
kiwi list                  # every app this machine knows about
kiwi list --check          # the same, and ask each app's repository for updates
kiwi search vpn            # find an app in every registered catalog
kiwi info <app>            # what it is, what it installs, whether it needs root
kiwi install <app>         # install an app (or several)
kiwi update                # update everything that has a new release
kiwi uninstall <app>       # remove an app; --purge also removes its settings
kiwi-gui                   # the desktop app, "Kiwi Apps"
```

`kiwi install` needs an app name, or `--all` to install every app of every
catalog. `kiwi update` without a name updates everything that is installed.

## Before you install or update

Installing an app runs that app's `install.sh`. These commands show what will
happen first:

```bash
kiwi info --installer <app>    # print the script an install would run, per part if they differ
kiwi diff <app>                # what an update changes, including the script
kiwi install <app> --dry-run   # scope, source, version and script — and do nothing
```

To stay on a version until you decide otherwise:

```bash
kiwi pin <app> v1.2.0          # stay on v1.2.0
kiwi unpin <app>               # follow new releases again
```

## When something is wrong

```bash
kiwi doctor                    # missing tools, stale locks, version mismatch, bad list files, timers
kiwi version                   # this copy and the root-owned copy
```

`kiwi doctor` exits with a non-zero code when it finds something.

### An app that is no longer in any list

An app you installed stays installed when its catalog is removed, or when
the catalog drops it. `kiwi list` then shows it with
`[no longer in any list]`, and `kiwi list --porcelain` names its source as
`no longer listed`.

- `kiwi uninstall <app>` removes it. It runs the app's own uninstaller from
  the copy kiwi kept, so it also works offline.
- kiwi does not check, update or install it while no list names its source.
  `kiwi update <app>` says so and exits with 1; `kiwi update` leaves it out.
- To get updates again, list its source: `kiwi add <url>`, or add the
  catalog again. The URL is in the message `kiwi update <app>` prints.

### An update that failed

When an app's update fails, kiwi puts the files of the installed release back
by running that release's installer again. If that fails as well, kiwi says
`REPAIR REQUIRED`, `kiwi list` shows the app as partly installed, and
`kiwi doctor` names it. Fix the cause (a full disk, a missing package), then
run `kiwi update <app>`.

An update of kiwi itself is prepared next to the installed files and switched
in one step. If the new kiwi does not start, the old one stays.

## All commands

| Command | What it does |
|---|---|
| `kiwi list [--check] [--no-sync]` | Every known app. `--check` also asks for updates; `--no-sync` stays offline. |
| `kiwi search <term>` | Search names, descriptions, components, categories, tags and URLs. |
| `kiwi info [--installer] <app>` | Details, dependencies, why it needs root; `--installer` prints the script. |
| `kiwi install <app>… \| --all` | Install. Also re-installs an installed app. |
| `kiwi update [<app>…]` | Update the named apps, or everything installed. Its last line counts every app: up to date, pinned, updated, in no list any more, waiting for root, could not be checked, failed. |
| `kiwi uninstall <app>… [--purge]` | Remove; `--purge` also removes the app's settings and data. |
| `kiwi check` | Asks every installed app's source. Exit code `0`: all asked, nothing to update. `10`: updates are available. `1`: no update found, but some app could not be checked. The apps it could not check are named. |
| `kiwi diff <app>` | Commits, files and installer changes an update would bring. Each part is compared with its own target; exits 1 when a comparison could not be made. |
| `kiwi pin <app> <tag>` / `kiwi unpin <app>` | Stay on a version / follow releases again. |
| `kiwi add <git-url>` | Track one repository directly, without a catalog. |
| `kiwi add --system <https-url>` | Let root install and update this repository (asks for your password). |
| `kiwi catalog add <url>` / `list` / `remove <url>` | Manage catalogs. See [Catalogs](catalogs.md). |
| `kiwi sync` | Fetch catalogs and app details now. |
| `kiwi self-update` | Update kiwi itself (the background updates do this too). |
| `kiwi doctor` | Check the installation. |
| `kiwi trust <app>` | Forget the signing key kiwi pinned for an app; `--system` for its root part. See [Security](security.md). |
| `kiwi catalog trust <name>` | Forget the signing key kiwi pinned for a catalog; `--system` for root's. See [Catalogs](catalogs.md#signed-catalogs). |
| `kiwi version` | Show the version of this copy and of the root-owned copy. |

Options can go anywhere on the line. `--` ends the options.

| Option | Effect |
|---|---|
| `--user`, `--system` | Only that part (scope) of an app. |
| `--cli-only`, `--gui` | Install without or with the app's desktop parts. kiwi remembers the choice for updates. |
| `--dry-run` | With `install`, `update`, `uninstall` and `self-update`: say what would happen, change nothing. Any other command refuses it and does nothing. |
| `--force` | Run the installer even when nothing changed; uninstall even if the uninstaller fails. |
| `--purge` | With `uninstall`: also remove settings and data. |
| `--quiet`, `--notify` | Less output; a desktop notification after updates. |

## Scopes: the user part and the root part

Each app says in its manifest which parts it has:

- **user** — installed into `~/.local`, runs as you, never needs root;
- **system** — installed as root into `/usr/local`, `/etc` and `/var/lib`.

An app can have both. A catalog lists it once, and `kiwi list` shows one row.
An asterisk means part of it needs root:

```
NAME                 SCOPES       COMPONENTS             VERSION   STATUS
kiwi-killswitch      user+system* daemon cli gui gnome-… 0.2.3     installed
* needs root for part of the install
```

`sudo kiwi …` reaches root's program, which works on the system part only:
`sudo kiwi install <app>` installs the root part and nothing into root's
home, and `--user` is refused there. (A kiwi installed for root, with
`get-kiwi.sh` run as root, is root's own kiwi and has both.)

`kiwi info <app>` shows why an app needs root, before you are asked for a
password. What root may install, and when it asks, is described in
[Security](security.md).

## Kiwi Apps (the desktop app)

`kiwi-gui` shows the same apps as `kiwi list`. On the left you choose what to
look at: **All Apps**, **Installed**, **Updates**, **Activity**, or one of the
categories. On the right are the apps as cards, one to four beside each other,
depending on the width of the window. Each has its version and its buttons:
**Open** for an app with a window, **Update** or **Install**, and a menu with
Reinstall, Uninstall and Details.

![Kiwi Apps: the categories on the left; on the right the apps as cards, three beside each other, with Open, Update and Install buttons](images/kiwi-apps.png)

The search looks through all apps, whichever category is chosen. The menu next
to it changes the order: by category; updates first, then what is installed; or
by name. By category, All Apps shows the first six apps of each category, and a
click on the category's heading shows all of them. Until you choose an order,
it is by category with more than 24 apps and updates first with fewer.
**Update All** installs every update; to leave one out, use the **Updates**
page.

**Install** asks first: what, from whom, which version, and for whom.
An app with a part that installs as root gets a dialog that says why and names
the release and its commit.

![The question before an app is installed](images/kiwi-apps-question.png)

A click on an app opens its page: its add-ons, its pictures, and the details,
which are license and signature, what the app installs inside and outside your
home directory, what it needs, its installer, what an update changes, the
README, and the field that pins it to a version. The arrows on a picture show
the next and the previous one; a click on it shows it full size. The arrow at
the top left, Alt+Left or the mouse's back button returns to where you were:
the category, the search, or the app an add-on belongs to.

![The page of Kiwi Proxy: its providers with an Install button each, and its pictures](images/kiwi-apps-details.png)

**Add-ons**, such as the providers of Kiwi Proxy, are on the page of the app
they belong to, not among the apps, unless they have an update. The search finds
them too, and leads to that page with the add-on marked. **Installed** next to
an add-on offers to remove it.

**Updates** lists what is new, from which version to which. Untick what should
wait; the button says how many it updates. Apps that could not be checked,
were not installed completely or are pinned are listed below.

![The Updates page with one update ready](images/kiwi-apps-updates.png)

**Activity** shows what was installed, updated and removed, also by the
background updates, and why something failed, with **Retry**. It reads
`~/.local/share/kiwi-updater/activity`, which `kiwi` writes since 3.4.0. For
apps that were last changed before that, **Earlier** shows when that was.

In a narrow window the left side, the apps and an app's page take turns.

Clicks are queued: install several apps in a row and they run one after the
other, in as few password prompts as possible. The list first shows what is
installed, then fills in which apps have updates.

While an install, update or uninstall runs, a strip above kiwi's output shows
what is running and how many of its apps are done, next to a kiwi slice that
fills as they finish. The output below it is `kiwi`'s own, unchanged.

The gear button opens Preferences:

- **Updates**: "Update in the background" shows when kiwi's timer last updated
  your apps and when it does so next, and switches it on or off
  (`systemctl --user enable --now kiwi-updater.timer`, or `disable`). The parts
  of apps that run as root have their own rules, see
  [Security](security.md).
  "Check while open" — Kiwi Apps checks for updates by itself
  every minute, 5, 15 or 30 minutes, or every hour while its window is open,
  the same as pressing Refresh. It only shows what is new; you still press
  Update. The default is to check when you open it and when you press Refresh. A check never
  starts while an install or update is running.
- **Packages**: what kiwi does when an app needs a package this system does
  not have (the `auto-deps` setting, see [Settings](#settings)). Kiwi Apps
  has no terminal to ask in, so "Ask first" shows the install command in the
  output instead.
- **Appearance**: the app icon in the app grid, the dash and the window. Pick
  one of the kiwi-icons colourways and styles, or an icon of your own: put a
  PNG or SVG file in `~/.config/kiwi-updater/icons/` (the folder button opens
  it) and open Preferences again. Updates of kiwi keep your choice.
- **Window**: when you close it while it works, Kiwi Apps finishes that work
  first. It keeps its size; Reset goes back to
  the default size. "Show output while working" is on by default; switched
  off, a job shows only the strip with the kiwi, and kiwi's output opens by
  itself if the job fails. The output button in the header opens it at any
  time.

These choices are in `~/.config/kiwi-updater/settings.json` and
`window.json`. (`settings`, without `.json`, is kiwi's own file; see
[Settings](#settings).) Versions before 2.9.0 kept them in `gui.conf`, which
2.9.0 moves over.

![Preferences: Updates, Packages, Appearance (app icon and style) and Window](images/kiwi-apps-preferences.png)

**Sources**, the second page of Preferences and an entry in the menu (☰), adds
and removes catalogs, like `kiwi catalog add` and `remove` (see
[Catalogs](catalogs.md)).

The menu also has "Check This Install", which runs `kiwi doctor` and shows
what it found, then Help and About.

![Preferences, Sources: the registered Kiwi catalog and a field for another one](images/kiwi-apps-sources.png)

Kiwi Apps needs GTK 4 and libadwaita 1.5 or newer. It uses the `kiwi` command
for everything, so whatever it shows, `kiwi` can do from a terminal.

## Background updates

The install enables one user timer, `kiwi-updater.timer`. It runs
`kiwi update --all` as you: 10 to 25 minutes after you log in, and within
15 minutes after 0:00, 6:00, 12:00 and 18:00. If the computer was asleep at
that time, the run comes when it wakes up.

- User parts are updated directly.
- Root parts — including kiwi's own root-owned copy — are updated through the
  passwordless helper, but only to releases signed by the key root pinned for
  that app. Anything else waits for your next `kiwi update` in a terminal,
  where you type your password.
- In manual mode, the timer leaves all root parts for your next
  `kiwi update`.

There is no root timer, unless you chose timer mode: then root has
`kiwi-updater-root.timer`, which updates the root parts shortly after boot and
then every six hours, half an hour before your timer. Your timer updates the
user part of an app after it. See [Install](install.md).

A run that reaches none of your apps' sources is normal when the computer is
offline, and is not reported as a failure. When no source has answered for
3 days, in at least 4 runs, updates are not arriving: a firewall, a VPN or a
kill switch may block the way. From then on `kiwi-updater.service` shows as
failed, a notification says so once a day, and `kiwi doctor` names the date
since when. This ends with the first run that reaches a source.

`kiwi doctor` also says when kiwi last looked for updates. It reports a
problem when that was 3 days ago or more, and when the timer is switched on
but has no next run. Kiwi Apps shows the days on its Updates page.

Root's helper is called on every run, also when nothing looks new from your
side. Root decides by its own lists, and this run refreshes its copies of the
catalogs.

Check it with `systemctl --user status kiwi-updater.timer` or `kiwi doctor`.

Switch it off with `systemctl --user disable --now kiwi-updater.timer`. It
stays off when kiwi is updated. The same holds for the Kiwi catalog: once you
have removed it, an update does not add it again.

## Settings

`kiwi config` shows and changes kiwi's settings. There is one so far:

| Setting | Default | Effect |
|---|---|---|
| `auto-deps` | `ask` | What kiwi does when an app needs a package that is not installed. `ask`: show the install command and ask. `yes`: install it without asking. `no`: only show the command. |

```bash
kiwi config                    # show the settings
kiwi config auto-deps yes      # install missing packages without asking
kiwi config --system auto-deps yes   # the same for root apps (asks for your password)
```

Your settings are in `~/.config/kiwi-updater/settings`, root's are in
`/etc/kiwi-updater/settings`. In Kiwi Apps, Preferences → Packages →
"Missing packages" changes your `auto-deps`.

Whatever the setting, kiwi never installs packages during a background
update. On read-only systems (Fedora Atomic with `rpm-ostree`, openSUSE Leap
Immutable with `transactional-update`) it always asks first, because the
packages are only there after a restart.

kiwi also reads these environment variables. Root ignores all of them except
`KIWI_UNATTENDED`.

| Variable | Default | Effect |
|---|---|---|
| `KIWI_LOCK_WAIT` | `20` | Seconds to wait when another kiwi is running (usually the timer). |
| `KIWI_NET_TIMEOUT` | `180` | Seconds before a network git call is given up. |
| `KIWI_FETCH_JOBS` | `4` | How many repositories are asked at the same time. |
| `KIWI_GUI` | detected | `0` or `1`: force installs without or with desktop parts. |
| `KIWI_UNATTENDED` | unset | `1`: never ask for a password (the timer sets this). |

## For scripts

- `kiwi check` exits `0` when every installed app was asked and none has an
  update, `10` when updates are available, and `1` when it found no update
  but could not check every app. With `10`, apps it could not check are
  named on standard error. An app counts as not checked when its source does
  not answer, or when a list pins it to a tag or branch the source does not
  have.
- `kiwi install` and `kiwi update <app>` exit `1` when an app that was named
  could not be reached, also when others in the same call went through.
  `kiwi update` without names (the timer's call) leaves unreachable apps
  for the next run and exits `0`. It exits `1` when no source of any
  installed app has answered for 3 days; see
  [Background updates](#background-updates).
- `kiwi sync` exits `1` when a catalog or an app's details could not be
  fetched; the cached copies stay in use. `kiwi catalog add` exits `1` when
  the catalog was registered but could not be fetched.
- `kiwi list --no-sync --check` is refused: `--check` asks every source.
- `kiwi list --porcelain` prints one tab-separated line per app. Fields are
  only ever added at the end, never moved:

  | # | Field | # | Field |
  |---|---|---|---|
  | 1 | name | 10 | tags |
  | 2 | scopes | 11 | clone directory |
  | 3 | components | 12 | why it needs root |
  | 4 | status | 13 | scopes it is installed in |
  | 5 | version | 14 | pinned ref |
  | 6 | repository URL | 15 | icon (manifest `ICON`) |
  | 7 | description | 16 | where the entry comes from |
  | 8 | release it would update to | 17 | root lists this source (`1`/`0`; empty for user-only apps) |
  | 9 | category | 18 | title (manifest `TITLE`) |
  | | | 19 | the app it is an add-on of |
  | | | 20 | desktop entry that opens it (manifest `DESKTOP_ID`) |

  Status is one of `installed`, `update-available`, `partial`,
  `not-installed`, `unreachable`.
- `kiwi info --porcelain <app>` and `kiwi catalog list --porcelain` print
  `key=value` lines and tab-separated lines. `target_user=` and
  `target_system=` are the commits the two parts would be installed at,
  `target_ref_user=` and `target_ref_system=` their releases; a part the app
  does not have is empty. `pinned=` is the pin in your list, `pinned_system=`
  the one in root's. The fifth field of a catalog's line says who registered
  it: `user`, `system` or both. `depends_target_system=` names the commits of the apps
  that would be installed as root along with it (`name=commit`).
- `--expect <app>:<user|system>=<commit>`, with `install` and `update`, runs
  that part's installer only if the release to install is that commit.
  Otherwise nothing runs and the command fails. It can be given several times.
