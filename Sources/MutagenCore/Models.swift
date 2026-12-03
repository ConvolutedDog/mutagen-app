import Foundation

// MARK: - Transport Protocol

/// The transport protocol used to reach an endpoint.
public enum EndpointProtocol: String, Codable, Sendable, Hashable, CaseIterable {
  case local
  case ssh
  case docker

  public var displayName: String {
    switch self {
    case .local: return "Local"
    case .ssh: return "SSH"
    case .docker: return "Docker"
    }
  }

  public var symbolName: String {
    switch self {
    case .local: return "laptopcomputer"
    case .ssh: return "network"
    case .docker: return "shippingbox"
    }
  }
}

// MARK: - Synchronization Status

/// The lifecycle status of a synchronization session.
/// Raw values match `synchronization.Status.MarshalText` in the Go sources.
public enum SyncStatus: String, Codable, Sendable, Hashable {
  case disconnected
  case haltedOnRootEmptied = "halted-on-root-emptied"
  case haltedOnRootDeletion = "halted-on-root-deletion"
  case haltedOnRootTypeChange = "halted-on-root-type-change"
  case connectingAlpha = "connecting-alpha"
  case connectingBeta = "connecting-beta"
  case watching
  case scanning
  case waitingForRescan = "waiting-for-rescan"
  case reconciling
  case stagingAlpha = "staging-alpha"
  case stagingBeta = "staging-beta"
  case transitioning
  case saving
  case unknown

  /// Human-readable description, mirroring `synchronization.Status.Description`.
  public var description: String {
    switch self {
    case .disconnected: return "Disconnected"
    case .haltedOnRootEmptied: return "Halted due to one-sided root emptying"
    case .haltedOnRootDeletion: return "Halted due to root deletion"
    case .haltedOnRootTypeChange: return "Halted due to root type change"
    case .connectingAlpha: return "Connecting to alpha"
    case .connectingBeta: return "Connecting to beta"
    case .watching: return "Watching for changes"
    case .scanning: return "Scanning files"
    case .waitingForRescan: return "Waiting 5 seconds for rescan"
    case .reconciling: return "Reconciling changes"
    case .stagingAlpha: return "Staging files on alpha"
    case .stagingBeta: return "Staging files on beta"
    case .transitioning: return "Applying changes"
    case .saving: return "Saving archive"
    case .unknown: return "Unknown"
    }
  }

  /// Whether the session is actively performing work right now.
  public var isActive: Bool {
    switch self {
    case .connectingAlpha, .connectingBeta, .scanning, .waitingForRescan,
      .reconciling, .stagingAlpha, .stagingBeta, .transitioning, .saving:
      return true
    default:
      return false
    }
  }

  /// Whether the session is in a terminal, attention-requiring state.
  public var isHalted: Bool {
    switch self {
    case .haltedOnRootEmptied, .haltedOnRootDeletion, .haltedOnRootTypeChange:
      return true
    default:
      return false
    }
  }
}

// MARK: - Forwarding Status

/// The lifecycle status of a forwarding session.
public enum ForwardingStatus: String, Codable, Sendable, Hashable {
  case disconnected
  case connectingSource = "connecting-source"
  case connectingDestination = "connecting-destination"
  case forwarding

  public var description: String {
    switch self {
    case .disconnected: return "Disconnected"
    case .connectingSource: return "Connecting to source"
    case .connectingDestination: return "Connecting to destination"
    case .forwarding: return "Forwarding"
    }
  }

  public var isActive: Bool {
    switch self {
    case .connectingSource, .connectingDestination, .forwarding: return true
    default: return false
    }
  }
}

// MARK: - Synchronization Mode

/// The synchronization mode governing conflict resolution semantics.
public enum SyncMode: String, Codable, Sendable, Hashable, CaseIterable {
  case twoWaySafe = "two-way-safe"
  case twoWayResolved = "two-way-resolved"
  case oneWaySafe = "one-way-safe"
  case oneWayReplica = "one-way-replica"

  public var displayName: String {
    switch self {
    case .twoWaySafe: return "Two-way safe"
    case .twoWayResolved: return "Two-way resolved"
    case .oneWaySafe: return "One-way safe"
    case .oneWayReplica: return "One-way replica"
    }
  }

