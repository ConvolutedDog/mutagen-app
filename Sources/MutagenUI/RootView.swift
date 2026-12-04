import AppKit
import MutagenCore
import SwiftUI

/// The application's root three-column layout.
public struct RootView: View {
  @EnvironmentObject var store: AppStore
  @EnvironmentObject var updates: UpdateController
  @StateObject private var layout = ColumnLayoutModel()

  public init() {}

  public var body: some View {
    VStack(spacing: 0) {
      UpdateBanner()
      HStack(spacing: 0) {
        SidebarView()
          .frame(width: layout.sidebarWidth)
        ColumnResizeHandle(width: $layout.sidebarWidth, range: 196...320)

        listColumn
          .frame(width: layout.listWidth)
        ColumnResizeHandle(width: $layout.listWidth, range: 340...620)

        detail
          .frame(maxWidth: .infinity)
      }
    }
    .frame(minWidth: 960, minHeight: 640)
    .background(Theme.detailBackground)
    .overlay(alignment: .bottom) {
      if let toast = store.toast {
        ToastView(text: toast.text, isError: toast.isError)
          .padding(.bottom, 24)
          .transition(.opacity.combined(with: .move(edge: .bottom)))
      }
    }
    .animation(.easeInOut(duration: 0.18), value: store.toast)
    .onAppear {
      if store.isLive, !store.isPreviewData, !store.isMutagenMissing {
        updates.checkForUpdates(interactive: false)
      }
    }
  }

  private var setupDetail: some View {
    VStack {
      Spacer(minLength: 0)
      MutagenSetupCard {
        store.reload()
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.detailBackground)
  }

  @ViewBuilder
  private var listColumn: some View {
    switch store.section {
    case .sync:
      SessionListView()
    case .forwarding:
      ForwardingListView()
    case .projects:
      ProjectListView()
    case .archived:
      ArchivedListView()
    }
  }

  @ViewBuilder
  private var detail: some View {
    switch store.section {
    case .sync:
      if store.isMutagenMissing {
        setupDetail
      } else if let session = store.selectedSyncSession {
        SessionDetailView(session: session)
      } else {
        EmptyStateView(
          symbolName: "arrow.triangle.2.circlepath",
          title: "No session selected",
          message:
            "Choose a synchronization session from the list to inspect its endpoints, activity and conflicts."
        )
        .background(Theme.detailBackground)
      }
    case .forwarding:
      if store.isMutagenMissing {
        setupDetail
      } else if let session = store.selectedForwardingSession {
        ForwardingDetailView(session: session)
      } else {
        EmptyStateView(
          symbolName: "network",
          title: "No forward selected",
          message: "Choose a port forward to inspect its route and traffic statistics."
        )
        .background(Theme.detailBackground)
      }
    case .projects:
      if store.isMutagenMissing {
        setupDetail
      } else if let project = store.selectedProject {
        ProjectDetailView(project: project)
      } else {
        EmptyStateView(
          symbolName: "square.stack.3d.up",
          title: "No project selected",
          message: "Choose a project to inspect the sessions it declares."
        )
        .background(Theme.detailBackground)
      }
    case .archived:
      if let session = store.selectedArchivedSession {
        ArchivedDetailView(session: session)
      } else if let forward = store.selectedArchivedForward {
        ArchivedForwardDetailView(session: forward)
      } else {
        EmptyStateView(
          symbolName: "trash",
          title: "Nothing archived",
          message:
            "Sessions and port forwards terminated from the app are kept here, ready to be restored with a single click."
        )
        .background(Theme.detailBackground)
      }
    }
  }
}

// MARK: - Column Layout

/// Persists the user's column widths across launches.
final class ColumnLayoutModel: ObservableObject {
  private static let sidebarKey = "mutagen.layout.sidebarWidth"
  private static let listKey = "mutagen.layout.listWidth"

  @Published var sidebarWidth: CGFloat {
    didSet { UserDefaults.standard.set(Double(sidebarWidth), forKey: Self.sidebarKey) }
  }
  @Published var listWidth: CGFloat {
    didSet { UserDefaults.standard.set(Double(listWidth), forKey: Self.listKey) }
  }

  init() {
    let defaults = UserDefaults.standard
    let storedSidebar = CGFloat(defaults.double(forKey: Self.sidebarKey))
    let storedList = CGFloat(defaults.double(forKey: Self.listKey))
    sidebarWidth = min(max(storedSidebar == 0 ? 232 : storedSidebar, 196), 320)
    listWidth = min(max(storedList == 0 ? 408 : storedList, 340), 620)
  }
}

/// A draggable divider between two columns.
private struct ColumnResizeHandle: View {
  @Binding var width: CGFloat
  let range: ClosedRange<CGFloat>
  @StateObject private var drag = ColumnDragModel()

  var body: some View {
    ZStack {
      Rectangle()
        .fill(Theme.hairline)
        .frame(width: 1)
      Rectangle()
        .fill(Color.clear)
        .frame(width: 9)
        .contentShape(Rectangle())
        .onHover { inside in
          if inside {
            NSCursor.resizeLeftRight.set()
          } else {
            NSCursor.arrow.set()
          }
        }
        .gesture(
          DragGesture(minimumDistance: 1)
            .onChanged { value in
              if drag.startWidth == nil { drag.startWidth = width }
              let start = drag.startWidth ?? width
              width = min(max(start + value.translation.width, range.lowerBound), range.upperBound)
            }
            .onEnded { _ in drag.startWidth = nil }
        )
    }
    .frame(width: 9)
    .zIndex(1)
  }
}

final class ColumnDragModel: ObservableObject {
  var startWidth: CGFloat?
}
