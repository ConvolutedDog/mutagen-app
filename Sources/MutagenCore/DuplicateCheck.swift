import Foundation

/// Detects sessions and port forwards that would collide with existing ones.
///
/// Mutagen allows duplicate display names, but two sessions pointing at the
/// same endpoint pair, or two forwards listening on the same local address,
/// are almost always a mistake. The app checks before it sends the create
/// command so the user gets a clear explanation instead of a daemon error.
public enum DuplicateCheck {

  /// A canonical representation of a synchronization endpoint.
  public static func canonicalEndpoint(_ raw: String) -> String {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let endpoint = EndpointURL.parse(value) else { return value.lowercased() }
    switch endpoint.transport {
    case .local:
      return "local:" + canonicalLocalPath(endpoint.path)
    case .ssh:
      let user = (endpoint.user ?? "").lowercased()
      let host = (endpoint.host ?? "").lowercased()
      let port = endpoint.port ?? 22
      return "ssh:\(user)@\(host):\(port):\(canonicalRemotePath(endpoint.path))"
    case .docker:
      let user = (endpoint.user ?? "").lowercased()
      let host = (endpoint.host ?? "").lowercased()
      return "docker:\(user)@\(host):\(canonicalRemotePath(endpoint.path))"
    }
  }

  /// Compares a candidate sync session with the live sessions.
  public static func syncDuplicateMessage(
    name: String,
    alpha: String,
    beta: String,
    sessions: [SyncSession],
    excluding identifier: String? = nil
  ) -> String? {
    let candidateName = normalizedName(name)
    let candidateAlpha = canonicalEndpoint(alpha)
    let candidateBeta = canonicalEndpoint(beta)

    for session in sessions where session.identifier != identifier {
      if !candidateName.isEmpty, matchesName(candidateName, session) {
        return
          "A session named “\(session.title)” already exists. Use a different name or edit that session."
      }
      let existingAlpha = canonicalEndpoint(session.alpha.formatted)
      let existingBeta = canonicalEndpoint(session.beta.formatted)
      if candidateAlpha == existingAlpha, candidateBeta == existingBeta {
        return "A session between the same two endpoints already exists: “\(session.title)”."
      }
      if candidateAlpha == existingBeta, candidateBeta == existingAlpha {
        return "A session between the same two endpoints already exists: “\(session.title)”."
      }
    }
    return nil
  }

  /// Compares an archived session with the live sessions before restoring it.
  public static func archivedDuplicateMessage(
    _ archived: ArchivedSession,
    sessions: [SyncSession]
  ) -> String? {
    syncDuplicateMessage(
      name: archived.name,
      alpha: archived.alpha,
      beta: archived.beta,
      sessions: sessions
    )
  }

  /// Compares a candidate port forward with the live forwards.
  ///
  /// The source is the local listener, so reusing it is the important
  /// conflict: only one process can bind a local port or socket.
  public static func forwardingDuplicateMessage(
    name: String,
    source: String,
    destination _: String,
    sessions: [ForwardingSession],
    excluding identifier: String? = nil
  ) -> String? {
    let candidateName = normalizedName(name)
    let candidateSource = canonicalForwardingEndpoint(source)

    for session in sessions where session.identifier != identifier {
      if !candidateName.isEmpty,
        normalizedName(session.name) == candidateName
      {
        return
          "A port forward named “\(session.title)” already exists. Use a different name or edit that forward."
      }
      let existingSource = canonicalForwardingEndpoint(session.source.formattedURL)
      if candidateSource == existingSource {
        return
          "Another port forward already listens on \(session.source.formattedURL): “\(session.title)”."
      }
    }
    return nil
  }

  /// Compares a project configuration path with projects already known to the app.
  ///
  /// Uniqueness is keyed on the YAML path so multiple `-f` configs in one
  /// folder are allowed. When `configurationPath` is omitted, the conventional
  /// `directory/mutagen.yml` path is assumed (create-project flow).
  public static func projectDuplicateMessage(
    directory: String,
    configurationPath: String? = nil,
    projects: [MutagenProject],
    registeredDirectories: [String],
    registeredConfigurationPaths: [String] = []
  ) -> String? {
    let candidateDirectory = canonicalLocalPath(directory)
    let candidatePath = canonicalLocalPath(
      configurationPath
        ?? (directory as NSString).appendingPathComponent(ProjectDiscovery.configurationFileName)
    )
    if let project = projects.first(where: {
      guard let path = $0.configurationPath else { return false }
      return canonicalLocalPath(path) == candidatePath
    }) {
      return "The configuration is already used by the project “\(project.name)”."
    }
    if registeredConfigurationPaths.contains(where: { canonicalLocalPath($0) == candidatePath }) {
      return "That configuration is already registered as a project."
    }
    // Legacy directory-only registrations (pre path persistence) still collide
    // with creating conventional mutagen.yml in that folder.
    if configurationPath == nil {
      let registeredInDirectory = registeredConfigurationPaths.filter {
        canonicalLocalPath(($0 as NSString).deletingLastPathComponent) == candidateDirectory
      }
      if registeredInDirectory.isEmpty,
        registeredDirectories.contains(where: { canonicalLocalPath($0) == candidateDirectory })
      {
        return "That folder is already registered as a project."
      }
    }
    return nil
  }

  // MARK: Helpers

  private static func normalizedName(_ value: String) -> String {
    value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  }

  private static func matchesName(_ candidate: String, _ session: SyncSession) -> Bool {
    normalizedName(session.daemonName) == candidate || normalizedName(session.title) == candidate
  }

  private static func canonicalLocalPath(_ raw: String) -> String {
    var path = (raw.trimmingCharacters(in: .whitespacesAndNewlines) as NSString)
      .expandingTildeInPath
    path = (path as NSString).standardizingPath
    while path.count > 1, path.hasSuffix("/") {
      path.removeLast()
    }
    return path
  }

  private static func canonicalRemotePath(_ raw: String) -> String {
    var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    while path.count > 1, path.hasSuffix("/") {
      path.removeLast()
    }
    return path
  }

  private static func canonicalForwardingEndpoint(_ raw: String) -> String {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let endpoint = ForwardingURL.parse(value) else {
      return value.lowercased()
    }
    switch endpoint.transport {
    case .local:
      let address = endpoint.address.lowercased()
        .replacingOccurrences(of: "127.0.0.1", with: "localhost")
      return "\(endpoint.protocolName.lowercased()):\(address)"
    case .ssh:
      let user = (endpoint.user ?? "").lowercased()
      let host = (endpoint.host ?? "").lowercased()
      let port = endpoint.port ?? 22
      return
        "ssh:\(user)@\(host):\(port):\(endpoint.protocolName.lowercased()):"
        + endpoint.address.lowercased()
    case .docker:
      let user = (endpoint.user ?? "").lowercased()
      let host = (endpoint.host ?? "").lowercased()
      return
        "docker:\(user)@\(host):\(endpoint.protocolName.lowercased()):"
        + endpoint.address.lowercased()
    }
  }
}
