import Combine
import MutagenCore
import SwiftUI

// MARK: - Side

/// Which endpoint editor a folder choice belongs to.
public enum FileSide: String, Sendable {
  case alpha
  case beta

  public var title: String {
    switch self {
    case .alpha: return "Alpha"
    case .beta: return "Beta"
    }
  }
}

// MARK: - Model

/// Drives the folder browser panel.
///
/// Listing a remote folder blocks, so every load runs off the main actor and
/// publishes its result back here.
public final class FileBrowserModel: ObservableObject {
  @Published public var isOpen = false
  @Published public var side: FileSide = .alpha
  @Published public var target: FileSystemTarget = .local
  @Published public var targetName = "This Mac"
  @Published public var path = ""
  @Published public var entries: [FileSystemEntry] = []
  @Published public var shortcuts: [FileSystemShortcut] = []
  @Published public var isLoading = false
  @Published public var errorMessage: String?
  @Published public var isCreatingFolder = false
  @Published public var newFolderName = ""

  private var browser: FileSystemBrowser?

  public init() {}

  /// Opens the browser for one side of the sheet.
  public func open(
    side: FileSide,
    target: FileSystemTarget,
    targetName: String,
    initialPath: String
  ) {
    self.side = side
    self.target = target
    self.targetName = targetName
    let browser = FileSystemBrowser(target: target)
    self.browser = browser
    self.shortcuts = browser.shortcuts
    self.entries = []
    self.errorMessage = nil
    self.isCreatingFolder = false
    self.newFolderName = ""
    self.path = initialPath
    self.isOpen = true
    load(path: initialPath)
  }

  /// Closes the browser without changing anything.
  public func close() {
    isOpen = false
    isLoading = false
  }

  /// Reloads the folder currently shown.
  public func reload() {
    load(path: path)
  }

  /// Loads a folder. An empty path asks the target for its home directory.
  public func load(path newPath: String) {
    guard let browser else { return }
    let requested = newPath.trimmingCharacters(in: .whitespacesAndNewlines)
    isLoading = true
    errorMessage = nil
    Task { @MainActor [weak self] in
      let result: Result<(String, [FileSystemEntry]), Error> = await Task.detached(
        priority: .userInitiated
      ) {
        Result {
          let resolved = requested.isEmpty ? try browser.homeDirectory() : requested
          let listing = try browser.list(resolved)
          return (resolved, listing)
        }
      }.value
      guard let self else { return }
      self.isLoading = false
      switch result {
      case .success(let (resolved, listing)):
        self.path = resolved
        self.entries = listing
      case .failure(let error):
        self.errorMessage =
          (error as? LocalizedError)?.errorDescription
          ?? error.localizedDescription
      }
    }
  }

  /// Navigates into a directory entry.
  public func openFolder(_ entry: FileSystemEntry) {
    guard entry.isDirectory else { return }
    isCreatingFolder = false
    load(path: FileSystemBrowser.joining(path, entry.name))
  }

  /// Navigates to a sidebar shortcut.
  public func navigate(to shortcut: FileSystemShortcut) {
    isCreatingFolder = false
    load(path: shortcut.path)
  }

  /// Navigates to the parent folder.
  public func goUp() {
    let parent = FileSystemBrowser.parentPath(of: path)
    guard parent != path else { return }
    isCreatingFolder = false
    load(path: parent)
  }

  /// Creates the folder named in `newFolderName` and opens it.
  public func createFolder() {
    guard let browser else { return }
    let name = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty else { return }
    let parent = path
    isLoading = true
    errorMessage = nil
    Task { @MainActor [weak self] in
      let result: Result<String, Error> = await Task.detached(priority: .userInitiated) {
        Result { try browser.createDirectory(in: parent, named: name) }
      }.value
      guard let self else { return }
      self.isLoading = false
      switch result {
      case .success(let created):
        self.isCreatingFolder = false
        self.newFolderName = ""
        self.load(path: created)
      case .failure(let error):
        self.errorMessage =
          (error as? LocalizedError)?.errorDescription
          ?? error.localizedDescription
      }
    }
  }

  // MARK: Preview

