import AppKit
import Foundation
import UniformTypeIdentifiers

/// Native folder picker used by the project and path editors.
public enum FolderPicker {
  public static func choose(title: String, initialPath: String? = nil) -> String? {
    let panel = NSOpenPanel()
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = true
    panel.prompt = "Choose"
    panel.message = title
    if let initialPath, !initialPath.isEmpty {
      let expanded = (initialPath as NSString).expandingTildeInPath
      panel.directoryURL = URL(fileURLWithPath: expanded)
    }
    return panel.runModal() == .OK ? panel.url?.path : nil
  }

  /// Picks a Mutagen project YAML, including custom names used with `-f`.
  public static func chooseProjectYAML(title: String, initialPath: String? = nil) -> String? {
    let panel = NSOpenPanel()
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    var types: [UTType] = [.plainText]
    if let yml = UTType(filenameExtension: "yml") { types.insert(yml, at: 0) }
    if let yaml = UTType(filenameExtension: "yaml") { types.insert(yaml, at: 0) }
    panel.allowedContentTypes = types
    panel.allowsOtherFileTypes = true
    panel.prompt = "Choose"
    panel.message = title
    if let initialPath, !initialPath.isEmpty {
      let expanded = (initialPath as NSString).expandingTildeInPath
      panel.directoryURL = URL(fileURLWithPath: expanded)
    }
    return panel.runModal() == .OK ? panel.url?.path : nil
  }
}
