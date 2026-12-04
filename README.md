# Mutagen for macOS

A native macOS front end for the local [Mutagen](https://mutagen.io) daemon.
Manage synchronization sessions, port forwards and Mutagen projects from a
SwiftUI app that talks to the official `mutagen` CLI — no private protocol fork.

![Sync Sessions](docs/assets/sync-sessions.png)

## Install

1. Install the Mutagen CLI (required):

   ```bash
   brew install mutagen-io/mutagen/mutagen
   ```

2. Install the app from a [GitHub Release](https://github.com/ConvolutedDog/mutagen-app/releases):

   - download `MutagenApp-<version>.dmg` (preferred) or the `.zip`
   - drag **Mutagen** into Applications
   - launch it once; if macOS warns about an unidentified developer, wait for a
     notarized release or build from source below

3. Optional Homebrew Cask (after the formula is published):

   ```bash
   brew install --cask mutagen-app
   ```

The app shell remains a client of the CLI you already trust. Closing the main
window keeps Mutagen in the menu bar.

> **Distribution note:** production downloads should be Developer ID–signed and
> notarized. See [docs/distribution.md](docs/distribution.md). Until those
> credentials are configured, Release artifacts may be ad-hoc signed and are
> intended for development verification only.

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
- **First-run guidance**: if the Mutagen CLI is missing, the UI shows the
  Homebrew install command with copy/retry instead of a blank window.
- **Resizable three-column layout**: drag the dividers between the sidebar, list
  and detail columns; widths are persisted.
- **Menu bar mode**: closing the main window removes the Dock icon and keeps the
  menu bar item; Sessions, Ports and Projects are available as submenus.
- **Isolated demo data**: 13 sync sessions, 4 port forwards and 2 projects in a
  separate daemon, without touching the real `~/.mutagen` data.
- **In-app updates**: checks GitHub Releases, verifies the SHA-256 checksum,
  installs the new app and relaunches it (requires a public repository).
- **Tests and CI**: core checks, an isolated-daemon smoke test, and GitHub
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
| Mutagen CLI | 0.18+ |
| Swift (from source) | 6.0+, Xcode 16 or matching Command Line Tools |
| swift-format (from source) | Formatting and CI; usually provided by Xcode 16 |

## Build from source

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

# Zip + DMG (notarizes when Apple credentials are configured)
./build-script.sh release-artifacts 0.2.0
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

- `CI`: formatter check, core checks, release build, app artifact upload and
  the demo smoke test.
- `Auto Format`: runs `swift-format` on pushes to non-`main` branches and commits
  the result.
- `Release`: publishes a GitHub Release for `v*` tags (or a manual dispatch),
  including zip/DMG artifacts and SHA-256 checksums. This is the only shipping
  channel (no App Store). Developer ID signing and notarization run when
  repository secrets are configured.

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
packaging/           Entitlements and Homebrew Cask template
docs/                Architecture, development, testing and distribution
build-script.sh      Build, test, demo, preview, DMG and CI helper
.github/workflows/   CI and automatic formatting
```

## Documentation

See [`docs/`](docs/README.md) for the full documentation:

- [Architecture](docs/architecture.md)
- [Development and build](docs/development.md)
- [Feature reference](docs/features.md)
- [Distribution and notarization](docs/distribution.md)
- [Data sources and demo](docs/data-and-demo.md)
- [In-app updates](docs/updates.md)
- [Testing and CI](docs/testing.md)
- [QA and regression checklist](docs/qa-checklist.md)
- [Troubleshooting](docs/troubleshooting.md)
- [Contributing](CONTRIBUTING.md)

## License

[MIT](LICENSE)

This project is an independent community client. It is not affiliated with
Mutagen / Docker, Inc.

## Known limitations

- The app depends on the locally installed `mutagen` CLI; it does not implement
  the native gRPC protocol.
- Demo SSH and Docker endpoints are paused synthetic addresses and do not verify
  real remote connectivity.
- Column resizing, save panels, sheet alerts and menu bar interactions are
  verified manually; automated checks focus on core logic.
- In-app updates require the GitHub repository and its releases to be public.
- Gatekeeper-ready distribution needs Developer ID signing and notarization
  secrets; without them, CI still publishes ad-hoc artifacts for verification.
- CI runs on a `macos-15` runner and installs Mutagen through Homebrew for the
  smoke test.