  public var explanation: String {
    switch self {
    case .twoWaySafe:
      return "Files are synchronized in both directions. Conflicts are preserved on both sides."
    case .twoWayResolved:
      return "Files are synchronized in both directions. Conflicts are resolved automatically."
    case .oneWaySafe:
      return "Files are synchronized in one direction. Source deletions are propagated safely."
    case .oneWayReplica:
      return
        "Files are mirrored in one direction. The destination is an exact replica of the source."
    }
  }

  /// Whether changes flow from alpha to beta, beta to alpha, or both.
  public var direction: SyncDirection {
    switch self {
    case .twoWaySafe, .twoWayResolved: return .bidirectional
    case .oneWaySafe, .oneWayReplica: return .alphaToBeta
    }
  }
}

public enum SyncDirection: String, Sendable, Hashable {
  case alphaToBeta
  case bidirectional
}

// MARK: - Settings

/// Non-default session configuration, mirroring the payload shape produced by
/// Mutagen's `pkg/api/models/synchronization` package.
public struct SyncSettings: Codable, Sendable, Hashable {
  /// The content hashing algorithm.
  public var hash: String
  /// The filesystem scanning mode (`watched` or `manual`).
  public var scanMode: String
  /// The staging mode (`staged` or `optimistic`).
  public var stageMode: String
  /// The symbolic link handling mode (`ignore`, `relative` or `absolute`).
  public var symlinkMode: String
  /// The file watching mode (`ignore`, `watch` or `poll`).
  public var watchMode: String
  /// The polling interval for poll-based watching, in seconds.
  public var watchPollingInterval: UInt32
  /// The permission propagation mode (`portable` or `fixed`).
  public var permissionsMode: String
  /// The list of ignore specifications.
  public var ignorePaths: [String]
  /// Whether version control directories are ignored.
  public var ignoreVCS: Bool
  /// The maximum number of entries endpoints will manage.
  public var maxEntryCount: UInt64
  /// The maximum size of an individual file that endpoints will stage.
  public var maxStagingFileSize: String
  /// The filesystem probing mode.
  public var probeMode: String
  /// The ignore syntax (`mutagen` or `docker`).
  public var ignoreSyntax: String
  /// The default file permission mode, in octal form.
  public var defaultFileMode: String
  /// The default directory permission mode, in octal form.
  public var defaultDirectoryMode: String
  /// The default owner for new entries.
  public var defaultOwner: String
  /// The default group for new entries.
  public var defaultGroup: String
  /// The compression algorithm.
  public var compression: String

  public init(
    hash: String = "sha1",
    scanMode: String = "full",
    stageMode: String = "mutagen",
    symlinkMode: String = "portable",
    watchMode: String = "portable",
    watchPollingInterval: UInt32 = 0,
    permissionsMode: String = "portable",
    ignorePaths: [String] = [],
    ignoreVCS: Bool = true,
    maxEntryCount: UInt64 = 0,
    maxStagingFileSize: String = "",
    probeMode: String = "",
    ignoreSyntax: String = "",
    defaultFileMode: String = "",
    defaultDirectoryMode: String = "",
    defaultOwner: String = "",
    defaultGroup: String = "",
    compression: String = ""
  ) {
    self.hash = hash
    self.scanMode = scanMode
    self.stageMode = stageMode
    self.symlinkMode = symlinkMode
    self.watchMode = watchMode
    self.watchPollingInterval = watchPollingInterval
    self.permissionsMode = permissionsMode
    self.ignorePaths = ignorePaths
    self.ignoreVCS = ignoreVCS
    self.maxEntryCount = maxEntryCount
    self.maxStagingFileSize = maxStagingFileSize
    self.probeMode = probeMode
    self.ignoreSyntax = ignoreSyntax
    self.defaultFileMode = defaultFileMode
    self.defaultDirectoryMode = defaultDirectoryMode
    self.defaultOwner = defaultOwner
    self.defaultGroup = defaultGroup
    self.compression = compression
  }
}

// MARK: - Endpoint

