import Foundation

// MARK: - Data Source

/// Where the sessions shown by the app come from.
public enum DataSource: String, Sendable, CaseIterable {
  /// Live state read from the local Mutagen daemon through the CLI.
  case live
  /// Bundled sample data, used for design work and the rendered previews.
  case fixtures

  public var displayName: String {
    switch self {
    case .live: return "Live"
    case .fixtures: return "Sample"
    }
  }

  public var symbolName: String {
    switch self {
    case .live: return "dot.radiowaves.left.and.right"
    case .fixtures: return "shippingbox"
    }
  }
}

// MARK: - Data Source Policy

/// Decides which data source the app starts with.
public enum DataSourcePolicy {
  /// The environment variable that overrides the data source.
  public static let environmentKey = "MUTAGEN_APP_DATA_SOURCE"

  /// Resolves the data source to use.
  ///
  /// Live data is the default: a release build has to show the user's real
  /// Mutagen sessions, never a canned sample set. Sample data is opt-in via
  /// `MUTAGEN_APP_DATA_SOURCE=fixtures`.
  public static func resolve(
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) -> DataSource {
    let raw = environment[environmentKey]?.trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
    switch raw {
    case "fixtures", "fixture", "sample", "samples":
      return .fixtures
    case "live":
      return .live
    default:
      return .live
    }
  }
}

// MARK: - Snapshot

/// A point-in-time view of everything the daemon knows.
public struct MutagenSnapshot: Sendable {
  public var syncSessions: [SyncSession]
  public var forwardingSessions: [ForwardingSession]
  public var projects: [MutagenProject]
  public var daemon: DaemonStatus

  public init(
    syncSessions: [SyncSession],
    forwardingSessions: [ForwardingSession],
    projects: [MutagenProject],
    daemon: DaemonStatus
  ) {
    self.syncSessions = syncSessions
    self.forwardingSessions = forwardingSessions
    self.projects = projects
    self.daemon = daemon
  }
}

// MARK: - Backend

/// Reads and manipulates live state in the local Mutagen daemon.
///
/// The daemon speaks a gRPC protocol over a Unix domain socket. Rather than
/// reimplementing that protocol, the app drives the `mutagen` command-line
/// tool, which is guaranteed to be present on any machine that already runs
/// Mutagen and is kept in sync with the daemon by its own release cadence.
public struct MutagenBackend: Sendable {

  /// The command-line wrapper used to talk to the daemon.
  public let cli: MutagenCLI

  public init(cli: MutagenCLI = MutagenCLI()) {
    self.cli = cli
  }

  /// Whether a usable `mutagen` binary was found.
  public var isAvailable: Bool { cli.isAvailable }

  // MARK: Reading

  /// Loads the current state of the daemon.
  public func load(
    projectSearchRoots: [String] = ProjectDiscovery.defaultSearchRoots,
    registeredConfigurationPaths: [String] = []
  ) throws -> MutagenSnapshot {
    let sync = try cli.syncSessions()
    let forwards = try cli.forwardingSessions()
    let projects = ProjectCatalog.build(
      configurations: ProjectDiscovery.discover(
        searchRoots: projectSearchRoots,
        registeredConfigurationPaths: registeredConfigurationPaths),
      syncSessions: sync,
      forwardingSessions: forwards,
      orphanSearchRoots: projectSearchRoots
    )
    return MutagenSnapshot(
      syncSessions: sync,
      forwardingSessions: forwards,
      projects: projects,
      daemon: cli.daemonStatus(activeSessions: sync.count + forwards.count)
    )
  }

  // MARK: Synchronization

  /// Pauses a synchronization session.
  public func pauseSyncSession(_ identifier: String) throws {
    try cli.pauseSyncSession(identifier)
  }

  /// Resumes a paused synchronization session.
  public func resumeSyncSession(_ identifier: String) throws {
    try cli.resumeSyncSession(identifier)
  }

  /// Terminates a synchronization session permanently.
  public func terminateSyncSession(_ identifier: String) throws {
    try cli.terminateSyncSession(identifier)
  }

