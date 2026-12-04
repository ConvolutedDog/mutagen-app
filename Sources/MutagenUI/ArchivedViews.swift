import Combine
import MutagenCore
import SwiftUI

// MARK: - Archived List

/// The middle column of the archive: sessions that were terminated from the
/// app but can be recreated with a single click.
public struct ArchivedListView: View {
  @EnvironmentObject var store: AppStore

  public init() {}

  public var body: some View {
    VStack(spacing: 0) {
      listHeader
      Rectangle().fill(Theme.hairline).frame(height: 1)
      if store.archivedItemCount == 0 {
        EmptyStateView(
          symbolName: "trash",
          title: "The archive is empty",
          message:
            "Terminating a sync session or port forward from the app keeps its configuration here, so it can be restored later without typing the endpoints again."
        )
      } else {
        ScrollableStack(fadeColor: Theme.listBackground) {
          VStack(spacing: 0) {
            ForEach(store.archivedSessions) { session in
              ArchivedRow(
                title: session.name,
                subtitleLeft: session.alpha,
                subtitleRight: session.beta,
                kindSymbol: "arrow.triangle.2.circlepath",
                archivedAt: session.archivedAt,
                yaml: YAMLExport.sync(archived: session),
                isSelected: store.selectedArchivedID == session.identifier
              ) {
                store.selectedArchivedID = session.identifier
              }
              Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
                .padding(.leading, 14)
            }
            ForEach(store.archivedForwards) { session in
              ArchivedRow(
                title: session.name,
                subtitleLeft: session.source,
                subtitleRight: session.destination,
                kindSymbol: "network",
                archivedAt: session.archivedAt,
                yaml: YAMLExport.forwarding(archived: session),
                isSelected: store.selectedArchivedID == session.archiveEntryID
              ) {
                store.selectedArchivedID = session.archiveEntryID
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
    .onAppear {
      if store.selectedArchivedID == nil {
        store.selectedArchivedID =
          store.archivedSessions.first?.identifier
          ?? store.archivedForwards.first?.archiveEntryID
      }
    }
  }

  private var listHeader: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline, spacing: 7) {
        Text("Archived")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("\(store.archivedItemCount)")
          .font(.system(size: 10.5, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(Theme.tertiaryText)
          .padding(.horizontal, 5)
          .padding(.vertical, 1.5)
          .background(Capsule().fill(Theme.insetSurface))
        Spacer()
      }
      Text("Terminated syncs and port forwards that can be restored.")
        .font(.system(size: 10.5))
        .foregroundStyle(Theme.tertiaryText)
    }
    .padding(.horizontal, 14)
    .padding(.top, 12)
    .padding(.bottom, 10)
  }
}

/// A row in the archive list.
private struct ArchivedRow: View {
  var title: String
  var subtitleLeft: String
  var subtitleRight: String
  var kindSymbol: String
  var archivedAt: Date
  var yaml: String
  var isSelected: Bool
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 7) {
          Image(systemName: kindSymbol)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(Theme.tertiaryText)
          Text(title)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
            .lineLimit(1)
          Spacer(minLength: 4)
          Text(Format.relativeDate(archivedAt))
            .font(.system(size: 9.5))
            .foregroundStyle(Theme.tertiaryText)
        }

        HStack(spacing: 4) {
          ArchiveEndpointChip(url: subtitleLeft, side: "α", width: 118)
          Image(systemName: "arrow.right")
            .font(.system(size: 8.5, weight: .bold))
            .foregroundStyle(Theme.tertiaryText)
            .frame(width: 16)
          ArchiveEndpointChip(url: subtitleRight, side: "β", width: 118)
          Spacer(minLength: 0)
        }
        .padding(.leading, 21)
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
      Button("Copy YAML") { Clipboard.copy(yaml) }
      Button("Export YAML\u{2026}") {
        YAMLExportPanel.export(yaml, suggestedName: title)
      }
    }
  }
}

/// A compact chip that shows one side of an archived session.
private struct ArchiveEndpointChip: View {
  var url: String
  var side: String
  var width: CGFloat?

  private var label: String {
    if url.isEmpty { return "unknown" }
    if url.hasPrefix("docker://") {
      let rest = String(url.dropFirst("docker://".count))
      return String(rest.split(separator: "/").first ?? "docker")
    }
    if url.hasPrefix("/") {
      return (url as NSString).lastPathComponent
    }
    // user@host:path
    let withoutPath = url.split(separator: ":").first.map(String.init) ?? url
    return withoutPath.split(separator: "@").last.map(String.init) ?? withoutPath
  }

  var body: some View {
    sizedChip
      .background(RoundedRectangle(cornerRadius: 4.5, style: .continuous).fill(Theme.chipSurface))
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
      Text(side)
        .font(.system(size: 9, weight: .bold))
        .foregroundStyle(Theme.tertiaryText)
      Image(systemName: "link")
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

// MARK: - Archived Detail

/// The detail pane for an archived session.
public struct ArchivedDetailView: View {
  @EnvironmentObject var store: AppStore
  var session: ArchivedSession

  @StateObject private var actions = ArchiveActionsModel()

  public init(session: ArchivedSession) {
    self.session = session
  }

  public var body: some View {
    ScrollableStack {
      VStack(alignment: .leading, spacing: 17) {
        header
        recipeSection
        ignoreSection
      }
      .padding(20)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(Theme.detailBackground)
    .alert(
      "Delete “\(session.name)” permanently?",
      isPresented: $actions.isConfirmingDelete
    ) {
      Button("Cancel", role: .cancel) {}
      Button("Delete", role: .destructive) {
        store.deleteArchived(session)
      }
    } message: {
      Text(
        "The saved configuration will be removed. This cannot be undone — the session is not running and its recipe would be lost."
      )
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 8) {
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 8) {
            Image(systemName: "trash")
              .font(.system(size: 12))
              .foregroundStyle(Theme.tertiaryText)
            Text(session.name)
              .font(.system(size: 21, weight: .bold))
              .foregroundStyle(Theme.primaryText)
          }
          Text("Terminated on \(Format.absoluteDate(session.archivedAt)).")
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.tertiaryText)
        }
        Spacer(minLength: 8)
        HStack(spacing: 7) {
          PrimaryButton(title: "Restart", symbolName: "play.fill") {
            store.restore(session)
          }
          SecondaryButton(title: "Edit", symbolName: "slider.horizontal.3") {
            store.beginEdit(session)
          }
          SecondaryButton(title: "Export YAML", symbolName: "square.and.arrow.up") {
            YAMLExportPanel.export(
              YAMLExport.sync(archived: session),
              suggestedName: session.name
            )
          }
          SecondaryButton(title: "Delete", symbolName: "trash", tint: Theme.red) {
            actions.isConfirmingDelete = true
          }
        }
      }
    }
  }

  private var recipeSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Configuration", symbolName: "slider.horizontal.3")
      Card {
        VStack(alignment: .leading, spacing: 10) {
          KeyValueRow(key: "Alpha", value: session.alpha)
          KeyValueRow(key: "Beta", value: session.beta)
          KeyValueRow(key: "Mode", value: session.mode)
          KeyValueRow(key: "Archived", value: Format.absoluteDate(session.archivedAt))
        }
      }

      VStack(alignment: .leading, spacing: 7) {
        HStack {
          Text("EQUIVALENT COMMAND")
            .font(.system(size: 9.5, weight: .bold))
            .tracking(0.7)
            .foregroundStyle(Theme.tertiaryText)
          Spacer()
          CopyButton(text: session.restoreCommand)
        }
        Text(session.restoreCommand)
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
  }

  private var ignoreSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Ignored Paths", symbolName: "eye.slash")
      IgnorePathsCard(ignoreVCS: session.ignoreVCS, ignorePaths: session.ignorePaths)
    }
  }
}