/// Per-endpoint configuration overrides.
public struct SyncEndpointConfiguration: Codable, Sendable, Hashable {
  public var probeMode: String?
  public var scanMode: String?
  public var stageMode: String?
  public var symlinkMode: String?
  public var watchMode: String?
  public var watchPollingInterval: UInt32?
  public var permissionsMode: String?
  public var defaultFileMode: String?
  public var defaultDirectoryMode: String?
  public var defaultOwner: String?
  public var defaultGroup: String?
  public var compression: String?

  public init(
    probeMode: String? = nil,
    scanMode: String? = nil,
    stageMode: String? = nil,
    symlinkMode: String? = nil,
    watchMode: String? = nil,
    watchPollingInterval: UInt32? = nil,
    permissionsMode: String? = nil,
    defaultFileMode: String? = nil,
    defaultDirectoryMode: String? = nil,
    defaultOwner: String? = nil,
    defaultGroup: String? = nil,
    compression: String? = nil
  ) {
    self.probeMode = probeMode
    self.scanMode = scanMode
    self.stageMode = stageMode
    self.symlinkMode = symlinkMode
    self.watchMode = watchMode
    self.watchPollingInterval = watchPollingInterval
    self.permissionsMode = permissionsMode
    self.defaultFileMode = defaultFileMode
    self.defaultDirectoryMode = defaultDirectoryMode
    self.defaultOwner = defaultOwner
    self.defaultGroup = defaultGroup
    self.compression = compression
  }

  /// Whether this configuration carries no overrides at all.
  public var isEmpty: Bool {
    probeMode == nil && scanMode == nil && stageMode == nil && symlinkMode == nil
      && watchMode == nil && watchPollingInterval == nil && permissionsMode == nil
      && defaultFileMode == nil && defaultDirectoryMode == nil && defaultOwner == nil
      && defaultGroup == nil && compression == nil
  }
}

/// A synchronization endpoint and its live connection state.
public struct SyncEndpoint: Codable, Sendable, Hashable {
  /// The transport used to reach the endpoint. Encoded as `protocol` on the wire.
  public var transport: EndpointProtocol
  public var user: String?
  public var host: String?
  public var port: UInt16?
  public var path: String
  public var connected: Bool
  public var state: EndpointState?
  public var configuration: SyncEndpointConfiguration?

  private enum CodingKeys: String, CodingKey {
    case transport = "protocol"
    case user
    case host
    case port
    case path
    case connected
    case state
    case configuration
  }

  public init(
    transport: EndpointProtocol,
    user: String? = nil,
    host: String? = nil,
    port: UInt16? = nil,
    path: String,
    connected: Bool,
    state: EndpointState? = nil,
    configuration: SyncEndpointConfiguration? = nil
  ) {
    self.transport = transport
    self.user = user
    self.host = host
    self.port = port
    self.path = path
    self.connected = connected
    self.state = state
    self.configuration = configuration
  }

  /// A short label for the endpoint, e.g. `deploy@prod-01`.
  public var shortLabel: String {
    switch transport {
    case .local:
      return "This Mac"
    case .ssh:
      var parts = [String]()
      if let user, !user.isEmpty { parts.append(user) }
      if let host, !host.isEmpty { parts.append(host) }
      if let port, port != 0 { parts.append(String(port)) }
      return parts.isEmpty ? "SSH" : parts.joined(separator: ":")
    case .docker:
      return host ?? "Docker"
    }
  }

  /// The human-readable URL representation, mirroring `url.URL.Format`.
  public var formatted: String {
    switch transport {
    case .local:
      return path
    case .ssh:
      var result = host ?? ""
      if let user, !user.isEmpty { result = "\(user)@\(result)" }
      if let port, port != 0 { result = "\(result):\(port)" }
      return "\(result):\(path)"
    case .docker:
      var result = host ?? ""
      if let user, !user.isEmpty { result = "\(user)@\(result)" }
      return "docker://\(result)\(path.hasPrefix("/") ? path : "/\(path)")"
    }
  }
}

