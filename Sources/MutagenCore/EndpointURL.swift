import Foundation

/// A parsed synchronization endpoint URL.
///
/// The app stores endpoints as strings (that is what the daemon reports), but
/// the editor needs the individual fields back. Parsing lives here so the new,
/// edit and archive sheets all agree on what a URL means.
public struct EndpointURL: Sendable, Hashable {
  public var transport: EndpointProtocol
  public var user: String?
  public var host: String?
  public var port: UInt16?
  public var path: String

  public init(
    transport: EndpointProtocol,
    user: String? = nil,
    host: String? = nil,
    port: UInt16? = nil,
    path: String
  ) {
    self.transport = transport
    self.user = user
    self.host = host
    self.port = port
    self.path = path
  }

  /// Creates a URL description from a live endpoint.
  public init(endpoint: SyncEndpoint) {
    self.init(
      transport: endpoint.transport,
      user: endpoint.user,
      host: endpoint.host,
      port: endpoint.port,
      path: endpoint.path
    )
  }

  /// The canonical string form, mirroring `url.URL.Format` in Mutagen.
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

  /// Parses a Mutagen endpoint URL.
  ///
  /// Supported forms:
  /// - Local paths: `/absolute/path`, `~/path` or `file:///path`
  /// - SSH (SCP style): `[user@]host:path` and `[user@]host:port:path`
  /// - Docker: `docker://[user@]container/path`
  public static func parse(_ raw: String) -> EndpointURL? {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty, !value.hasPrefix("<") else { return nil }

    if value.hasPrefix("docker://") {
      let rest = String(value.dropFirst("docker://".count))
      guard !rest.isEmpty else { return nil }
      guard let slash = rest.firstIndex(of: "/") else {
        return EndpointURL(transport: .docker, host: rest, path: "/")
      }
      let head = String(rest[..<slash])
      let path = String(rest[slash...])
      var user: String?
      var host = head
      if let at = head.firstIndex(of: "@") {
        user = String(head[..<at])
        host = String(head[head.index(after: at)...])
      }
      return EndpointURL(
        transport: .docker, user: user?.nonEmpty, host: host.nonEmpty, path: path)
    }

    if value.hasPrefix("file://") {
      return EndpointURL(transport: .local, path: String(value.dropFirst("file://".count)))
    }

    if value.hasPrefix("/") || value.hasPrefix("~") || value.hasPrefix(".") {
      return EndpointURL(transport: .local, path: value)
    }

    // SCP-style SSH URL. The user name, when present, ends at the first `@`;
    // the host ends at the next `:` and an all-digit segment there is a port.
    var user: String?
    var remainder = value
    if let at = value.firstIndex(of: "@") {
      user = String(value[..<at])
      remainder = String(value[value.index(after: at)...])
    }
    guard let colon = remainder.firstIndex(of: ":") else { return nil }
    let host = String(remainder[..<colon])
    guard !host.isEmpty else { return nil }
    var after = String(remainder[remainder.index(after: colon)...])
    var port: UInt16?
    if let second = after.firstIndex(of: ":") {
      let candidate = String(after[..<second])
      if let parsed = UInt16(candidate), parsed > 0 {
        port = parsed
        after = String(after[after.index(after: second)...])
      }
    }
    return EndpointURL(
      transport: .ssh, user: user?.nonEmpty, host: host, port: port, path: after)
  }
}

extension String {
  /// The string itself, or `nil` when it is empty.
  var nonEmpty: String? { isEmpty ? nil : self }
}
