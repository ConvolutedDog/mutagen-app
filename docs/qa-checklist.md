# QA and Regression Checklist

This checklist collects every reported bug, feature request and follow-up from
the implementation sessions. Use it to re-audit the app. `[x]` means the change
was implemented and verified locally; `[ ]` is a manual or environment-specific
check that still needs attention.

## 1. Version and build metadata

- [x] Sidebar header shows `Version 0.0.1`.
- [x] Menu bar header shows `Mutagen 0.0.1`.
- [x] `CFBundleShortVersionString` defaults to `0.0.1`.
- [x] Release workflow injects the version from a `v*` tag.
- [x] `release-artifacts` produces zip + DMG + SHA-256 under `build/dist/`.
- [ ] Create the first real `v0.0.1` GitHub Release in a **public** repository.

## 2. Three-column layout

- [x] Sidebar, list and detail columns are present.
- [x] The list column default is 408 pt (previously 328).
- [x] Sidebar and list dividers are draggable.
- [x] Widths persist across launches.
- [x] Detail column takes the remaining width.
- [x] Long endpoint and route strings truncate instead of wrapping.
- [x] Detail action bar no longer truncates the session title.
- [x] Minimum window size lowered to 960×640 for smaller displays.
- [ ] Re-check at the minimum window size and after multiple resizes on a real display.

## 3. Sync sessions

- [x] Removed the pencil/arrow next to the session title.
- [x] Bidirectional mode uses the stacked `arrow.left.arrow.right` symbol.
- [x] Create, edit, rename, pause, resume, flush, reset and terminate work.
- [x] Terminated sessions can be archived and restored.
- [x] Advanced `sync create` options are available in the create/edit sheet.
- [x] Duplicate names and endpoint pairs are rejected.
- [x] Editing excludes the session itself from duplicate checks.
- [x] Restoring checks for a live duplicate and keeps the archive entry on conflict.
- [x] Create/edit keeps the sheet open while the CLI runs and shows errors inline.
- [ ] Verify duplicate alerts and inline errors in the actual sheet UI.
- [ ] Verify a real SSH/Docker sync matrix; the demo matrix is intentionally paused.

## 4. Port forwards

- [x] The plus button opens the New Port Forward sheet.
- [x] Create, edit, pause/resume and terminate are wired to the CLI.
- [x] Source and destination semantics are labelled.
- [x] Remote source shows a `Reverse forward` hint.
- [x] The sheet stays open while the CLI runs.
- [x] The footer shows a progress indicator during create/edit.
- [x] Failure shows a red inline error instead of silently returning.
- [x] Success closes the sheet, selects the new forward and reloads the list.
- [x] Duplicate names and duplicate local listener ports are rejected.
- [ ] Test a valid Local to SSH forward against a real reachable host.
- [ ] Test a deliberately unreachable SSH/Docker destination and confirm the timeout/error is visible.
- [ ] Confirm the new forward appears in the list immediately after success.
- [ ] Confirm no success/failure message is lost behind the sheet.

## 5. Projects

- [x] The plus button opens the New Project sheet.
- [x] Project YAML generation and overwrite protection work.
- [x] Discovery reads `mutagen.yml` and `mutagen.yml.lock`.
- [x] Start, restart, pause, resume, flush, reset and terminate are wired.
- [x] Duplicate project folders are rejected.
- [x] Project YAML can be copied or exported.
- [ ] Verify a real project start/stop cycle against a non-demo project.

## 6. Menu bar, Dock and windows

- [x] Menu bar icon was trimmed and rendered as a template image (~18–22 pt hit target).
- [x] Closing the last main window switches to `.accessory` (no Dock icon).
- [x] Reopening restores `.regular` and shows the window.
- [x] The app uses a single `Window` scene; repeated Show Mutagen must reuse it.
- [x] `MainWindowPresenter` moves windows to the active Space / full-screen Space.
- [x] Pending accessory switches are cancelled when presenting again.
- [x] Auto-refresh skips identical snapshots so the status menu is not rebuilt every 5s.
- [x] Auto-refresh pauses while the status menu is open (`onAppear`/`onDisappear`).
- [x] Background reloads no longer flip `isLoading` (avoids menu-bar click drops).
- [x] The menu has Sessions / Ports / Projects rows with counts and submenu chevrons.
- [x] Session/forward/project submenu actions are wired.
- [x] Check for Updates is available from the app menu and menu bar.
- [x] Menu header uses SF Symbols for daemon / Live data / resource counts (not grey plain text).
- [x] Menu offers New Sync Session, New Port Forward and New Project.
- [x] File menu commands include the same three create actions with shortcuts.
- [ ] Manual: from a **non-main Space**, click the status item repeatedly for ~30s and confirm the menu always opens.
- [ ] Manual: from a full-screen Space, choose Show Mutagen and confirm the window appears on that Space.
- [ ] Manual: close the window, wait for Dock icon to disappear, Show Mutagen again — only one window.
- [ ] Manual: exercise nested Pause/Resume/Terminate actions on demo data.