/// Live state for a connected endpoint.
public struct EndpointState: Codable, Sendable, Hashable {
  public var scanned: Bool
  public var directories: UInt64
  public var files: UInt64
  public var symbolicLinks: UInt64
  public var totalFileSize: UInt64
  public var scanProblems: [SyncProblem]
  public var transitionProblems: [SyncProblem]
  public var stagingProgress: StagingProgress?

  public init(
    scanned: Bool = false,
    directories: UInt64 = 0,
    files: UInt64 = 0,
    symbolicLinks: UInt64 = 0,
    totalFileSize: UInt64 = 0,
    scanProblems: [SyncProblem] = [],
    transitionProblems: [SyncProblem] = [],
    stagingProgress: StagingProgress? = nil
  ) {
    self.scanned = scanned
    self.directories = directories
    self.files = files
    self.symbolicLinks = symbolicLinks
    self.totalFileSize = totalFileSize
    self.scanProblems = scanProblems
    self.transitionProblems = transitionProblems
    self.stagingProgress = stagingProgress
  }

  public var totalEntries: UInt64 { directories + files + symbolicLinks }
}

/// Progress of an in-flight rsync staging operation.
public struct StagingProgress: Codable, Sendable, Hashable {
  public var path: String
  public var receivedSize: UInt64
  public var expectedSize: UInt64
  public var receivedFiles: UInt64
  public var expectedFiles: UInt64
  public var totalReceivedSize: UInt64

  public init(
    path: String,
    receivedSize: UInt64,
    expectedSize: UInt64,
    receivedFiles: UInt64,
    expectedFiles: UInt64,
    totalReceivedSize: UInt64
  ) {
    self.path = path
    self.receivedSize = receivedSize
    self.expectedSize = expectedSize
    self.receivedFiles = receivedFiles
    self.expectedFiles = expectedFiles
    self.totalReceivedSize = totalReceivedSize
  }

  /// Fraction complete in the range 0...1.
  public var fraction: Double {
    guard expectedSize > 0 else { return 0 }
    return min(1, Double(receivedSize) / Double(expectedSize))
  }
}

/// A non-terminal problem encountered while scanning or transitioning.
public struct SyncProblem: Codable, Sendable, Hashable, Identifiable {
  public var id: String { "\(path)-\(error)" }
  public var path: String
  public var error: String

  public init(path: String, error: String) {
    self.path = path
    self.error = error
  }
}

/// A conflict detected during reconciliation.
public struct SyncConflict: Codable, Sendable, Hashable, Identifiable {
  public var id: String { root }
  public var root: String
  public var alphaChanges: [SyncChange]
  public var betaChanges: [SyncChange]

  public init(root: String, alphaChanges: [SyncChange] = [], betaChanges: [SyncChange] = []) {
    self.root = root
    self.alphaChanges = alphaChanges
    self.betaChanges = betaChanges
  }
}

/// A filesystem content change on one side of a conflict.
public struct SyncChange: Codable, Sendable, Hashable {
  public var path: String

  public init(path: String) {
    self.path = path
  }
}

// MARK: - Activity Event

/// A single entry in a session's activity timeline.
public struct SyncEvent: Codable, Sendable, Hashable, Identifiable {
  /// The category of activity an event represents.
  public enum Kind: String, Codable, Sendable, Hashable {
    case scan
    case stage
    case transition
    case cycle
    case conflict
    case problem
    case error
    case info

    public var symbolName: String {
      switch self {
      case .scan: return "magnifyingglass"
      case .stage: return "shippingbox"
      case .transition: return "arrow.triangle.swap"
      case .cycle: return "checkmark.circle"
      case .conflict: return "exclamationmark.triangle.fill"
      case .problem: return "folder.badge.questionmark"
      case .error: return "xmark.octagon.fill"
      case .info: return "info.circle"
      }
    }
  }

  public var id: String
  public var timestamp: String
  public var kind: Kind
  public var message: String
  public var detail: String?

  public init(
    id: String,
    timestamp: String,
    kind: Kind,
    message: String,
    detail: String? = nil
  ) {
    self.id = id
    self.timestamp = timestamp
    self.kind = kind
    self.message = message
    self.detail = detail
  }
}

// MARK: - Session

/// A synchronization session.
public struct SyncSession: Codable, Sendable, Hashable, Identifiable {
  public var id: String { identifier }

