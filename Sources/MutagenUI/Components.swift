import AppKit
import MutagenCore
import SwiftUI

// MARK: - Status Dot

/// A colored dot, with a soft halo when the session is actively working.
public struct StatusDot: View {
  var color: Color
  var isBusy: Bool = false
  var size: CGFloat = 8

  public init(color: Color, isBusy: Bool = false, size: CGFloat = 8) {
    self.color = color
    self.isBusy = isBusy
    self.size = size
  }

  public var body: some View {
    ZStack {
      if isBusy {
        Circle()
          .fill(color.opacity(0.22))
          .frame(width: size + 7, height: size + 7)
      }
      Circle()
        .fill(color)
        .frame(width: size, height: size)
    }
    .frame(width: size + 8, height: size + 8)
  }
}

// MARK: - Status Pill

/// A rounded pill that communicates the session state.
public struct StatusPill: View {
  var style: StatusStyle
  var compact: Bool = false

  public init(style: StatusStyle, compact: Bool = false) {
    self.style = style
    self.compact = compact
  }

  public var body: some View {
    HStack(spacing: 5) {
      Image(systemName: style.symbolName)
        .font(.system(size: compact ? 9 : 10, weight: .semibold))
      Text(style.label)
        .font(.system(size: compact ? 10.5 : 11.5, weight: .semibold))
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }
    .foregroundStyle(style.color)
    .padding(.horizontal, compact ? 7 : 9)
    .padding(.vertical, compact ? 3 : 4.5)
    .background(
      RoundedRectangle(cornerRadius: compact ? 5 : 6, style: .continuous)
        .fill(style.color.opacity(0.12))
    )
    .overlay(
      RoundedRectangle(cornerRadius: compact ? 5 : 6, style: .continuous)
        .stroke(style.color.opacity(0.22), lineWidth: 0.5)
    )
  }
}

// MARK: - Badge

/// A small count badge used for conflicts, problems and errors.
public struct Badge: View {
  var symbolName: String
  var count: Int?
  var color: Color
  var tooltip: String = ""

  public init(symbolName: String, count: Int? = nil, color: Color, tooltip: String = "") {
    self.symbolName = symbolName
    self.count = count
    self.color = color
    self.tooltip = tooltip
  }

  public var body: some View {
    HStack(spacing: 3) {
      Image(systemName: symbolName)
        .font(.system(size: 9, weight: .bold))
      if let count, count > 0 {
        Text("\(count)")
          .font(.system(size: 9.5, weight: .bold))
          .monospacedDigit()
      }
    }
    .foregroundStyle(color)
    .padding(.horizontal, 5)
    .padding(.vertical, 2.5)
    .background(
      RoundedRectangle(cornerRadius: 4, style: .continuous)
        .fill(color.opacity(0.14))
    )
    .help(tooltip)
  }
}

// MARK: - Endpoint Chip

/// A compact chip identifying an endpoint by transport and host.
public struct EndpointChip: View {
  var endpoint: SyncEndpoint
  var side: String?
  var width: CGFloat?

  public init(endpoint: SyncEndpoint, side: String? = nil, width: CGFloat? = nil) {
    self.endpoint = endpoint
    self.side = side
    self.width = width
  }

  private var label: String {
    switch endpoint.transport {
    case .local:
      return (endpoint.path as NSString).lastPathComponent
    case .ssh:
      return endpoint.host ?? "ssh"
    case .docker:
      return endpoint.host ?? "docker"
    }
  }

  public var body: some View {
    // The background is applied *after* the width is fixed: applying it
    // before would leave the visible chip at its content width and the arrow
    // between two invisible frames instead of between the drawn chips.
    sizedChip
      .background(
        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
          .fill(Theme.chipSurface)
      )
  }

  @ViewBuilder
  private var sizedChip: some View {
    if let width {
      chipContent.frame(width: width, alignment: .leading)
    } else {
      chipContent.frame(maxWidth: 150, alignment: .leading)
    }
  }

