import Foundation

enum CheckError: Error, CustomStringConvertible {
  case failed(String)

  var description: String {
    switch self {
    case .failed(let message): return message
    }
  }
}

/// A tiny zero-dependency assertion runner.
///
/// The Command Line Tools installation on this machine has neither XCTest nor
/// the Swift Testing macro plugin, so the project ships its own runner. It is
/// still a normal executable: a non-zero exit status means a check failed.
final class CheckRunner {
  private(set) var passed = 0
  private(set) var failed = 0

  func test(_ name: String, _ body: () throws -> Void) {
    do {
      try body()
      passed += 1
      print("  ok    \(name)")
    } catch {
      failed += 1
      print("  FAIL  \(name)")
      print("        \(error)")
    }
  }

  func expect(
    _ condition: Bool,
    _ message: String,
    file: StaticString = #filePath,
    line: UInt = #line
  ) throws {
    guard condition else {
      throw CheckError.failed("\(message) — \(file):\(line)")
    }
  }

  func equal<T: Equatable>(
    _ actual: T,
    _ expected: T,
    _ message: String = "values differ",
    file: StaticString = #filePath,
    line: UInt = #line
  ) throws {
    guard actual == expected else {
      throw CheckError.failed("\(message): got \(actual), expected \(expected) — \(file):\(line)")
    }
  }

  func require<T>(
    _ value: T?,
    _ message: String = "required value was nil",
    file: StaticString = #filePath,
    line: UInt = #line
  ) throws -> T {
    guard let value else {
      throw CheckError.failed("\(message) — \(file):\(line)")
    }
    return value
  }

  func expectThrows(
    _ body: () throws -> Void,
    file: StaticString = #filePath,
    line: UInt = #line
  ) throws {
    do {
      try body()
    } catch {
      return
    }
    throw CheckError.failed("expected an error — \(file):\(line)")
  }
}
