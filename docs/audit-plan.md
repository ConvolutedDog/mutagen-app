# Full audit execution plan

Goal: finish every code-side improvement that still blocks a solid GitHub-tagged
release experience. Manual-only items stay marked in `qa-checklist.md`.
No App Store path — `v*` tags publish GitHub Releases only.

## Spec

`docs/qa-checklist.md` is the binding checklist. Completed batches A–D already
landed in the working tree; Tasks 1–5 below are the residual code-side gaps.

## Global Constraints

- TDD on every behaviour change.
- English docs/UI strings.
- Do not push, tag, or publish.
- Do not require App Store / notarization.

## Completed earlier (do not redo)

- Batch A UI polish, Batch B logic, Batch C release path, Batch D verification.

## Task 1: Session list filtering helpers + forward label search

**Goal:** Make sync/forward list filtering pure and testable; forward search must
match labels the same way sync search does.

**Files:**
- Create: `Sources/MutagenCore/SessionListFiltering.swift`
- Modify: `Sources/MutagenCore/AppStore.swift` (delegate to helpers)
- Modify: `Tests/MutagenCoreChecks/AppStoreTests.swift` or new filter tests file
- Modify: `Tests/MutagenCoreChecks/main.swift` if a new file is registered

**Steps:**

1. Write failing tests:
   - sync filter `.attention` / `.paused` / `.active` / `.all` with fixture sessions
   - sync search matches name, path, host, labels
   - forward search matches name, endpoints, **and labels**
   - empty/whitespace query returns all (subject to sync filter)
2. Run the filter-related tests. Expected: FAIL because helpers/label search missing.
3. Implement `SessionListFiltering` with:
   - `matches(sync:filter:query:)`
   - `matches(forward:query:)` including label values
4. Wire `AppStore.filteredSyncSessions` / `filteredForwardingSessions` to helpers.
5. Re-run tests. Expected: PASS.
6. Commit: `fix: search forwards by labels and cover session list filters`

**Completion:** filter tests green; forward with label `env=ci` found by query `ci`.

## Task 2: Forward YAML socket configuration export

**Goal:** Exported forward YAML includes session `socket:` plus
`configurationSource` / `configurationDestination` socket blocks when present,
matching Mutagen project schema.

**Files:**
- Modify: `Sources/MutagenCore/YAMLExport.swift`
- Modify: `Tests/MutagenCoreChecks/DuplicateAndExportTests.swift`
- Modify: `docs/features.md` (forward export example)

**Steps:**

1. Write failing test: forward with global + source + destination socket options
   exports `socket:`, `overwriteMode`, `configurationSource`, `configurationDestination`.
2. Run export test. Expected: FAIL.
3. Implement append helpers in `YAMLExport.forwarding`.
4. Re-run. Expected: PASS.
5. Update features.md example.
6. Commit: `fix: export forward socket options in project YAML`

**Completion:** export test green; features doc shows socket keys.

## Task 3: Release docs + QA checklist residual code claims

**Goal:** Align distribution/QA docs with GitHub-tag-only release; mark newly
covered automated items; keep manual blockers explicit.

**Files:**
- Modify: `docs/qa-checklist.md`
- Modify: `docs/distribution.md` / `README.md` if wording still implies App Store
- Modify: `docs/testing.md` if filter/export coverage needs listing

**Steps:**

1. Grep docs for App Store / TestFlight claims that contradict GitHub-only.
2. Update qa-checklist: check off items covered by Tasks 1–2; refresh expected
   test count after suite grows.
3. No production code unless a doc claim is false — then fix the claim or code.
4. Commit: `docs: align QA and distribution with GitHub-tag releases`

**Completion:** docs consistent; checklist expected count matches suite.

## Task 4: Residual correctness sweep (updater, CLI, duplicates)

**Goal:** Close any remaining testable correctness gaps found in a focused sweep:
CLI rediscovery edge cases already covered; add any missing duplicate-message
helper coverage; verify update error mapping still green.

**Files:** as discovered — prefer tests first under `Tests/MutagenCoreChecks/`.

**Steps:**

1. Scan `UpdateController`, `MutagenCLI.rediscover`, duplicate helpers for
   untested branches that affect users.
2. For each real gap: failing test → minimal fix → green.
3. If no code gap remains after scan: add one regression test that locks a
   previously fixed behaviour (e.g. SnapshotDiff or WindowPresentationPolicy)
   only if coverage is thin; otherwise ledger `Ruling: no further code gaps`.
4. Commit only if code/tests change.

**Completion:** suite still green; ledger notes findings.

## Task 5: Full verification gate

**Goal:** Run the full local release candidate commands and record results.

**Commands:**

```bash
./build-script.sh fmt --check
./build-script.sh test
./build-script.sh check release
./build-script.sh smoke
```

**Expected:** format clean; all tests pass; check passed; smoke 13/4/2.

**Completion:** all four green; update qa-checklist command section counts.

## Review Focus

- Forward YAML socket nesting matches Mutagen project schema (`socket` vs
  `configurationSource.socket`).
- Filter helpers must not change semantics for sync filters already used in UI.
- Do not invent App Store packaging.
- Manual Space / real SSH items stay manual.

## Tasks 1–5 ✅ (executed)

Filtering helpers + forward label/host search; forward YAML sockets; docs/QA
GitHub-tag alignment; residual audit WIP landed; fmt/test/check/smoke green
(`77 passed`, smoke `13/4/2`).

## Still needs you (cannot automate)

- Make the GitHub repo **public** and push a `v0.0.1` tag.
- Manual Space / full-screen menu-bar click pass.
- Real SSH/Docker connectivity.
- Optional Developer ID notarization secrets.
