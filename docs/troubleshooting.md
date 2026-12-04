# Troubleshooting

## `state debug` and `state release` print the same data

Expected. `debug` and `release` are build configurations, not data sources.
Both read the normal `~/.mutagen` daemon. Use:

```bash
./build-script.sh state demo
```

to inspect the isolated demo daemon.

## The app shows no demo sessions

The demo daemon is not the normal daemon. Start it with:

```bash
./build-script.sh demo
```

and confirm the app was launched with `--data-directory build/demo/data
--profile demo`. `./build-script.sh state demo` should print
`data source : demo (isolated daemon)`.

## `mutagen` is not installed

Live, demo and smoke modes require the CLI. Install Mutagen and check:

```bash
brew install mutagen-io/mutagen/mutagen
mutagen version
```

The app also surfaces this as a first-run setup card with a copyable Homebrew
command. After installing, press **Retry** — the client re-probes
`/opt/homebrew/bin` and `/usr/local/bin` without a relaunch.

On CI, the workflow installs Mutagen from the `mutagen-io/mutagen` tap. Homebrew
may ask you to trust the tap; the workflow runs `brew trust mutagen-io/mutagen`
before installing.

## The app opens but text fields do not accept input

Launch the packaged `.app`, not the raw executable. An unbundled executable has
no key window and cannot receive keyboard input.

```bash
./build-script.sh run
```

## Menu bar icon does nothing on another Space

Close the main window first (menu-bar-only / accessory mode), then click the
status item on the other Space. If the menu still fails to open:

1. Confirm the process is alive (`./build-script.sh status`).
2. Rebuild with the current `MainWindowPresenter` + snapshot-diff refresh logic.
3. Avoid leaving a sheet open; sheets pause normal interaction paths.

Show Mutagen should move the window onto the active Space. If it appears on the
wrong desktop, use Show Mutagen again after the Dock icon returns.

## `swift-format` is missing

The script looks for `swift-format` on `PATH` and then via
`xcrun --find swift-format`.

```bash
xcrun --find swift-format
# or
brew install swift-format
```

## Formatting fails in CI but passes locally

Check the toolchain versions. CI uses the latest `macos-15` runner. Run:

```bash
./build-script.sh fmt
./build-script.sh fmt --check
```

and commit the formatted result. The auto-format workflow can also do this on a
feature branch.

## Demo re-run created duplicate sessions

The seeder is supposed to be idempotent. Check the daemon directory:

```bash
MUTAGEN_DATA_DIRECTORY="$PWD/build/demo/data" mutagen sync list
```

If the data is inconsistent, remove it and seed again:

```bash
./build-script.sh demo clean
./build-script.sh demo
```

## Screen capture fails

`screencapture` needs Screen Recording permission for the terminal/app that
invokes it. If you only need UI verification, render previews instead:

```bash
./build-script.sh preview
```

## Ad-hoc signing or Gatekeeper

`build-script.sh bundle` applies an ad-hoc signature. If macOS refuses to open
the bundle, verify it with:

```bash
codesign --verify --deep --strict build/MutagenApp.app
```

For distribution, set `CODESIGN_IDENTITY` and Apple notary credentials, then run
`./build-script.sh release-artifacts <version>`. See
[distribution.md](distribution.md).

## YAML export is rejected by Mutagen

Export from a current build and check the document:

```bash
.build/debug/MutagenApp --dump-yaml <session-name>
```

The export must be a project configuration (`sync:` or `forward:`), not a bare
CLI argument list. Validate it with:

```bash
mutagen project start --paused -f exported.yml
```

## Check for Updates says there are no releases

The update feed requires a **public** GitHub repository with a published
release. The configured repository is:

```text
https://github.com/ConvolutedDog/mutagen-app
```

A private repository cannot be read by a distributed app without an embedded
token. Make the repository public, push a `v*` tag and let the Release workflow
finish.

For local testing against a private repository, set `MUTAGEN_UPDATE_TOKEN` in
the environment of the launched process (never in a release build).

## Check for Updates is rate-limited

The unauthenticated GitHub API allows 60 requests per hour per IP. Automatic
checks run at most every six hours; manual checks use the same limit. Try again
later.

## Install Update fails because the app is not writable

The updater replaces the running `.app` directly. If the app is in a protected
location and the process cannot write there, move it to a writable folder such
as `~/Applications`, or distribute a signed/notarized installer that can request
authorization.

