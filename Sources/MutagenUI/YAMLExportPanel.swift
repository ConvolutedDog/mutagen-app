import AppKit
import UniformTypeIdentifiers

/// Saves exported YAML through the standard macOS save panel.
public enum YAMLExportPanel {
  public static func export(_ text: String, suggestedName: String) {
    let panel = NSSavePanel()
    panel.title = "Export YAML"
    panel.prompt = "Export"
    panel.nameFieldStringValue = filename(from: suggestedName)
    if let yaml = UTType(filenameExtension: "yml") {
      panel.allowedContentTypes = [yaml]
    }
    panel.canCreateDirectories = true
    guard panel.runModal() == .OK, let url = panel.url else { return }
    try? text.write(to: url, atomically: true, encoding: .utf8)
  }

  private static func filename(from name: String) -> String {
    let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
    let cleaned =
      name
      .components(separatedBy: invalid)
      .joined(separator: "-")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let base = cleaned.isEmpty ? "mutagen" : cleaned
    return base.lowercased().hasSuffix(".yml") || base.lowercased().hasSuffix(".yaml")
      ? base : base + ".yml"
  }
}