  private var chipContent: some View {
    HStack(spacing: 4) {
      if let side {
        Text(side)
          .font(.system(size: 9, weight: .bold))
          .foregroundStyle(Theme.tertiaryText)
      }
      Image(systemName: endpoint.transport.symbolName)
        .font(.system(size: 9, weight: .semibold))
      Text(label)
        .font(.system(size: 10.5, weight: .medium))
        .lineLimit(1)
        .truncationMode(.tail)
    }
    .foregroundStyle(Theme.secondaryText)
    .padding(.horizontal, 6)
    .padding(.vertical, 3)
  }
}

/// A compact chip for one side of a port-forward route in the list.
public struct ForwardEndpointChip: View {
  var endpoint: ForwardingEndpoint

  public init(endpoint: ForwardingEndpoint) {
    self.endpoint = endpoint
  }

  private var label: String {
    switch endpoint.transport {
    case .local:
      return endpoint.endpoint
    case .ssh, .docker:
      return endpoint.host ?? endpoint.endpoint
    }
  }

  public var body: some View {
    HStack(spacing: 4) {
      Image(systemName: endpoint.transport.symbolName)
        .font(.system(size: 9, weight: .semibold))
      Text(label)
        .font(.system(size: 10.5, weight: .medium))
        .lineLimit(1)
        .truncationMode(.middle)
    }
    .foregroundStyle(Theme.secondaryText)
    .padding(.horizontal, 6)
    .padding(.vertical, 3)
    .frame(maxWidth: 150, alignment: .leading)
    .background(
      RoundedRectangle(cornerRadius: 4.5, style: .continuous)
        .fill(Theme.chipSurface)
    )
  }
}

// MARK: - Label Chip

/// A key/value chip used for session labels.
public struct LabelChip: View {
  var key: String
  var value: String

  public init(key: String, value: String) {
    self.key = key
    self.value = value
  }

  public var body: some View {
    HStack(spacing: 4) {
      Text(key)
        .font(.system(size: 9.5, weight: .semibold))
        .foregroundStyle(Theme.tertiaryText)
      Text(value)
        .font(.system(size: 9.5, weight: .medium))
        .foregroundStyle(Theme.secondaryText)
    }
    .padding(.horizontal, 6)
    .padding(.vertical, 2.5)
    .background(
      RoundedRectangle(cornerRadius: 4.5, style: .continuous)
        .fill(Theme.insetSurface)
    )
  }
}

// MARK: - Card

/// A rounded, bordered container used throughout the detail pane.
public struct Card<Content: View>: View {
  var padding: CGFloat
  var background: Color
  @ViewBuilder var content: Content

  public init(
    padding: CGFloat = 14, background: Color = Theme.cardBackground,
    @ViewBuilder content: () -> Content
  ) {
    self.padding = padding
    self.background = background
    self.content = content()
  }

  public var body: some View {
    content
      .padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(background)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .stroke(Theme.cardBorder, lineWidth: 1)
      )
  }
}

// MARK: - Section Header

/// An uppercase section heading with an optional trailing accessory.
public struct SectionHeader<Accessory: View>: View {
  var title: String
  var symbolName: String?
  @ViewBuilder var accessory: Accessory

  public init(title: String, symbolName: String? = nil, @ViewBuilder accessory: () -> Accessory) {
    self.title = title
    self.symbolName = symbolName
    self.accessory = accessory()
  }

  public var body: some View {
    HStack(spacing: 6) {
      if let symbolName {
        Image(systemName: symbolName)
          .font(.system(size: 9.5, weight: .bold))
          .foregroundStyle(Theme.tertiaryText)
      }
      Text(title.uppercased())
        .font(.system(size: 10, weight: .bold))
        .tracking(0.7)
        .foregroundStyle(Theme.tertiaryText)
      Spacer(minLength: 8)
      accessory
    }
  }
}

extension SectionHeader where Accessory == EmptyView {
  public init(title: String, symbolName: String? = nil) {
    self.init(title: title, symbolName: symbolName) { EmptyView() }
  }
}

// MARK: - Progress Bar

/// A rounded progress bar with a determinate fill.
public struct ProgressBar: View {
  var fraction: Double
  var tint: Color

  public init(fraction: Double, tint: Color = Theme.accent) {
    self.fraction = min(max(fraction, 0), 1)
    self.tint = tint
  }

