# Mutagen for macOS — Development Docs

This directory is the entry point for working on the app. The source comments
focus on implementation details; these documents explain how the pieces fit
together and how to build, test and release the app.

## Documentation index

| Document | Contents |
| --- | --- |
| [architecture.md](architecture.md) | Module layout, data flow, daemon access, local state |
| [development.md](development.md) | Environment setup, build/run/package commands, CI |
| [features.md](features.md) | UI behaviour and every supported Mutagen operation |
| [distribution.md](distribution.md) | Signing, notarization, DMG, Homebrew, public-launch checklist |
| [data-and-demo.md](data-and-demo.md) | Live / demo / fixture data, seeding and cleanup |
| [updates.md](updates.md) | GitHub release checking, verified download, self-install |
| [testing.md](testing.md) | Test harness, core checks, smoke test, CI and manual QA |
| [qa-checklist.md](qa-checklist.md) | Full regression checklist for re-auditing every reported issue |
| [troubleshooting.md](troubleshooting.md) | Common failures and how to diagnose them |
| [qa-checklist.md](qa-checklist.md) | Regression checklist and remaining manual checks |
| [audit-plan.md](audit-plan.md) | Batch plan for polish, correctness and release readiness |
| [conversations/01-original-session.md](conversations/01-original-session.md) | First session: original requirements and execution log |
| [conversations/02-continuation.md](conversations/02-continuation.md) | Continuation session: layout, duplicates, YAML, tests, CI |

## What the app does

- Lists and controls `mutagen sync` sessions.
- Lists and controls `mutagen forward` sessions.
- Creates, starts, pauses and stops `mutagen project` sessions.
- Exposes advanced CLI options that are useful but hidden by default.
- Validates duplicate names, endpoint pairs and listener ports before creating.
- Exports sessions and forwards as project-format YAML.
- Keeps a local archive of terminated sessions so they can be restored.
- Runs as a menu bar app after the main window is closed.
- Guides first-run users when the Mutagen CLI is missing.

## Repository map

```text
Sources/
  MutagenCore/        Models, CLI wrapper, local store, projects, YAML export
  MutagenUI/          SwiftUI views and reusable components
  MutagenApp/         App entry point, menu bar, diagnostic modes
Tests/
  MutagenCoreChecks/  Zero-dependency executable test suite
Tools/
  RenderPreviews/     Offscreen UI screenshot renderer
Resources/Branding/   App icon source and .icns
packaging/            Entitlements and Homebrew Cask template
build-script.sh       Build, test, demo, preview, DMG and CI helper
.github/workflows/    CI and automatic formatting
```

## Requirements

- macOS 14+
- Swift 6 toolchain (Xcode 16 or Command Line Tools)
- `mutagen` 0.18+ for live and demo modes
- `swift-format` for formatting (`xcrun --find swift-format`)

## Most-used commands

```bash
./build-script.sh build debug
./build-script.sh run
./build-script.sh test
./build-script.sh fmt
./build-script.sh fmt --check
./build-script.sh smoke
./build-script.sh check release
./build-script.sh demo
./build-script.sh state demo
```

See [development.md](development.md) for the complete command reference.

## Screenshots

![Sync sessions](assets/sync-sessions.png)

![Port forwards](assets/port-forwards.png)

![Projects](assets/projects.png)

