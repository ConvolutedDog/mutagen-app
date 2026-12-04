import Foundation

/// Titles and SF Symbol names used by the menu-bar status item.
///
/// Kept in Core so the presentation rules can be unit-tested without AppKit.
/// Symbol choices mirror the main sidebar / status pills where practical.
public enum MenuBarPresentation {

  public static func daemonTitle(running: Bool) -> String {
    running ? "Daemon running" : "Daemon stopped"
  }

  public static func daemonSymbol(running: Bool) -> String {
    running ? "checkmark.circle.fill" : "xmark.circle.fill"
  }

  public static func dataSourceTitle(
    isPreviewData: Bool,
    isLive: Bool,
    isDemoProfile: Bool,
    isIsolatedDaemon: Bool
  ) -> String {
    if isPreviewData || !isLive { return "Sample data" }
    if isDemoProfile { return "Demo data" }
    if isIsolatedDaemon { return "Isolated daemon" }
    return "Live data"
  }

  public static func dataSourceSymbol(
    isPreviewData: Bool,
    isLive: Bool,
    isDemoProfile: Bool,
    isIsolatedDaemon: Bool
  ) -> String {
    if isPreviewData || !isLive { return "shippingbox.fill" }
    if isDemoProfile { return "testtube.2" }
    if isIsolatedDaemon { return "externaldrive.connected.to.line.below" }
    return "dot.radiowaves.left.and.right"
  }

  public static func resourceSummary(
    sessionCount: Int,
    portCount: Int,
    projectCount: Int
  ) -> String {
    [
      Format.plural(sessionCount, "session"),
      Format.plural(portCount, "port"),
      Format.plural(projectCount, "project"),
    ].joined(separator: " · ")
  }

  public static func syncSymbol(paused: Bool, status: SyncStatus) -> String {
    if paused { return "pause.circle.fill" }
    switch status {
    case .watching:
      return "eye.circle.fill"
    case .scanning:
      return "magnifyingglass.circle.fill"
    case .waitingForRescan:
      return "clock.fill"
    case .reconciling:
      return "arrow.triangle.branch"
    case .stagingAlpha, .stagingBeta:
      return "arrow.up.arrow.down.circle.fill"
    case .transitioning:
      return "arrow.triangle.2.circlepath"
    case .saving:
      return "archivebox.fill"
    case .connectingAlpha, .connectingBeta:
      return "bolt.horizontal.circle.fill"
    case .haltedOnRootEmptied, .haltedOnRootDeletion, .haltedOnRootTypeChange:
      return "exclamationmark.triangle.fill"
    case .disconnected:
      return "bolt.slash.circle"
    case .unknown:
      return "questionmark.circle"
    }
  }

  public static func syncStatusLabel(paused: Bool, status: SyncStatus) -> String {
    if paused { return "Paused" }
    switch status {
    case .watching: return "Watching"
    case .scanning: return "Scanning"
    case .waitingForRescan: return "Waiting for rescan"
    case .reconciling: return "Reconciling"
    case .stagingAlpha: return "Staging on alpha"
    case .stagingBeta: return "Staging on beta"
    case .transitioning: return "Applying changes"
    case .saving: return "Saving archive"
    case .connectingAlpha: return "Connecting to alpha"
    case .connectingBeta: return "Connecting to beta"
    case .haltedOnRootEmptied: return "Halted — root emptied"
    case .haltedOnRootDeletion: return "Halted — root deleted"
    case .haltedOnRootTypeChange: return "Halted — type change"
    case .disconnected: return "Disconnected"
    case .unknown: return "Unknown"
    }
  }

  public static func forwardSymbol(paused: Bool, status: ForwardingStatus) -> String {
    if paused { return "pause.circle.fill" }
    switch status {
    case .forwarding:
      return "arrow.left.arrow.right.circle.fill"
    case .connectingSource, .connectingDestination:
      return "bolt.horizontal.circle.fill"
    case .disconnected:
      return "bolt.slash.circle"
    }
  }

  public static func forwardStatusLabel(paused: Bool, status: ForwardingStatus) -> String {
    if paused { return "Paused" }
    switch status {
    case .forwarding: return "Forwarding"
    case .connectingSource: return "Connecting to source"
    case .connectingDestination: return "Connecting to destination"
    case .disconnected: return "Disconnected"
    }
  }

  public static func projectSymbol(isRunning: Bool) -> String {
    isRunning ? "play.circle.fill" : "stop.circle"
  }

  public static func projectStatusLabel(isRunning: Bool) -> String {
    isRunning ? "Running" : "Stopped"
  }

  public static func sessionRowTitle(name: String, statusLabel: String) -> String {
    "\(name) — \(statusLabel)"
  }
}
