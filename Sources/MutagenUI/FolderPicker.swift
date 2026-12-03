import AppKit
import Foundation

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
}
