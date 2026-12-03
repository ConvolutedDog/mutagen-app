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
/// Mutagen itself has no notion of a project registry: a project is simply a
/// directory holding a `mutagen.yml` file, and it only becomes visible to the
/// daemon while it is running. The app therefore scans the usual workspace
/// directories for configuration files and reads the sibling lock file, which
/// Mutagen uses to store the identifier of the running project.
public enum ProjectDiscovery {

  /// The name of a project configuration file.
  public static let configurationFileName = "mutagen.yml"

  /// The name of the lock file that accompanies a project configuration file.
  public static let lockFileName = configurationFileName + ".lock"

  /// The directories that are scanned for projects by default.
  public static var defaultSearchRoots: [String] {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    var roots = [FileManager.default.currentDirectoryPath]
    roots.append(contentsOf: [
      home + "/Projects",
      home + "/Developer",
      home + "/Development",
      home + "/Code",
      home + "/code",
      home + "/dev",
      home + "/src",
      home + "/workspace",
      home + "/work",
      home + "/repos",
    ])
    return roots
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
  ///   - maximumDepth: How deep to descend below each root.
  ///   - fileManager: The file manager used to access the filesystem.
  /// - Returns: The discovered project configurations, sorted by path.
  public static func discover(
    searchRoots: [String] = defaultSearchRoots,
    maximumDepth: Int = 3,
    fileManager: FileManager = .default
  ) -> [MutagenProjectConfiguration] {
    var seenDirectories = Set<String>()
    var configurations: [MutagenProjectConfiguration] = []
    var visitedCount = 0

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

        if let configuration = configuration(at: url, fileManager: fileManager) {
          configurations.append(configuration)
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

    return configurations.sorted { $0.configurationPath < $1.configurationPath }
  }

  /// Reads the project configuration in a directory, if there is one.
  private static func configuration(
    at directory: URL, fileManager: FileManager
  ) -> MutagenProjectConfiguration? {
    let configurationURL = directory.appendingPathComponent(configurationFileName)
    guard let text = try? String(contentsOf: configurationURL, encoding: .utf8) else {
      return nil
    }

    // The lock file holds the identifier of the running project. An empty or
    // missing lock file means the project is not running.
    let lockURL = directory.appendingPathComponent(lockFileName)
    let lockText =
      (try? String(contentsOf: lockURL, encoding: .utf8))?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let identifier = lockText.isEmpty ? nil : lockText

    return MutagenProjectConfiguration(
      directory: directory.standardizedFileURL.path,
      name: directory.lastPathComponent,
      configurationPath: configurationURL.standardizedFileURL.path,
      identifier: identifier,
      isRunning: identifier != nil,
      configurationText: text
    )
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
    forwardingSessions: [ForwardingSession]
  ) -> [MutagenProject] {
    var projects: [MutagenProject] = []
    var claimedIdentifiers = Set<String>()

    for configuration in configurations {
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
