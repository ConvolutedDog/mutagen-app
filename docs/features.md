# Features

## Empty states

Empty sync, port-forward and project lists show a short explanation and a
primary **New…** button, matching the header plus control. Filter/search misses
keep the explanatory empty state without a create action.

## First-run Mutagen CLI setup

If the app cannot find a `mutagen` binary (common when launched from Finder with
a minimal `PATH`), the list banner switches to a warning and the detail column
shows an install card with three choices:

1. **Download from GitHub** — official Darwin archive into
   `~/Library/Application Support/MutagenApp/cli/` (no Homebrew required);
2. **Install with Homebrew** — runs `brew install mutagen-io/mutagen/mutagen`;
3. **Install it yourself** — copyable Homebrew command plus the official guide;

plus a **Retry** action that re-probes managed, Homebrew, and system prefixes
without relaunching.

Once the CLI is available, the normal session lists load as usual.

## Three-column window

The main window has three resizable columns:

1. Sidebar — section switcher, search, daemon health, data-source label.
2. List — sync sessions, port forwards, projects or archive.
3. Detail — endpoints, activity, traffic, YAML preview and actions.

The divider between sidebar and list and the divider between list and detail
are draggable. Widths persist in `UserDefaults`:

- `mutagen.layout.sidebarWidth` (default 232)
- `mutagen.layout.listWidth` (default 408)

The detail column takes the remaining width. Endpoint chips and port-forward
routes shrink or truncate instead of wrapping.

## Synchronization sessions

The list shows status, endpoint transport, ignore summary, conflicts and
labels. Available operations:

- create / edit / rename
- pause / resume
- flush / reset
- terminate (adds a restorable entry to the archive)
- open either endpoint in the file browser
- export YAML

### Advanced sync options

The create/edit sheet exposes the `mutagen sync create --help` options behind
an **Advanced Options** toggle:

- paused creation
- labels
- `--no-global-configuration`
- additional configuration files
- hash algorithm, entry count and staging size limits
- probe / scan / stage modes
- symlink / watch / permissions modes
- ignore syntax
- default file/directory mode, owner and group
- compression
- alpha- and beta-specific overrides

## Port forwarding

The forwarding list shows the local listener, the remote transport and the
number of open connections. Supported operations:

- create / edit / pause / resume / terminate
- SSH, Docker and unix-socket destinations
- socket overwrite mode, owner, group and permission mode
- source- and destination-specific socket overrides

Paused demo forwards display **Paused**, not Disconnected.

Creating or editing a forwarding session keeps the sheet open until the CLI
finishes. The footer shows a spinner while the command runs and a red error
message if it fails, so an SSH timeout or unreachable Docker host is visible
instead of silently returning to an empty list. A remote source is labelled as
a reverse forward.

## Projects

A project is a directory containing `mutagen.yml`. The app:

- discovers projects in common workspace folders and user-added directories;
- reads the `mutagen.yml.lock` file to detect a running project;
- shows sync and forward counts and the raw YAML;
- starts, restarts, pauses, resumes, flushes, resets and terminates projects;
- opens a built-in YAML editor and can run a named project command;
- exports/copies the project YAML.

The **New Project** sheet generates a valid project file with an optional sync
entry and optional port forward.

## Duplicate protection

Mutagen itself allows some duplicates; the app blocks the ones that are almost
always accidental:

| Operation | Duplicate key |
| --- | --- |
| New / edited sync session | display name or endpoint pair (including reversed pair) |
| New / edited port forward | display name or local listener endpoint |
| New project | project directory already known |
| Restore archived session | name or endpoint pair already live |

For a sheet, the warning appears as an alert and the sheet stays open. For a
restore from the archive, the archive entry is kept and an error toast is shown.

## YAML export

Every session, forward, archived session and project can be exported:

- `Copy YAML` — clipboard;
- `Export YAML…` — `NSSavePanel` with a `.yml` filename.

Session exports use the Mutagen project configuration format:

