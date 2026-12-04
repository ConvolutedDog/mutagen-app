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

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/mdfind")
    // Content query: the lock file's body is exactly the project identifier.
    process.arguments = [trimmed]
    let stdout = Pipe()
    process.standardOutput = stdout
    process.standardError = FileHandle.nullDevice
    do {
      try process.run()
      process.waitUntilExit()
    } catch {
      return []
    }
    guard process.terminationStatus == 0 else { return [] }
    let data = stdout.fileHandleForReading.readDataToEndOfFile()
    let text = String(decoding: data, as: UTF8.self)
    return
      text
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
