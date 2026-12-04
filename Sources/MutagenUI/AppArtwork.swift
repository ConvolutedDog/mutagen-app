import AppKit
import Foundation

/// Branding images that ship inside the Swift package resource bundle.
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

  private static func load(_ name: String) -> NSImage? {
    guard let url = Bundle.module.url(forResource: name, withExtension: "png") else {
      return nil
    }
    return NSImage(contentsOf: url)
  }
}
