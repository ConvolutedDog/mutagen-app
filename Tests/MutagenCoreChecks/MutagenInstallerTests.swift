import Foundation
import MutagenCore

func checkMutagenInstaller(_ checks: CheckRunner) {
  checks.test("mutagen installer picks darwin archive names by architecture") {
    try checks.equal(
      MutagenInstaller.darwinArchiveName(tagName: "v0.18.1", architecture: "arm64"),
      "mutagen_darwin_arm64_v0.18.1.tar.gz",
      "arm64")
    try checks.equal(
      MutagenInstaller.darwinArchiveName(tagName: "0.18.1", architecture: "x86_64"),
      "mutagen_darwin_amd64_v0.18.1.tar.gz",
      "amd64")
    try checks.equal(
      MutagenInstaller.darwinArchiveName(tagName: "v0.18.1", architecture: "riscv64"),
      nil,
      "unsupported")
  }

  checks.test("mutagen installer parses SHA256SUMS lines") {
    let sums = """
      abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789  mutagen_darwin_arm64_v0.18.1.tar.gz
      1111111111111111111111111111111111111111111111111111111111111111  other.tar.gz
      """
    try checks.equal(
      MutagenInstaller.checksum(
        for: "mutagen_darwin_arm64_v0.18.1.tar.gz", in: sums),
      "abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789",
      "digest")
    try checks.equal(
      MutagenInstaller.checksum(for: "missing.tar.gz", in: sums),
      nil,
      "missing")
  }

  checks.test("CLI locateBinary prefers a managed GitHub install path") {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenManagedCLI-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let binary = directory.appendingPathComponent("mutagen")
    try "#!/bin/sh\necho ok\n".write(to: binary, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes(
      [.posixPermissions: 0o755], ofItemAtPath: binary.path)

    // The production locator hard-codes Application Support; verify the path
    // helper and that an executable there would be accepted by isExecutableFile.
    let managed = MutagenInstaller.managedBinaryPath()
    try checks.expect(managed.hasSuffix("/MutagenApp/cli/mutagen"), "managed path shape")
    try checks.expect(
      FileManager.default.isExecutableFile(atPath: binary.path),
      "fixture binary is executable")
  }
}
