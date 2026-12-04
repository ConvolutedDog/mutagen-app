import Foundation

/// Finds Mutagen project lock files that store a given project identifier.
///
/// Mutagen writes the running project id into a sibling `<config>.lock` next to
/// whatever YAML path was passed to `mutagen project start -f`. That file can
/// live anywhere on disk, so resolution must not assume Downloads/Desktop/etc.
public protocol ProjectLockLocator: Sendable {
  /// Absolute paths of candidate `.lock` files that may belong to `identifier`.
  func locateLockPaths(containingIdentifier identifier: String) -> [String]
}

/// Uses Spotlight (`mdfind`) to locate lock files by project identifier content.
///
/// This works for any user-chosen path that Spotlight has indexed, without
/// hard-coding personal folder names.
public struct SpotlightProjectLockLocator: ProjectLockLocator {
  public init() {}

  public func locateLockPaths(containingIdentifier identifier: String) -> [String] {
    let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }

    // Bound the Spotlight query so a stalled mdfind cannot freeze Terminate /
    // reload on the main actor or a worker thread.
    let output: ShellOutput
    do {
      output = try ShellCommand.run(
        "/usr/bin/mdfind",
        arguments: [trimmed],
        timeout: 5
      )
    } catch {
      return []
    }
    return
      output.standardOutput
      .split(whereSeparator: \.isNewline)
      .map(String.init)
      .filter { $0.hasSuffix(".lock") }
  }
}

/// A deterministic locator for unit checks.
public struct FixedProjectLockLocator: ProjectLockLocator {
  public var paths: [String]

  public init(paths: [String] = []) {
    self.paths = paths
  }

  public func locateLockPaths(containingIdentifier identifier: String) -> [String] {
    _ = identifier
    return paths
  }
}
