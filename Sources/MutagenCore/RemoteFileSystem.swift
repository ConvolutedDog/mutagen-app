import Foundation

// MARK: - Entry

/// One entry in a directory listing.
public struct FileSystemEntry: Identifiable, Hashable, Sendable {
  public var id: String { name }
  public var name: String
  public var isDirectory: Bool
  public var isSymbolicLink: Bool

  public init(name: String, isDirectory: Bool, isSymbolicLink: Bool = false) {
    self.name = name
    self.isDirectory = isDirectory
    self.isSymbolicLink = isSymbolicLink
  }
}

// MARK: - Shortcut

/// A shortcut shown in the sidebar of the folder browser.
public struct FileSystemShortcut: Identifiable, Hashable, Sendable {
  public var id: String { "\(title)|\(path)" }
  public var title: String
  public var path: String
  public var symbolName: String

  public init(title: String, path: String, symbolName: String) {
    self.title = title
    self.path = path
    self.symbolName = symbolName
  }
}

// MARK: - Target

/// Where a folder lives.
public enum FileSystemTarget: Hashable, Sendable {
  case local
  case ssh(user: String?, host: String, port: UInt16?)
  case docker(container: String, user: String?)

  /// Whether the target has to be reached over the network.
  public var isRemote: Bool {
    switch self {
    case .local: return false
    default: return true
    }
  }

  /// A short label for the target, e.g. `SSH deploy@prod-01`.
  public var displayName: String {
    switch self {
    case .local:
      return "This Mac"
    case .ssh(let user, let host, let port):
      var result = user.map { "\($0)@\(host)" } ?? host
      if let port, port > 0 { result += ":\(port)" }
      return "SSH \(result)"
    case .docker(let container, let user):
      return user.map { "Docker \($0)@\(container)" } ?? "Docker \(container)"
    }
  }
}

// MARK: - Errors

/// Errors produced while browsing a folder.
public enum FileSystemError: LocalizedError {
  case unavailable(String)
  case failed(String)

  public var errorDescription: String? {
    switch self {
    case .unavailable(let message): return message
    case .failed(let message): return message
    }
  }
}

// MARK: - Browser

/// Lists and creates folders on the local machine, an SSH host or a Docker
/// container.
///
/// Remote listings run a small POSIX script through `sh`, so they work on
/// remote machines whose login shell is not POSIX either.
public struct FileSystemBrowser: Sendable {
  public let target: FileSystemTarget

  public init(target: FileSystemTarget) {
    self.target = target
  }

  // MARK: Shortcuts

  /// The shortcuts offered in the browser sidebar.
  public var shortcuts: [FileSystemShortcut] {
    switch target {
    case .local:
      return [
        FileSystemShortcut(title: "Home", path: "~", symbolName: "house"),
        FileSystemShortcut(title: "Desktop", path: "~/Desktop", symbolName: "display"),
        FileSystemShortcut(title: "Documents", path: "~/Documents", symbolName: "doc.text"),
        FileSystemShortcut(
          title: "Downloads", path: "~/Downloads", symbolName: "arrow.down.circle"),
      ]
    case .ssh:
      return [
        FileSystemShortcut(title: "Home", path: "~", symbolName: "house"),
        FileSystemShortcut(title: "Root", path: "/", symbolName: "externaldrive"),
        FileSystemShortcut(title: "Temporary", path: "/tmp", symbolName: "clock"),
      ]
    case .docker:
      return [
        FileSystemShortcut(title: "Home", path: "~", symbolName: "house"),
        FileSystemShortcut(title: "Root", path: "/", symbolName: "externaldrive"),
        FileSystemShortcut(
          title: "Workspace", path: "/workspace", symbolName: "square.stack.3d.up"),
        FileSystemShortcut(title: "Temporary", path: "/tmp", symbolName: "clock"),
      ]
    }
  }

  // MARK: Home

  /// Resolves the home directory of the target.
  public func homeDirectory() throws -> String {
    switch target {
    case .local:
      return NSHomeDirectory()
    case .ssh:
      return try remoteHomeDirectory()
    case .docker:
      return try dockerHomeDirectory()
    }
  }

