import Foundation

// MARK: - Project Labels

/// The label that Mutagen applies to every session orchestrated by a project.
public enum MutagenProjectLabel {
  /// The label key, matching `project.LabelKey` in the Mutagen sources.
  public static let key = "io.mutagen.project"
  /// The prefix of a project identifier, matching `identifier.PrefixProject`.
  public static let identifierPrefix = "proj_"
}

// MARK: - Project Model

/// A Mutagen project, i.e. a directory containing a `mutagen.yml` file.
public struct MutagenProject: Identifiable, Sendable, Hashable {
  /// The stable identity of the project.
  public var id: String
  /// The display name of the project, which is the name of its directory.
  public var name: String
  /// The directory that contains the project configuration.
  public var path: String
  /// The number of synchronization sessions orchestrated by the project.
  public var syncCount: Int
  /// The number of port forwarding sessions orchestrated by the project.
  public var forwardCount: Int
  /// The creation time of the most recent session of the project, if any.
  public var lastRun: String
  /// The project identifier, which is only known while the project is running.
  public var identifier: String?
  /// The absolute path of the `mutagen.yml` file.
  public var configurationPath: String?
  /// Whether the project is currently running.
  public var isRunning: Bool
  /// The identifiers of the sessions orchestrated by the project.
  public var sessionIdentifiers: [String]
  /// The raw contents of the `mutagen.yml` file.
  public var configurationText: String?

  public init(
    id: String,
    name: String,
    path: String,
    syncCount: Int,
    forwardCount: Int,
    lastRun: String,
    identifier: String? = nil,
    configurationPath: String? = nil,
    isRunning: Bool = false,
    sessionIdentifiers: [String] = [],
    configurationText: String? = nil
  ) {
    self.id = id
    self.name = name
    self.path = path
    self.syncCount = syncCount
    self.forwardCount = forwardCount
    self.lastRun = lastRun
    self.identifier = identifier
    self.configurationPath = configurationPath
    self.isRunning = isRunning
    self.sessionIdentifiers = sessionIdentifiers
    self.configurationText = configurationText
  }
}

// MARK: - Project Configuration

/// A project configuration file discovered on the local filesystem.
public struct MutagenProjectConfiguration: Sendable, Hashable {
  /// The directory that holds the configuration file.
  public var directory: String
  /// The display name of the project, which is the directory's base name.
  public var name: String
  /// The absolute path of the `mutagen.yml` file.
  public var configurationPath: String
  /// The project identifier, read from the lock file while the project runs.
  public var identifier: String?
  /// Whether the project is currently running.
  public var isRunning: Bool
  /// The raw contents of the configuration file.
  public var configurationText: String

  public init(
    directory: String,
    name: String,
    configurationPath: String,
    identifier: String?,
    isRunning: Bool,
    configurationText: String
  ) {
    self.directory = directory
    self.name = name
    self.configurationPath = configurationPath
    self.identifier = identifier
    self.isRunning = isRunning
    self.configurationText = configurationText
  }
}

// MARK: - Discovery

/// Locates Mutagen project configuration files on the local filesystem.
///
/// Mutagen itself has no notion of a project registry: a project is a YAML
/// file (commonly `mutagen.yml`, but any path passed to
/// `mutagen project start -f`) plus an optional sibling `.lock` file that
/// stores the running project identifier. The app scans the usual workspace
/// directories for those files.
public enum ProjectDiscovery {

  /// The conventional project configuration file name.
  public static let configurationFileName = "mutagen.yml"

  /// The lock file that accompanies the conventional configuration file.
  public static let lockFileName = configurationFileName + ".lock"

  /// Directories scanned for project YAML when no better signal exists.
  ///
  /// Uses the process working directory only when it looks like a real project
  /// tree. Finder-launched apps often have cwd `/`, which would otherwise burn
  /// the BFS budget walking the whole volume every reload. Prefer registered
  /// YAML paths / folders and Spotlight lock lookup for everything else.
  public static var defaultSearchRoots: [String] {
    let cwd = (FileManager.default.currentDirectoryPath as NSString).standardizingPath
    guard cwd != "/", !cwd.isEmpty else { return [] }
    let home = (NSHomeDirectory() as NSString).standardizingPath
    guard cwd == home || cwd.hasPrefix(home + "/") else { return [] }
    return [cwd]
  }

