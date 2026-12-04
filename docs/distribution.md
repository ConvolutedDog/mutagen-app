# Distribution

This document is the checklist for shipping a build that other people can
install without Gatekeeper friction, and that is credible enough to recommend
publicly (including a potential listing under Mutagen's external projects).

**Shipping channel:** GitHub Releases only. Pushing a `v*` tag (for example
`v0.0.1`) runs `.github/workflows/release.yml`, which publishes zip/DMG assets.
There is no App Store / TestFlight path.

## Prerequisites

| Requirement | Why |
| --- | --- |
| Public GitHub repository | In-app updates hit the anonymous Releases API |
| MIT `LICENSE` | Clear reuse terms for users and the Mutagen community |
| Apple Developer Program membership | Developer ID signing + notarization |
| Writable install location for updates | The self-updater cannot escalate to root |

## End-user install options

Preferred order once a signed release exists:

1. **GitHub Release** — download `MutagenApp-<version>.zip` or the `.dmg`.
2. **Homebrew Cask** — see `packaging/homebrew/Casks/mutagen-app.rb`.
3. **Build from source** — `./build-script.sh bundle release`.

The Mutagen CLI remains a separate dependency:

```bash
brew install mutagen-io/mutagen/mutagen
```

## Local packaging commands

```bash
# Ad-hoc signed .app (development / CI without secrets)
./build-script.sh bundle release

# Developer ID signed + notarized when credentials are present
CODESIGN_IDENTITY="Developer ID Application: Example (TEAMID)" \
  APPLE_ID="you@example.com" \
  APPLE_TEAM_ID="TEAMID" \
  APPLE_APP_SPECIFIC_PASSWORD="xxxx-xxxx-xxxx-xxxx" \
  ./build-script.sh release-artifacts 0.2.0

# DMG only (uses the already packaged release app)
./build-script.sh dmg release
```

Artifacts land in `build/dist/`:

```text
MutagenApp-<version>.zip
MutagenApp-<version>.zip.sha256
MutagenApp-<version>.dmg
MutagenApp-<version>.dmg.sha256
```

## Signing behaviour

`build-script.sh bundle` signs the app as follows:

1. If `CODESIGN_IDENTITY` is set, sign with that identity, hardened runtime and
   the entitlements in `packaging/MutagenApp.entitlements`.
2. Otherwise fall back to an ad-hoc signature so local bundles still launch.

Notarization runs only when all of these are set:

- `APPLE_ID`
- `APPLE_TEAM_ID`
- `APPLE_APP_SPECIFIC_PASSWORD` (or `NOTARIZE_PASSWORD`)

## GitHub Actions release secrets

Configure these repository secrets before expecting notarized CI artifacts:

| Secret | Purpose |
| --- | --- |
| `APPLE_CERTIFICATE_P12` | Base64-encoded Developer ID Application `.p12` |
| `APPLE_CERTIFICATE_PASSWORD` | Password for the `.p12` |
| `APPLE_API_KEY_ID` / `APPLE_API_ISSUER` / `APPLE_API_KEY` **or** `APPLE_ID` + `APPLE_APP_SPECIFIC_PASSWORD` + `APPLE_TEAM_ID` | Notarytool credentials |
| `CODESIGN_IDENTITY` | Full codesign identity string |

When secrets are absent, the Release workflow still publishes an ad-hoc zip so
the pipeline stays usable for development tags. Do not advertise ad-hoc builds
as production downloads.

## Public-launch checklist

- [ ] Repository visibility is **public**.
- [ ] `LICENSE` is present (MIT).
- [ ] README leads with end-user install, not developer commands.
- [ ] At least one Developer ID–signed, notarized GitHub Release exists.
- [ ] SHA-256 checksums are published next to the zip/dmg.
- [ ] In-app update check finds that release without a token.
- [ ] Fresh Mac install path verified: install Mutagen CLI → install app →
      create a disposable local sync → quit to menu bar → reopen.
- [ ] Optional: submit a Homebrew Cask PR using `packaging/homebrew/Casks/mutagen-app.rb`.
- [ ] Optional: open a Mutagen upstream docs PR linking this app under
      external/community projects, after a notarized release is live.

## Positioning for an official link

Mutagen already lists monitoring GUIs. This app is a **full management client**
(create/edit sync and forwards, projects, archive, YAML export). Keep that
distinction in README language. A credible link request usually needs:

- a public repo and clear license;
- notarized macOS builds;
- a short description that does not claim affiliation with Mutagen Inc./Docker;
- evidence the app talks to the public CLI rather than a private protocol fork.
