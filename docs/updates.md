# In-App Updates

The app checks GitHub Releases and can download, verify and install a newer
version without leaving the application.

![Update sheet](assets/update-sheet.png)

![Update banner](assets/update-banner.png)

## Repository requirement

The updater reads:

```text
https://api.github.com/repos/ConvolutedDog/mutagen-app/releases/latest
```

The repository and its releases must be **public**. A token cannot be embedded
in a distributed app, and the GitHub API returns 404 for private repositories
when no credentials are supplied.

For development against a private repository, launch the app with a token in
the environment:

```bash
MUTAGEN_UPDATE_TOKEN="$(gh auth token)" \
  open -n build/MutagenApp-debug.app \
  --args --data-directory "$PWD/build/demo/data" --profile demo
```

`open` may not forward the environment; running the bundle executable directly
is the reliable way to test this path. The token is never stored in the app and
must never be committed or shipped.

## User flow

### Automatic check

`RootView` starts a silent check when the main window appears. Silent checks:

- run at most once every 6 hours;
- never show errors;
- show a banner when a newer release is found.

The date of the last successful check is stored in
`UserDefaults` under `mutagen.update.lastCheck`.

### Manual check

Use one of:

- **Mutagen → Check for Updates…**
- the menu bar item → **Check for Updates…**
- the update banner → **View Update**

The update sheet shows the current version, the latest version, release notes
and the available action.

### Install

1. The app downloads the release `.zip` asset.
2. It downloads the matching `.sha256` asset and verifies the archive.
3. The archive is unpacked with `ditto`.
4. The new app's version, bundle identifier and code signature are validated.
5. A detached shell script waits for the current process to exit.
6. The current `.app` is moved to a temporary backup.
7. The new `.app` is copied into place, the quarantine attribute is removed and
   the new app is opened.
8. If replacement fails, the backup is restored and the old app is reopened.

The install only works when the app is running from an `.app` bundle and its
parent directory is writable. If Mutagen is in a protected location such as
`/Applications` and the process lacks write permission, the update fails with a
clear message. Move the app to a writable folder such as `~/Applications` or
distribute a properly signed/notarized build.

## Release asset contract

The release workflow publishes:

```text
MutagenApp-<version>.zip
MutagenApp-<version>.zip.sha256
```

For a tag `v0.2.0`, the assets are:

```text
MutagenApp-0.2.0.zip
MutagenApp-0.2.0.zip.sha256
```

The updater first looks for the exact asset name, then falls back to any `.zip`
and `.sha256` assets in the release.

## Version comparison

`AppVersion` accepts a leading `v` and 1–4 numeric components:

```text
v1.2.3  → 1.2.3
0.2     → 0.2.0
1.10.0  > 1.9.9
```

Pre-release suffixes such as `v0.2.0-beta` are not supported by the version
parser or the release workflow.

## Security notes

- The app only downloads assets from the configured GitHub repository.
- The SHA-256 checksum is mandatory.
- `codesign --verify --deep --strict` is run on the downloaded app.
- The bundle identifier must match the currently installed app.
- The build is ad-hoc signed. This verifies integrity, not developer identity.
  Production distribution should use Developer ID signing and notarization.
- The installer does not request administrator privileges. It restores the old
  app and exits if it cannot write to the target directory.

## Publishing an update

1. Make the repository public.
2. Prefer a Developer ID–signed, notarized build (see [distribution.md](distribution.md)).
3. Bump the app version if needed.
4. Push a tag:

   ```bash
   git tag v0.2.0
   git push origin v0.2.0
   ```

5. The **Release** workflow builds zip/DMG artifacts (and notarizes when secrets
   exist), then creates or updates the GitHub Release.
6. Existing installations detect the release on the next check.

## Limitations

- The GitHub API is unauthenticated for end users, so checks are subject to the
  anonymous rate limit (60 requests/hour per IP). Failed checks are silent.
- Draft and pre-release GitHub releases are not returned by the `latest`
  endpoint.
- The app cannot update itself from a read-only or translocated location.
- The update is a whole-app replacement, not a delta update.

