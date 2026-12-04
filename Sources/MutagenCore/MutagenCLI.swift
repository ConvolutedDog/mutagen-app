import Darwin
import Foundation

// MARK: - Errors

/// Errors produced while driving the local `mutagen` command-line tool.
public enum MutagenCLIError: LocalizedError {
  /// The `mutagen` binary could not be located.
  case notInstalled
  /// The binary was found but could not be started.
  case launchFailed(String)
  /// The command did not finish within the allotted time.
  case timedOut(TimeInterval)
  /// The command exited with a non-zero status.
  case failed(status: Int32, message: String)
  /// The command succeeded but its output could not be decoded.
  case malformedOutput(String)

  public var errorDescription: String? {
    switch self {
    case .notInstalled:
      return
        "The mutagen command-line tool was not found. Install it with `brew install mutagen` or point MUTAGEN_BINARY at the binary."
    case .launchFailed(let reason):
      return "The mutagen command-line tool could not be launched: \(reason)"
    case .timedOut(let seconds):
      return "The mutagen command-line tool did not respond within \(Int(seconds)) seconds."
    case .failed(_, let message):
      return message.isEmpty ? "The mutagen command-line tool reported an error." : message
    case .malformedOutput(let detail):
      return "The mutagen command-line tool returned unexpected output: \(detail)"
    }
  }
}

// MARK: - CLI

/// A thin wrapper around the `mutagen` command-line tool.
///
/// The CLI is the only interface to the Mutagen daemon that is guaranteed to
/// exist on a machine that already runs Mutagen, so the app drives it instead
/// of reimplementing the daemon's socket protocol. Machine-readable output is
/// requested with the CLI's built-in `json` template function, which serializes
/// the very same public models that the daemon's REST API exposes.
public struct MutagenCLI: Sendable {

  /// The template that asks the CLI for machine-readable output.
  private static let jsonTemplate = "{{ json . }}"

  /// Locations searched for the binary when it is not on `PATH`.
  ///
  /// Applications launched from Finder inherit a minimal `PATH`, so the common
  /// installation prefixes have to be probed explicitly. The app-managed
  /// install from “Download from GitHub” is checked first.
  private static var fallbackBinaryPaths: [String] {
    [
      MutagenInstaller.managedBinaryPath(),
      "/opt/homebrew/bin/mutagen",
      "/usr/local/bin/mutagen",
      "/opt/local/bin/mutagen",
      "/usr/bin/mutagen",
    ]
  }

  /// The resolved path of the `mutagen` binary, or `nil` if it was not found.
  public let binaryPath: String?

  /// The Mutagen data directory, usually `~/.mutagen`.
  public let dataDirectory: String

  /// Creates a CLI wrapper.
  ///
  /// - Parameters:
  ///   - binaryPath: An explicit path to the binary. When `nil`, the binary is
  ///     looked up via `MUTAGEN_BINARY`, `PATH` and the usual install prefixes.
  ///   - dataDirectory: The Mutagen data directory. Defaults to `~/.mutagen`.
  public init(binaryPath: String? = nil, dataDirectory: String? = nil) {
    self.binaryPath = binaryPath ?? MutagenCLI.locateBinary()
    self.dataDirectory = dataDirectory ?? MutagenCLI.defaultDataDirectory()
  }

  /// Whether a usable `mutagen` binary was found.
  ///
  /// Re-probes the filesystem when the cached path is missing or stale so a
  /// Retry after installing Mutagen can succeed without relaunching the app.
  public var isAvailable: Bool {
    resolvedBinaryPath() != nil
  }

  /// Returns a currently executable Mutagen binary, re-probing if needed.
  public func resolvedBinaryPath() -> String? {
    if let binaryPath, FileManager.default.isExecutableFile(atPath: binaryPath) {
      return binaryPath
    }
    return Self.locateBinary()
  }

  // MARK: Binary discovery

