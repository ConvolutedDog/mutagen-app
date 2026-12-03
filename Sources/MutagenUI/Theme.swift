import MutagenCore
import SwiftUI

// MARK: - Palette

/// Visual design tokens for the Mutagen macOS app.
///
/// The palette is currently expressed as explicit light-mode values so that
/// rendered previews are deterministic. Production builds should swap these
/// for dynamic `NSColor`-backed equivalents.
public enum Theme {

  // MARK: Surfaces

  public static let sidebarBackground = Color(red: 0.902, green: 0.906, blue: 0.918)
  public static let listBackground = Color(red: 0.949, green: 0.953, blue: 0.961)
  public static let detailBackground = Color.white
  public static let cardBackground = Color.white
  public static let cardBorder = Color(red: 0.0, green: 0.0, blue: 0.0, opacity: 0.09)
  public static let hairline = Color(red: 0.0, green: 0.0, blue: 0.0, opacity: 0.07)
  public static let insetSurface = Color(red: 0.0, green: 0.0, blue: 0.0, opacity: 0.035)
  public static let chipSurface = Color(red: 0.0, green: 0.0, blue: 0.0, opacity: 0.055)

  // MARK: Text

  public static let primaryText = Color(red: 0.09, green: 0.10, blue: 0.12)
  public static let secondaryText = Color(red: 0.40, green: 0.42, blue: 0.47)
  public static let tertiaryText = Color(red: 0.57, green: 0.59, blue: 0.63)

  // MARK: Accent

  public static let accent = Color(red: 0.19, green: 0.38, blue: 0.93)
  public static let accentSoft = Color(red: 0.19, green: 0.38, blue: 0.93, opacity: 0.13)

  // MARK: Semantic

  public static let green = Color(red: 0.11, green: 0.60, blue: 0.36)
  public static let blue = Color(red: 0.16, green: 0.45, blue: 0.92)
  public static let amber = Color(red: 0.83, green: 0.58, blue: 0.11)
  public static let orange = Color(red: 0.88, green: 0.41, blue: 0.19)
  public static let yellow = Color(red: 0.82, green: 0.65, blue: 0.09)
  public static let red = Color(red: 0.87, green: 0.23, blue: 0.26)
  public static let gray = Color(red: 0.55, green: 0.57, blue: 0.61)
  public static let purple = Color(red: 0.51, green: 0.34, blue: 0.85)
}

// MARK: - Status Style

/// A resolved visual style for a session status.
public struct StatusStyle {
  public var color: Color
  public var label: String
  public var symbolName: String
  /// Whether the status represents in-flight work.
  public var isBusy: Bool

  public init(color: Color, label: String, symbolName: String, isBusy: Bool = false) {
    self.color = color
    self.label = label
    self.symbolName = symbolName
    self.isBusy = isBusy
  }
}

// MARK: - Sync Status Styling

extension SyncStatus {
  public var style: StatusStyle {
    switch self {
    case .watching:
      return StatusStyle(color: Theme.green, label: "Watching", symbolName: "eye")
    case .scanning:
      return StatusStyle(
        color: Theme.blue, label: "Scanning", symbolName: "magnifyingglass", isBusy: true)
    case .waitingForRescan:
      return StatusStyle(
        color: Theme.blue, label: "Waiting for rescan", symbolName: "clock", isBusy: true)
    case .reconciling:
      return StatusStyle(
        color: Theme.blue, label: "Reconciling", symbolName: "arrow.triangle.branch", isBusy: true)
    case .stagingAlpha:
      return StatusStyle(
        color: Theme.blue, label: "Staging on alpha", symbolName: "arrow.up.circle", isBusy: true)
    case .stagingBeta:
      return StatusStyle(
        color: Theme.blue, label: "Staging on beta", symbolName: "arrow.down.circle", isBusy: true)
    case .transitioning:
      return StatusStyle(
        color: Theme.blue, label: "Applying changes", symbolName: "arrow.triangle.swap",
        isBusy: true)
    case .saving:
      return StatusStyle(
        color: Theme.blue, label: "Saving archive", symbolName: "archivebox", isBusy: true)
    case .connectingAlpha:
      return StatusStyle(
        color: Theme.purple, label: "Connecting to alpha", symbolName: "bolt.horizontal",
        isBusy: true)
    case .connectingBeta:
      return StatusStyle(
        color: Theme.purple, label: "Connecting to beta", symbolName: "bolt.horizontal",
        isBusy: true)
    case .haltedOnRootEmptied:
      return StatusStyle(
        color: Theme.orange, label: "Halted — root emptied",
        symbolName: "exclamationmark.triangle.fill")
    case .haltedOnRootDeletion:
      return StatusStyle(
        color: Theme.orange, label: "Halted — root deleted",
        symbolName: "exclamationmark.triangle.fill")
    case .haltedOnRootTypeChange:
      return StatusStyle(
        color: Theme.orange, label: "Halted — type change",
        symbolName: "exclamationmark.triangle.fill")
    case .disconnected:
      return StatusStyle(color: Theme.gray, label: "Disconnected", symbolName: "bolt.slash")
    case .unknown:
      return StatusStyle(color: Theme.gray, label: "Unknown", symbolName: "questionmark")
    }
  }
}

// MARK: - Forwarding Status Styling

extension ForwardingStatus {
  public var style: StatusStyle {
    switch self {
    case .forwarding:
      return StatusStyle(
        color: Theme.green, label: "Forwarding", symbolName: "arrow.left.arrow.right")
    case .connectingSource:
      return StatusStyle(
        color: Theme.purple, label: "Connecting to source", symbolName: "bolt.horizontal",
        isBusy: true)
    case .connectingDestination:
      return StatusStyle(
        color: Theme.purple, label: "Connecting to destination", symbolName: "bolt.horizontal",
        isBusy: true)
    case .disconnected:
      return StatusStyle(color: Theme.gray, label: "Disconnected", symbolName: "bolt.slash")
    }
  }
}

// MARK: - Endpoint Styling

extension EndpointProtocol {
  /// A compact human label such as `Local`, `SSH` or `Docker`.
  public var chipLabel: String {
    switch self {
    case .local: return "Local"
    case .ssh: return "SSH"
    case .docker: return "Docker"
    }
  }
}