  /// Directories that are never descended into.
  private static let skippedDirectoryNames: Set<String> = [
    ".git", ".build", "build", "Build", "node_modules", "vendor", "target", "DerivedData",
    ".venv", "venv", "__pycache__", ".cache", "Library", ".Trash", ".idea", ".vscode",
    "Pods", ".gradle", ".next", ".nuxt", "dist", "out", "coverage",
  ]

  /// The maximum number of directories that are visited during a scan.
  private static let directoryBudget = 4000

  /// Scans the given roots for project configuration files.
  ///
  /// - Parameters:
  ///   - searchRoots: The directories to scan.
  ///   - registeredConfigurationPaths: Explicit YAML paths (including custom
  ///     `-f` names) that must stay visible even when no sibling `.lock` exists.
  ///   - maximumDepth: How deep to descend below each root.
  ///   - fileManager: The file manager used to access the filesystem.
  /// - Returns: The discovered project configurations, sorted by path.
  public static func discover(
    searchRoots: [String] = defaultSearchRoots,
    registeredConfigurationPaths: [String] = [],
    maximumDepth: Int = 3,
    fileManager: FileManager = .default
  ) -> [MutagenProjectConfiguration] {
    var seenDirectories = Set<String>()
    var discovered: [MutagenProjectConfiguration] = []
    var visitedCount = 0

    for path in registeredConfigurationPaths {
      if let configuration = configuration(atPath: path, fileManager: fileManager) {
        discovered.append(configuration)
      }
    }

    for root in searchRoots {
      let standardizedRoot = (root as NSString).standardizingPath
      guard visitedCount < directoryBudget else { break }
      guard
        let attributes = try? fileManager.attributesOfItem(atPath: standardizedRoot),
        attributes[.type] as? FileAttributeType == .typeDirectory
      else { continue }

      // Breadth-first traversal, so that shallow projects win over deep ones.
      var queue: [(url: URL, depth: Int)] = [(URL(fileURLWithPath: standardizedRoot), 0)]

      while let (url, depth) = queue.first {
        queue.removeFirst()
        visitedCount += 1
        if visitedCount > directoryBudget { break }

        let directoryPath = url.standardizedFileURL.path
        guard seenDirectories.insert(directoryPath).inserted else { continue }

        let found = configurations(in: url, fileManager: fileManager)
        if !found.isEmpty {
          discovered.append(contentsOf: found)
          // A directory that holds a project configuration is not scanned any
          // deeper, because nested projects are not a thing in Mutagen.
          continue
        }

        guard depth < maximumDepth else { continue }
        guard
          let contents = try? fileManager.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        else { continue }

        for child in contents {
          let name = child.lastPathComponent
          if skippedDirectoryNames.contains(name) { continue }
          let values = try? child.resourceValues(forKeys: [.isDirectoryKey])
          guard values?.isDirectory == true else { continue }
          queue.append((child, depth + 1))
        }
      }
    }

    return uniqueConfigurations(discovered)
  }

  /// Locates the configuration whose lock file stores `identifier`.
  ///
  /// Resolution order:
  /// 1. Machine-wide lock lookup via `lockLocator` (Spotlight by default), so
  ///    `mutagen project start -f` works no matter where the YAML lives.
  /// 2. Directory scan of `searchRoots` / registered project folders.
  public static func resolveConfiguration(
    matchingIdentifier identifier: String,
    searchRoots: [String] = defaultSearchRoots,
    maximumDepth: Int = 4,
    fileManager: FileManager = .default,
    lockLocator: any ProjectLockLocator = SpotlightProjectLockLocator()
  ) -> MutagenProjectConfiguration? {
    let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }

    for lockPath in lockLocator.locateLockPaths(containingIdentifier: trimmed) {
      if let configuration = configuration(
        fromLockPath: lockPath, expectedIdentifier: trimmed, fileManager: fileManager)
      {
        return configuration
      }
    }

