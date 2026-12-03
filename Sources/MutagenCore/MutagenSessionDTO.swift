import Foundation

// MARK: - Synchronization Wire Format

/// The wire format of a synchronization session.
///
/// This mirrors `pkg/api/models/synchronization` in the Mutagen sources, which
/// is what the CLI's `json` template function serializes. It is deliberately
/// kept separate from the UI-facing `SyncSession` model: the UI model carries
/// derived, presentation-only fields that the daemon does not report.
struct MutagenSyncSessionDTO: Decodable {
  var identifier: String
  var version: Int?
  var creationTime: String
  var creatingVersion: String
  var alpha: MutagenEndpointDTO
  var beta: MutagenEndpointDTO
  var name: String?
  var labels: [String: String]?
  var paused: Bool
  var status: String
  var lastError: String?
  var successfulCycles: UInt64?
  var conflicts: [MutagenConflictDTO]?
  var excludedConflicts: UInt64?

  // The session configuration is embedded in the session object. Every field
  // is optional because Mutagen omits values that match the default.
  var mode: String?
  var hash: String?
  var maxEntryCount: UInt64?
  var probeMode: String?
  var scanMode: String?
  var stageMode: String?
  var ignore: MutagenIgnoreConfigurationDTO?
  var symlink: MutagenSymlinkConfigurationDTO?
  var watch: MutagenWatchConfigurationDTO?
  var permissions: MutagenPermissionsConfigurationDTO?
  var compression: MutagenCompressionConfigurationDTO?
}

extension MutagenSyncSessionDTO {
  /// Converts the wire format into the UI-facing model.
  func asSyncSession() -> SyncSession {
    SyncSession(
      identifier: identifier,
      name: name ?? "",
      labels: labels ?? [:],
      paused: paused,
      status: SyncStatus(rawValue: status) ?? .unknown,
      alpha: alpha.asSyncEndpoint(),
      beta: beta.asSyncEndpoint(),
      mode: SyncMode(rawValue: mode ?? "") ?? .twoWaySafe,
      creationTime: creationTime,
      creatingVersion: creatingVersion,
      lastError: lastError,
      successfulCycles: successfulCycles ?? 0,
      conflicts: (conflicts ?? []).map { $0.asSyncConflict() },
      excludedConflicts: excludedConflicts ?? 0,
      events: [],
      settings: SyncSettings(
        hash: hash ?? "sha1",
        scanMode: scanMode ?? "full",
        stageMode: stageMode ?? "mutagen",
        symlinkMode: symlink?.mode ?? "portable",
        watchMode: watch?.mode ?? "portable",
        watchPollingInterval: watch?.pollingInterval ?? 0,
        permissionsMode: permissions?.mode ?? "portable",
        ignorePaths: ignore?.paths ?? [],
        ignoreVCS: ignore?.vcs ?? false,
        maxEntryCount: maxEntryCount ?? 0,
        probeMode: probeMode ?? "",
        ignoreSyntax: ignore?.syntax ?? "",
        defaultFileMode: Self.octal(permissions?.defaultFileMode),
        defaultDirectoryMode: Self.octal(permissions?.defaultDirectoryMode),
        defaultOwner: permissions?.defaultOwner ?? "",
        defaultGroup: permissions?.defaultGroup ?? "",
        compression: compression?.algorithm ?? ""
      )
    )
  }

  private static func octal(_ value: UInt32?) -> String {
    guard let value, value != 0 else { return "" }
    return String(format: "%04o", value)
  }
}

// MARK: - Endpoint Wire Format

/// The wire format of a synchronization endpoint and its live state.
struct MutagenEndpointDTO: Decodable {
  var `protocol`: String
  var user: String?
  var host: String?
  var port: UInt16?
  var path: String
  var environment: [String: String]?
  var parameters: [String: String]?
  var probeMode: String?
  var scanMode: String?
  var stageMode: String?
  var ignore: MutagenIgnoreConfigurationDTO?
  var symlink: MutagenSymlinkConfigurationDTO?
  var watch: MutagenWatchConfigurationDTO?
  var permissions: MutagenPermissionsConfigurationDTO?
  var compression: MutagenCompressionConfigurationDTO?
  var connected: Bool
  /// Paused sessions omit every live-state field, including `scanned`.
  var scanned: Bool?
  var directories: UInt64?
  var files: UInt64?
  var symbolicLinks: UInt64?
  var totalFileSize: UInt64?
  var scanProblems: [MutagenProblemDTO]?
  var excludedScanProblems: UInt64?
  var transitionProblems: [MutagenProblemDTO]?
  var excludedTransitionProblems: UInt64?
  var stagingProgress: MutagenStagingProgressDTO?
}