  /// A filled-in model used by the preview renderer.
  public static func preview() -> FileBrowserModel {
    let target = FileSystemTarget.ssh(user: "deploy", host: "prod-01.acme.dev", port: 22)
    let model = FileBrowserModel()
    model.isOpen = true
    model.side = .beta
    model.target = target
    model.targetName = target.displayName
    model.path = "/srv/www/aurora"
    model.shortcuts = FileSystemBrowser(target: target).shortcuts
    model.entries = [
      FileSystemEntry(name: "assets", isDirectory: true),
      FileSystemEntry(name: "dist", isDirectory: true),
      FileSystemEntry(name: "src", isDirectory: true),
      FileSystemEntry(name: "index.html", isDirectory: false),
      FileSystemEntry(name: "package.json", isDirectory: false),
      FileSystemEntry(name: "README.md", isDirectory: false),
    ]
    return model
  }
}

// MARK: - Panel

/// A full-width folder browser shown inside the session sheet.
public struct FileBrowserPanel: View {
  @ObservedObject var model: FileBrowserModel
  var onCancel: () -> Void
  var onChoose: (String) -> Void

  @FocusState private var focusedField: Field?

  private enum Field: Hashable {
    case path
    case newFolder
  }

  public init(
    model: FileBrowserModel,
    onCancel: @escaping () -> Void,
    onChoose: @escaping (String) -> Void
  ) {
    self.model = model
    self.onCancel = onCancel
    self.onChoose = onChoose
  }

