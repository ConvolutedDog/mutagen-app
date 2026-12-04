import MutagenCore
import SwiftUI

/// The sheet that creates a new Mutagen project.
public struct NewProjectView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss

  @FocusState private var isFolderFocused: Bool

  public static let panelSize = CGSize(width: 720, height: 720)

  public init() {}

  public var body: some View {
    VStack(spacing: 0) {
      header
      Rectangle().fill(Theme.hairline).frame(height: 1)

      ScrollableStack {
        VStack(alignment: .leading, spacing: 16) {
          projectSection
          syncSection
          forwardSection
          behaviorSection
          yamlPreview
        }
        .padding(20)
      }

      Rectangle().fill(Theme.hairline).frame(height: 1)
      footer
    }
    .frame(width: Self.panelSize.width, height: Self.panelSize.height)
    .background(Theme.detailBackground)
    .alert("Duplicate project", isPresented: duplicateAlertBinding) {
      Button("OK", role: .cancel) { store.duplicateWarning = nil }
    } message: {
      Text(store.duplicateWarning ?? "")
    }
    .onAppear {
      WindowActivation.activate()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
        isFolderFocused = true
      }
    }
  }

  private var existingConfiguration: Bool {
    let path = store.projectDraft.configurationPath
    return !path.isEmpty && FileManager.default.fileExists(atPath: path)
  }

  // MARK: Header

  private var header: some View {
    HStack(alignment: .top, spacing: 11) {
      ZStack {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(
            LinearGradient(
              colors: [Theme.accent, Color(red: 0.42, green: 0.30, blue: 0.95)],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
          .frame(width: 30, height: 30)
        Image(systemName: "square.stack.3d.up")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(.white)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text("New Project")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("Create a mutagen.yml and optionally start its sessions.")
          .font(.system(size: 11.5))
          .foregroundStyle(Theme.secondaryText)
      }
      Spacer()
    }
    .padding(.horizontal, 20)
    .padding(.top, 16)
    .padding(.bottom, 14)
  }

  // MARK: Project

  private var projectSection: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text("PROJECT")
        .font(.system(size: 9.5, weight: .bold))
        .tracking(0.7)
        .foregroundStyle(Theme.tertiaryText)

      Card(padding: 12) {
        VStack(alignment: .leading, spacing: 10) {
          VStack(alignment: .leading, spacing: 4) {
            Text("FOLDER")
              .font(.system(size: 8.5, weight: .bold))
              .tracking(0.5)
              .foregroundStyle(Theme.tertiaryText)
            HStack(spacing: 7) {
              TextField("~/Projects/aurora", text: $store.projectDraft.directory)
                .textFieldStyle(.plain)
                .font(.system(size: 11, design: .monospaced))
                .focused($isFolderFocused)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                  RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.insetSurface)
                )
                .overlay(
                  RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Color.black.opacity(0.09), lineWidth: 1)
                )
              SecondaryButton(title: "Choose…", symbolName: "folder") {
                chooseProjectFolder()
              }
            }
            HStack(spacing: 6) {
              Text("PROJECT NAME")
                .font(.system(size: 8.5, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(Theme.tertiaryText)
              Text(store.projectDraft.displayName)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(Theme.primaryText)
              Text("(taken from the folder name)")
                .font(.system(size: 9.5))
                .foregroundStyle(Theme.tertiaryText)
              Spacer()
            }
          }

          if existingConfiguration {
            InlineBanner(
              kind: .warning,
              title: "A mutagen.yml already exists here",
              message: "Add the existing project, or enable replace below to overwrite the file.",
              actionTitle: "Add Existing"
            ) {
              store.addProjectDirectory(store.projectDraft.expandedDirectory)
              dismiss()
            }
          }

          HStack(spacing: 18) {
            Toggle("Create the folder if needed", isOn: $store.projectDraft.createDirectory)
              .toggleStyle(.switch)
              .font(.system(size: 11.5))
              .tint(Theme.accent)
            if existingConfiguration {
              Toggle("Replace existing mutagen.yml", isOn: $store.projectDraft.overwriteExisting)
                .toggleStyle(.switch)
                .font(.system(size: 11.5))
                .tint(Theme.red)
            }
            Spacer(minLength: 0)
          }
        }
      }
    }
  }

  // MARK: Sync

  private var syncSection: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text("INITIAL SYNC")
        .font(.system(size: 9.5, weight: .bold))
        .tracking(0.7)
        .foregroundStyle(Theme.tertiaryText)

      Card(padding: 12) {
        VStack(alignment: .leading, spacing: 10) {
          Toggle("Include a synchronization session", isOn: $store.projectDraft.includeSync)
            .toggleStyle(.switch)
            .font(.system(size: 11.5))
            .tint(Theme.accent)

          if store.projectDraft.includeSync {
            pathField(
              "ALPHA URL", "~/Projects/aurora", $store.projectDraft.alphaURL,
              browse: true)
            pathField(
              "BETA URL", "deploy@example.com:/srv/aurora", $store.projectDraft.betaURL,
              browse: true)

            HStack(alignment: .top, spacing: 14) {
              VStack(alignment: .leading, spacing: 4) {
                Text("MODE")
                  .font(.system(size: 8.5, weight: .bold))
                  .tracking(0.5)
                  .foregroundStyle(Theme.tertiaryText)
                Picker("Mode", selection: $store.projectDraft.mode) {
                  ForEach(SyncMode.allCases, id: \.self) { mode in
                    Text(mode.displayName).tag(mode)
                  }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
              }

              VStack(alignment: .leading, spacing: 4) {
                Text("IGNORE PATTERNS")
                  .font(.system(size: 8.5, weight: .bold))
                  .tracking(0.5)
                  .foregroundStyle(Theme.tertiaryText)
                TextField("node_modules, *.log", text: $store.projectDraft.ignore)
                  .textFieldStyle(.plain)
                  .font(.system(size: 11, design: .monospaced))
                  .padding(.horizontal, 8)
                  .padding(.vertical, 6)
                  .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.insetSurface)
                  )
                  .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                      .stroke(Color.black.opacity(0.09), lineWidth: 1)
                  )
              }
            }

            Toggle("Ignore version control directories", isOn: $store.projectDraft.ignoreVCS)
              .toggleStyle(.switch)
              .font(.system(size: 11.5))
              .tint(Theme.accent)
          }
        }
      }
    }
  }

  // MARK: Forward

  private var forwardSection: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text("INITIAL PORT FORWARD")
        .font(.system(size: 9.5, weight: .bold))
        .tracking(0.7)
        .foregroundStyle(Theme.tertiaryText)

      Card(padding: 12) {
        VStack(alignment: .leading, spacing: 10) {
          Toggle("Include a port-forwarding session", isOn: $store.projectDraft.includeForward)
            .toggleStyle(.switch)
            .font(.system(size: 11.5))
            .tint(Theme.accent)

          if store.projectDraft.includeForward {
            pathField(
              "SOURCE", "tcp:localhost:8080", $store.projectDraft.forwardSource, browse: false)
            pathField(
              "DESTINATION", "deploy@example.com:tcp:localhost:80",
              $store.projectDraft.forwardDestination, browse: false)
          }
        }
      }
    }
  }

  // MARK: Behavior

  private var behaviorSection: some View {
    Card(padding: 12) {
      VStack(alignment: .leading, spacing: 9) {
        Toggle("Start the project after creating it", isOn: $store.projectDraft.startAfterCreate)
          .toggleStyle(.switch)
          .font(.system(size: 11.5))
          .tint(Theme.accent)
        Toggle(
          "Ignore the global Mutagen configuration when starting",
          isOn: $store.projectDraft.noGlobalConfiguration
        )
        .toggleStyle(.switch)
        .font(.system(size: 11.5))
        .tint(Theme.accent)
      }
    }
  }

  // MARK: YAML

  private var yamlPreview: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack {
        Text("MUTAGEN.YML PREVIEW")
          .font(.system(size: 9.5, weight: .bold))
          .tracking(0.7)
          .foregroundStyle(Theme.tertiaryText)
        Spacer()
        CopyButton(text: store.projectDraft.yaml)
      }
      Text(store.projectDraft.yaml)
        .font(.system(size: 10, design: .monospaced))
        .foregroundStyle(Theme.primaryText)
        .lineLimit(18)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.insetSurface))
        .overlay(
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .stroke(Color.black.opacity(0.07), lineWidth: 1)
        )
    }
  }

  // MARK: Footer

  private var footer: some View {
    HStack(spacing: 9) {
      if !store.projectDraft.isValid {
        Label(
          "Choose a folder and fill in the required fields",
          systemImage: "exclamationmark.circle"
        )
        .font(.system(size: 11))
        .foregroundStyle(Theme.tertiaryText)
      }
      Spacer()
      SecondaryButton(title: "Cancel", action: { dismiss() })
      PrimaryButton(
        title: "Create Project",
        symbolName: "plus",
        tint: store.projectDraft.isValid ? Theme.accent : Theme.gray
      ) {
        guard store.projectDraft.isValid else {
          store.notify("Choose a folder and fill in the required fields.", isError: true)
          return
        }
        if let message = store.projectDuplicateMessage(for: store.projectDraft) {
          store.duplicateWarning = message
          return
        }
        if store.createProject(from: store.projectDraft) {
          dismiss()
        }
      }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 13)
  }

  // MARK: Helpers

  private var duplicateAlertBinding: Binding<Bool> {
    Binding(
      get: { store.duplicateWarning != nil },
      set: { if !$0 { store.duplicateWarning = nil } }
    )
  }

  private func pathField(
    _ title: String, _ placeholder: String, _ path: Binding<String>, browse: Bool
  ) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.system(size: 8.5, weight: .bold))
        .tracking(0.5)
        .foregroundStyle(Theme.tertiaryText)
      HStack(spacing: 7) {
        TextField(placeholder, text: path)
          .textFieldStyle(.plain)
          .font(.system(size: 11, design: .monospaced))
          .padding(.horizontal, 8)
          .padding(.vertical, 6)
          .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.insetSurface)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
              .stroke(Color.black.opacity(0.09), lineWidth: 1)
          )
        if browse {
          SecondaryButton(title: "Browse…", symbolName: "folder") {
            if let selected = FolderPicker.choose(
              title: "Choose a folder", initialPath: path.wrappedValue)
            {
              path.wrappedValue = selected
            }
          }
        }
      }
    }
  }

  private func chooseProjectFolder() {
    guard
      let selected = FolderPicker.choose(
        title: "Choose a project folder", initialPath: store.projectDraft.directory)
    else { return }
    store.projectDraft.directory = selected
    if store.projectDraft.alphaURL.trimmingCharacters(in: .whitespaces).isEmpty {
      store.projectDraft.alphaURL = selected
    }
  }
}