extension MutagenEndpointDTO {
  /// Converts the wire format into the UI-facing model.
  func asSyncEndpoint() -> SyncEndpoint {
    // A paused session has no endpoint state at all. Reporting a synthetic
    // zero-value state would make the UI claim it is still scanning, so the
    // state is left nil instead.
    let hasState =
      scanned != nil || directories != nil || files != nil || symbolicLinks != nil
      || totalFileSize != nil || scanProblems != nil || transitionProblems != nil
      || stagingProgress != nil
    return SyncEndpoint(
      transport: EndpointProtocol(rawValue: `protocol`) ?? .local,
      user: user.nilIfEmpty,
      host: host.nilIfEmpty,
      port: port.flatMap { $0 == 0 ? nil : $0 },
      path: path,
      connected: connected,
      state: hasState
        ? EndpointState(
          scanned: scanned ?? false,
          directories: directories ?? 0,
          files: files ?? 0,
          symbolicLinks: symbolicLinks ?? 0,
          totalFileSize: totalFileSize ?? 0,
          scanProblems: (scanProblems ?? []).map { $0.asSyncProblem() },
          transitionProblems: (transitionProblems ?? []).map { $0.asSyncProblem() },
          stagingProgress: stagingProgress.map { $0.asStagingProgress() }
        )
        : nil,
      configuration: endpointConfiguration()
    )
  }

  private func endpointConfiguration() -> SyncEndpointConfiguration? {
    func nonEmpty(_ value: String?) -> String? {
      guard let value, !value.isEmpty else { return nil }
      return value
    }
    let configuration = SyncEndpointConfiguration(
      probeMode: nonEmpty(probeMode),
      scanMode: nonEmpty(scanMode),
      stageMode: nonEmpty(stageMode),
      symlinkMode: nonEmpty(symlink?.mode),
      watchMode: nonEmpty(watch?.mode),
      watchPollingInterval: (watch?.pollingInterval ?? 0) > 0 ? watch?.pollingInterval : nil,
      permissionsMode: nonEmpty(permissions?.mode),
      defaultFileMode: Self.octal(permissions?.defaultFileMode).nonEmpty,
      defaultDirectoryMode: Self.octal(permissions?.defaultDirectoryMode).nonEmpty,
      defaultOwner: nonEmpty(permissions?.defaultOwner),
      defaultGroup: nonEmpty(permissions?.defaultGroup),
      compression: nonEmpty(compression?.algorithm)
    )
    return configuration.isEmpty ? nil : configuration
  }

  private static func octal(_ value: UInt32?) -> String {
    guard let value, value != 0 else { return "" }
    return String(format: "%04o", value)
  }
}

// MARK: - Configuration Wire Format

/// The ignore configuration of a session.
struct MutagenIgnoreConfigurationDTO: Decodable {
  var syntax: String?
  var paths: [String]?
  var vcs: Bool?
}

/// The symbolic link configuration of a session.
struct MutagenSymlinkConfigurationDTO: Decodable {
  var mode: String?
}

/// The file watching configuration of a session.
struct MutagenWatchConfigurationDTO: Decodable {
  var mode: String?
  var pollingInterval: UInt32?
}

/// The permission propagation configuration of a session.
struct MutagenPermissionsConfigurationDTO: Decodable {
  var mode: String?
  var defaultFileMode: UInt32?
  var defaultDirectoryMode: UInt32?
  var defaultOwner: String?
  var defaultGroup: String?
}

/// The compression configuration of a session.
struct MutagenCompressionConfigurationDTO: Decodable {
  var algorithm: String?
}

// MARK: - Problem, Conflict and Staging Wire Format

/// A scan or transition problem.
struct MutagenProblemDTO: Decodable {
  var path: String
  var error: String
}

extension MutagenProblemDTO {
  func asSyncProblem() -> SyncProblem {
    SyncProblem(path: path, error: error)
  }
}

/// A reconciliation conflict.
struct MutagenConflictDTO: Decodable {
  var root: String
  var alphaChanges: [MutagenChangeDTO]?
  var betaChanges: [MutagenChangeDTO]?
}