  public var body: some View {
    GeometryReader { geo in
      ZStack(alignment: .leading) {
        Capsule().fill(Color.black.opacity(0.09))
        Capsule()
          .fill(tint)
          .frame(width: max(2, geo.size.width * fraction))
      }
    }
    .frame(height: 6)
  }
}

// MARK: - Buttons

/// A filled primary action button.
public struct PrimaryButton: View {
  var title: String
  var symbolName: String?
  var tint: Color = Theme.accent
  var action: () -> Void

  public init(
    title: String, symbolName: String? = nil, tint: Color = Theme.accent,
    action: @escaping () -> Void
  ) {
    self.title = title
    self.symbolName = symbolName
    self.tint = tint
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      HStack(spacing: 5) {
        if let symbolName {
          Image(systemName: symbolName).font(.system(size: 10, weight: .bold))
        }
        Text(title)
          .font(.system(size: 11.5, weight: .semibold))
          .lineLimit(1)
          .fixedSize(horizontal: true, vertical: false)
      }
      .foregroundStyle(.white)
      .padding(.horizontal, 11)
      .padding(.vertical, 6)
      .background(
        RoundedRectangle(cornerRadius: 6, style: .continuous).fill(tint)
      )
    }
    .buttonStyle(.plain)
  }
}

/// A bordered secondary action button.
public struct SecondaryButton: View {
  var title: String
  var symbolName: String?
  var tint: Color = Theme.primaryText
  var action: () -> Void

  public init(
    title: String, symbolName: String? = nil, tint: Color = Theme.primaryText,
    action: @escaping () -> Void
  ) {
    self.title = title
    self.symbolName = symbolName
    self.tint = tint
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      HStack(spacing: 5) {
        if let symbolName {
          Image(systemName: symbolName).font(.system(size: 10, weight: .semibold))
        }
        Text(title)
          .font(.system(size: 11.5, weight: .medium))
          .lineLimit(1)
          .fixedSize(horizontal: true, vertical: false)
      }
      .foregroundStyle(tint)
      .padding(.horizontal, 11)
      .padding(.vertical, 6)
      .background(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(Color.white)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .stroke(Color.black.opacity(0.14), lineWidth: 1)
      )
    }
    .buttonStyle(.plain)
  }
}

/// A square icon-only button used for row affordances.
public struct IconButton: View {
  var symbolName: String
  var help: String = ""
  var tint: Color = Theme.secondaryText
  var action: () -> Void

  public init(
    symbolName: String, help: String = "", tint: Color = Theme.secondaryText,
    action: @escaping () -> Void
  ) {
    self.symbolName = symbolName
    self.help = help
    self.tint = tint
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      Image(systemName: symbolName)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(tint)
        .frame(width: 24, height: 22)
        .background(
          RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(Color.black.opacity(0.05))
        )
    }
    .buttonStyle(.plain)
    .help(help)
  }
}

// MARK: - Search Field

/// A macOS-style inline search field.
public struct SearchField: View {
  @Binding var text: String
  var placeholder: String

  public init(text: Binding<String>, placeholder: String) {
    self._text = text
    self.placeholder = placeholder
  }

  public var body: some View {
    HStack(spacing: 5) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Theme.tertiaryText)
      TextField(placeholder, text: $text)
        .textFieldStyle(.plain)
        .font(.system(size: 11.5))
        .foregroundStyle(Theme.primaryText)
      if !text.isEmpty {
        Button {
          text = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
            .font(.system(size: 11))
            .foregroundStyle(Theme.tertiaryText)
        }
        .buttonStyle(.plain)
      }
    }
    .padding(.horizontal, 7)
    .padding(.vertical, 5)
    .background(
      RoundedRectangle(cornerRadius: 6, style: .continuous)
        .fill(Color.white)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 6, style: .continuous)
        .stroke(Color.black.opacity(0.12), lineWidth: 1)
    )
  }
}

// MARK: - Key / Value Row

/// A label/value pair rendered as a table row.
public struct KeyValueRow: View {
  var key: String
  var value: String
  var monospaced: Bool = false
  var valueColor: Color = Theme.primaryText