  public var identifier: String
  public var name: String
  /// A local display name that overrides the daemon's name.
  ///
  /// The Mutagen daemon cannot rename a session, so the app keeps its own
  /// name for the session and shows it everywhere the session is listed.
  public var localAlias: String?
  public var labels: [String: String]
  public var paused: Bool
  public var status: SyncStatus
  public var alpha: SyncEndpoint
  public var beta: SyncEndpoint
  public var mode: SyncMode
  public var creationTime: String
  public var creatingVersion: String
  public var lastError: String?
  public var successfulCycles: UInt64
  public var conflicts: [SyncConflict]
  public var excludedConflicts: UInt64
  public var events: [SyncEvent]
  public var settings: SyncSettings

  public init(
    identifier: String,
    name: String,
    localAlias: String? = nil,
    labels: [String: String] = [:],
    paused: Bool = false,
    status: SyncStatus,
    alpha: SyncEndpoint,
    beta: SyncEndpoint,
    mode: SyncMode = .twoWaySafe,
    creationTime: String = "",
    creatingVersion: String = "0.0.0",
    lastError: String? = nil,
    successfulCycles: UInt64 = 0,
    conflicts: [SyncConflict] = [],
    excludedConflicts: UInt64 = 0,
    events: [SyncEvent] = [],
    settings: SyncSettings = SyncSettings()
  ) {
    self.identifier = identifier
    self.name = name
    self.localAlias = localAlias
    self.labels = labels
    self.paused = paused
    self.status = status
    self.alpha = alpha
    self.beta = beta
    self.mode = mode
    self.creationTime = creationTime
    self.creatingVersion = creatingVersion
    self.lastError = lastError
    self.successfulCycles = successfulCycles
    self.conflicts = conflicts
    self.excludedConflicts = excludedConflicts
    self.events = events
    self.settings = settings
  }

  /// The display title for the session, falling back to the identifier.
  ///
  /// A local alias wins over the daemon's name, because that is what the
  /// user typed in the app.
  public var title: String {
    if let localAlias, !localAlias.isEmpty { return localAlias }
    return name.isEmpty ? String(identifier.prefix(8)) : name
  }

  /// The name the daemon knows the session by, ignoring any local alias.
  public var daemonName: String {
    name.isEmpty ? String(identifier.prefix(8)) : name
  }

  /// Whether the visible title differs from the daemon's name.
  public var hasAlias: Bool {
    guard let localAlias, !localAlias.isEmpty else { return false }
    return localAlias != daemonName
  }

  /// Every non-default CLI option needed to recreate this session.
  public var advancedOptions: SyncAdvancedOptions {
    var options = SyncAdvancedOptions()
    options.paused = paused
    options.labels = labels
    options.hash = settings.hash == "sha1" ? "" : settings.hash
    options.maxEntryCount = settings.maxEntryCount > 0 ? String(settings.maxEntryCount) : ""
    options.maxStagingFileSize = settings.maxStagingFileSize
    options.probeMode = settings.probeMode
    options.scanMode = settings.scanMode == "full" ? "" : settings.scanMode
    options.stageMode = settings.stageMode == "mutagen" ? "" : settings.stageMode
    options.symlinkMode = settings.symlinkMode == "portable" ? "" : settings.symlinkMode
    options.watchMode = settings.watchMode == "portable" ? "" : settings.watchMode
    options.watchPollingInterval =
      settings.watchPollingInterval > 0 ? String(settings.watchPollingInterval) : ""
    options.ignoreSyntax = settings.ignoreSyntax
    options.permissionsMode = settings.permissionsMode == "portable" ? "" : settings.permissionsMode
    options.defaultFileMode = settings.defaultFileMode
    options.defaultDirectoryMode = settings.defaultDirectoryMode
    options.defaultOwner = settings.defaultOwner
    options.defaultGroup = settings.defaultGroup
    options.compression = settings.compression
    options.alpha = SyncSideOptions(configuration: alpha.configuration)
    options.beta = SyncSideOptions(configuration: beta.configuration)
    return options
  }

