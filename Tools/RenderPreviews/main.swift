import AppKit
import MutagenCore
import MutagenUI
import SwiftUI

// MARK: - Window Chrome

/// A mock macOS title bar so previews read as real application windows.
struct WindowChrome<Content: View>: View {
  var title: String
  var content: Content

  init(title: String, @ViewBuilder content: () -> Content) {
    self.title = title
    self.content = content()
  }

  var body: some View {
    VStack(spacing: 0) {
      ZStack {
        HStack {
          HStack(spacing: 8) {
            Circle().fill(Color(red: 1.00, green: 0.37, blue: 0.34)).frame(width: 12, height: 12)
            Circle().fill(Color(red: 1.00, green: 0.74, blue: 0.20)).frame(width: 12, height: 12)
            Circle().fill(Color(red: 0.16, green: 0.79, blue: 0.26)).frame(width: 12, height: 12)
          }
          .padding(.leading, 13)
          Spacer()
        }
        Text(title)
          .font(.system(size: 12.5, weight: .semibold))
          .foregroundStyle(Color(red: 0.30, green: 0.31, blue: 0.34))
        Spacer()
        HStack { Spacer() }
          .frame(width: 60)
      }
      .frame(height: 38)
      .background(Color(red: 0.86, green: 0.86, blue: 0.87))
      .overlay(alignment: .bottom) {
        Rectangle().fill(Color.black.opacity(0.10)).frame(height: 1)
      }

      content
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .stroke(Color.black.opacity(0.18), lineWidth: 1)
    )
    .shadow(color: Color.black.opacity(0.22), radius: 18, y: 6)
  }
}

// MARK: - Rendering

@MainActor
func render<V: View>(_ view: V, size: CGSize, name: String, into directory: String) {
  let renderer = ImageRenderer(
    content:
      view
      .frame(width: size.width, height: size.height)
      .environment(\.colorScheme, .light)
      .environment(\.isStaticRender, true)
  )
  renderer.scale = 2
  guard let image = renderer.nsImage,
    let tiff = image.tiffRepresentation,
    let rep = NSBitmapImageRep(data: tiff),
    let png = rep.representation(using: .png, properties: [:])
  else {
    print("FAILED: \(name)")
    return
  }
  let url = URL(fileURLWithPath: directory).appendingPathComponent("\(name).png")
  do {
    try png.write(to: url)
    print("wrote \(url.path) — \(png.count / 1024) KB")
  } catch {
    print("write error for \(name): \(error)")
  }
}

// MARK: - Entry Point