  public init(
    key: String, value: String, monospaced: Bool = false, valueColor: Color = Theme.primaryText
  ) {
    self.key = key
    self.value = value
    self.monospaced = monospaced
    self.valueColor = valueColor
  }

  public var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text(key)
        .font(.system(size: 11.5))
        .foregroundStyle(Theme.secondaryText)
        .frame(width: 132, alignment: .leading)
        .lineLimit(1)
      Text(value)
        .font(.system(size: 11.5, weight: .medium, design: monospaced ? .monospaced : .default))
        .foregroundStyle(valueColor)
        .lineLimit(1)
        .truncationMode(.middle)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

// MARK: - Configuration Grid

/// A compact two-column grid of labeled configuration values.
public struct ConfigGrid: View {
  /// A single labeled value in the grid.
  public struct Entry: Identifiable {
    public var id: String { label }
    public var label: String
    public var value: String
    public var monospaced: Bool
    public var valueColor: Color

    public init(
      label: String, value: String, monospaced: Bool = false, valueColor: Color = Theme.primaryText
    ) {
      self.label = label
      self.value = value
      self.monospaced = monospaced
      self.valueColor = valueColor
    }
  }

  var entries: [Entry]

  public init(entries: [Entry]) {
    self.entries = entries
  }

  /// The entries grouped into rows of two.
  private var rows: [[Entry]] {
    stride(from: 0, to: entries.count, by: 2).map { index in
      Array(entries[index..<min(index + 2, entries.count)])
    }
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 11) {
      ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
        HStack(alignment: .top, spacing: 14) {
          ForEach(row) { entry in
            VStack(alignment: .leading, spacing: 2) {
              Text(entry.label)
                .font(.system(size: 10))
                .foregroundStyle(Theme.tertiaryText)
              Text(entry.value)
                .font(
                  .system(
                    size: 12, weight: .medium, design: entry.monospaced ? .monospaced : .default)
                )
                .foregroundStyle(entry.valueColor)
                .lineLimit(1)
                .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          if row.count == 1 {
            Color.clear.frame(maxWidth: .infinity)
          }
        }
      }
    }
  }
}

// MARK: - Empty State

/// A placeholder shown when a list has nothing to display.
public struct EmptyStateView: View {
  var symbolName: String
  var title: String
  var message: String
  var actionTitle: String?
  var actionSymbol: String?
  var action: (() -> Void)?

  public init(
    symbolName: String,
    title: String,
    message: String,
    actionTitle: String? = nil,
    actionSymbol: String? = "plus",
    action: (() -> Void)? = nil
  ) {
    self.symbolName = symbolName
    self.title = title
    self.message = message
    self.actionTitle = actionTitle
    self.actionSymbol = actionSymbol
    self.action = action
  }

