import AppKit
import Foundation

/// Branding images that ship inside the Swift package resource bundle.
///
/// Do not use `Bundle.module` here. Classic `swift build` embeds an accessor that
/// only looks next to `Bundle.main.bundleURL` (the `.app` root) or a hardcoded
/// CI build path, then `fatalError`s — which is why packaged releases crashed in
/// the sidebar while the same resources sat unused under `Contents/Resources/`.
public enum AppArtwork {
  /// The full-colour application logo, used in the sidebar.
  public static var logo: NSImage? {
    load("AppLogo")
  }

  /// A monochrome template image for the macOS menu bar.
  public static var menuBarIcon: NSImage? {
    guard let image = load("MenuBarIcon") else { return nil }
    image.isTemplate = true
    image.size = NSSize(width: 20, height: 20)
    return image
  }

  private static let resourceBundleName = "MutagenApp_MutagenUI"

  private static func load(_ name: String) -> NSImage? {
    for bundle in resourceBundles() {
      if let url = bundle.url(forResource: name, withExtension: "png"),
        let image = NSImage(contentsOf: url)
      {
        return image
      }
      // Flat resource folders (no Contents/Info.plist) still expose files at the root.
      let flat = bundle.bundleURL.appendingPathComponent("\(name).png")
      if let image = NSImage(contentsOf: flat) {
        return image
      }
    }
    return nil
  }

  private static func resourceBundles() -> [Bundle] {
    var seen = Set<String>()
    var bundles: [Bundle] = []
    for url in candidateBundleURLs() {
      let path = url.standardizedFileURL.path
      guard seen.insert(path).inserted else { continue }
      guard FileManager.default.fileExists(atPath: path) else { continue }
      if let bundle = Bundle(url: url) {
        bundles.append(bundle)
      }
    }
    return bundles
  }

  private static func candidateBundleURLs() -> [URL] {
    let fileName = resourceBundleName + ".bundle"
    var urls: [URL] = []
    if let resources = Bundle.main.resourceURL {
      urls.append(resources.appendingPathComponent(fileName))
    }
    urls.append(Bundle.main.bundleURL.appendingPathComponent(fileName))
    if let executableDirectory = Bundle.main.executableURL?.deletingLastPathComponent() {
      urls.append(executableDirectory.appendingPathComponent(fileName))
    }
    // `swift build` layout: sibling of the executable during development.
    urls.append(
      URL(fileURLWithPath: CommandLine.arguments[0])
        .resolvingSymlinksInPath()
        .deletingLastPathComponent()
        .appendingPathComponent(fileName)
    )
    return urls
  }
}