  // MARK: Listing

  /// Lists the entries of a folder, directories first.
  public func list(_ path: String) throws -> [FileSystemEntry] {
    switch target {
    case .local:
      return try listLocal(path)
    case .ssh:
      return try listRemote(path)
    case .docker:
      return try listDocker(path)
    }
  }

  // MARK: Creating folders

  /// Creates a folder and returns its full path.
  public func createDirectory(in parent: String, named name: String) throws -> String {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, trimmed != ".", trimmed != "..", !trimmed.contains("/") else {
      throw FileSystemError.failed("Enter a folder name without slashes.")
    }
    let destination = Self.joining(parent, trimmed)
    switch target {
    case .local:
      try FileManager.default.createDirectory(
        atPath: Self.expandLocal(destination), withIntermediateDirectories: true)
    case .ssh:
      let script = "mkdir -p \(Self.remoteExpression(destination))"
      _ = try runSSH(script: script)
    case .docker:
      let script = "mkdir -p \(Self.remoteExpression(destination))"
      _ = try runDocker(script: script)
    }
    return destination
  }

  // MARK: Path helpers

  /// Joins a folder and a child name.
  public static func joining(_ parent: String, _ name: String) -> String {
    if parent.isEmpty { return name }
    if parent == "/" { return "/\(name)" }
    if parent.hasSuffix("/") { return parent + name }
    return "\(parent)/\(name)"
  }

  /// The parent of a folder path.
  public static func parentPath(of path: String) -> String {
    var trimmed = path
    while trimmed.count > 1 && trimmed.hasSuffix("/") { trimmed.removeLast() }
    if trimmed == "/" || trimmed == "~" || trimmed.isEmpty {
      return trimmed.isEmpty ? "/" : trimmed
    }
    guard let index = trimmed.lastIndex(of: "/") else { return "~" }
    if index == trimmed.startIndex { return "/" }
    let parent = String(trimmed[..<index])
    return parent.isEmpty ? "/" : parent
  }

  // MARK: Local

  private static func expandLocal(_ path: String) -> String {
    if path == "~" { return NSHomeDirectory() }
    if path.hasPrefix("~/") {
      return NSHomeDirectory() + String(path.dropFirst(1))
    }
    return path
  }

  private func listLocal(_ path: String) throws -> [FileSystemEntry] {
    let manager = FileManager.default
    let expanded = Self.expandLocal(path)
    var isDirectory: ObjCBool = false
    guard manager.fileExists(atPath: expanded, isDirectory: &isDirectory) else {
      throw FileSystemError.failed("The folder “\(path)” does not exist.")
    }
    guard isDirectory.boolValue else {
      throw FileSystemError.failed("“\(path)” is not a folder.")
    }
    let names: [String]
    do {
      names = try manager.contentsOfDirectory(atPath: expanded)
    } catch {
      throw FileSystemError.failed(error.localizedDescription)
    }
    let entries = names.map { name -> FileSystemEntry in
      let full = Self.joining(expanded, name)
      var childIsDirectory: ObjCBool = false
      _ = manager.fileExists(atPath: full, isDirectory: &childIsDirectory)
      let attributes = try? manager.attributesOfItem(atPath: full)
      let isLink = (attributes?[.type] as? FileAttributeType) == .typeSymbolicLink
      return FileSystemEntry(
        name: name, isDirectory: childIsDirectory.boolValue, isSymbolicLink: isLink)
    }
    return Self.sorted(entries)
  }

  // MARK: Remote

  private func listRemote(_ path: String) throws -> [FileSystemEntry] {
    let script = Self.listScript(path)
    let output = try runSSH(script: script)
    return Self.parseListing(output.standardOutput)
  }

  private func listDocker(_ path: String) throws -> [FileSystemEntry] {
    let script = Self.listScript(path)
    let output = try runDocker(script: script)
    return Self.parseListing(output.standardOutput)
  }

  private func remoteHomeDirectory() throws -> String {
    let output = try runSSH(script: "printf '%s' \"$HOME\"")
    let home = output.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !home.isEmpty else {
      throw FileSystemError.failed("The SSH host did not report a home directory.")
    }
    return home
  }