    return discover(searchRoots: searchRoots, maximumDepth: maximumDepth, fileManager: fileManager)
      .first { $0.identifier == trimmed }
  }

  /// Loads a project configuration from an absolute YAML path, with or without a lock.
  public static func configuration(
    atPath path: String,
    fileManager: FileManager = .default
  ) -> MutagenProjectConfiguration? {
    let standardized = (path as NSString).standardizingPath
    let url = URL(fileURLWithPath: standardized)
    return configuration(
      named: url.lastPathComponent,
      in: url.deletingLastPathComponent(),
      fileManager: fileManager)
  }

  /// Builds a configuration from a `<yaml>.lock` path when the lock body matches.
  public static func configuration(
    fromLockPath lockPath: String,
    expectedIdentifier: String? = nil,
    fileManager: FileManager = .default
  ) -> MutagenProjectConfiguration? {
    let standardizedLock = (lockPath as NSString).standardizingPath
    guard standardizedLock.hasSuffix(".lock") else { return nil }
    let configurationPath = String(standardizedLock.dropLast(".lock".count))
    let configurationURL = URL(fileURLWithPath: configurationPath)
    let directory = configurationURL.deletingLastPathComponent()
    let fileName = configurationURL.lastPathComponent
    guard
      let configuration = configuration(
        named: fileName, in: directory, fileManager: fileManager)
    else { return nil }
    if let expectedIdentifier {
      let trimmed = expectedIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
      guard configuration.identifier == trimmed else { return nil }
    }
    return configuration
  }

  /// Reads every recognizable project configuration in a directory.
  ///
  /// Includes the conventional `mutagen.yml` and any `*.yml` / `*.yaml` that
  /// has a sibling `.lock` file (the pattern used by `mutagen project start -f`).
  private static func configurations(
    in directory: URL, fileManager: FileManager
  ) -> [MutagenProjectConfiguration] {
    var results: [MutagenProjectConfiguration] = []
    var claimedNames = Set<String>()

    if let standard = configuration(
      named: configurationFileName, in: directory, fileManager: fileManager)
    {
      results.append(standard)
      claimedNames.insert(configurationFileName)
    }

    guard
      let contents = try? fileManager.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
    else { return results }

    for item in contents {
      let name = item.lastPathComponent
      guard name.hasSuffix(".yml.lock") || name.hasSuffix(".yaml.lock") else { continue }
      let configurationName = String(name.dropLast(".lock".count))
      guard claimedNames.insert(configurationName).inserted else { continue }
      if let configuration = configuration(
        named: configurationName, in: directory, fileManager: fileManager)
      {
        results.append(configuration)
      }
    }
    return results
  }

  /// Reads one named project configuration file in a directory, if present.
  private static func configuration(
    named fileName: String, in directory: URL, fileManager: FileManager
  ) -> MutagenProjectConfiguration? {
    let configurationURL = directory.appendingPathComponent(fileName)
    guard fileManager.isReadableFile(atPath: configurationURL.path),
      let text = try? String(contentsOf: configurationURL, encoding: .utf8)
    else {
      return nil
    }

    // The lock file holds the identifier of the running project. An empty or
    // missing lock file means the project is not running.
    let lockURL = directory.appendingPathComponent(fileName + ".lock")
    let lockText =
      (try? String(contentsOf: lockURL, encoding: .utf8))?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let identifier = lockText.isEmpty ? nil : lockText
    let displayName =
      fileName == configurationFileName
      ? directory.lastPathComponent
      : (fileName as NSString).deletingPathExtension

    return MutagenProjectConfiguration(
      directory: directory.standardizedFileURL.path,
      name: displayName,
      configurationPath: configurationURL.standardizedFileURL.path,
      identifier: identifier,
      isRunning: identifier != nil,
      configurationText: text
    )
  }

  private static func uniqueConfigurations(_ configurations: [MutagenProjectConfiguration])
    -> [MutagenProjectConfiguration]
  {
    var seen = Set<String>()
    var unique: [MutagenProjectConfiguration] = []
    for configuration in configurations.sorted(by: {
      $0.configurationPath < $1.configurationPath
    }) {
      guard seen.insert(configuration.configurationPath).inserted else { continue }
      unique.append(configuration)
    }
    return unique
  }
}

