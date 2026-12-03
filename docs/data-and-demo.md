# Data Sources, Demo Data and YAML

## Three kinds of data

| Mode | Daemon | UI label | Use case |
| --- | --- | --- | --- |
| Live | `~/.mutagen` | Live data | Normal app use |
| Demo | `build/demo/data` | Demo data | Screenshots, manual QA, feature demos |
| Fixtures | no daemon | Sample data | Offscreen preview rendering |

A custom `MUTAGEN_DATA_DIRECTORY` is labelled **Isolated daemon**. Demo and
fixtures are deliberately different: demo uses real Mutagen sessions in a
throwaway daemon, fixtures are in-memory sample objects.

## Starting the demo

```bash
./build-script.sh demo
```

The command:

1. starts an isolated daemon under `build/demo/data`;
2. seeds sync sessions, forwards and project files;
3. builds and launches `build/MutagenApp-debug.app` with
   `--data-directory build/demo/data --profile demo`;
4. leaves the user's `~/.mutagen` untouched.

## Demo contents

### Synchronization sessions (13)

Four local demonstration sessions:

- `demo-website` — two-way-safe, watching
- `demo-assets` — one-way-safe, watching
- `demo-build` — two-way-safe, watching
- `demo-notes` — two-way-resolved, paused

Eight paused protocol combinations:

| Session | Alpha | Beta |
| --- | --- | --- |
| `demo-ssh-ssh` | SSH | SSH |
| `demo-ssh-local` | SSH | local |
| `demo-local-ssh` | local | SSH |
| `demo-docker-local` | Docker | local |
| `demo-local-docker` | local | Docker |
| `demo-docker-docker` | Docker | Docker |
| `demo-ssh-docker` | SSH | Docker |
| `demo-docker-ssh` | Docker | SSH |

One project-owned session:

- `aurora-code` — paused, labelled with the `aurora` project identifier.

### Port forwards (4)

| Forward | Source | Destination | Transport |
| --- | --- | --- | --- |
| `demo-postgres` | `tcp:localhost:15432` | `deploy@prod-01.acme.dev:22:tcp:localhost:5432` | SSH |
| `demo-grafana` | `tcp:localhost:13000` | `deploy@prod-01.acme.dev:22:tcp:localhost:3000` | SSH |
| `demo-redis` | `tcp:localhost:16379` | `docker://aurora-cache:tcp:localhost:6379` | Docker |
| `aurora-web` | `tcp:localhost:18080` | `deploy@demo.example.com:22:tcp:localhost:80` | SSH, project-owned |

All demo forwards are paused, so no local ports are bound and no remote host is
contacted.

### Projects (2)

- `aurora` — running (started with `mutagen project start --paused`), one sync
  and one forward;
- `design-system` — configured but stopped, one sync.

The demo project directory is written to
`~/Library/Application Support/MutagenApp/local-store-demo.json` under
`projectDirectories`. The file is merged, not replaced, so repeated demo runs
keep aliases and archived entries.

### Idempotency

Re-running `demo` does not duplicate sessions:

- existing sync sessions are detected by name;
- existing forwards are detected by name;
- an already running project is not started again.

The expected steady state is always:

```text
13 sync sessions · 4 port forwards · 2 projects
```

## Inspecting demo state

`state debug` and `state release` intentionally read the normal daemon, so both
show the same real `~/.mutagen` data. Use the explicit demo target:

```bash
./build-script.sh state demo
# or
./build-script.sh demo state
```

Output begins with:

```text
==> Reading demo daemon state (debug)
    data dir: .../build/demo/data
data source : demo (isolated daemon)
```

Other useful checks:

```bash
MUTAGEN_DATA_DIRECTORY="$PWD/build/demo/data" mutagen sync list
MUTAGEN_DATA_DIRECTORY="$PWD/build/demo/data" mutagen forward list
```

## Smoke test

```bash
./build-script.sh smoke
```

The smoke test uses a temporary `build/smoke` daemon and profile, seeds the demo
data, then asserts:

```text
13 sync sessions
4 forwarding sessions
2 project files
```

It removes the temporary daemon and local-store file on exit. No UI is launched.
This is the integration counterpart to the unit checks and is also run in CI.

## YAML export

The in-app export (right-click or header button) produces files in the Mutagen
project format. The same renderer is available from the CLI:

```bash
MUTAGEN_DATA_DIRECTORY="$PWD/build/demo/data" \
MUTAGEN_APP_PROFILE=demo \
.build/debug/MutagenApp --dump-yaml demo-website
```

The exported sync and forward documents were validated by feeding them back to:

```bash
mutagen project start --paused -f exported.yml
```

Mutagen accepted both and created the paused sessions.

## Cleaning up

```bash
./build-script.sh demo stop    # stop the demo daemon
./build-script.sh demo clean   # stop, remove build/demo and local-store-demo.json
```

The normal daemon (`~/.mutagen`) is never touched by demo or smoke commands.