  public var body: some View {
    VStack(spacing: 0) {
      header
      Rectangle().fill(Theme.hairline).frame(height: 1)
      HStack(spacing: 0) {
        sidebar
        Rectangle().fill(Theme.hairline).frame(width: 1)
        VStack(spacing: 0) {
          toolbar
          Rectangle().fill(Theme.hairline).frame(height: 1)
          if let error = model.errorMessage {
            InlineBanner(kind: .error, title: "Cannot open this folder", message: error)
              .padding(.horizontal, 12)
              .padding(.top, 10)
          }
          if model.isCreatingFolder { newFolderBar }
          listing
          Rectangle().fill(Theme.hairline).frame(height: 1)
          footer
        }
      }
    }
    .background(Theme.detailBackground)
    .onAppear {
      WindowActivation.activate()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
        focusedField = .path
      }
    }
  }

  // MARK: Header

  private var header: some View {
    HStack(alignment: .center, spacing: 11) {
      ZStack {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(
            LinearGradient(
              colors: [Theme.blue, Theme.accent],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
          .frame(width: 30, height: 30)
        Image(systemName: "folder")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(.white)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(model.side == .alpha ? "Choose the Alpha Folder" : "Choose the Beta Folder")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("\(model.side.title) · \(model.targetName)")
          .font(.system(size: 11.5))
          .foregroundStyle(Theme.secondaryText)
      }
      Spacer()
      Button(action: onCancel) {
        Image(systemName: "xmark")
          .font(.system(size: 10, weight: .semibold))
          .foregroundStyle(Theme.secondaryText)
          .frame(width: 24, height: 22)
          .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
              .fill(Color.black.opacity(0.05))
          )
      }
      .buttonStyle(.plain)
      .help("Close the browser")
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 14)
  }

  // MARK: Sidebar

  private var sidebar: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("LOCATIONS")
        .font(.system(size: 9, weight: .bold))
        .tracking(0.6)
        .foregroundStyle(Theme.tertiaryText)
        .padding(.horizontal, 12)
        .padding(.top, 14)
        .padding(.bottom, 4)
      ForEach(model.shortcuts) { shortcut in
        Button {
          model.navigate(to: shortcut)
        } label: {
          HStack(spacing: 7) {
            Image(systemName: shortcut.symbolName)
              .font(.system(size: 10.5, weight: .medium))
              .frame(width: 14)
            Text(shortcut.title)
              .font(.system(size: 11.5))
            Spacer(minLength: 0)
          }
          .foregroundStyle(Theme.secondaryText)
          .padding(.horizontal, 10)
          .padding(.vertical, 5)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
              .fill(Color.clear)
          )
        }
        .buttonStyle(.plain)
      }
      Spacer()
      VStack(alignment: .leading, spacing: 3) {
        Image(systemName: model.target.isRemote ? "network" : "laptopcomputer")
          .font(.system(size: 11))
        Text(model.target.displayName)
          .font(.system(size: 10))
          .lineLimit(2)
          .truncationMode(.middle)
      }
      .foregroundStyle(Theme.tertiaryText)
      .padding(12)
    }
    .frame(width: 150)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.listBackground)
  }

  // MARK: Toolbar

  private var toolbar: some View {
    HStack(spacing: 6) {
      toolbarButton("chevron.up", help: "Parent folder") { model.goUp() }
      toolbarButton("arrow.clockwise", help: "Reload") { model.reload() }
      HStack(spacing: 4) {
        Image(systemName: "folder")
          .font(.system(size: 9.5))
          .foregroundStyle(Theme.tertiaryText)
        TextField("Path", text: $model.path)
          .textFieldStyle(.plain)
          .font(.system(size: 11, design: .monospaced))
          .foregroundStyle(Theme.primaryText)
          .focused($focusedField, equals: .path)
          .onSubmit { model.load(path: model.path) }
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

      SecondaryButton(title: "New Folder", symbolName: "folder.badge.plus") {
        model.isCreatingFolder.toggle()
        if model.isCreatingFolder {
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            focusedField = .newFolder
          }
        }
      }
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
  }

  private func toolbarButton(
    _ symbol: String, help: String, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Image(systemName: symbol)
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(Theme.secondaryText)
        .frame(width: 24, height: 24)
        .background(
          RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(Color.black.opacity(0.05))
        )
    }
    .buttonStyle(.plain)
    .help(help)
  }

  // MARK: New Folder

  private var newFolderBar: some View {
    HStack(spacing: 7) {
      Image(systemName: "folder.badge.plus")
        .font(.system(size: 10.5))
        .foregroundStyle(Theme.accent)
      TextField("New folder name", text: $model.newFolderName)
        .textFieldStyle(.plain)
        .font(.system(size: 11.5))
        .focused($focusedField, equals: .newFolder)
        .onSubmit { model.createFolder() }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(
          RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(Color.white)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 5, style: .continuous)
            .stroke(Color.black.opacity(0.12), lineWidth: 1)
        )
      PrimaryButton(title: "Create", symbolName: "plus") { model.createFolder() }
      SecondaryButton(title: "Cancel") {
        model.isCreatingFolder = false
        model.newFolderName = ""
      }
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
    .background(Theme.accentSoft)
  }

  // MARK: Listing

  private var listing: some View {
    ScrollableStack(fadeColor: Theme.detailBackground) {
      VStack(spacing: 0) {
        if model.isLoading && model.entries.isEmpty {
          HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text(
              model.target.isRemote ? "Connecting and reading the folder…" : "Reading the folder…"
            )
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.secondaryText)
            Spacer()
          }
          .padding(16)
        } else if model.entries.isEmpty {
          Text("This folder is empty.")
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.tertiaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        ForEach(model.entries) { entry in
          entryRow(entry)
          Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
            .padding(.leading, 30)
        }
      }
    }
  }

  @ViewBuilder
  private func entryRow(_ entry: FileSystemEntry) -> some View {
    let label = HStack(spacing: 7) {
      Image(systemName: entry.isDirectory ? "folder.fill" : "doc")
        .font(.system(size: 11.5))
        .foregroundStyle(entry.isDirectory ? Theme.accent : Theme.tertiaryText)
        .frame(width: 16)
      Text(entry.name)
        .font(.system(size: 11.5, weight: entry.isDirectory ? .medium : .regular))
        .foregroundStyle(entry.isDirectory ? Theme.primaryText : Theme.secondaryText)
        .lineLimit(1)
        .truncationMode(.middle)
      if entry.isSymbolicLink {
        Image(systemName: "link")
          .font(.system(size: 8.5))
          .foregroundStyle(Theme.tertiaryText)
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 6)
    .contentShape(Rectangle())

    if entry.isDirectory {
      Button {
        model.openFolder(entry)
      } label: {
        label
      }
      .buttonStyle(.plain)
    } else {
      label
    }
  }

  // MARK: Footer

  private var footer: some View {
    HStack(spacing: 9) {
      Image(systemName: "folder")
        .font(.system(size: 10))
        .foregroundStyle(Theme.tertiaryText)
      Text(model.path)
        .font(.system(size: 10.5, design: .monospaced))
        .foregroundStyle(Theme.secondaryText)
        .lineLimit(1)
        .truncationMode(.middle)
      Spacer(minLength: 8)
      SecondaryButton(title: "Cancel", action: onCancel)
      PrimaryButton(title: "Use This Folder", symbolName: "checkmark") {
        onChoose(model.path)
      }
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 11)
  }
}
