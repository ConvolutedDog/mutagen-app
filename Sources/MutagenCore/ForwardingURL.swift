import Foundation

// MARK: - Forwarding URL

/// A parsed port-forwarding endpoint.
///
/// Mutagen forwarding URLs look like `tcp:localhost:8080` for a local
/// listener, `user@host:tcp:localhost:80` for an SSH destination, and
/// `docker://container:tcp:localhost:80` inside a container.
public struct ForwardingURL: Codable, Sendable, Hashable {
  public static let protocols = ["tcp", "tcp4", "tcp6", "unix", "npipe"]

  public var transport: EndpointProtocol
  public var user: String?
  public var host: String?
  public var port: UInt16?
  public var protocolName: String
  public var address: String

  public init(
    transport: EndpointProtocol,
    user: String? = nil,
    host: String? = nil,
    port: UInt16? = nil,
    protocolName: String = "tcp",
    address: String
  ) {
    self.transport = transport
    self.user = user
    self.host = host
    self.port = port
    self.protocolName = protocolName
    self.address = address
  }

  public var formatted: String {
    let path = "\(protocolName):\(address)"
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
      return "docker://\(result):\(path)"
    }
  }

  public static func parse(_ raw: String) -> ForwardingURL? {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return nil }

    if value.hasPrefix("docker://") {
      let rest = String(value.dropFirst("docker://".count))
      guard let colon = rest.firstIndex(of: ":") else { return nil }
      let head = String(rest[..<colon])
      let path = String(rest[rest.index(after: colon)...])
      guard let pathComponents = parseProtocolAndAddress(path) else { return nil }
      var user: String?
      var container = head
      if let at = head.firstIndex(of: "@") {
        user = String(head[..<at])
        container = String(head[head.index(after: at)...])
      }
      guard !container.isEmpty else { return nil }
      return ForwardingURL(
        transport: .docker,
        user: user?.nonEmpty,
        host: container,
        protocolName: pathComponents.protocol,
        address: pathComponents.address
      )
    }

    let components = value.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
    guard let protocolIndex = components.firstIndex(where: { protocols.contains($0) }) else {
      return nil
    }
    guard protocolIndex + 1 < components.count else { return nil }
    let protocolName = components[protocolIndex]
    let address = components[(protocolIndex + 1)...].joined(separator: ":")

    if protocolIndex == 0 {
      return ForwardingURL(
        transport: .local, protocolName: protocolName, address: address)
    }

    let head = Array(components[..<protocolIndex])
    guard let first = head.first, !first.isEmpty else { return nil }
    var user: String?
    var host = first
    if let at = first.firstIndex(of: "@") {
      user = String(first[..<at])
      host = String(first[first.index(after: at)...])
    }
    var sshPort: UInt16?
    if head.count > 1 {
      sshPort = UInt16(head[1])
    }
    return ForwardingURL(
      transport: .ssh,
      user: user?.nonEmpty,
      host: host,
      port: sshPort,
      protocolName: protocolName,
      address: address
    )
  }

  private static func parseProtocolAndAddress(_ path: String) -> (
    protocol: String, address: String
  )? {
    guard let colon = path.firstIndex(of: ":") else { return nil }
    let protocolName = String(path[..<colon])
    let address = String(path[path.index(after: colon)...])
    guard protocols.contains(protocolName), !address.isEmpty else { return nil }
    return (protocolName, address)
  }
}

extension ForwardingEndpoint {
  /// The canonical forwarding URL for this endpoint.
  public var formattedURL: String {
    switch transport {
    case .local:
      return endpoint
    case .ssh:
      var result = host ?? ""
      if let user, !user.isEmpty { result = "\(user)@\(result)" }
      if let port, port != 0 { result = "\(result):\(port)" }
      return "\(result):\(endpoint)"
    case .docker:
      var result = host ?? ""
      if let user, !user.isEmpty { result = "\(user)@\(result)" }
      return "docker://\(result):\(endpoint)"
    }
  }
}

// MARK: - Drafts

/// One editable side of a port-forwarding session.
public struct ForwardingEndpointDraft: Codable, Sendable, Hashable {
  public var transport: EndpointProtocol = .local
  public var forwardingProtocol: String = "tcp"
  public var address: String = "localhost:8080"
  public var user: String = ""
  public var host: String = ""
  public var port: String = ""

  public init() {}

  public init(
    transport: EndpointProtocol,
    forwardingProtocol: String = "tcp",
    address: String,
    user: String = "",
    host: String = "",
    port: String = ""
  ) {
    self.transport = transport
    self.forwardingProtocol = forwardingProtocol
    self.address = address
    self.user = user
    self.host = host
    self.port = port
  }

  public init(url: ForwardingURL) {
    self.transport = url.transport
    self.forwardingProtocol = url.protocolName
    self.address = url.address
    self.user = url.user ?? ""
    self.host = url.host ?? ""
    self.port = url.port.map(String.init) ?? ""
  }

  public var url: String {
    ForwardingURL(
      transport: transport,
      user: user.trimmingCharacters(in: .whitespaces).nonEmpty,
      host: host.trimmingCharacters(in: .whitespaces).nonEmpty,
      port: UInt16(port),
      protocolName: forwardingProtocol,
      address: address.trimmingCharacters(in: .whitespaces)
    ).formatted
  }