## 7. Counts and grammar

- [x] Sync, port and project counts are separate.
- [x] Version/PID and resource counts are on separate lines.
- [x] `1 session` uses singular.
- [x] `0 ports` and `0 projects` use standard English plural for zero.
- [x] The menu uses category labels (`Sessions (1)`, `Ports (0)`, `Projects (0)`) to avoid ambiguity.
- [x] Product decision: keep standard English plural for zero.

## 8. Demo and fixture data

- [x] Demo seeds 13 sync sessions, 4 forwards and 2 projects.
- [x] Protocol matrix covers SSH x SSH, SSH x local, local x SSH and Docker combinations.
- [x] Demo is idempotent on repeated runs.
- [x] Demo is isolated under `build/demo`.
- [x] Demo labels show `Demo data` and `Showing demo data`.
- [x] `state demo` and `demo state` read the demo daemon.
- [x] Fixtures use `Sample data`.
- [x] `smoke` asserts 13 sync / 4 forwards / 2 projects.
- [ ] Run `demo` and `smoke` after every release candidate push.

## 9. YAML export

- [x] Sync session, archived session, port forward and project export.
- [x] Copy and save-panel actions are wired.
- [x] Exported sync and forward YAML were accepted by `mutagen project start --paused`.
- [ ] Exercise the save panel manually.
- [x] Advanced options (including labels and alpha/beta overrides) map to project-schema YAML keys.
- [x] Forward export includes `socket` plus `configurationSource` / `configurationDestination` when set.
- [x] Sidebar search filters sync by name/path/host/labels and forwards by name/endpoints/labels.
- [ ] Round-trip an exported project through `mutagen project start` on a real host.

## 10. In-app updates

- [x] Checks GitHub `releases/latest` for `ConvolutedDog/mutagen-app`.
- [x] Compares semantic numeric versions.
- [x] Shows an update banner and sheet.
- [x] Downloads zip + SHA-256 asset.
- [x] Verifies checksum, version, bundle identifier and code signature.
- [x] Installs through a detached backup/replace/relaunch script.
- [x] Supports `MUTAGEN_UPDATE_TOKEN` for development only.
- [x] Release workflow publishes zip/DMG and checksums on `v*` tags.
- [x] Missing-asset / rate-limit / no-release error copy is covered by unit checks.
- [x] Re-download overwrite no longer fails when the temp zip already exists.
- [x] The repository is **public** so anonymous `releases/latest` checks work.
- [x] First `v0.0.1` release publishes zip/DMG + checksums the updater expects.
- [ ] Test the real check/download/install flow from `~/Applications` against a newer tag.
- [ ] Confirm clear errors when the GitHub API is rate-limited interactively.

## 11. First-run / missing CLI

- [x] Missing Mutagen CLI shows a setup card with copyable Homebrew command.
- [x] Retry re-probes Homebrew prefixes without relaunching.
- [x] Unit checks cover CLI rediscovery and `isMutagenMissing` for fixtures.

## 12. CI, formatting and release

- [x] `.gitignore` covers SwiftPM, build output, demo data, previews and editor state.
- [x] `.swift-format` is configured and `fmt --check` passes.
- [x] CI runs format, core checks, release build and demo smoke.
- [x] Auto-format workflow exists for non-main branches.
- [x] Release workflow runs on `v*` tags and manual dispatch (GitHub Releases only; no App Store).
- [x] Optional Developer ID / notarization secrets are supported when present.
- [ ] Push the repository to GitHub and confirm every workflow is green.
- [ ] Confirm a `v*` tag publishes assets the updater can consume.

## 13. Documentation and privacy

- [x] Main README and all docs are English.
- [x] Architecture, development, features, distribution, data/demo, testing, updates and troubleshooting docs exist.
- [x] Conversation records are documented and redacted.
- [x] No personal usernames, home paths or IPs remain in source/docs.
- [x] Relative documentation links are valid.
- [ ] Re-read the docs after the first real release and update version examples.

## Commands for a re-audit

```bash
./build-script.sh fmt --check
./build-script.sh test
./build-script.sh check release
./build-script.sh smoke
./build-script.sh demo
./build-script.sh state demo
./build-script.sh release-artifacts 0.0.1
```

Expected local results:

```text
77 passed, 0 failed
check passed
smoke passed: 13 sync, 4 forwards, 2 projects
```

## Manual Space / menu-bar script

```bash
# Leave the app in menu-bar-only mode, then switch Spaces and click the icon.
./build-script.sh run
# In the UI: close the main window, move to another Space / full-screen app,
# click the Mutagen status item 10+ times, then Show Mutagen.
```

## External blockers

1. The GitHub repository must be public with a `v*` release before in-app updates work for end users.
2. A real end-to-end Port Forward test needs a reachable SSH/Docker host.
3. Full-screen / multi-Space menu-bar behaviour still needs a short manual pass after each UI change in `MutagenApp.swift`.
4. Gatekeeper-ready downloads need Developer ID signing + notarization; ad-hoc GitHub artifacts are fine for early testing if users right-click → Open.
