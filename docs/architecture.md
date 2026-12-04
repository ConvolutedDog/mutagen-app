# Architecture

## High-level data flow

```text
mutagen daemon
      │  gRPC over a Unix socket
      ▼
 mutagen CLI ── JSON / plain text ──► MutagenBackend ──► AppStore ──► SwiftUI
                                          │                 │
                                          │                 └── LocalStore
                                          └── create / pause / resume / terminate
```

The app never implements Mutagen's gRPC protocol. It shells out to the
`mutagen` binary and parses the CLI's JSON or list output. This keeps the app
compatible with the daemon version installed on the user's machine and avoids
maintaining a protobuf client.

## Targets

| Target | Type | Responsibility |
| --- | --- | --- |
| `MutagenCore` | library | Models, CLI wrapper, backend, local store, project discovery, YAML export, duplicate checks |
| `MutagenUI` | library | SwiftUI views, reusable components, theme, preview renderer support |
| `MutagenApp` | executable | App lifecycle, menu bar, launch options, diagnostic modes |
| `RenderPreviews` | executable | Renders the views into PNG files with `ImageRenderer` |
| `MutagenCoreChecks` | executable | Zero-dependency test runner |

`Package.swift` uses Swift tools 6.0 and compiles the targets in Swift 5
language mode. The Command Line Tools installation on the development machine
does not ship XCTest or the Swift Testing macro plugin, which is why the tests
are a normal executable rather than an XCTest bundle.

## Core types

- `SyncSession`, `SyncEndpoint`, `SyncStatus`, `SyncSettings` — synchronization
  state as reported by the daemon.
- `ForwardingSession`, `ForwardingEndpoint` — port-forwarding state.
- `MutagenProject`, `MutagenProjectConfiguration` — project metadata and
  discovered `mutagen.yml` files.
- `ArchivedSession` — the client-side recipe used to restore a terminated
  session.
- `DaemonStatus` — version, PID, data directory and active-session count.
- `SessionDraft`, `ForwardingDraft`, `ProjectDraft` — editable form state that
  also generates CLI commands and YAML.

## Backend

`MutagenBackend` owns a `MutagenCLI` instance. Reads run in a detached task;
the UI never blocks on the CLI.

```text
AppStore.reload()
  └── MutagenBackend.load(projectSearchRoots:)
        ├── mutagen sync list -l --template={{json ...}}
        ├── mutagen forward list -l --template={{json ...}}
        ├── ProjectDiscovery.discover(...)
        └── mutagen daemon version
```

Create, pause, resume, flush, reset and terminate operations are individual CLI
invocations. Failures are converted into user-facing messages and shown as a
toast; the list is reloaded afterwards.

## AppStore

`AppStore` is a `@MainActor` `ObservableObject`. It holds:

- session, forwarding and project arrays;
- daemon status and load errors;
- the current sidebar section, search text and filters;
- selection IDs for each section;
- draft form state and the currently presented sheet;
- local aliases, archived sessions and extra project directories;
- the resolved data source and the data-source badge state.

It refreshes automatically on a timer while no sheet is open and no load is in
progress. A sheet deliberately pauses auto-refresh so typing is not interrupted
by a list replacement.

## LocalStore

The daemon cannot rename a session and forgets terminated sessions, so the app
stores client-side state in:

```text
~/Library/Application Support/MutagenApp/local-store.json
~/Library/Application Support/MutagenApp/local-store-<profile>.json
```

The file contains:

- `aliases`: local display names keyed by session identifier;
- `archived`: recipes for terminated sync sessions;
- `projectDirectories`: extra folders scanned for `mutagen.yml`.

`MUTAGEN_APP_PROFILE` selects an isolated file, e.g. `demo` uses
`local-store-demo.json`. The demo profile is how the app keeps demo aliases and
archive entries away from real data.

## Project discovery

A Mutagen project is just a directory containing `mutagen.yml`. There is no
global registry, so the app scans:

- the process working directory;
- common workspace folders under the home directory;
- every directory the user added, stored in `projectDirectories`.

When a project is running, Mutagen writes a sibling `mutagen.yml.lock` file with
the project identifier. The app reads that lock file to decide whether a
project is running and matches sessions through the
`io.mutagen.project=<identifier>` label.

## UI structure

`RootView` is a three-column `HStack`:

1. `SidebarView` — section switcher, search, daemon health, data-source badge.
2. A list column — `SessionListView`, `ForwardingListView`,
   `ProjectListView` or `ArchivedListView`.
3. A detail column — the corresponding detail view or an empty state.

The sidebar and list widths are draggable and persisted in `UserDefaults`
(`mutagen.layout.sidebarWidth`, `mutagen.layout.listWidth`). The detail column
takes the remaining width.

The app uses a single `Window` scene with id `main`, not a `WindowGroup`, so
`openWindow` reuses the existing window instead of creating stacked copies.

## Menu bar

The app uses both a `WindowGroup` and a `MenuBarExtra`. `AppDelegate`:

- switches to `.regular` activation when the main window is shown;
- allows the last window to close without terminating;
- switches to `.accessory` after the last window closes;
- handles reopen events from the Dock or menu bar.

The menu bar menu shows session/port/project counts, can reopen the main
window, create a session or quit. Sessions, ports and projects are exposed as
three submenus; each item opens the corresponding detail. Closing the main
window switches the activation policy to `.accessory` (no Dock icon), while
reopening moves the window to the active Space.

## Data source policy

`DataSourcePolicy.resolve()` reads `MUTAGEN_APP_DATA_SOURCE`:

- `fixtures`, `fixture`, `sample`, `samples` → bundled sample data;
- `live` or anything else → the daemon.

Demo mode is not a `DataSource`; it is a live daemon pointed at an isolated
directory with `MUTAGEN_APP_PROFILE=demo`. The UI labels it **Demo data**.
Fixtures are labelled **Sample data**, and a custom live directory is labelled
**Isolated daemon**.

## Diagnostics

`MutagenApp` supports:

- `--dump-state` — print the daemon state the app reads;
- `--dump-yaml <name>` — print project-format YAML for a sync/forward session;
- `--section <sync|forwarding|projects|archived>` — open a section directly;
- `--open-new-session` — open the create sheet after launch;
- `--hide-window-after-launch` — exercise the menu-bar path;
- `--data-directory <path>` and `--profile <name>` — isolated daemon/profile.

These options are used by `build-script.sh`, the preview renderer and manual
smoke tests.