  public var body: some View {
    VStack(spacing: 12) {
      Image(systemName: symbolName)
        .font(.system(size: 26, weight: .light))
        .foregroundStyle(Theme.tertiaryText)
      Text(title)
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Theme.secondaryText)
      Text(message)
        .font(.system(size: 11.5))
        .foregroundStyle(Theme.tertiaryText)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 280)
      if let actionTitle, let action {
        PrimaryButton(title: actionTitle, symbolName: actionSymbol, action: action)
          .padding(.top, 2)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

// MARK: - Mutagen Setup Card

/// First-run guidance shown when the Mutagen CLI cannot be found.
public struct MutagenSetupCard: View {
  public static let installCommand = MutagenInstaller.brewInstallCommand
  public static let installGuideURL = MutagenInstaller.installGuideURL

  var onRetry: () -> Void

  @StateObject private var copyFeedback = CopyFeedbackModel()
  @StateObject private var installer = MutagenSetupInstallModel()

  public init(onRetry: @escaping () -> Void) {
    self.onRetry = onRetry
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: "shippingbox.fill")
          .font(.system(size: 18, weight: .semibold))
          .foregroundStyle(Theme.blue)
          .padding(.top, 1)
        VStack(alignment: .leading, spacing: 4) {
          Text("Install the Mutagen CLI")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
          Text(
            "This app drives the Mutagen daemon through the official `mutagen` command. Choose how you want to install it."
          )
          .font(.system(size: 11.5))
          .foregroundStyle(Theme.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
        }
      }

      VStack(alignment: .leading, spacing: 10) {
        installOption(
          title: "1. Download from GitHub",
          detail:
            "Fetches the official Darwin binary into Application Support. No Homebrew needed.",
          buttonTitle: installer.isInstalling(.github) ? "Downloading…" : "Install from GitHub",
          symbolName: "arrow.down.circle",
          enabled: !installer.isBusy
        ) {
          installer.install(.github, onSuccess: onRetry)
        }

        installOption(
          title: "2. Install with Homebrew",
          detail: "Runs `\(Self.installCommand)` using your local Homebrew.",
          buttonTitle: installer.isInstalling(.homebrew) ? "Installing…" : "Install with Homebrew",
          symbolName: "mug.fill",
          enabled: !installer.isBusy
        ) {
          installer.install(.homebrew, onSuccess: onRetry)
        }

        VStack(alignment: .leading, spacing: 6) {
          Text("3. Install it yourself")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
          Text("Copy the Homebrew command, or follow the official guide, then press Retry.")
            .font(.system(size: 11))
            .foregroundStyle(Theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
          HStack(spacing: 8) {
            Text(Self.installCommand)
              .font(.system(size: 11.5, design: .monospaced))
              .foregroundStyle(Theme.primaryText)
              .padding(.horizontal, 10)
              .padding(.vertical, 8)
              .frame(maxWidth: .infinity, alignment: .leading)
              .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                  .fill(Color.black.opacity(0.04))
              )
              .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                  .stroke(Color.black.opacity(0.08), lineWidth: 1)
              )
            Button {
              Clipboard.copy(Self.installCommand)
              copyFeedback.markCopied()
            } label: {
              Text(copyFeedback.copied ? "Copied" : "Copy")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.blue)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                  RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Theme.blue.opacity(0.12))
                )
            }
            .buttonStyle(.plain)
            .disabled(installer.isBusy)
          }
        }
      }

      if let message = installer.statusMessage {
        Text(message)
          .font(.system(size: 11))
          .foregroundStyle(installer.statusIsError ? Theme.red : Theme.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }

      HStack(spacing: 8) {
        PrimaryButton(title: "Retry", symbolName: "arrow.clockwise") {
          onRetry()
        }
        .disabled(installer.isBusy)
        Button {
          NSWorkspace.shared.open(Self.installGuideURL)
        } label: {
          Label("Installation guide", systemImage: "safari")
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(Theme.secondaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .buttonStyle(.plain)
        .disabled(installer.isBusy)
      }
    }
    .padding(16)
    .frame(maxWidth: 520)
    .background(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .fill(Color.white)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(Theme.blue.opacity(0.22), lineWidth: 1)
    )
    .shadow(color: Color.black.opacity(0.08), radius: 16, y: 6)
  }

  private func installOption(
    title: String,
    detail: String,
    buttonTitle: String,
    symbolName: String,
    enabled: Bool,
    action: @escaping () -> Void
  ) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(Theme.primaryText)
      Text(detail)
        .font(.system(size: 11))
        .foregroundStyle(Theme.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
      SecondaryButton(
        title: buttonTitle, symbolName: symbolName, tint: Theme.blue, action: action
      )
      .disabled(!enabled)
    }
  }
}

/// Tracks an in-flight Mutagen CLI install from the setup card.
@MainActor
final class MutagenSetupInstallModel: ObservableObject {
  @Published var activeMethod: MutagenInstallMethod?
  @Published var statusMessage: String?
  @Published var statusIsError = false

  var isBusy: Bool { activeMethod != nil }

  func isInstalling(_ method: MutagenInstallMethod) -> Bool {
    activeMethod == method
  }

