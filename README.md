# Mutagen for macOS

A native macOS front end for the local [Mutagen](https://mutagen.io) daemon.
It manages synchronization sessions, port forwards and Mutagen projects with
SwiftUI and talks to the daemon through the `mutagen` CLI rather than shipping a
private gRPC client.

![Sync Sessions](docs/assets/sync-sessions.png)

## Features

- **Sync Sessions**: create, edit, rename, pause/resume, flush, reset, terminate
  and restore archived sessions.
- **Port Forwards**: local, SSH, Docker and Unix-socket transports; create,
  edit, pause/resume and terminate.
- **Mutagen Projects**: discover `mutagen.yml`, create projects, start, restart,
  pause, resume, flush, reset and terminate, and edit YAML in the app.
- **Advanced options**: the most useful `sync create` / `forward create` CLI
  flags live behind a collapsible advanced panel.
- **Duplicate protection**: checks for duplicate names, endpoint pairs and
  listener ports before creating, editing or restoring a session.
- **YAML export**: copy or export sessions, archived sessions, port forwards and
  projects as project-format YAML.
- **Resizable three-column layout**: drag the dividers between the sidebar, list
  and detail columns; widths are persisted.
- **Menu bar mode**: closing the main window keeps the app running, and the menu
  bar item can reopen it.
- **Isolated demo data**: 13 sync sessions, 4 port forwards and 2 projects in a
  separate daemon, without touching the real `~/.mutagen` data.
- **In-app updates**: checks `ConvolutedDog/mutagen-app` releases, verifies the
  SHA-256 checksum, installs the new app and relaunches it.
- **Tests and CI**: 61 core checks, an isolated-daemon smoke test, and GitHub
  Actions for formatting, testing and release builds.

## Screenshots

### Sync Sessions

![Sync Sessions](docs/assets/sync-sessions.png)

### Port Forwards

![Port Forwards](docs/assets/port-forwards.png)

### Projects

![Projects](docs/assets/projects.png)

## Requirements

| Dependency | Version / notes |
| --- | --- |
| macOS | 14 or newer |
| Swift | 6.0+, Xcode 16 or matching Command Line Tools |
| Mutagen CLI | 0.18+ for live and demo modes |
| swift-format | Formatting and CI; usually provided by Xcode 16 |

## Quick start

```bash
# Debug build
./build-script.sh build

# Build, package and launch
./build-script.sh run

# Run the core checks
./build-script.sh test

# Isolated-daemon integration smoke test (13 sync / 4 forwards / 2 projects)
./build-script.sh smoke

# CI entry point: tests + release build
./build-script.sh check release
```

The app reads the real daemon in `~/.mutagen` by default. To run against demo
data:

```bash
./build-script.sh demo
```

`demo` starts a separate daemon under `build/demo` and never modifies real
sessions.

## Data sources

| Mode | Daemon directory | UI label | Use case |
| --- | --- | --- | --- |
| Live | `~/.mutagen` | Live data | Normal use |
| Demo | `build/demo/data` | Demo data | Demos, screenshots, manual QA |
| Fixtures | no daemon | Sample data | Offscreen preview rendering |

Inspect the demo daemon with:

```bash
./build-script.sh state demo
```

Note that `state debug` and `state release` are build configurations, not data
sources. Both read the real `~/.mutagen` daemon, so identical output is expected.

## Demo data

`./build-script.sh demo` creates:

- 4 base sync sessions;
- 8 paused SSH/Docker protocol combinations;
- 3 standalone port forwards (SSH and Docker, paused);
- 2 projects: `aurora` (running, paused) and `design-system` (stopped).

Steady state:

```text
13 sessions · 4 ports · 2 projects
```

Re-running `demo` does not duplicate data. Clean up with:

```bash
./build-script.sh demo stop
./build-script.sh demo clean
```

## Testing and CI

### Local

```bash
./build-script.sh fmt --check
./build-script.sh test
./build-script.sh smoke
./build-script.sh check release
```

The test suite is a normal executable and does not require XCTest or Swift
Testing, so it also works with Command Line Tools only.

### GitHub Actions

- `CI`: formatter check, 61 core checks, release build, app artifact upload and
  the demo smoke test.
- `Auto Format`: runs `swift-format` on pushes to non-`main` branches and commits
  the result.
- `Release`: publishes a GitHub Release for `v*` tags (or a manual dispatch),
  including the zipped app and a SHA-256 checksum.

## Build and release

```bash
./build-script.sh bundle release
```

Output:

```text
build/MutagenApp.app/
  Contents/MacOS/MutagenApp
  Contents/Resources/AppIcon.icns
  Contents/Resources/MutagenApp_MutagenUI.bundle
  Contents/Info.plist
```

The bundle currently uses an ad-hoc signature. Distribution requires a
Developer ID signature and notarization.

Release builds can inject the bundle version without editing the plist:

```bash
APP_VERSION=0.2.0 APP_BUILD=17 ./build-script.sh bundle release
```

The release workflow derives these values from the tag, for example `v0.2.0`
becomes `CFBundleShortVersionString=0.2.0`.

## Project structure

```text
Sources/
  MutagenCore/       Models, CLI wrapper, LocalStore, projects, YAML export
  MutagenUI/         SwiftUI views and components
  MutagenApp/        App entry point, menu bar, diagnostic modes
Tests/
  MutagenCoreChecks/ Zero-dependency test executable
Tools/
  RenderPreviews/    Offscreen UI screenshot renderer
Resources/Branding/  App icon source and .icns
docs/                Architecture, development, testing and conversation history
build-script.sh      Build, test, demo, preview and CI helper
.github/workflows/   CI and automatic formatting
```

## Documentation

See [`docs/`](docs/README.md) for the full documentation:

- [Architecture](docs/architecture.md)
- [Development and build](docs/development.md)
- [Feature reference](docs/features.md)
- [Data sources and demo](docs/data-and-demo.md)
- [In-app updates](docs/updates.md)
- [Testing and CI](docs/testing.md)
- [Troubleshooting](docs/troubleshooting.md)
- [First session record](docs/conversations/01-original-session.md)
- [Continuation session record](docs/conversations/02-continuation.md)

## Known limitations

- The app depends on the locally installed `mutagen` CLI; it does not implement
  the native gRPC protocol.
- Demo SSH and Docker endpoints are paused synthetic addresses and do not verify
  real remote connectivity.
- Column resizing, save panels, sheet alerts and menu bar interactions are
  verified manually; automated checks focus on core logic.
- In-app updates require the GitHub repository and its releases to be public;
  the current private repository cannot be read by distributed builds.
- CI runs on a `macos-15` runner and installs Mutagen through Homebrew for the
  smoke test.
