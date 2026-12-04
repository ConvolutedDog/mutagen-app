import MutagenCore
import SwiftUI

// MARK: - Forwarding List

/// The middle column when the Port Forwards section is active.
public struct ForwardingListView: View {
  @EnvironmentObject var store: AppStore

  public init() {}

  public var body: some View {
    VStack(spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 7) {
        Text("Port Forwards")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("\(store.forwardingSessions.count)")
          .font(.system(size: 10.5, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(Theme.tertiaryText)
          .padding(.horizontal, 5)
          .padding(.vertical, 1.5)
          .background(Capsule().fill(Theme.insetSurface))
        Spacer()
        IconButton(symbolName: "plus", help: "New port forward") {
          store.beginCreateForward()
        }
      }
      .padding(.horizontal, 14)
      .padding(.top, 12)
      .padding(.bottom, 10)

      Rectangle().fill(Theme.hairline).frame(height: 1)

      DataSourceBanner()
        .padding(.horizontal, 10)
        .padding(.top, 10)

      if store.filteredForwardingSessions.isEmpty {
        EmptyStateView(
          symbolName: "network",
          title: "No port forwards",
          message:
            "Port forwards expose a remote port on your machine. None are configured right now.",
          actionTitle: "New Port Forward",
          actionSymbol: "plus"
        ) {
          store.beginCreateForward()
        }
      } else {
        ScrollableStack(fadeColor: Theme.listBackground) {
          VStack(spacing: 0) {
            ForEach(store.filteredForwardingSessions) { session in
              ForwardingRow(
                session: session,
                isSelected: store.selectedForwardID == session.identifier,
                onEdit: { store.beginEditForward(session) },
                onTogglePause: { store.togglePause(session) },
                onTerminate: { store.terminate(session) }
              ) {
                store.selectedForwardID = session.identifier
              }
              Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
                .padding(.leading, 14)
            }
          }
        }
      }
    }
    .background(Theme.listBackground)
  }
}

/// A row in the forwarding list.
private struct ForwardingRow: View {
  var session: ForwardingSession
  var isSelected: Bool
  var onEdit: () -> Void
  var onTogglePause: () -> Void
  var onTerminate: () -> Void
  var action: () -> Void

  private var style: StatusStyle { session.status.style }

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 7) {
          StatusDot(color: style.color, isBusy: style.isBusy, size: 7)
          Text(session.title)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
          Spacer(minLength: 4)
          if session.openConnections > 0 {
            Text("\(session.openConnections) open")
              .font(.system(size: 9.5, weight: .semibold))
              .monospacedDigit()
              .foregroundStyle(Theme.accent)
              .padding(.horizontal, 5)
              .padding(.vertical, 2)
              .background(RoundedRectangle(cornerRadius: 4).fill(Theme.accentSoft))
          }
        }
        Text(session.paused ? "Paused" : style.label)
          .font(.system(size: 10.5))
          .foregroundStyle(Theme.tertiaryText)
          .padding(.leading, 14)
        HStack(spacing: 5) {
          HStack(spacing: 4) {
            Image(systemName: session.source.transport.symbolName)
              .font(.system(size: 9, weight: .semibold))
            Text(session.source.endpoint)
              .font(.system(size: 10.5, weight: .medium, design: .monospaced))
              .lineLimit(1)
              .truncationMode(.middle)
          }
          .foregroundStyle(Theme.secondaryText)
          .frame(maxWidth: .infinity, alignment: .leading)
          Image(systemName: "arrow.right")
            .font(.system(size: 8.5, weight: .bold))
            .foregroundStyle(Theme.tertiaryText)
          HStack(spacing: 4) {
            Image(systemName: session.destination.transport.symbolName)
              .font(.system(size: 9, weight: .semibold))
            Text(session.destination.endpoint)
              .font(.system(size: 10.5, weight: .medium, design: .monospaced))
              .lineLimit(1)
              .truncationMode(.middle)
          }
          .foregroundStyle(Theme.secondaryText)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 14)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 10)
      .background(isSelected ? Color.white : Color.clear)
      .overlay(alignment: .leading) {
        Rectangle()
          .fill(isSelected ? Theme.accent : Color.clear)
          .frame(width: 3)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .contextMenu {
      Button("Edit\u{2026}") { onEdit() }
      Button(session.paused ? "Resume" : "Pause") { onTogglePause() }
      Divider()
      Button("Copy YAML") { Clipboard.copy(YAMLExport.forwarding(session: session)) }
      Button("Export YAML\u{2026}") {
        YAMLExportPanel.export(
          YAMLExport.forwarding(session: session),
          suggestedName: session.title
        )
      }
      Divider()
      Button("Terminate", role: .destructive) { onTerminate() }
    }
  }
}

// MARK: - Forwarding Detail