```yaml
sync:
  "website":
    alpha: "/Users/example/Sites/website"
    beta: "deploy@example.com:/srv/website"
    mode: "two-way-safe"
    ignore:
      vcs: true
      paths:
        - "node_modules"
```

Forward exports use:

```yaml
forward:
  "postgres":
    source: "tcp:localhost:15432"
    destination: "deploy@example.com:22:tcp:localhost:5432"
    socket:
      overwriteMode: "overwrite"
      permissionMode: "0600"
    configurationSource:
      socket:
        owner: "src-user"
    configurationDestination:
      socket:
        group: "staff"
```

The exported file can be started with:

```bash
mutagen project start -f exported.yml
```

The diagnostic CLI `--dump-yaml <name>` emits the same document.

## Data-source labels and counts

The sidebar footer separates version/PID from resource counts:

```text
v0.18.1 · PID 4537
13 sessions · 4 ports · 2 projects
Demo data
```

Pluralization is handled by `Format.plural` (`1 session`, `0 sessions`,
`2 projects`). The data-source label is:

- **Live data** — normal `~/.mutagen`;
- **Demo data** — `MUTAGEN_APP_PROFILE=demo`;
- **Sample data** — bundled fixtures;
- **Isolated daemon** — a custom `MUTAGEN_DATA_DIRECTORY`.

The list banner explains the active source, and demo mode explicitly says
**Showing demo data**.

## Menu bar

Closing the last window keeps the process alive and switches it to the menu
bar. The Dock icon disappears; only the menu bar status item remains.

The `MenuBarExtra` shows:

- daemon/version/data-source status;
- **Sessions (n)** submenu with each session and its state;
- **Ports (n)** submenu with each forward and its state;
- **Projects (n)** submenu with each project and its state;
- **Show Mutagen**;
- **Check for Updates…**;
- **New Sync Session…** / **New Port Forward…** / **New Project…**;
- **Quit Mutagen**.

The header rows use SF Symbols that match the main window: a checkmark for a
running daemon, the Live-data radio waves glyph, and per-session status icons
instead of plain grey text.

Each category row has the native submenu chevron. Selecting an item opens the
main window on the active Space, switches to the matching section and selects
the item.

Session and forward submenu items show a coloured status dot and expose basic
actions: Show Details, Pause/Resume, Flush, Reset and Terminate for sync
sessions; Show Details, Pause/Resume and Terminate for forwards. Project rows
expose Start/Restart, Pause, Resume, Flush, Reset and Terminate.

The menu bar icon is a trimmed template image so it matches the visual weight
of other status items.

Show Mutagen / Dock reopen go through `MainWindowPresenter`, which activates the
app, moves the window onto the current Space (including full-screen Spaces) and
cancels any pending switch back to the accessory Dock policy. Auto-refresh is
paused while the status menu is open, and identical daemon snapshots are not
republished, so the menu is less likely to rebuild underneath a click on a
secondary desktop.

The app also uses the blue Mutagen icon in the Dock, the About panel and the
menu bar.

## In-app updates

The app checks `ConvolutedDog/mutagen-app` GitHub Releases:

- silently on launch, at most once every six hours;
- manually from the app menu, the menu bar or the update banner.

When a newer release exists, the sheet shows release notes and an **Install
Update** action. The updater downloads the zip and checksum, verifies SHA-256,
checks the bundle version/identifier/code signature, then replaces the app and
reopens it. See [updates.md](updates.md) for the full flow and limitations.

## Launch options

| Option | Purpose |
| --- | --- |
| `--data-directory <path>` | Use an isolated daemon data directory |
| `--profile <name>` | Use an isolated local store |
| `--fixtures` | Use bundled sample data |
| `--section <name>` | Open `sync`, `forwarding`, `projects` or `archived` |
| `--open-new-session` | Open the create sheet after launch |
| `--hide-window-after-launch` | Exercise the menu bar path |
| `--dump-state` | Print the daemon snapshot and exit |
| `--dump-yaml <name>` | Print project-format YAML and exit |

