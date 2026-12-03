import MutagenCore
import SwiftUI

/// A vertical activity log describing what a session has been doing.
public struct ActivityTimeline: View {
  var events: [SyncEvent]

  public init(events: [SyncEvent]) {
    self.events = events
  }

  public var body: some View {
    Card(padding: 0) {
      VStack(spacing: 0) {
        ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
          TimelineRow(event: event, isLast: index == events.count - 1)
        }
      }
    }
  }
}

/// A single entry in an `ActivityTimeline`.
private struct TimelineRow: View {
  var event: SyncEvent
  var isLast: Bool

  private var tint: Color {
    switch event.kind {
    case .error: return Theme.red
    case .conflict: return Theme.yellow
    case .problem: return Theme.orange
    case .stage: return Theme.blue
    case .transition: return Theme.purple
    case .cycle: return Theme.green
    case .scan: return Theme.secondaryText
    case .info: return Theme.tertiaryText
    }
  }

  var body: some View {
    HStack(alignment: .top, spacing: 11) {
      ZStack {
        Circle()
          .fill(tint.opacity(0.13))
          .frame(width: 21, height: 21)
        Image(systemName: event.kind.symbolName)
          .font(.system(size: 9.5, weight: .bold))
          .foregroundStyle(tint)
      }
      .frame(width: 21, height: 21)

      VStack(alignment: .leading, spacing: 2) {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text(event.message)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 8)
          Text(Format.clockTime(event.timestamp))
            .font(.system(size: 10, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(Theme.tertiaryText)
        }
        if let detail = event.detail, !detail.isEmpty {
          Text(detail)
            .font(.system(size: 10.5))
            .foregroundStyle(Theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(.bottom, isLast ? 0 : 11)
    }
    .padding(.horizontal, 14)
    .padding(.top, 11)
    .padding(.bottom, isLast ? 13 : 0)
    .background(alignment: .topLeading) {
      if !isLast {
        Rectangle()
          .fill(Theme.hairline)
          .frame(width: 1.5)
          .padding(.top, 22)
          .padding(.bottom, -30)
          .offset(x: 9.75)
      }
    }
  }
}