  private func dockerHomeDirectory() throws -> String {
    let output = try runDocker(script: "printf '%s' \"$HOME\"")
    let home = output.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !home.isEmpty else {
      throw FileSystemError.failed("The container did not report a home directory.")
    }
    return home
  }

  private static func listScript(_ path: String) -> String {
    let expression = remoteExpression(path)
    return """
      cd \(expression) || { printf 'Cannot open %s\\n' \(expression) >&2; exit 1; }
      for f in ./* ./.[!.]*; do
        [ -e "$f" ] || [ -L "$f" ] || continue
        n=${f#./}
        if [ -d "$f" ]; then printf 'd\\t%s\\n' "$n"
        elif [ -L "$f" ]; then printf 'l\\t%s\\n' "$n"
        else printf 'f\\t%s\\n' "$n"
        fi
      done
      """
  }

  /// Expands `~` on the remote side without letting the local shell touch it.
  private static func remoteExpression(_ path: String) -> String {
    let trimmed = path.trimmingCharacters(in: .whitespaces)
    if trimmed.isEmpty || trimmed == "~" { return "\"$HOME\"" }
    if trimmed.hasPrefix("~/") {
      return "\"$HOME\"/" + ShellCommand.quote(String(trimmed.dropFirst(2)))
    }
    return ShellCommand.quote(trimmed)
  }

  private static func parseListing(_ output: String) -> [FileSystemEntry] {
    var entries: [FileSystemEntry] = []
    for line in output.split(whereSeparator: \.isNewline) {
      guard let tab = line.firstIndex(of: "\t") else { continue }
      let kind = line[..<tab]
      let name = String(line[line.index(after: tab)...])
      guard !name.isEmpty else { continue }
      entries.append(
        FileSystemEntry(name: name, isDirectory: kind == "d", isSymbolicLink: kind == "l"))
    }
    return sorted(entries)
  }

  private static func sorted(_ entries: [FileSystemEntry]) -> [FileSystemEntry] {
    entries.sorted { lhs, rhs in
      if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
      return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
    }
  }

  // MARK: SSH / Docker

  private func runSSH(script: String) throws -> ShellOutput {
    guard case .ssh(let user, let host, let port) = target else {
      throw FileSystemError.failed("This endpoint is not an SSH endpoint.")
    }
    guard let ssh = ShellCommand.locate("ssh", extraPaths: ["/usr/bin/ssh", "/bin/ssh"]) else {
      throw FileSystemError.unavailable("The OpenSSH client was not found on this Mac.")
    }
    var arguments = ["-o", "BatchMode=yes", "-o", "ConnectTimeout=10"]
    if let port, port > 0 {
      arguments.append(contentsOf: ["-p", String(port)])
    }
    let destination = user.map { "\($0)@\(host)" } ?? host
    arguments.append(destination)
    arguments.append("sh -c \(ShellCommand.quote(script))")
    do {
      return try ShellCommand.run(ssh, arguments: arguments, timeout: 30)
    } catch let error as ShellError {
      throw FileSystemError.failed(error.localizedDescription)
    }
  }

  private func runDocker(script: String) throws -> ShellOutput {
    guard case .docker(let container, let user) = target else {
      throw FileSystemError.failed("This endpoint is not a Docker endpoint.")
    }
    guard
      let docker = ShellCommand.locate(
        "docker",
        extraPaths: ["/usr/local/bin/docker", "/opt/homebrew/bin/docker"])
    else {
      throw FileSystemError.unavailable("The Docker CLI was not found on this Mac.")
    }
    var arguments = ["exec"]
    if let user, !user.isEmpty {
      arguments.append(contentsOf: ["-u", user])
    }
    arguments.append(container)
    arguments.append(contentsOf: ["sh", "-c", script])
    do {
      return try ShellCommand.run(docker, arguments: arguments, timeout: 30)
    } catch let error as ShellError {
      throw FileSystemError.failed(error.localizedDescription)
    }
  }
}