/// Detail pane for an archived port forward.
public struct ArchivedForwardDetailView: View {
  @EnvironmentObject var store: AppStore
  var session: ArchivedForwardingSession

  @StateObject private var actions = ArchiveActionsModel()

  public init(session: ArchivedForwardingSession) {
    self.session = session
  }

  public var body: some View {
    ScrollableStack {
      VStack(alignment: .leading, spacing: 17) {
        header
        recipeSection
      }
      .padding(20)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(Theme.detailBackground)
    .alert(
      "Delete “\(session.name)” permanently?",
      isPresented: $actions.isConfirmingDelete
    ) {
      Button("Cancel", role: .cancel) {}
      Button("Delete", role: .destructive) {
        store.deleteArchivedForward(session)
      }
    } message: {
      Text(
        "The saved port-forward configuration will be removed. This cannot be undone."
      )
    }
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .top, spacing: 8) {
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 8) {
            Image(systemName: "network")
              .font(.system(size: 12))
              .foregroundStyle(Theme.tertiaryText)
            Text(session.name)
              .font(.system(size: 21, weight: .bold))
              .foregroundStyle(Theme.primaryText)
          }
          Text("Terminated on \(Format.absoluteDate(session.archivedAt)).")
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.tertiaryText)
        }
        Spacer(minLength: 8)
        HStack(spacing: 7) {
          PrimaryButton(title: "Restart", symbolName: "play.fill") {
            store.restoreForward(session)
          }
          SecondaryButton(title: "Export YAML", symbolName: "square.and.arrow.up") {
            YAMLExportPanel.export(
              YAMLExport.forwarding(archived: session),
              suggestedName: session.name
            )
          }
          SecondaryButton(title: "Delete", symbolName: "trash", tint: Theme.red) {
            actions.isConfirmingDelete = true
          }
        }
      }
    }
  }

  private var recipeSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Configuration", symbolName: "slider.horizontal.3")
      Card {
        VStack(alignment: .leading, spacing: 10) {
          KeyValueRow(key: "Source", value: session.source)
          KeyValueRow(key: "Destination", value: session.destination)
          KeyValueRow(key: "Archived", value: Format.absoluteDate(session.archivedAt))
        }
      }

      VStack(alignment: .leading, spacing: 7) {
        HStack {
          Text("EQUIVALENT COMMAND")
            .font(.system(size: 9.5, weight: .bold))
            .tracking(0.7)
            .foregroundStyle(Theme.tertiaryText)
          Spacer()
          CopyButton(text: session.restoreCommand)
        }
        Text(session.restoreCommand)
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
  }
}

/// Holds the confirmation state of the archive detail pane.
///
/// `@State` cannot be used in this project, so the small piece of view state
/// lives in an observable object instead.
final class ArchiveActionsModel: ObservableObject {
  @Published var isConfirmingDelete = false
}
