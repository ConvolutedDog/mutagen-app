import Foundation
import MutagenCore

func checkFileBrowser(_ checks: CheckRunner) {
  checks.test("path helpers") {
    try checks.equal(FileSystemBrowser.joining("/", "tmp"), "/tmp", "join root")
    try checks.equal(FileSystemBrowser.joining("/srv", "www"), "/srv/www", "join child")
    try checks.equal(FileSystemBrowser.joining("/srv/", "www"), "/srv/www", "join slash")
    try checks.equal(FileSystemBrowser.parentPath(of: "/a/b/c"), "/a/b", "nested parent")
    try checks.equal(FileSystemBrowser.parentPath(of: "/a"), "/", "root parent")
    try checks.equal(FileSystemBrowser.parentPath(of: "~/x"), "~", "home parent")
  }

  checks.test("local listing and folder creation") {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenCoreChecks-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }

    try "hello".write(
      to: root.appendingPathComponent("file.txt"), atomically: true, encoding: .utf8)
    let browser = FileSystemBrowser(target: .local)
    let entries = try browser.list(root.path)
    try checks.equal(entries.map(\.name), ["file.txt"], "listing")

    let created = try browser.createDirectory(in: root.path, named: "New Folder")
    try checks.expect(FileManager.default.fileExists(atPath: created), "created folder exists")
    let after = try browser.list(root.path)
    try checks.equal(after.first?.name, "New Folder", "new folder sorts first")
  }

  checks.test("local listing rejects a file") {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenCoreChecks-\(UUID().uuidString)")
    try "hello".write(to: root, atomically: true, encoding: .utf8)
    defer { try? FileManager.default.removeItem(at: root) }
    let browser = FileSystemBrowser(target: .local)
    try checks.expectThrows {
      _ = try browser.list(root.path)
    }
  }
}