  /// The `mutagen sync create` command that recreates this session.
  public var equivalentCommand: String {
    SyncCommand.create(
      name: title,
      mode: mode.rawValue,
      ignoreVCS: settings.ignoreVCS,
      ignorePaths: settings.ignorePaths,
      alpha: alpha.formatted,
      beta: beta.formatted,
      advanced: advancedOptions
    )
  }

  /// Whether the session requires user attention.
  public var needsAttention: Bool {
    if paused || status.isHalted { return true }
    if let lastError, !lastError.isEmpty { return true }
    if !conflicts.isEmpty { return true }
    let scanProblems =
      (alpha.state?.scanProblems.count ?? 0) + (beta.state?.scanProblems.count ?? 0)
    let transitionProblems =
      (alpha.state?.transitionProblems.count ?? 0) + (beta.state?.transitionProblems.count ?? 0)
    return scanProblems > 0 || transitionProblems > 0
  }
}

// MARK: - Forwarding

/// A port forwarding session.
public struct ForwardingSession: Codable, Sendable, Hashable, Identifiable {
  public var id: String { identifier }

  public var identifier: String
  public var name: String
  public var labels: [String: String]
  public var paused: Bool
  public var status: ForwardingStatus
  public var source: ForwardingEndpoint
  public var destination: ForwardingEndpoint
  public var openConnections: UInt64
  public var totalConnections: UInt64
  public var totalOutboundData: UInt64
  public var totalInboundData: UInt64
  public var lastError: String?
  public var socketConfiguration: ForwardingSocketConfiguration?

  public init(
    identifier: String,
    name: String,
    labels: [String: String] = [:],
    paused: Bool = false,
    status: ForwardingStatus,
    source: ForwardingEndpoint,
    destination: ForwardingEndpoint,
    openConnections: UInt64 = 0,
    totalConnections: UInt64 = 0,
    totalOutboundData: UInt64 = 0,
    totalInboundData: UInt64 = 0,
    lastError: String? = nil,
    socketConfiguration: ForwardingSocketConfiguration? = nil
  ) {
    self.identifier = identifier
    self.name = name
    self.labels = labels
    self.paused = paused
    self.status = status
    self.source = source
    self.destination = destination
    self.openConnections = openConnections
    self.totalConnections = totalConnections
    self.totalOutboundData = totalOutboundData
    self.totalInboundData = totalInboundData
    self.lastError = lastError
    self.socketConfiguration = socketConfiguration
  }

  public var title: String {
    name.isEmpty ? String(identifier.prefix(8)) : name
  }
}

/// Unix-domain-socket options for a port forward.
public struct ForwardingSocketConfiguration: Codable, Sendable, Hashable {
  public var overwriteMode: String?
  public var owner: String?
  public var group: String?
  public var permissionMode: String?

  public init(
    overwriteMode: String? = nil,
    owner: String? = nil,
    group: String? = nil,
    permissionMode: String? = nil
  ) {
    self.overwriteMode = overwriteMode
    self.owner = owner
    self.group = group
    self.permissionMode = permissionMode
  }

  public var isEmpty: Bool {
    overwriteMode == nil && owner == nil && group == nil && permissionMode == nil
  }
}

/// One side of a forwarding session.
public struct ForwardingEndpoint: Codable, Sendable, Hashable {
  /// The transport used to reach the endpoint. Encoded as `protocol` on the wire.
  public var transport: EndpointProtocol
  public var user: String?
  public var host: String?
  public var port: UInt16?
  public var endpoint: String
  public var connected: Bool
  public var socketConfiguration: ForwardingSocketConfiguration?

  private enum CodingKeys: String, CodingKey {
    case transport = "protocol"
    case user
    case host
    case port
    case endpoint
    case connected
    case socketConfiguration
  }

  public init(
    transport: EndpointProtocol,
    user: String? = nil,
    host: String? = nil,
    port: UInt16? = nil,
    endpoint: String,
    connected: Bool,
    socketConfiguration: ForwardingSocketConfiguration? = nil
  ) {
    self.transport = transport
    self.user = user
    self.host = host
    self.port = port
    self.endpoint = endpoint
    self.connected = connected
    self.socketConfiguration = socketConfiguration
  }
}

// MARK: - Daemon

