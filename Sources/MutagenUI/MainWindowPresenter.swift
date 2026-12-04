import AppKit
import Foundation
import MutagenCore

/// Shared rules for presenting the main window from the menu bar, Dock and
/// reopen events — especially across Spaces and full-screen apps.
@MainActor
public enum MainWindowPresenter {

  /// Cancels a pending switch to the accessory activation policy.
  public static var cancelPendingAccessory: (() -> Void)?

  /// Whether any visible, main-capable window currently exists.
  public static func hasVisibleMainWindow() -> Bool {
    NSApp.windows.contains { isMainWindow($0) && $0.isVisible }
  }

  /// The preferred main window, whether or not it is currently visible.
  public static func mainWindow() -> NSWindow? {
    let windows = NSApp.windows
    return windows.first { isMainWindow($0) && $0.isVisible }
      ?? windows.first { isMainWindow($0) }
  }

  /// Whether a window should be treated as the app's primary UI surface.
  public static func isMainWindow(_ window: NSWindow) -> Bool {
    window.canBecomeMain && !(window is NSPanel)
  }

  /// Brings the process to the foreground so a closed or off-Space window can
  /// become key on the active Space.
  public static func activateForPresentation() {
    cancelPendingAccessory?()
    NSApp.setActivationPolicy(.regular)
    if #available(macOS 14.0, *) {
      NSApp.activate()
    } else {
      NSApp.activate(ignoringOtherApps: true)
    }
  }

  /// Raises an existing window onto the active Space, including full-screen
  /// Spaces where a normal `makeKeyAndOrderFront` is easy to miss.
  public static func raise(_ window: NSWindow) {
    activateForPresentation()
    window.collectionBehavior.insert([.moveToActiveSpace, .fullScreenAuxiliary])
    // `orderFrontRegardless` makes the window visible even while another app
    // is still finishing its resignation of active status.
    window.orderFrontRegardless()
    window.makeKeyAndOrderFront(nil)

    let previousLevel = window.level
    if previousLevel < .floating {
      window.level = .floating
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
        // Only drop the level if nothing else raised it again.
        if window.level == .floating {
          window.level = .normal
        }
      }
    }
  }

  /// Presents the main window, opening a new scene when necessary.
  public static func present(openWindow: () -> Void) {
    activateForPresentation()
    if let window = mainWindow() {
      raise(window)
    } else {
      openWindow()
    }
    // SwiftUI's `openWindow` is asynchronous; retry briefly so Space moves and
    // first-key status still land when the scene is recreated.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
      if let window = mainWindow() {
        raise(window)
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
      if let window = mainWindow() {
        raise(window)
      }
    }
  }

  /// Returns true when the app should hide its Dock icon after the last main
  /// window disappears.
  public static func shouldEnterAccessoryMode(
    hasVisibleMainWindow: Bool
  ) -> Bool {
    WindowPresentationPolicy.shouldEnterAccessoryMode(
      hasVisibleMainWindow: hasVisibleMainWindow)
  }
}