  /// Locates the `mutagen` binary.
  ///
  /// The `MUTAGEN_BINARY` environment variable wins, followed by `PATH`, then
  /// the usual installation prefixes.
  public static func locateBinary(
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) -> String? {
    let manager = FileManager.default

    if let explicit = environment["MUTAGEN_BINARY"], !explicit.isEmpty {
      return manager.isExecutableFile(atPath: explicit) ? explicit : nil
    }

    var candidates: [String] = []
    if let searchPath = environment["PATH"] {
      candidates = searchPath.split(separator: ":").map { "\($0)/mutagen" }
    }
    candidates.append(contentsOf: fallbackBinaryPaths)

    return candidates.first { manager.isExecutableFile(atPath: $0) }
  }

  /// The default Mutagen data directory.
  ///
  /// This honours `MUTAGEN_DATA_DIRECTORY`, so the app can be pointed at an
  /// isolated demo daemon.
  public static func defaultDataDirectory(
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) -> String {
    if let explicit = environment["MUTAGEN_DATA_DIRECTORY"], !explicit.isEmpty {
      return explicit
    }
    return standardDataDirectory(environment: environment)
  }

  /// The user's normal `~/.mutagen` directory, ignoring any override.
  public static func standardDataDirectory(
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) -> String {
    let home = environment["HOME"] ?? NSHomeDirectory()
    return "\(home)/.mutagen"
  }

  // MARK: Session queries

  /// Lists the synchronization sessions known to the daemon.
  public func syncSessions() throws -> [SyncSession] {
    let output = try execute(["sync", "list", "--template", Self.jsonTemplate])
    let dtos: [MutagenSyncSessionDTO] = try decodeSessions(output)
    return dtos.map { $0.asSyncSession() }
  }

  /// Lists the port forwarding sessions known to the daemon.
  public func forwardingSessions() throws -> [ForwardingSession] {
    let output = try execute(["forward", "list", "--template", Self.jsonTemplate])
    let dtos: [MutagenForwardingSessionDTO] = try decodeSessions(output)
    return dtos.map { $0.asForwardingSession() }
  }

  // MARK: Session commands

  /// Pauses a synchronization session.
  public func pauseSyncSession(_ identifier: String) throws {
    _ = try execute(["sync", "pause", identifier])
  }

  /// Resumes a paused synchronization session.
  public func resumeSyncSession(_ identifier: String) throws {
    _ = try execute(["sync", "resume", identifier])
  }

  /// Terminates a synchronization session permanently.
  public func terminateSyncSession(_ identifier: String) throws {
    _ = try execute(["sync", "terminate", identifier])
  }

  /// Forces a synchronization cycle.
  public func flushSyncSession(_ identifier: String) throws {
    _ = try execute(["sync", "flush", identifier])
  }

  /// Resets the history of a synchronization session.
  public func resetSyncSession(_ identifier: String) throws {
    _ = try execute(["sync", "reset", identifier])
  }

  /// Pauses a port forwarding session.
  public func pauseForwardingSession(_ identifier: String) throws {
    _ = try execute(["forward", "pause", identifier])
  }

  /// Resumes a paused port forwarding session.
  public func resumeForwardingSession(_ identifier: String) throws {
    _ = try execute(["forward", "resume", identifier])
  }

  /// Terminates a port forwarding session permanently.
  public func terminateForwardingSession(_ identifier: String) throws {
    _ = try execute(["forward", "terminate", identifier])
  }

  // MARK: Daemon status

  /// Collects the status of the local Mutagen daemon.
  ///
  /// The daemon does not expose a status subcommand, so its state is derived
  /// from the control socket plus the CLI's own version output.
  public func daemonStatus(activeSessions: Int) -> DaemonStatus {
    let socketPath = "\(dataDirectory)/daemon/daemon.sock"
    let running = FileManager.default.fileExists(atPath: socketPath) && Self.isReachable(socketPath)
    let version =
      (try? execute(["version"], timeout: 10))?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return DaemonStatus(
      running: running,
      version: version.isEmpty ? "unknown" : version,
      dataDirectory: dataDirectory,
      activeSessions: activeSessions,
      pid: running ? Self.daemonProcessID(socketPath: socketPath) : nil
    )
  }