  /// Forces a synchronization cycle.
  public func flushSyncSession(_ identifier: String) throws {
    try cli.flushSyncSession(identifier)
  }

  /// Resets the history of a synchronization session.
  public func resetSyncSession(_ identifier: String) throws {
    try cli.resetSyncSession(identifier)
  }

  /// Creates a port-forwarding session from an editable draft.
  @discardableResult
  public func createForwardingSession(from draft: ForwardingDraft) throws -> String {
    var arguments = ["forward", "create"]
    arguments.append(contentsOf: draft.commandArguments)
    let output = try cli.execute(arguments)
    return Self.createdIdentifier(from: output)
  }

  /// Creates a new synchronization session.
  ///
  /// - Parameters:
  ///   - name: The session name. Empty names are left to the daemon.
  ///   - mode: The synchronization mode, e.g. `two-way-safe`.
  ///   - ignoreVCS: Whether version control directories should be ignored.
  ///   - ignorePaths: The ignore specifications.
  ///   - alpha: The alpha endpoint URL.
  ///   - beta: The beta endpoint URL.
  @discardableResult
  public func createSyncSession(
    name: String,
    mode: String,
    ignoreVCS: Bool,
    ignorePaths: [String],
    alpha: String,
    beta: String,
    advanced: SyncAdvancedOptions = SyncAdvancedOptions()
  ) throws -> String {
    var arguments = ["sync", "create"]
    if !name.isEmpty { arguments.append("--name=\(name)") }
    if !mode.isEmpty { arguments.append("--mode=\(mode)") }
    if ignoreVCS { arguments.append("--ignore-vcs") }
    for path in ignorePaths where !path.isEmpty {
      arguments.append("--ignore=\(path)")
    }
    arguments.append(contentsOf: advanced.commandArguments)
    arguments.append(alpha)
    arguments.append(beta)
    let output = try cli.execute(arguments)
    return Self.createdIdentifier(from: output)
  }

  /// Extracts the identifier from the CLI's `Created session <id>` line.
  public static func createdIdentifier(from output: String) -> String {
    let prefix = "Created session "
    for line in output.split(whereSeparator: \.isNewline) {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed.hasPrefix(prefix) {
        return String(trimmed.dropFirst(prefix.count))
          .trimmingCharacters(in: .whitespacesAndNewlines)
      }
    }
    return ""
  }

  // MARK: Forwarding

  /// Pauses a port forwarding session.
  public func pauseForwardingSession(_ identifier: String) throws {
    try cli.pauseForwardingSession(identifier)
  }

  /// Resumes a paused port forwarding session.
  public func resumeForwardingSession(_ identifier: String) throws {
    try cli.resumeForwardingSession(identifier)
  }

  /// Terminates a port forwarding session permanently.
  public func terminateForwardingSession(_ identifier: String) throws {
    try cli.terminateForwardingSession(identifier)
  }

  // MARK: Projects

  public func startProject(
    configurationPath: String, noGlobalConfiguration: Bool = false
  ) throws {
    try cli.runProjectCommand(
      "start", configurationPath: configurationPath,
      extraArguments: noGlobalConfiguration ? ["--no-global-configuration"] : [])
  }

  public func terminateProject(configurationPath: String) throws {
    try cli.runProjectCommand(
      "terminate", configurationPath: configurationPath, extraArguments: [])
  }

  public func pauseProject(configurationPath: String) throws {
    try cli.runProjectCommand(
      "pause", configurationPath: configurationPath, extraArguments: [])
  }

  public func resumeProject(configurationPath: String) throws {
    try cli.runProjectCommand(
      "resume", configurationPath: configurationPath, extraArguments: [])
  }

  public func flushProject(configurationPath: String) throws {
    try cli.runProjectCommand(
      "flush", configurationPath: configurationPath, extraArguments: [])
  }

  public func resetProject(configurationPath: String) throws {
    try cli.runProjectCommand(
      "reset", configurationPath: configurationPath, extraArguments: [])
  }

  public func runProjectCommand(configurationPath: String, command: String) throws {
    try cli.runProjectCommand(
      "run", configurationPath: configurationPath, extraArguments: [command])
  }
}
