# Testing

## Harness

`Tests/MutagenCoreChecks` is a normal Swift executable, not an XCTest bundle.
The project is developed with Command Line Tools, which do not ship XCTest or
the Swift Testing macro plugin. A non-zero exit status still fails CI.

Run it with:

```bash
./build-script.sh test
```

## Current checks (80)

| Area | Coverage |
| --- | --- |
| Endpoint URLs | local paths, `file://`, `~`, SSH, SSH port, Docker, invalid input |
| Sync commands | core flags, quoting, every advanced CLI option |
| Mutagen decoding | active/paused sessions, endpoint state, forwarding socket options |
| File browser | path joining, parent path, local listing, folder creation, file rejection |
| Port forwarding | local/SSH/Docker/unix URL parsing, draft round-trip, labels, socket options |
| Projects | YAML generation, file overwrite protection, discovery, lock state, catalog, orphan sessions |
| Duplicate checks | sync name/endpoints, forward name/listener, project folder, self-exclusion, restore |
| YAML export | session, archived session, forward (labels + socket sides), project, advanced option mapping |
| Session list filtering | sync filter/search (name/path/host/labels), forward search including labels |
| LocalStore | alias/archive/project-directory round-trip, corrupt file fallback |
| Data source | fixtures/live policy, display metadata, CLI rediscovery, snapshot equality |
| Menu bar presentation | daemon/data-source labels, plural resource summary, status symbols |
| AppStore | create, archive, edit, duplicate blocking, create forward, create project, missing-CLI flag |
| In-app updates | version comparison, release decoding, checksum parsing, repository URLs, error copy |

Formatting is checked separately with `./build-script.sh fmt --check`.

## Integration smoke test

```bash
./build-script.sh smoke
```

This starts an isolated daemon, seeds the demo data and asserts:

```text
13 sync sessions
4 forwarding sessions
2 project files
```

It then stops the daemon and deletes the temporary data and local store.

## CI checks

`.github/workflows/ci.yml` runs on `macos-15`:

1. **Format check** — `fmt --check`;
2. **Unit checks** — `test`;
3. **Release build** — `check release`, `bundle release`, upload artifact;
4. **Demo smoke test** — install Mutagen and run `smoke`.

`.github/workflows/format.yml` runs on non-`main` pushes and manual dispatch,
applies `swift-format` and commits the result.

## What is not covered automatically

The zero-dependency harness cannot drive AppKit UI. These are verified manually
with the demo app and `build/previews`:

- dragging the three column dividers;
- `NSSavePanel` export flow;
- duplicate warning alerts inside sheets;
- menu bar close/reopen behaviour;
- visual layout, truncation and responsive widths.

Real SSH and Docker connectivity is also manual: the demo matrix uses paused
synthetic endpoints so it can run without network access or containers.

## Manual QA checklist

1. `./build-script.sh demo`; verify `13 sessions · 4 ports · 2 projects` and
   **Demo data**.
2. Drag both dividers; restart the app and verify widths persist.
3. Open Port Forwards and Projects; confirm the seeded rows render.
4. Create a session with the same name or endpoints; confirm the alert and that
   the sheet stays open.
5. Restore an archived session whose name already exists; confirm the toast and
   that the archive entry is kept.
6. Export a sync session and a port forward; start each with
   `mutagen project start --paused -f`.
7. Check for updates against a public release; verify the banner/sheet and, on a
   writable copy of the app, the install-and-relaunch flow.
8. Close the main window; reopen it from the menu bar.
9. Run `./build-script.sh check release` and `./build-script.sh smoke`.