  // MARK: Process plumbing

  /// Runs a `mutagen` subcommand and returns its standard output.
  public func execute(
    _ arguments: [String],
    timeout: TimeInterval = 25,
    workingDirectory: String? = nil
  ) throws -> String {
    guard let executable = resolvedBinaryPath() else {
      throw MutagenCLIError.notInstalled
    }
    return try Self.run(
      executable: executable,
      arguments: arguments,
      timeout: timeout,
      workingDirectory: workingDirectory
    )
  }

  /// Runs a `mutagen project` subcommand against a specific project file.
  public func runProjectCommand(
    _ command: String,
    configurationPath: String,
    extraArguments: [String]
  ) throws {
    let directory = URL(fileURLWithPath: configurationPath).deletingLastPathComponent().path
    var arguments = ["project", command]
    if command == "run" {
      arguments.append(contentsOf: extraArguments)
    }
    arguments.append(contentsOf: ["--project-file", configurationPath])
    if command != "run" {
      arguments.append(contentsOf: extraArguments)
    }
    _ = try execute(arguments, timeout: 120, workingDirectory: directory)
  }

  /// Runs an arbitrary executable and returns its standard output.
  private static func run(
    executable: String,
    arguments: [String],
    timeout: TimeInterval,
    workingDirectory: String? = nil
  ) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    if let workingDirectory {
      process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)
    }
    process.standardInput = FileHandle.nullDevice

    let outputPipe = Pipe()
    let errorPipe = Pipe()
    process.standardOutput = outputPipe
    process.standardError = errorPipe

    do {
      try process.run()
    } catch {
      throw MutagenCLIError.launchFailed(error.localizedDescription)
    }

    // Both pipes must be drained concurrently. The CLI can emit more data than
    // a single pipe buffer holds, and reading them one after the other would
    // deadlock the child process.
    let output = DataBox()
    let errorOutput = DataBox()
    let ioGroup = DispatchGroup()
    let ioQueue = DispatchQueue(label: "io.mutagen.cli", attributes: .concurrent)

    ioGroup.enter()
    ioQueue.async {
      output.store(outputPipe.fileHandleForReading.readDataToEndOfFile())
      ioGroup.leave()
    }
    ioGroup.enter()
    ioQueue.async {
      errorOutput.store(errorPipe.fileHandleForReading.readDataToEndOfFile())
      ioGroup.leave()
    }

    // Wait for the child, but do not hang forever: the CLI retries when the
    // daemon cannot be reached.
    let waitGroup = DispatchGroup()
    waitGroup.enter()
    DispatchQueue.global(qos: .userInitiated).async {
      process.waitUntilExit()
      waitGroup.leave()
    }

    if waitGroup.wait(timeout: .now() + timeout) == .timedOut {
      process.terminate()
      _ = waitGroup.wait(timeout: .now() + 2)
      throw MutagenCLIError.timedOut(timeout)
    }
    ioGroup.wait()

    let standardOutput = String(decoding: output.load(), as: UTF8.self)
    let standardError = String(decoding: errorOutput.load(), as: UTF8.self)

    guard process.terminationStatus == 0 else {
      throw MutagenCLIError.failed(
        status: process.terminationStatus,
        message: Self.errorMessage(from: standardError, fallback: standardOutput))
    }
    return standardOutput
  }

  /// Extracts a human-readable message from the CLI's error output.
  private static func errorMessage(from standardError: String, fallback: String) -> String {
    let trimmed = standardError.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmed.isEmpty { return trimmed }
    return fallback.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Decodes the JSON array emitted by the CLI's `json` template function.
  private func decodeSessions<T: Decodable>(_ output: String) throws -> [T] {
    let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let start = trimmed.firstIndex(of: "["), let end = trimmed.lastIndex(of: "]"), start < end
    else {
      throw MutagenCLIError.malformedOutput(trimmed.isEmpty ? "empty output" : trimmed)
    }
    let json = String(trimmed[start...end])
    do {
      return try JSONDecoder().decode([T].self, from: Data(json.utf8))
    } catch {
      throw MutagenCLIError.malformedOutput(String(describing: error))
    }
  }

  /// Decodes a synchronization-session list payload.
  ///
  /// Exposed so diagnostics and the test suite can exercise the wire-format
  /// mapping without starting a daemon.
  public static func decodeSyncSessions(_ output: String) throws -> [SyncSession] {
    let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let start = trimmed.firstIndex(of: "["), let end = trimmed.lastIndex(of: "]"),
      start < end
    else {
      throw MutagenCLIError.malformedOutput(trimmed.isEmpty ? "empty output" : trimmed)
    }
    let json = String(trimmed[start...end])
    do {
      let dtos = try JSONDecoder().decode([MutagenSyncSessionDTO].self, from: Data(json.utf8))
      return dtos.map { $0.asSyncSession() }
    } catch {
      throw MutagenCLIError.malformedOutput(String(describing: error))
    }
  }

  /// Decodes a forwarding-session list payload.
  public static func decodeForwardingSessions(_ output: String) throws -> [ForwardingSession] {
    let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let start = trimmed.firstIndex(of: "["), let end = trimmed.lastIndex(of: "]"),
      start < end
    else {
      throw MutagenCLIError.malformedOutput(trimmed.isEmpty ? "empty output" : trimmed)
    }
    let json = String(trimmed[start...end])
    do {
      let dtos = try JSONDecoder().decode(
        [MutagenForwardingSessionDTO].self, from: Data(json.utf8))
      return dtos.map { $0.asForwardingSession() }
    } catch {
      throw MutagenCLIError.malformedOutput(String(describing: error))
    }
  }

  // MARK: Daemon inspection

  /// Checks whether a Unix domain socket accepts connections.
  private static func isReachable(_ path: String) -> Bool {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    let pathBytes = Array(path.utf8)
    let capacity = MemoryLayout.size(ofValue: address.sun_path)
    guard pathBytes.count < capacity else { return false }
    // `sun_path` is a fixed-size tuple, so it has to be filled through a
    // pointer rather than with a subscript.
    withUnsafeMutablePointer(to: &address.sun_path) { pointer in
      pointer.withMemoryRebound(to: CChar.self, capacity: capacity) { destination in
        for (index, byte) in pathBytes.enumerated() {
          destination[index] = CChar(bitPattern: byte)
        }
      }
    }
    let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
    guard descriptor >= 0 else { return false }
    defer { close(descriptor) }
    let result = withUnsafePointer(to: &address) { pointer in
      pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
      }
    }
    return result == 0
  }

  /// Looks up the process identifier that holds the daemon's control socket.
  ///
  /// Matching on the process name alone reports the wrong daemon when an
  /// isolated demo daemon runs next to the normal one, so the socket's owner
  /// is used instead.
  private static func daemonProcessID(socketPath: String) -> Int? {
    guard
      let output = try? Self.run(
        executable: "/usr/sbin/lsof", arguments: ["-t", socketPath], timeout: 5)
    else { return nil }
    for line in output.split(whereSeparator: \.isNewline) {
      if let pid = Int(line.trimmingCharacters(in: .whitespaces)) { return pid }
    }
    return nil
  }
}

// MARK: - Helpers

/// A minimal thread-safe box for values produced by concurrent pipe readers.
private final class DataBox: @unchecked Sendable {
  private let lock = NSLock()
  private var storage = Data()

  func store(_ data: Data) {
    lock.lock()
    storage = data
    lock.unlock()
  }

  func load() -> Data {
    lock.lock()
    defer { lock.unlock() }
    return storage
  }
}