  func install(_ method: MutagenInstallMethod, onSuccess: @escaping () -> Void) {
    guard activeMethod == nil else { return }
    activeMethod = method
    statusIsError = false
    statusMessage =
      method == .github
      ? "Downloading the official Mutagen release…"
      : "Running Homebrew install…"
    Task {
      do {
        try await MutagenInstaller.install(method: method)
        statusIsError = false
        statusMessage = "Mutagen is installed. Loading sessions…"
        activeMethod = nil
        onSuccess()
      } catch {
        statusIsError = true
        statusMessage = error.localizedDescription
        activeMethod = nil
      }
    }
  }
}

// MARK: - Inline Banner

/// A slim banner that explains a problem or a special mode of the current
/// data source.
public struct InlineBanner: View {

  /// The severity of the banner.
  public enum Kind {
    case error
    case warning
    case info

    public var color: Color {
      switch self {
      case .error: return Theme.red
      case .warning: return Theme.amber
      case .info: return Theme.blue
      }
    }

    public var symbolName: String {
      switch self {
      case .error: return "exclamationmark.triangle.fill"
      case .warning: return "exclamationmark.circle.fill"
      case .info: return "info.circle.fill"
      }
    }
  }

  var kind: Kind
  var title: String
  var message: String?
  var actionTitle: String?
  var action: (() -> Void)?

  public init(
    kind: Kind,
    title: String,
    message: String? = nil,
    actionTitle: String? = nil,
    action: (() -> Void)? = nil
  ) {
    self.kind = kind
    self.title = title
    self.message = message
    self.actionTitle = actionTitle
    self.action = action
  }

  public var body: some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: kind.symbolName)
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(kind.color)
        .padding(.top, 1)
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(Theme.primaryText)
        if let message {
          Text(message)
            .font(.system(size: 10.5))
            .foregroundStyle(Theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: 6)
      if let actionTitle, let action {
        Button(action: action) {
          Text(actionTitle)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(kind.color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
              RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(kind.color.opacity(0.14))
            )
        }
        .buttonStyle(.plain)
      }
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(
      RoundedRectangle(cornerRadius: 7, style: .continuous)
        .fill(kind.color.opacity(0.10))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 7, style: .continuous)
        .stroke(kind.color.opacity(0.22), lineWidth: 1)
    )
  }
}

// MARK: - Toast

/// A transient message that floats over the interface.
public struct ToastView: View {
  var text: String
  var isError: Bool

  public init(text: String, isError: Bool = false) {
    self.text = text
    self.isError = isError
  }

  public var body: some View {
    HStack(spacing: 8) {
      Image(systemName: isError ? "exclamationmark.octagon.fill" : "checkmark.circle.fill")
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(isError ? Theme.red : Theme.green)
      Text(text)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(Theme.primaryText)
        .lineLimit(2)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 9)
    .background(
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .fill(Color.white)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .stroke(Color.black.opacity(0.10), lineWidth: 1)
    )
    .shadow(color: Color.black.opacity(0.16), radius: 12, y: 4)
  }
}

// MARK: - Data Source Banner

/// Reports the state of the data source at the top of a list column.
///
/// A live app that cannot talk to the daemon must say so, rather than
/// silently showing an empty or stale list.
public struct DataSourceBanner: View {
  @EnvironmentObject var store: AppStore

  public init() {}

  public var body: some View {
    if store.isMutagenMissing {
      InlineBanner(
        kind: .warning,
        title: "Mutagen CLI not found",
        message:
          "Use the setup card to download from GitHub, install with Homebrew, or install it yourself — then press Retry.",
        actionTitle: "Retry"
      ) {
        store.reload()
      }
    } else if let error = store.loadError {
      InlineBanner(
        kind: .error,
        title: "Cannot reach the Mutagen daemon",
        message: error,
        actionTitle: "Retry"
      ) {
        store.reload()
      }
    } else if !store.isLive {
      InlineBanner(
        kind: .info,
        title: "Showing sample data",
        message: "Set MUTAGEN_APP_DATA_SOURCE=live to read the real daemon."
      )
    } else if store.isUsingIsolatedDaemon {
      InlineBanner(
        kind: .info,
        title: store.isDemoProfile
          ? "Showing demo data"
          : "Using an isolated Mutagen daemon",
        message:
          "This window is using \(store.daemon.dataDirectory). Your normal ~/.mutagen sessions are untouched."
      )
    }
  }
}
