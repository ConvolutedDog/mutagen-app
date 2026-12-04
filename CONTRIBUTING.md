# Contributing

Thanks for helping improve Mutagen for macOS. Small, focused changes are
easiest to review.

## Development setup

1. Install macOS 14+, a Swift 6 toolchain, and the Mutagen CLI
   (`brew install mutagen-io/mutagen/mutagen`).
2. Clone the repository and run:

   ```bash
   ./build-script.sh check release
   ./build-script.sh smoke
   ```

3. Use `./build-script.sh demo` for a safe UI playground that never touches
   `~/.mutagen`.

## Before you open a PR

- Format with `./build-script.sh fmt`.
- Keep the zero-dependency checks green: `./build-script.sh test`.
- Prefer Core logic changes that can be covered by `MutagenCoreChecks`.
- UI-only changes should include a short manual QA note (demo mode is fine).
- Do not commit tokens, Developer ID certificates, or notarization credentials.

## Scope guidance

Good first contributions:

- clearer empty states and error copy;
- missing CLI / first-run guidance;
- YAML export edge cases;
- additional unit checks around parsing and drafts;
- documentation fixes.

Please open an issue first for large redesigns, new network protocols, or
anything that would replace the CLI backend with a private gRPC client.

## Release path

See [docs/distribution.md](docs/distribution.md) for signing, notarization,
DMG packaging and Homebrew Cask publishing.
