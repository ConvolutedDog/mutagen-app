# Development

## Prerequisites

| Requirement | Notes |
| --- | --- |
| macOS 14+ | The package declares `.macOS(.v14)` |
| Swift 6 toolchain | Xcode 16 or matching Command Line Tools |
| `mutagen` CLI | 0.18+ for live and demo modes |
| `swift-format` | Available through `xcrun --find swift-format` in Xcode 16 |

The project intentionally supports a Command Line Tools-only setup. There is no
XCTest bundle; the test target is a normal executable.

## Build and launch

```bash
./build-script.sh build            # debug
./build-script.sh build release    # release
./build-script.sh run              # build, bundle and launch (debug)
./build-script.sh run release      # build, bundle and launch (release)
./build-script.sh bundle           # package .app without launching
./build-script.sh open             # package and open
```

The app must be launched from an `.app` bundle for keyboard focus and sheets to
work correctly. `build-script.sh` handles the bundle, resource bundle, icon and
ad-hoc code signature.

## The build script

Run `./build-script.sh help` for the authoritative list.

| Command | Purpose |
| --- | --- |
| `build [debug\|release]` | Compile the Swift package |
| `run [debug\|release]` | Build, package and launch |
| `bundle [debug\|release]` | Package the `.app` bundle |
| `open [debug\|release]` | Package and open the bundle |
| `test` | Run the zero-dependency test suite |
| `check [debug\|release]` | Tests + build (CI entry point) |
| `fmt` | Format `Sources/`, `Tests/`, `Tools/` in place |
| `fmt --check` | Lint formatting without modifying files |
| `preview [dir]` | Render UI previews into `build/previews` |
| `clean` | Remove `.build/` and `build/` |
| `status` | Show environment, artifacts and daemon state |
| `state [debug\|release\|demo]` | Print the state the app reads |
| `daemon [start\|stop\|status\|list]` | Control the normal Mutagen daemon |
| `demo [start\|stop\|clean\|state]` | Isolated demo daemon and seeded data |
| `smoke` | Integration test for demo seeding (13/4/2) |
| `fixtures [debug\|release]` | Launch against bundled sample data |
| `bridge [debug\|release]` | Build the Go bridge, if present |
| `dmg [debug\|release]` | Build a drag-and-drop DMG under `build/dist/` |
| `release-artifacts <version>` | Zip + DMG, with signing/notarization when configured |

Distribution details live in [distribution.md](distribution.md).

## Data directories

| Mode | Daemon data | Local store |
| --- | --- | --- |
| Normal live | `~/.mutagen` | `local-store.json` |
| Demo | `build/demo/data` | `local-store-demo.json` |
| Fixtures | no daemon access | `local-store-fixtures.json` |
| Smoke | `build/smoke/data` (temporary) | `local-store-smoke.json` (temporary) |

`MUTAGEN_DATA_DIRECTORY` overrides the daemon directory.
`MUTAGEN_APP_PROFILE` selects the local store filename and is also used by the
app to label demo mode.

## Formatting

The repository uses `swift-format` with [`.swift-format`](../.swift-format):

- 2-space indentation;
- 100-column lines;
- existing line breaks preserved;
- trailing commas in multi-element collections.

```bash
./build-script.sh fmt
./build-script.sh fmt --check
```

`fmt --check` runs `swift-format lint --strict`. CI uses this mode; unformatted
code fails the workflow.

## CI workflows

### `.github/workflows/ci.yml`

Triggers on pushes to `main`, pull requests and manual dispatch.

| Job | Steps |
| --- | --- |
| Format check | Checkout, verify toolchain, `fmt --check` |
| Unit checks | `./build-script.sh test` |
| Release build | `check release`, `bundle release`, upload `MutagenApp-release.zip` |
| Demo smoke test | Install Mutagen, run `./build-script.sh smoke` |

### `.github/workflows/format.yml`

Triggers on pushes to non-`main` branches and manual dispatch. It:

1. runs `./build-script.sh fmt`;
2. commits changed sources as `style: apply swift-format`;
3. pushes the commit back to the branch.

`main` is protected by the format-check job instead of auto-commit. A push made
with the workflow's `GITHUB_TOKEN` does not retrigger workflows, so there is no
formatting loop.

### `.github/workflows/release.yml`

Triggers on `v*` tags and manual dispatch with a tag/version input.

1. validates the tag (for example `v0.2.0`);
2. injects `APP_VERSION` and `APP_BUILD` into the bundle;
3. runs `check release` and packages the `.app`;
4. creates `MutagenApp-<version>.zip` and a SHA-256 checksum;
5. creates or updates a GitHub Release with both files.

If a release already exists for the tag, the workflow uploads the new files with
`--clobber` instead of failing.

The in-app updater consumes these assets. It requires the repository and release
to be public; see [updates.md](updates.md) for the asset contract and install
flow.

## Release packaging

`bundle release` produces:

```text
build/MutagenApp.app/
  Contents/MacOS/MutagenApp
  Contents/Resources/AppIcon.icns
  Contents/Resources/MutagenApp_MutagenUI.bundle
  Contents/Info.plist
```

The bundle is ad-hoc signed unless a different signing identity is added to the
script.

The bundle version defaults to `0.0.1` / build `1`. Override it for a release:

```bash
APP_VERSION=0.2.0 APP_BUILD=17 ./build-script.sh bundle release
```

The release workflow reads the version from the tag (`v0.2.0` → `0.2.0`) and
uses the GitHub run number as `CFBundleVersion`.

## Adding a feature

1. Add or extend the core model/command builder in `MutagenCore`.
2. Add a backend method that invokes the CLI through `MutagenCLI`.
3. Add draft state and duplicate validation if the operation creates data.
4. Add the SwiftUI controls in the relevant sheet/detail view.
5. Add a check in `Tests/MutagenCoreChecks` when the behaviour is testable
   without a daemon.
6. Run:
   ```bash
   ./build-script.sh fmt
   ./build-script.sh test
   ./build-script.sh check release
   ./build-script.sh smoke
   ```
7. Update the relevant document in `docs/`.

## Notes for contributors

- The zero-dependency test runner deliberately avoids XCTest. Keep new tests as
  functions registered from `Tests/MutagenCoreChecks/main.swift`.
- Avoid `@State` in new views. The macOS 27 SDK in this toolchain declares it
  as a macro and the plugin is not available; use a small `ObservableObject`
  and `@StateObject` instead (see `RenameSheet`, `ArchiveActionsModel`,
  `CopyFeedbackModel`).
- Do not hard-code personal home directories in fixtures or tests. Use
  `/Users/example`, `/Users/me`, `example.com` or temporary directories.
- The SwiftPM progress output is attached to the terminal; the script filters
  only linker noise and sandbox warnings.