extension MutagenConflictDTO {
  func asSyncConflict() -> SyncConflict {
    SyncConflict(
      root: root,
      alphaChanges: (alphaChanges ?? []).map { SyncChange(path: $0.path) },
      betaChanges: (betaChanges ?? []).map { SyncChange(path: $0.path) }
    )
  }
}

/// A single change on one side of a conflict.
struct MutagenChangeDTO: Decodable {
  var path: String
}

/// The progress of an in-flight rsync staging operation.
struct MutagenStagingProgressDTO: Decodable {
  var path: String
  var receivedSize: UInt64
  var expectedSize: UInt64
  var receivedFiles: UInt64
  var expectedFiles: UInt64
  var totalReceivedSize: UInt64
}

extension MutagenStagingProgressDTO {
  func asStagingProgress() -> StagingProgress {
    StagingProgress(
      path: path,
      receivedSize: receivedSize,
      expectedSize: expectedSize,
      receivedFiles: receivedFiles,
      expectedFiles: expectedFiles,
      totalReceivedSize: totalReceivedSize
    )
  }
}

// MARK: - Forwarding Wire Format

/// The wire format of a port forwarding session.
struct MutagenForwardingSessionDTO: Decodable {
  var identifier: String
  var version: Int?
  var creationTime: String
  var creatingVersion: String
  var source: MutagenForwardingEndpointDTO
  var destination: MutagenForwardingEndpointDTO
  var name: String?
  var labels: [String: String]?
  var paused: Bool
  var status: String
  var lastError: String?
  var openConnections: UInt64?
  var totalConnections: UInt64?
  var totalOutboundData: UInt64?
  var totalInboundData: UInt64?
  var socket: MutagenForwardingSocketDTO?
}

extension MutagenForwardingSessionDTO {
  /// Converts the wire format into the UI-facing model.
  func asForwardingSession() -> ForwardingSession {
    ForwardingSession(
      identifier: identifier,
      name: name ?? "",
      labels: labels ?? [:],
      paused: paused,
      status: ForwardingStatus(rawValue: status) ?? .disconnected,
      source: source.asForwardingEndpoint(),
      destination: destination.asForwardingEndpoint(),
      openConnections: openConnections ?? 0,
      totalConnections: totalConnections ?? 0,
      totalOutboundData: totalOutboundData ?? 0,
      totalInboundData: totalInboundData ?? 0,
      lastError: lastError,
      socketConfiguration: socket?.asConfiguration()
    )
  }
}

/// One side of a port forwarding session.
struct MutagenForwardingEndpointDTO: Decodable {
  var `protocol`: String
  var user: String?
  var host: String?
  var port: UInt16?
  var endpoint: String
  var environment: [String: String]?
  var parameters: [String: String]?
  var connected: Bool
  var socket: MutagenForwardingSocketDTO?
}

extension MutagenForwardingEndpointDTO {
  /// Converts the wire format into the UI-facing model.
  func asForwardingEndpoint() -> ForwardingEndpoint {
    ForwardingEndpoint(
      transport: EndpointProtocol(rawValue: `protocol`) ?? .local,
      user: user.nilIfEmpty,
      host: host.nilIfEmpty,
      port: port.flatMap { $0 == 0 ? nil : $0 },
      endpoint: endpoint,
      connected: connected,
      socketConfiguration: socket?.asConfiguration()
    )
  }
}

/// Unix-domain-socket configuration in the forwarding wire format.
struct MutagenForwardingSocketDTO: Decodable {
  var overwriteMode: String?
  var owner: String?
  var group: String?
  var permissionMode: UInt32?
}

extension MutagenForwardingSocketDTO {
  func asConfiguration() -> ForwardingSocketConfiguration? {
    let configuration = ForwardingSocketConfiguration(
      overwriteMode: overwriteMode.nilIfEmpty,
      owner: owner.nilIfEmpty,
      group: group.nilIfEmpty,
      permissionMode: permissionMode.flatMap { value -> String? in
        guard value != 0 else { return nil }
        return String(format: "%04o", value)
      }
    )
    return configuration.isEmpty ? nil : configuration
  }
}

// MARK: - Helpers

extension Optional where Wrapped == String {
  /// The wrapped value, or `nil` when it is empty.
  var nilIfEmpty: String? {
    guard let self, !self.isEmpty else { return nil }
    return self
  }
}