@MainActor
func run(outputDirectory: String) {
  // 1. Main window — sync sessions
  let store = AppStore.preview()
  store.selectedSyncID = "8f3a2c91d7e64b0fa5c3"
  render(
    WindowChrome(title: "Mutagen") {
      RootView().environmentObject(store).environmentObject(UpdateController())
    },
    size: CGSize(width: 1280, height: 900),
    name: "01-sync-sessions",
    into: outputDirectory
  )

  // 2. Main window — a session with staging progress and conflicts
  let busy = AppStore.preview()
  busy.selectedSyncID = "c41e7b60aa9241d38f02"
  render(
    WindowChrome(title: "Mutagen") {
      RootView().environmentObject(busy).environmentObject(UpdateController())
    },
    size: CGSize(width: 1280, height: 900),
    name: "02-staging-progress",
    into: outputDirectory
  )

  // 3. Main window — a halted session
  let halted = AppStore.preview()
  halted.selectedSyncID = "f0b8327d5e91a4b3c672"
  render(
    WindowChrome(title: "Mutagen") {
      RootView().environmentObject(halted).environmentObject(UpdateController())
    },
    size: CGSize(width: 1280, height: 900),
    name: "03-halted-session",
    into: outputDirectory
  )

  // 4. Port forwards
  let forwardStore = AppStore.preview()
  forwardStore.section = .forwarding
  forwardStore.selectedForwardID = "3a9c6d80f1b24e57a9c3"
  render(
    WindowChrome(title: "Mutagen") {
      RootView().environmentObject(forwardStore).environmentObject(UpdateController())
    },
    size: CGSize(width: 1280, height: 900),
    name: "04-port-forwards",
    into: outputDirectory
  )

  // 6. Projects
  let projectStore = AppStore.preview()
  projectStore.section = .projects
  render(
    WindowChrome(title: "Mutagen") {
      RootView().environmentObject(projectStore).environmentObject(UpdateController())
    },
    size: CGSize(width: 1280, height: 900),
    name: "06-projects",
    into: outputDirectory
  )

  // 7. Archived sessions (the recycle bin)
  let archivedStore = AppStore.preview()
  archivedStore.section = .archived
  archivedStore.selectedArchivedID = Fixtures.archivedSessions.first?.identifier
  render(
    WindowChrome(title: "Mutagen") {
      RootView().environmentObject(archivedStore).environmentObject(UpdateController())
    },
    size: CGSize(width: 1280, height: 900),
    name: "07-archived-sessions",
    into: outputDirectory
  )

  // 21. Software update sheet
  let previewRelease = UpdateRelease(
    version: AppVersion("0.2.0")!,
    tagName: "v0.2.0",
    title: "Mutagen 0.2.0",
    notes: """
      ## What's new

      - In-app update checking
      - Verified release downloads
      - Improved project discovery
      """,
    pageURL: URL(string: "https://github.com/ConvolutedDog/mutagen-app/releases")!,
    zipURL: URL(string: "https://example.com/MutagenApp-0.2.0.zip")!,
    zipName: "MutagenApp-0.2.0.zip",
    checksumURL: URL(string: "https://example.com/MutagenApp-0.2.0.zip.sha256")!,
    checksumName: "MutagenApp-0.2.0.zip.sha256"
  )
  let updateController = UpdateController(
    currentVersion: "0.0.1",
    initialState: .available(previewRelease)
  )
  render(
    WindowChrome(title: "Software Update") {
      UpdateSheet().environmentObject(updateController)
    },
    size: CGSize(width: 560, height: 478),
    name: "23-update-sheet",
    into: outputDirectory
  )

  // 22. Update banner in the main window
  let bannerStore = AppStore.preview()
  let bannerController = UpdateController(
    currentVersion: "0.0.1",
    initialState: .available(previewRelease)
  )
  render(
    WindowChrome(title: "Mutagen") {
      RootView().environmentObject(bannerStore).environmentObject(bannerController)
    },
    size: CGSize(width: 1280, height: 900),
    name: "24-update-banner",
    into: outputDirectory
  )

  // 8. Rename sheet
  let renameStore = AppStore.preview()
  let renameTarget = Fixtures.syncSessions.first!
  render(
    WindowChrome(title: "Rename Session") {
      RenameSessionSheet(session: renameTarget).environmentObject(renameStore)
    },
    size: CGSize(width: 420, height: 356),
    name: "08-rename-session",
    into: outputDirectory
  )

  // 5. New session sheet
  let sheetStore = AppStore.preview()
  sheetStore.draft.name = "website-assets"
  sheetStore.draft.alphaPath = "/Users/example/Sites/aurora"
  sheetStore.draft.betaUser = "deploy"
  sheetStore.draft.betaHost = "prod-01.acme.dev"
  sheetStore.draft.betaPath = "/srv/www/aurora"
  sheetStore.draft.ignore = "node_modules, *.log"
  sheetStore.draft.ignoreVCS = true
  render(
    WindowChrome(title: "New Sync Session") {
      NewSessionView().environmentObject(sheetStore)
    },
    size: CGSize(
      width: NewSessionView.panelSize.width, height: NewSessionView.panelSize.height + 38),
    name: "05-new-session",
    into: outputDirectory
  )

  // 9. Folder browser (SSH target)
  render(
    WindowChrome(title: "Choose Folder") {
      FileBrowserPanel(
        model: FileBrowserModel.preview(),
        onCancel: {},
        onChoose: { _ in }
      )
    },
    size: CGSize(
      width: NewSessionView.panelSize.width, height: NewSessionView.panelSize.height + 38),
    name: "09-file-browser",
    into: outputDirectory
  )

  // 10. Edit an existing session
  let editStore = AppStore.preview()
  let editTarget = Fixtures.syncSessions.first!
  editStore.draft = SessionDraft(session: editTarget)
  render(
    WindowChrome(title: "Edit Sync Session") {
      NewSessionView(mode: .edit(editTarget)).environmentObject(editStore)
    },
    size: CGSize(
      width: NewSessionView.panelSize.width, height: NewSessionView.panelSize.height + 38),
    name: "10-edit-session",
    into: outputDirectory
  )

  // 15. Advanced sync options
  let advancedStore = AppStore.preview()
  var advancedDraft = SessionDraft(session: Fixtures.syncSessions[0])
  advancedDraft.advanced.paused = true
  advancedDraft.advanced.hash = "xxh128"
  advancedDraft.advanced.scanMode = "accelerated"
  advancedDraft.advanced.compression = "zstandard"
  advancedDraft.advanced.watchPollingInterval = "10"
  advancedStore.draft = advancedDraft
  advancedStore.showAdvancedOptions = true
  render(
    WindowChrome(title: "Advanced Sync Options") {
      NewSessionView().environmentObject(advancedStore)
    },
    size: CGSize(
      width: NewSessionView.panelSize.width, height: NewSessionView.panelSize.height + 38),
    name: "15-advanced-sync",
    into: outputDirectory
  )

  // 16. New port forward
  let newForwardStore = AppStore.preview()
  newForwardStore.forwardingDraft.name = "postgres-proxy"
  newForwardStore.forwardingDraft.source = ForwardingEndpointDraft(
    transport: .local, address: "localhost:5432")
  newForwardStore.forwardingDraft.destination = ForwardingEndpointDraft(
    transport: .ssh, address: "localhost:5432", user: "deploy", host: "prod-01.acme.dev",
    port: "22")
  newForwardStore.forwardingDraft.labelsText = "project=aurora"
  render(
    WindowChrome(title: "New Port Forward") {
      NewForwardingView().environmentObject(newForwardStore)
    },
    size: CGSize(
      width: NewForwardingView.panelSize.width,
      height: NewForwardingView.panelSize.height + 38),
    name: "16-new-forward",
    into: outputDirectory
  )

  // 21b. Port-forward creation failure feedback
  let forwardErrorStore = AppStore.preview()
  forwardErrorStore.forwardingDraft.source = ForwardingEndpointDraft(
    transport: .local, address: "localhost:8090")
  forwardErrorStore.forwardingDraft.destination = ForwardingEndpointDraft(
    transport: .ssh, address: "localhost:8090", user: "deploy",
    host: "example.com", port: "22")
  forwardErrorStore.sheetOperationError =
    "The mutagen command-line tool did not respond within 25 seconds."
  render(
    WindowChrome(title: "New Port Forward") {
      NewForwardingView().environmentObject(forwardErrorStore)
    },
    size: CGSize(
      width: NewForwardingView.panelSize.width,
      height: NewForwardingView.panelSize.height + 38),
    name: "25-forward-error",
    into: outputDirectory
  )

  // 17. New project
  let newProjectStore = AppStore.preview()
  newProjectStore.projectDraft.directory = "/Users/example/Projects/aurora"
  newProjectStore.projectDraft.alphaURL = "/Users/example/Projects/aurora"
  newProjectStore.projectDraft.betaURL = "deploy@prod-01.acme.dev:/srv/aurora"
  newProjectStore.projectDraft.ignore = "node_modules, *.log"
  newProjectStore.projectDraft.includeForward = true
  newProjectStore.projectDraft.forwardSource = "tcp:localhost:5432"
  newProjectStore.projectDraft.forwardDestination = "deploy@prod-01.acme.dev:tcp:localhost:5432"
  render(
    WindowChrome(title: "New Project") {
      NewProjectView().environmentObject(newProjectStore)
    },
    size: CGSize(
      width: NewProjectView.panelSize.width, height: NewProjectView.panelSize.height + 38),
    name: "17-new-project",
    into: outputDirectory
  )

  // 18. Project YAML editor
  let yamlProject = AppStore.sampleProjects().first!
  render(
    WindowChrome(title: "Edit Project") {
      ProjectYAMLSheet(project: yamlProject).environmentObject(AppStore.preview())
    },
    size: CGSize(width: 760, height: 658),
    name: "18-project-yaml",
    into: outputDirectory
  )
}

let outputDirectory =
  CommandLine.arguments.count > 1
  ? CommandLine.arguments[1]
  : FileManager.default.currentDirectoryPath

MainActor.assumeIsolated {
  run(outputDirectory: outputDirectory)
}
