import AppKit
import MutagenCore
import SwiftUI

/// The middle column when the Projects section is active.
public struct ProjectListView: View {
  @EnvironmentObject var store: AppStore

  public init() {}

  public var body: some View {
    VStack(spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: 7) {
        Text("Projects")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("\(store.projects.count)")
          .font(.system(size: 10.5, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(Theme.tertiaryText)
          .padding(.horizontal, 5)
          .padding(.vertical, 1.5)
          .background(Capsule().fill(Theme.insetSurface))
        Spacer()
        IconButton(symbolName: "plus", help: "Add project") {
          store.beginCreateProject()
        }
      }
      .padding(.horizontal, 14)
      .padding(.top, 12)
      .padding(.bottom, 10)

      Rectangle().fill(Theme.hairline).frame(height: 1)

      if store.projects.isEmpty {
        EmptyStateView(
          symbolName: "square.stack.3d.up",
          title: "No projects yet",
          message:
            "Create a project to orchestrate synchronization and forwarding sessions with a mutagen.yml file.",
          actionTitle: "New Project",
          actionSymbol: "plus"
        ) {
          store.beginCreateProject()
        }
      } else {
        ScrollableStack(fadeColor: Theme.listBackground) {
          VStack(spacing: 0) {
            ForEach(store.projects) { project in
              ProjectRow(
                project: project,
                isSelected: store.selectedProjectID == project.id
              ) {
                store.selectedProjectID = project.id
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

/// A row in the project list.
private struct ProjectRow: View {
  var project: MutagenProject
  var isSelected: Bool
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 5) {
        HStack(spacing: 7) {
          Image(systemName: "square.stack.3d.up.fill")
            .font(.system(size: 11))
            .foregroundStyle(Theme.accent)
          Text(project.name)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
          Spacer()
          if project.isRunning {
            StatusDot(color: Theme.green, isBusy: false, size: 6)
          }
        }
        Text(project.path)
          .font(.system(size: 10.5, design: .monospaced))
          .foregroundStyle(Theme.tertiaryText)
          .lineLimit(1)
          .truncationMode(.middle)
          .padding(.leading, 18)
        HStack(spacing: 8) {
          Label(
            Format.plural(project.syncCount, "sync"),
            systemImage: "arrow.triangle.2.circlepath")
          if project.forwardCount > 0 {
            Label(
              Format.plural(project.forwardCount, "forward"),
              systemImage: "network")
          }
          Spacer(minLength: 0)
          Text(project.isRunning ? "Running" : "Stopped")
            .font(.system(size: 10))
            .foregroundStyle(project.isRunning ? Theme.green : Theme.tertiaryText)
        }
        .font(.system(size: 10))
        .foregroundStyle(Theme.tertiaryText)
        .padding(.leading, 18)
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
  }
}

/// The detail pane for a project.
public struct ProjectDetailView: View {
  @EnvironmentObject var store: AppStore
  var project: MutagenProject

  public init(project: MutagenProject) {
    self.project = project
  }

  public var body: some View {
    ScrollableStack {
      VStack(alignment: .leading, spacing: 20) {
        HStack(alignment: .top, spacing: 10) {
          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
              Text(project.name)
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(Theme.primaryText)
                .lineLimit(1)
                .truncationMode(.tail)
              StatusPill(
                style: StatusStyle(
                  color: project.isRunning ? Theme.green : Theme.tertiaryText,
                  label: project.isRunning ? "Running" : "Stopped",
                  symbolName: project.isRunning ? "checkmark.circle.fill" : "pause.circle.fill"))
            }
            Text(project.path)
              .font(.system(size: 11, design: .monospaced))
              .foregroundStyle(Theme.tertiaryText)
          }
          Spacer(minLength: 8)
          HStack(spacing: 7) {
            PrimaryButton(
              title: project.isRunning ? "Restart" : "Start",
              symbolName: project.isRunning ? "arrow.clockwise" : "play.fill",
              tint: project.isRunning ? Theme.accent : Theme.green
            ) {
              if project.isRunning {
                store.restartProject(project)
              } else {
                store.startProject(project)
              }
            }
            if project.isRunning {
              SecondaryButton(
                title: "Terminate", symbolName: "xmark.bin", tint: Theme.red
              ) {
                store.terminateProject(project)
              }
            }
            if project.configurationPath == nil {
              SecondaryButton(title: "Locate YAML", symbolName: "folder") {
                if let path = FolderPicker.chooseProjectYAML(
                  title: "Choose the project YAML used with mutagen project start -f")
                {
                  store.attachProjectConfiguration(project, configurationPath: path)
                }
              }
            } else {
              SecondaryButton(title: "Edit YAML", symbolName: "doc.text") {
                store.beginEditProject(project)
              }
            }
            projectMenu
          }
        }

        VStack(alignment: .leading, spacing: 9) {
          SectionHeader(title: "Contents", symbolName: "square.stack.3d.up")
          Card {
            VStack(spacing: 7) {
              KeyValueRow(key: "Sync sessions", value: "\(project.syncCount)")
              KeyValueRow(key: "Port forwards", value: "\(project.forwardCount)")
              KeyValueRow(
                key: "Last run",
                value: project.lastRun.isEmpty ? "—" : Format.relativeTime(project.lastRun))
              KeyValueRow(
                key: "Configuration",
                value: project.configurationPath ?? "—",
                monospaced: true)
              if let identifier = project.identifier {
                KeyValueRow(key: "Project ID", value: identifier, monospaced: true)
              }
            }
          }
        }

        VStack(alignment: .leading, spacing: 9) {
          SectionHeader(title: "YAML Preview", symbolName: "curlybraces")
          Text(yamlPreview)
            .font(.system(size: 10.5, design: .monospaced))
            .foregroundStyle(Theme.primaryText)
            .lineLimit(14)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
              RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.insetSurface)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.black.opacity(0.07), lineWidth: 1)
            )
        }

        VStack(alignment: .leading, spacing: 9) {
          SectionHeader(title: "Equivalent Command", symbolName: "terminal") {
            CopyButton(text: projectCommand)
          }
          Text(projectCommand)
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

        HStack(spacing: 7) {
          Image(systemName: "info.circle")
            .font(.system(size: 11))
          Text(
            "Projects are an experimental Mutagen feature. Editing the YAML file directly is fully supported."
          )
          .font(.system(size: 11))
          .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.secondaryText)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accentSoft))
      }
      .padding(22)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(Theme.detailBackground)
  }

  /// The contents of the project's `mutagen.yml` file.
  private var yamlPreview: String {
    if let text = project.configurationText, !text.isEmpty {
      return text
    }
    return "# No configuration file was found for this project."
  }

  private var projectMenu: some View {
    Menu {
      Toggle(
        "Ignore global configuration on start",
        isOn: $store.projectStartNoGlobalConfiguration)
      Divider()
      Button("Pause") { store.pauseProject(project) }
      Button("Resume") { store.resumeProject(project) }
      Button("Flush") { store.flushProject(project) }
      Button("Reset") { store.resetProject(project) }
      Divider()
      Button("Copy YAML") { Clipboard.copy(YAMLExport.project(project)) }
      Button("Export YAML\u{2026}") {
        YAMLExportPanel.export(
          YAMLExport.project(project),
          suggestedName: project.name
        )
      }
      Divider()
      Button("Open Folder") {
        NSWorkspace.shared.open(URL(fileURLWithPath: project.path))
      }
      Divider()
      Button("Remove from App", role: .destructive) {
        store.removeProject(project)
      }
    } label: {
      Image(systemName: "ellipsis.circle")
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(Theme.secondaryText)
        .frame(width: 24, height: 22)
        .background(
          RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(Color.black.opacity(0.05))
        )
    }
    .menuStyle(.borderlessButton)
    .fixedSize()
    .help("More project actions")
  }

  private var projectCommand: String {
    guard let path = project.configurationPath else {
      return "mutagen project list"
    }
    return "mutagen project start --project-file \(ShellCommand.quote(path))"
  }
}