/// The detail pane for a single port forwarding session.
public struct ForwardingDetailView: View {
  @EnvironmentObject var store: AppStore
  var session: ForwardingSession

  public init(session: ForwardingSession) {
    self.session = session
  }

  private var style: StatusStyle { session.status.style }

  public var body: some View {
    ScrollableStack {
      VStack(alignment: .leading, spacing: 20) {
        VStack(alignment: .leading, spacing: 10) {
          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
              Text(session.title)
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(Theme.primaryText)
                .lineLimit(1)
                .truncationMode(.tail)
              if session.paused {
                StatusPill(
                  style: StatusStyle(
                    color: Theme.amber, label: "Paused", symbolName: "pause.fill"))
              } else {
                StatusPill(style: style)
              }
            }
            Text(session.identifier)
              .font(.system(size: 10.5, design: .monospaced))
              .foregroundStyle(Theme.tertiaryText)
          }
          HStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(spacing: 7) {
              if session.paused {
                PrimaryButton(
                  title: "Resume", symbolName: "play.fill",
                  action: { store.togglePause(session) })
              } else {
                SecondaryButton(
                  title: "Pause", symbolName: "pause.fill",
                  action: { store.togglePause(session) })
              }
              SecondaryButton(
                title: "Edit", symbolName: "slider.horizontal.3",
                action: { store.beginEditForward(session) })
              IconButton(symbolName: "square.and.arrow.up", help: "Export YAML") {
                YAMLExportPanel.export(
                  YAMLExport.forwarding(session: session),
                  suggestedName: session.title
                )
              }
              IconButton(
                symbolName: "xmark.bin", help: "Terminate this port forward", tint: Theme.red,
                action: { store.terminate(session) })
            }
          }
        }

        VStack(alignment: .leading, spacing: 9) {
          SectionHeader(
            title: "Route", symbolName: "point.topleft.down.to.point.bottomright.curvepath")
          Card {
            HStack(alignment: .center, spacing: 14) {
              ForwardEndpointCard(title: "Source", endpoint: session.source, accent: Theme.blue)
              VStack(spacing: 4) {
                Image(systemName: "arrow.right")
                  .font(.system(size: 13, weight: .bold))
                  .foregroundStyle(Theme.accent)
                Text("forwarded")
                  .font(.system(size: 9))
                  .foregroundStyle(Theme.tertiaryText)
              }
              ForwardEndpointCard(
                title: "Destination", endpoint: session.destination, accent: Theme.purple)
            }
          }
        }

        VStack(alignment: .leading, spacing: 9) {
          SectionHeader(title: "Traffic", symbolName: "chart.bar.fill")
          Card {
            VStack(spacing: 7) {
              KeyValueRow(key: "Open connections", value: Format.count(session.openConnections))
              KeyValueRow(key: "Total connections", value: Format.count(session.totalConnections))
              KeyValueRow(key: "Data sent", value: Format.bytes(session.totalOutboundData))
              KeyValueRow(key: "Data received", value: Format.bytes(session.totalInboundData))
              KeyValueRow(
                key: "Last error", value: session.lastError ?? "None",
                valueColor: session.lastError == nil ? Theme.primaryText : Theme.red)
            }
          }
        }

        VStack(alignment: .leading, spacing: 9) {
          SectionHeader(title: "Equivalent Command", symbolName: "terminal") {
            CopyButton(text: ForwardingDraft(session: session).commandPreview)
          }
          Text(ForwardingDraft(session: session).commandPreview)
            .font(.system(size: 10.5, design: .monospaced))
            .foregroundStyle(Theme.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
              RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.insetSurface)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color.black.opacity(0.07), lineWidth: 1)
            )
        }
      }
      .padding(22)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(Theme.detailBackground)
  }
}

/// One side of a forwarding route.
private struct ForwardEndpointCard: View {
  var title: String
  var endpoint: ForwardingEndpoint
  var accent: Color

  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 6) {
        Text(title.uppercased())
          .font(.system(size: 10, weight: .bold))
          .tracking(0.6)
          .foregroundStyle(accent)
        Spacer()
        Circle()
          .fill(endpoint.connected ? Theme.green : Theme.gray)
          .frame(width: 6, height: 6)
      }
      Text(endpoint.endpoint)
        .font(.system(size: 15, weight: .semibold, design: .monospaced))
        .foregroundStyle(Theme.primaryText)
      HStack(spacing: 5) {
        Image(systemName: endpoint.transport.symbolName)
          .font(.system(size: 10))
        Text(endpoint.host.map { "\(endpoint.user.map { "\($0)@" } ?? "")\($0)" } ?? "This Mac")
          .font(.system(size: 10.5))
          .lineLimit(1)
      }
      .foregroundStyle(Theme.secondaryText)
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.insetSurface))
  }
}