// MARK: - Catalog

/// Combines discovered project configurations with the live session list.
public enum ProjectCatalog {

  /// Builds the project list shown in the user interface.
  ///
  /// Projects that are running are matched to their sessions through the
  /// `io.mutagen.project` label. Sessions that carry a project label without
  /// a matching configuration on disk are still surfaced, so that nothing
  /// that the daemon knows about silently disappears.
  public static func build(
    configurations: [MutagenProjectConfiguration],
    syncSessions: [SyncSession],
    forwardingSessions: [ForwardingSession],
    orphanSearchRoots: [String] = ProjectDiscovery.defaultSearchRoots,
    lockLocator: any ProjectLockLocator = SpotlightProjectLockLocator()
  ) -> [MutagenProject] {
    var projects: [MutagenProject] = []
    var claimedIdentifiers = Set<String>()
    var claimedPaths = Set<String>()

    for configuration in configurations {
      claimedPaths.insert(configuration.configurationPath)
      var sessionIdentifiers: [String] = []
      var syncCount = 0
      var forwardCount = 0
      var lastRun = ""

      if let identifier = configuration.identifier {
        claimedIdentifiers.insert(identifier)
        for session in syncSessions where session.labels[MutagenProjectLabel.key] == identifier {
          syncCount += 1
          sessionIdentifiers.append(session.identifier)
          if session.creationTime > lastRun { lastRun = session.creationTime }
        }
        for session in forwardingSessions
        where session.labels[MutagenProjectLabel.key] == identifier {
          forwardCount += 1
          sessionIdentifiers.append(session.identifier)
        }
      }

      projects.append(
        MutagenProject(
          id: configuration.configurationPath,
          name: configuration.name,
          path: configuration.directory,
          syncCount: syncCount,
          forwardCount: forwardCount,
          lastRun: lastRun,
          identifier: configuration.identifier,
          configurationPath: configuration.configurationPath,
          isRunning: configuration.isRunning,
          sessionIdentifiers: sessionIdentifiers,
          configurationText: configuration.configurationText
        )
      )
    }

    // Surface projects that are running somewhere else on the machine.
    let orphanedIdentifiers = Set(
      syncSessions.map { $0.labels[MutagenProjectLabel.key] ?? "" }
        + forwardingSessions.map { $0.labels[MutagenProjectLabel.key] ?? "" }
    )
    .subtracting(claimedIdentifiers)
    .subtracting([""])

    for identifier in orphanedIdentifiers {
      let sync = syncSessions.filter { $0.labels[MutagenProjectLabel.key] == identifier }
      let forwards = forwardingSessions.filter {
        $0.labels[MutagenProjectLabel.key] == identifier
      }
      let lastRun = sync.map(\.creationTime).max() ?? ""
      if let resolved = ProjectDiscovery.resolveConfiguration(
        matchingIdentifier: identifier,
        searchRoots: orphanSearchRoots,
        lockLocator: lockLocator),
        claimedPaths.insert(resolved.configurationPath).inserted
      {
        projects.append(
          MutagenProject(
            id: resolved.configurationPath,
            name: resolved.name,
            path: resolved.directory,
            syncCount: sync.count,
            forwardCount: forwards.count,
            lastRun: lastRun,
            identifier: identifier,
            configurationPath: resolved.configurationPath,
            isRunning: true,
            sessionIdentifiers: sync.map(\.identifier) + forwards.map(\.identifier),
            configurationText: resolved.configurationText
          )
        )
        continue
      }
      projects.append(
        MutagenProject(
          id: "orphan:\(identifier)",
          name: String(identifier.prefix(12)),
          path: "Unknown location",
          syncCount: sync.count,
          forwardCount: forwards.count,
          lastRun: lastRun,
          identifier: identifier,
          configurationPath: nil,
          isRunning: true,
          sessionIdentifiers: sync.map(\.identifier) + forwards.map(\.identifier),
          configurationText: nil
        )
      )
    }

    return projects.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
  }
}
