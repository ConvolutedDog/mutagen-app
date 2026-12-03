import AppKit
import MutagenCore
import MutagenUI
import SwiftUI

/// Brings the application to the front once it has finished launching.
///
/// A plain executable that is not launched from an application bundle starts
/// with a prohibited activation policy: it has no key window and never
/// receives keyboard focus, so text fields in the new-session sheet cannot be
/// typed into. Switching to a regular policy and activating the app fixes
/// that, whether the binary is started directly or through a bundle.
final class AppDelegate: NSObject, NSApplicationDelegate {

  /// Posted when the app should open the new-session sheet on its own.
  ///
  /// Used by the `--open-new-session` launch argument, which is handy for
  /// taking screenshots of the sheet and for automated checks.
  static let openNewSessionNotification = Notification.Name("MutagenApp.openNewSession")

  /// Hides the app from the Dock once its last window is closed.
  private var windowCloseObserver: NSObjectProtocol?

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.regular)
    NSApp.activate(ignoringOtherApps: true)
    DispatchQueue.main.async {
      NSApp.windows.first?.makeKeyAndOrderFront(nil)
    }
    if CommandLine.arguments.contains("--open-new-session") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        NotificationCenter.default.post(
          name: AppDelegate.openNewSessionNotification, object: nil)
      }
    }
    if CommandLine.arguments.contains("--hide-window-after-launch") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
        NSApp.windows.first(where: { $0.canBecomeMain })?.performClose(nil)
      }
    }

    // Closing the last window should leave the app running in the menu bar,
    // not terminate it.
    windowCloseObserver = NotificationCenter.default.addObserver(
      forName: NSWindow.willCloseNotification, object: nil, queue: .main
    ) { _ in
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
        guard NSApp.windows.allSatisfy({ !$0.isVisible }) else { return }
        NSApp.setActivationPolicy(.accessory)
      }
    }
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    false
  }

  func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    NSApp.setActivationPolicy(.regular)
    NSApp.activate(ignoringOtherApps: true)
    NSApp.windows.first(where: { $0.canBecomeMain })?.makeKeyAndOrderFront(nil)
    return true
  }
}

@main
struct MutagenApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
  @StateObject private var store: AppStore
  @StateObject private var updates = UpdateController()

  init() {
    // Launch options are applied before the store is created: the store and
    // the `mutagen` subprocesses inherit these environment variables.
    Self.applyLaunchOptions()

    // A diagnostic mode that prints the daemon state and exits, so that the
    // data pipeline can be verified without opening the user interface.
    if CommandLine.arguments.contains("--dump-state") {
      DumpState.run()
    }
    if let index = CommandLine.arguments.firstIndex(of: "--dump-yaml") {
      var name: String?
      if index + 1 < CommandLine.arguments.count {
        let candidate = CommandLine.arguments[index + 1]
        name = candidate.hasPrefix("-") ? nil : candidate
      }
      DumpState.runYAML(name: name)
    }
    _store = StateObject(wrappedValue: AppStore())
  }

  /// Applies the launch options used by `build-script.sh demo` and
  /// `build-script.sh fixtures`.
  private static func applyLaunchOptions() {
    let arguments = CommandLine.arguments
    func value(after flag: String) -> String? {
      guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else {
        return nil
      }
      return arguments[index + 1]
    }
    if let dataDirectory = value(after: "--data-directory") {
      setenv("MUTAGEN_DATA_DIRECTORY", dataDirectory, 1)
    }
    if let profile = value(after: "--profile") {
      setenv("MUTAGEN_APP_PROFILE", profile, 1)
    }
    if arguments.contains("--fixtures") {
      setenv("MUTAGEN_APP_DATA_SOURCE", "fixtures", 1)
    }
  }

  var body: some Scene {
    WindowGroup("Mutagen", id: "main") {
      RootView()
        .environmentObject(store)
        .environmentObject(updates)
        .onAppear(perform: applyLaunchSection)
        .sheet(item: $store.activeSheet) { sheet in
          switch sheet {
          case .newSession:
            NewSessionView()
              .environmentObject(store)
          case .rename(let session):
            RenameSessionSheet(session: session)
              .environmentObject(store)
          case .edit(let session):
            NewSessionView(mode: .edit(session))
              .environmentObject(store)
          case .editArchived(let archived):
            NewSessionView(mode: .editArchived(archived))
              .environmentObject(store)
          case .newForward:
            NewForwardingView()
              .environmentObject(store)
          case .editForward(let session):
            NewForwardingView(mode: .edit(session))
              .environmentObject(store)
          case .newProject:
            NewProjectView()
              .environmentObject(store)
          case .editProject(let project):
            ProjectYAMLSheet(project: project)
              .environmentObject(store)
          }
        }
        .sheet(isPresented: $updates.isPresented) {
          UpdateSheet()
            .environmentObject(updates)
        }
        .onReceive(
          NotificationCenter.default.publisher(
            for: AppDelegate.openNewSessionNotification)
        ) { _ in
          store.beginCreateSession()
        }
    }
    .defaultSize(width: 1280, height: 800)
    .commands {
      CommandGroup(after: .appInfo) {
        Button("Check for Updates\u{2026}") {
          updates.checkForUpdates()
        }
        .disabled(updates.isBusy || store.activeSheet != nil)
      }
      CommandGroup(after: .newItem) {
        Button("New Sync Session\u{2026}") {
          store.beginCreateSession()
        }
        .keyboardShortcut("n", modifiers: .command)
      }
    }

    MenuBarExtra {
      MenuBarContentView()
        .environmentObject(store)
        .environmentObject(updates)
    } label: {
      if let icon = AppArtwork.menuBarIcon {
        Image(nsImage: icon)
      } else {
        Image(systemName: "arrow.triangle.2.circlepath")
      }
    }
  }

  /// Selects a sidebar section from the command line, which keeps automated
  /// screenshots and smoke checks from having to click the UI.
  private func applyLaunchSection() {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: "--section"),
      index + 1 < arguments.count
    else { return }
    switch arguments[index + 1].lowercased() {
    case "sync", "sessions": store.section = .sync
    case "forwarding", "forwards", "ports": store.section = .forwarding
    case "projects": store.section = .projects
    case "archived", "archive": store.section = .archived
    default: break
    }
  }
}

/// The contents of the menu bar status item.
private struct MenuBarContentView: View {
  @Environment(\.openWindow) private var openWindow
  @EnvironmentObject var store: AppStore
  @EnvironmentObject var updates: UpdateController

  var body: some View {
    Text(
      store.daemon.running
        ? "Daemon running · "
          + Format.plural(store.syncSessions.count, "session") + " · "
          + Format.plural(store.forwardingSessions.count, "port") + " · "
          + Format.plural(store.projects.count, "project")
        : "Daemon stopped"
    )
    Divider()
    Button("Show Mutagen") { showMainWindow() }
    Button("Check for Updates\u{2026}") {
      showMainWindow()
      updates.checkForUpdates()
    }
    .disabled(updates.isBusy || store.activeSheet != nil)
    Button("New Sync Session\u{2026}") {
      showMainWindow()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
        NotificationCenter.default.post(
          name: AppDelegate.openNewSessionNotification, object: nil)
      }
    }
    Divider()
    Button("Quit Mutagen") { NSApp.terminate(nil) }
  }

  private func showMainWindow() {
    NSApp.setActivationPolicy(.regular)
    NSApp.activate(ignoringOtherApps: true)
    openWindow(id: "main")
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
      NSApp.windows.first(where: { $0.canBecomeMain })?.makeKeyAndOrderFront(nil)
    }
  }
}