  public var isValid: Bool {
    guard ForwardingURL.protocols.contains(forwardingProtocol) else { return false }
    let trimmedAddress = address.trimmingCharacters(in: .whitespaces)
    guard !trimmedAddress.isEmpty else { return false }
    if forwardingProtocol == "tcp" || forwardingProtocol == "tcp4"
      || forwardingProtocol == "tcp6"
    {
      guard trimmedAddress.contains(":") else { return false }
    }
    if transport != .local {
      guard !host.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
    }
    if transport == .ssh, !port.trimmingCharacters(in: .whitespaces).isEmpty {
      guard let value = UInt16(port), value > 0 else { return false }
    }
    return true
  }
}

/// A partially configured port-forwarding session.
public struct ForwardingDraft: Identifiable, Codable, Sendable, Hashable {
  public var id = UUID()
  public var name: String = ""
  public var labelsText: String = ""
  public var paused: Bool = false
  public var noGlobalConfiguration: Bool = false
  public var configurationFiles: String = ""
  public var source = ForwardingEndpointDraft(
    transport: .local, address: "localhost:8080")
  public var destination = ForwardingEndpointDraft(
    transport: .ssh, address: "localhost:80")
  public var socketOverwriteMode: String = ""
  public var socketOwner: String = ""
  public var socketGroup: String = ""
  public var socketPermissionMode: String = ""
  public var sourceOverwriteMode: String = ""
  public var sourceOwner: String = ""
  public var sourceGroup: String = ""
  public var sourcePermissionMode: String = ""
  public var destinationOverwriteMode: String = ""
  public var destinationOwner: String = ""
  public var destinationGroup: String = ""
  public var destinationPermissionMode: String = ""

  public init() {}

  public init(session: ForwardingSession) {
    self.name = session.title
    self.labelsText = session.labels
      .sorted { $0.key < $1.key }
      .map { "\($0.key)=\($0.value)" }
      .joined(separator: ", ")
    self.paused = session.paused
    if let sourceURL = ForwardingURL.parse(session.source.formattedURL) {
      self.source = ForwardingEndpointDraft(url: sourceURL)
    }
    if let destinationURL = ForwardingURL.parse(session.destination.formattedURL) {
      self.destination = ForwardingEndpointDraft(url: destinationURL)
    }
    if let socket = session.socketConfiguration {
      self.socketOverwriteMode = socket.overwriteMode ?? ""
      self.socketOwner = socket.owner ?? ""
      self.socketGroup = socket.group ?? ""
      self.socketPermissionMode = socket.permissionMode ?? ""
    }
    if let socket = session.source.socketConfiguration {
      self.sourceOverwriteMode = socket.overwriteMode ?? ""
      self.sourceOwner = socket.owner ?? ""
      self.sourceGroup = socket.group ?? ""
      self.sourcePermissionMode = socket.permissionMode ?? ""
    }
    if let socket = session.destination.socketConfiguration {
      self.destinationOverwriteMode = socket.overwriteMode ?? ""
      self.destinationOwner = socket.owner ?? ""
      self.destinationGroup = socket.group ?? ""
      self.destinationPermissionMode = socket.permissionMode ?? ""
    }
  }

  public var parsedLabels: [String: String] {
    var labels: [String: String] = [:]
    for pair in labelsText.split(separator: ",") {
      let pieces = pair.split(separator: "=", maxSplits: 1)
      guard pieces.count == 2 else { continue }
      let key = pieces[0].trimmingCharacters(in: .whitespaces)
      let value = pieces[1].trimmingCharacters(in: .whitespaces)
      guard !key.isEmpty else { continue }
      labels[key] = value
    }
    return labels
  }

  public var isValid: Bool {
    source.isValid && destination.isValid
  }

  /// Everything after `mutagen forward create`.
  public var commandArguments: [String] {
    var arguments: [String] = []
    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmedName.isEmpty { arguments.append("--name=\(trimmedName)") }
    for (key, value) in parsedLabels.sorted(by: { $0.key < $1.key }) {
      arguments.append("-l")
      arguments.append("\(key)=\(value)")
    }
    if paused { arguments.append("--paused") }
    if noGlobalConfiguration { arguments.append("--no-global-configuration") }
    for file in configurationFiles.split(separator: ",") {
      let trimmed = file.trimmingCharacters(in: .whitespaces)
      if !trimmed.isEmpty { arguments.append("--configuration-file=\(trimmed)") }
    }

    func add(_ flag: String, _ value: String) {
      guard !value.isEmpty else { return }
      arguments.append("--\(flag)=\(value)")
    }
    add("socket-overwrite-mode", socketOverwriteMode)
    add("socket-owner", socketOwner)
    add("socket-group", socketGroup)
    add("socket-permission-mode", socketPermissionMode)
    add("socket-overwrite-mode-source", sourceOverwriteMode)
    add("socket-owner-source", sourceOwner)
    add("socket-group-source", sourceGroup)
    add("socket-permission-mode-source", sourcePermissionMode)
    add("socket-overwrite-mode-destination", destinationOverwriteMode)
    add("socket-owner-destination", destinationOwner)
    add("socket-group-destination", destinationGroup)
    add("socket-permission-mode-destination", destinationPermissionMode)
    arguments.append(source.url)
    arguments.append(destination.url)
    return arguments
  }

  /// The equivalent command shown in the UI.
  public var commandPreview: String {
    let rendered = commandArguments.map { argument -> String in
      if argument.hasPrefix("--"), let equals = argument.firstIndex(of: "=") {
        let flag = String(argument[...equals])
        let value = String(argument[argument.index(after: equals)...])
        if value.contains(" ") || value.contains("'") {
          return flag + ShellCommand.quote(value)
        }
        return argument
      }
      if argument.contains(" ") || argument.contains("'") {
        return ShellCommand.quote(argument)
      }
      return argument
    }
    return (["mutagen", "forward", "create"] + rendered).joined(separator: " ")
  }
}
