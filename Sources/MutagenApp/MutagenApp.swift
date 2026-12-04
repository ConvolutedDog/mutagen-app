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
  static let openNewForwardNotification = Notification.Name("MutagenApp.openNewForward")
  static let openNewProjectNotification = Notification.Name("MutagenApp.openNewProject")
  static let showMainWindowNotification = Notification.Name("MutagenApp.showMainWindow")

  /// Hides the app from the Dock once its last window is closed.
  private var windowCloseObserver: NSObjectProtocol?
  /// Delayed accessory-policy switch so reopen/menu actions can cancel it.
  private var accessoryWorkItem: DispatchWorkItem?

  func applicationDidFinishLaunching(_ notification: Notification) {
    MainWindowPresenter.cancelPendingAccessory = { [weak self] in
      self?.accessoryWorkItem?.cancel()
      self?.accessoryWorkItem = nil
    }
    NSApp.setActivationPolicy(.regular)
    MainWindowPresenter.activateForPresentation()
    DispatchQueue.main.async {
      if let window = MainWindowPresenter.mainWindow() {
        MainWindowPresenter.raise(window)
      }
    }
    if CommandLine.arguments.contains("--open-new-session") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        NotificationCenter.default.post(
          name: AppDelegate.openNewSessionNotification, object: nil)
      }
    }
    if CommandLine.arguments.contains("--hide-window-after-launch") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
        MainWindowPresenter.mainWindow()?.performClose(nil)
      }
    }

    // Closing the last window should leave the app running in the menu bar,
    // not terminate it.
    windowCloseObserver = NotificationCenter.default.addObserver(
      forName: NSWindow.willCloseNotification, object: nil, queue: .main
    ) { [weak self] note in
      guard let window = note.object as? NSWindow,
        Self.isPrimaryWindow(window)
      else { return }
      self?.scheduleAccessoryModeIfNeeded()
    }
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    scheduleAccessoryModeIfNeeded()
    return false
  }

  func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    NotificationCenter.default.post(
      name: Self.showMainWindowNotification, object: nil)
    return true
  }

  private static func isPrimaryWindow(_ window: NSWindow) -> Bool {
    window.canBecomeMain && !(window is NSPanel)
  }

  private func scheduleAccessoryModeIfNeeded() {
    accessoryWorkItem?.cancel()
    let work = DispatchWorkItem {
      let visible = NSApp.windows.contains {
        AppDelegate.isPrimaryWindow($0) && $0.isVisible
      }
      if WindowPresentationPolicy.shouldEnterAccessoryMode(hasVisibleMainWindow: visible) {
        NSApp.setActivationPolicy(.accessory)
      }
    }
    accessoryWorkItem = work
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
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
    Window("Mutagen", id: "main") {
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
        .onReceive(
          NotificationCenter.default.publisher(
            for: AppDelegate.openNewForwardNotification)
        ) { _ in
          store.beginCreateForward()
        }
        .onReceive(
          NotificationCenter.default.publisher(
            for: AppDelegate.openNewProjectNotification)
        ) { _ in
          store.beginCreateProject()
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
        Button("New Port Forward\u{2026}") {
          store.beginCreateForward()
        }
        .keyboardShortcut("n", modifiers: [.command, .shift])
        Button("New Project\u{2026}") {
          store.beginCreateProject()
        }
        .keyboardShortcut("n", modifiers: [.command, .option])
      }
    }

    MenuBarExtra {
      MenuBarContentView()
        .environmentObject(store)
        .environmentObject(updates)
        // `.menu` style materialises this view while the status menu is open.
        // Pausing auto-refresh here prevents mid-click rebuilds that drop clicks
        // on secondary Spaces.
        .onAppear { store.isMenuBarMenuPresented = true }
        .onDisappear { store.isMenuBarMenuPresented = false }
    } label: {
      MenuBarLabel()
    }
    .menuBarExtraStyle(.menu)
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

/// The status item label also handles the reopen notification, because a
/// closed `Window` scene cannot be recreated from `AppDelegate` directly.
private struct MenuBarLabel: View {
  @Environment(\.openWindow) private var openWindow

  var body: some View {
    Group {
      if let icon = AppArtwork.menuBarIcon {
        Image(nsImage: icon)
          .resizable()
          .interpolation(.high)
          .frame(width: 18, height: 18)
      } else {
        Image(systemName: "arrow.triangle.2.circlepath")
          .font(.system(size: 14, weight: .semibold))
          .frame(width: 18, height: 18)
      }
    }
    .frame(width: 22, height: 22)
    .contentShape(Rectangle())
    .onReceive(
      NotificationCenter.default.publisher(for: AppDelegate.showMainWindowNotification)
    ) { _ in
      MainWindowPresenter.present {
        openWindow(id: "main")
      }
    }
  }
}

/// The contents of the menu bar status item.
private struct MenuBarContentView: View {
  @Environment(\.openWindow) private var openWindow
  @EnvironmentObject var store: AppStore
  @EnvironmentObject var updates: UpdateController

  var body: some View {
    Label("Mutagen \(version)", systemImage: "arrow.triangle.2.circlepath")
    Label(
      MenuBarPresentation.daemonTitle(running: store.daemon.running),
      systemImage: MenuBarPresentation.daemonSymbol(running: store.daemon.running))
    Label(dataSourceTitle, systemImage: dataSourceSymbol)
    if store.daemon.running {
      Label(resourceSummary, systemImage: "list.bullet.rectangle")
    }
    Divider()
    sessionsMenu
    portsMenu
    projectsMenu
    Divider()
    Button {
      showMainWindow()
    } label: {
      Label("Show Mutagen", systemImage: "macwindow")
    }
    Button {
      showMainWindow()
      waitUntilMainWindowVisible {
        updates.checkForUpdates()
      }
    } label: {
      Label("Check for Updates\u{2026}", systemImage: "arrow.down.circle")
    }
    .disabled(updates.isBusy || store.activeSheet != nil)
    Divider()
    Button {
      openCreateSheet(.session)
    } label: {
      Label("New Sync Session\u{2026}", systemImage: "plus.circle")
    }
    Button {
      openCreateSheet(.forward)
    } label: {
      Label("New Port Forward\u{2026}", systemImage: "plus.circle")
    }
    Button {
      openCreateSheet(.project)
    } label: {
      Label("New Project\u{2026}", systemImage: "plus.circle")
    }
    Divider()
    Button("Quit Mutagen") { NSApp.terminate(nil) }
  }

  private var sessionsMenu: some View {
    Menu {
      Button {
        showMainWindow(section: .sync)
      } label: {
        Label("Open Sync Sessions", systemImage: "arrow.triangle.2.circlepath")
      }
      Button {
        openCreateSheet(.session, section: .sync)
      } label: {
        Label("New Sync Session\u{2026}", systemImage: "plus")
      }
      if store.syncSessions.isEmpty {
        Divider()
        Label("No sync sessions", systemImage: "tray")
      } else {
        Divider()
        ForEach(store.syncSessions) { session in
          Menu {
            Button("Show Details") {
              showMainWindow(section: .sync, selection: session.identifier)
            }
            Divider()
            Button(session.paused ? "Resume" : "Pause") {
              store.togglePause(session)
            }
            Button("Flush") { store.flush(session) }
            Button("Reset") { store.reset(session) }
            Divider()
            Button("Terminate", role: .destructive) { store.terminate(session) }
          } label: {
            Label(
              MenuBarPresentation.sessionRowTitle(
                name: session.title,
                statusLabel: MenuBarPresentation.syncStatusLabel(
                  paused: session.paused, status: session.status)),
              systemImage: MenuBarPresentation.syncSymbol(
                paused: session.paused, status: session.status))
          }
        }
      }
    } label: {
      Label(
        "Sessions (\(store.syncSessions.count))",
        systemImage: "arrow.triangle.2.circlepath")
    }
  }

  private var portsMenu: some View {
    Menu {
      Button {
        showMainWindow(section: .forwarding)
      } label: {
        Label("Open Port Forwards", systemImage: "network")
      }
      Button {
        openCreateSheet(.forward, section: .forwarding)
      } label: {
        Label("New Port Forward\u{2026}", systemImage: "plus")
      }
      if store.forwardingSessions.isEmpty {
        Divider()
        Label("No port forwards", systemImage: "tray")
      } else {
        Divider()
        ForEach(store.forwardingSessions) { session in
          Menu {
            Button("Show Details") {
              showMainWindow(section: .forwarding, selection: session.identifier)
            }
            Divider()
            Button(session.paused ? "Resume" : "Pause") {
              store.togglePause(session)
            }
            Divider()
            Button("Terminate", role: .destructive) { store.terminate(session) }
          } label: {
            Label(
              MenuBarPresentation.sessionRowTitle(
                name: session.title,
                statusLabel: MenuBarPresentation.forwardStatusLabel(
                  paused: session.paused, status: session.status)),
              systemImage: MenuBarPresentation.forwardSymbol(
                paused: session.paused, status: session.status))
          }
        }
      }
    } label: {
      Label("Ports (\(store.forwardingSessions.count))", systemImage: "network")
    }
  }

  private var projectsMenu: some View {
    Menu {
      Button {
        showMainWindow(section: .projects)
      } label: {
        Label("Open Projects", systemImage: "square.stack.3d.up")
      }
      Button {
        openCreateSheet(.project, section: .projects)
      } label: {
        Label("New Project\u{2026}", systemImage: "plus")
      }
      if store.projects.isEmpty {
        Divider()
        Label("No projects", systemImage: "tray")
      } else {
        Divider()
        ForEach(store.projects) { project in
          Menu {
            Button("Show Details") {
              showMainWindow(section: .projects, selection: project.id)
            }
            Divider()
            Button(project.isRunning ? "Restart" : "Start") {
              if project.isRunning {
                store.restartProject(project)
              } else {
                store.startProject(project)
              }
            }
            Button("Pause") { store.pauseProject(project) }
            Button("Resume") { store.resumeProject(project) }
            Button("Flush") { store.flushProject(project) }
            Button("Reset") { store.resetProject(project) }
            Divider()
            Button("Terminate", role: .destructive) {
              store.terminateProject(project)
            }
          } label: {
            Label(
              MenuBarPresentation.sessionRowTitle(
                name: project.name,
                statusLabel: MenuBarPresentation.projectStatusLabel(
                  isRunning: project.isRunning)),
              systemImage: MenuBarPresentation.projectSymbol(isRunning: project.isRunning))
          }
        }
      }
    } label: {
      Label("Projects (\(store.projects.count))", systemImage: "square.stack.3d.up")
    }
  }

  private enum CreateKind {
    case session
    case forward
    case project
  }

  private var version: String {
    AppBuildInfo.version
  }

  private var dataSourceTitle: String {
    MenuBarPresentation.dataSourceTitle(
      isPreviewData: store.isPreviewData,
      isLive: store.isLive,
      isDemoProfile: store.isDemoProfile,
      isIsolatedDaemon: store.isUsingIsolatedDaemon)
  }

  private var dataSourceSymbol: String {
    MenuBarPresentation.dataSourceSymbol(
      isPreviewData: store.isPreviewData,
      isLive: store.isLive,
      isDemoProfile: store.isDemoProfile,
      isIsolatedDaemon: store.isUsingIsolatedDaemon)
  }

  private var resourceSummary: String {
    MenuBarPresentation.resourceSummary(
      sessionCount: store.syncSessions.count,
      portCount: store.forwardingSessions.count,
      projectCount: store.projects.count)
  }

  private func openCreateSheet(_ kind: CreateKind, section: SidebarSection? = nil) {
    showMainWindow(section: section)
    let name: Notification.Name
    switch kind {
    case .session: name = AppDelegate.openNewSessionNotification
    case .forward: name = AppDelegate.openNewForwardNotification
    case .project: name = AppDelegate.openNewProjectNotification
    }
    waitUntilMainWindowVisible {
      NotificationCenter.default.post(name: name, object: nil)
    }
  }

  /// Waits until the main window is actually visible before running `action`.
  ///
  /// Menu-bar actions used to fire after a fixed delay; on a cold Space reopen
  /// that was often too early and the create/update sheet never appeared.
  private func waitUntilMainWindowVisible(
    attempts: Int = 40,
    action: @escaping () -> Void
  ) {
    if MainWindowPresenter.hasVisibleMainWindow() {
      action()
      return
    }
    guard attempts > 0 else {
      action()
      return
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
      waitUntilMainWindowVisible(attempts: attempts - 1, action: action)
    }
  }

  private func showMainWindow(section: SidebarSection? = nil, selection: String? = nil) {
    if let section {
      store.section = section
    }
    if let selection {
      switch store.section {
      case .sync: store.selectedSyncID = selection
      case .forwarding: store.selectedForwardID = selection
      case .projects: store.selectedProjectID = selection
      case .archived: store.selectedArchivedID = selection
      }
    }
    MainWindowPresenter.present {
      openWindow(id: "main")
    }
  }
}