/// Status of the local Mutagen daemon.
public struct DaemonStatus: Sendable, Hashable {
  public var running: Bool
  public var version: String
  public var dataDirectory: String
  public var activeSessions: Int
  public var pid: Int?

  public init(
    running: Bool,
    version: String,
    dataDirectory: String,
    activeSessions: Int,
    pid: Int? = nil
  ) {
    self.running = running
    self.version = version
    self.dataDirectory = dataDirectory
    self.activeSessions = activeSessions
    self.pid = pid
  }
}

// MARK: - Formatting

public enum Format {
  /// The locale used for all user-facing number and date formatting.
  ///
  /// The app ships an English-only interface, so formatting must not follow
  /// the host locale — otherwise a German or Chinese system would render
  /// mixed-language dates inside an otherwise English UI.
  public static let locale = Locale(identifier: "en_US")

  /// Formats a byte count using decimal units, e.g. `284.7 MB`.
  ///
  /// `ByteCountFormatter` is avoided here because it renders an empty
  /// payload as "Zero KB" and has no locale override on Darwin.
  public static func bytes(_ count: UInt64) -> String {
    guard count > 0 else { return "0 B" }
    let units = ["B", "KB", "MB", "GB", "TB", "PB"]
    var value = Double(count)
    var unitIndex = 0
    while value >= 1000, unitIndex < units.count - 1 {
      value /= 1000
      unitIndex += 1
    }
    if unitIndex == 0 { return "\(count) B" }
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.locale = locale
    formatter.groupingSeparator = ","
    formatter.minimumFractionDigits = value < 10 ? 1 : 0
    formatter.maximumFractionDigits = value < 10 ? 1 : 0
    let number = formatter.string(from: NSNumber(value: value)) ?? String(value)
    return "\(number) \(units[unitIndex])"
  }

  /// Formats a count with thousands separators.
  public static func count(_ value: UInt64) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSeparator = ","
    formatter.locale = locale
    return formatter.string(from: NSNumber(value: value)) ?? String(value)
  }

  /// Formats a count with the correct singular or plural noun, e.g.
  /// `1 session`, `0 sessions`, `2 projects`.
  public static func plural(_ value: Int, _ singular: String, _ plural: String? = nil) -> String {
    let noun = value == 1 ? singular : (plural ?? singular + "s")
    return "\(value) \(noun)"
  }

  /// Parses an RFC 3339 timestamp into a `Date`.
  public static func date(_ timestamp: String) -> Date? {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    var date = formatter.date(from: timestamp)
    if date == nil {
      formatter.formatOptions = [.withInternetDateTime]
      date = formatter.date(from: timestamp)
    }
    return date
  }

  /// Formats an RFC 3339 timestamp as a relative duration from now.
  public static func relativeTime(_ timestamp: String, now: Date = Date()) -> String {
    guard let date = date(timestamp) else { return timestamp }
    let relative = RelativeDateTimeFormatter()
    relative.unitsStyle = .full
    relative.locale = locale
    return relative.localizedString(for: date, relativeTo: now)
  }

  /// Formats an RFC 3339 timestamp as a wall-clock time, e.g. `09:14:32`.
  public static func clockTime(_ timestamp: String) -> String {
    guard let date = date(timestamp) else { return "--:--:--" }
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.timeZone = TimeZone.current
    formatter.dateFormat = "HH:mm:ss"
    return formatter.string(from: date)
  }

  /// Formats an RFC 3339 timestamp as an absolute date and time.
  public static func absoluteTime(_ timestamp: String) -> String {
    guard let date = date(timestamp) else { return timestamp }
    return absoluteDate(date)
  }

  /// Formats a date as an absolute English date and time.
  public static func absoluteDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.timeZone = TimeZone.current
    formatter.dateFormat = "d MMM yyyy 'at' HH:mm:ss"
    return formatter.string(from: date)
  }

  /// Formats a date as a relative English duration from now.
  public static func relativeDate(_ date: Date, now: Date = Date()) -> String {
    let relative = RelativeDateTimeFormatter()
    relative.unitsStyle = .full
    relative.locale = locale
    return relative.localizedString(for: date, relativeTo: now)
  }
}
