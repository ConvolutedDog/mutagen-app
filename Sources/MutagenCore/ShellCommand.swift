import Foundation

// MARK: - Output

/// The captured result of a child process.
public struct ShellOutput: Sendable {
  public var standardOutput: String
  public var standardError: String
  public var status: Int32

  public init(standardOutput: String, standardError: String, status: Int32) {
    self.standardOutput = standardOutput
    self.standardError = standardError
    self.status = status
  }

  /// Whether the process exited successfully.
  public var succeeded: Bool { status == 0 }

  /// The most useful message the process produced, trimmed.
  public var message: String {
    let error = standardError.trimmingCharacters(in: .whitespacesAndNewlines)
    if !error.isEmpty { return error }
    return standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

// MARK: - Errors

/// Errors produced while running a helper process.
public enum ShellError: LocalizedError {
  /// The executable was not found on `PATH` or in the known locations.
  case notFound(String)
  /// The executable exists but could not be started.
  case launchFailed(String)
  /// The process did not finish in time.
  case timedOut(TimeInterval)
  /// The process exited with a non-zero status.
  case failed(status: Int32, message: String)

  public var errorDescription: String? {
    switch self {
    case .notFound(let name):
      return "The \(name) command was not found. Make sure it is installed and on your PATH."
    case .launchFailed(let reason):
      return "The command could not be started: \(reason)"
    case .timedOut(let seconds):
      return "The command did not respond within \(Int(seconds)) seconds."
    case .failed(_, let message):
      return message.isEmpty ? "The command failed." : message
    }
  }
}

// MARK: - Runner

/// Runs helper processes for the file browser.
///
/// `Process` does not resolve bare executable names through `PATH`, so the
/// locator probes both the inherited environment and the usual install
/// prefixes. That matters for applications launched from Finder, which get a
/// minimal environment.
public enum ShellCommand {

  /// Finds an executable by name.
  public static func locate(
    _ name: String,
    extraPaths: [String] = [],
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) -> String? {
    let manager = FileManager.default
    if name.contains("/") {
      return manager.isExecutableFile(atPath: name) ? name : nil
    }
    var candidates: [String] = []
    if let searchPath = environment["PATH"] {
      candidates.append(contentsOf: searchPath.split(separator: ":").map { "\($0)/\(name)" })
    }
    candidates.append(contentsOf: extraPaths)
    candidates.append(contentsOf: [
      "/usr/bin/\(name)", "/bin/\(name)", "/usr/sbin/\(name)", "/sbin/\(name)",
    ])
    return candidates.first { manager.isExecutableFile(atPath: $0) }
  }

  /// Runs an executable and captures both output streams.
  public static func run(
    _ executable: String,
    arguments: [String],
    timeout: TimeInterval = 30
  ) throws -> ShellOutput {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    process.standardInput = FileHandle.nullDevice

    let outputPipe = Pipe()
    let errorPipe = Pipe()
    process.standardOutput = outputPipe
    process.standardError = errorPipe

    do {
      try process.run()
    } catch {
      throw ShellError.launchFailed(error.localizedDescription)
    }

    // Both pipes must be drained concurrently, otherwise a process that
    // writes more than one pipe buffer deadlocks.
    let output = ShellDataBox()
    let errorOutput = ShellDataBox()
    let ioGroup = DispatchGroup()
    let ioQueue = DispatchQueue(label: "io.mutagen.shell", attributes: .concurrent)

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

    let waitGroup = DispatchGroup()
    waitGroup.enter()
    DispatchQueue.global(qos: .userInitiated).async {
      process.waitUntilExit()
      waitGroup.leave()
    }

    if waitGroup.wait(timeout: .now() + timeout) == .timedOut {
      process.terminate()
      _ = waitGroup.wait(timeout: .now() + 2)
      throw ShellError.timedOut(timeout)
    }
    ioGroup.wait()

    let result = ShellOutput(
      standardOutput: String(decoding: output.load(), as: UTF8.self),
      standardError: String(decoding: errorOutput.load(), as: UTF8.self),
      status: process.terminationStatus
    )
    guard result.succeeded else {
      throw ShellError.failed(status: result.status, message: result.message)
    }
    return result
  }

  /// Wraps a value in single quotes for a POSIX shell.
  public static func quote(_ value: String) -> String {
    "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }
}

// MARK: - Helpers

/// A minimal thread-safe box for values produced by concurrent pipe readers.
private final class ShellDataBox: @unchecked Sendable {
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
