import SwiftUI

// MARK: - Static Render Mode

/// `ImageRenderer` cannot rasterise `ScrollView` content, so preview renders
/// need a non-scrolling equivalent. `isStaticRender` flips every scroll
/// container in the app over to a static, clipped stack.
private struct StaticRenderKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  public var isStaticRender: Bool {
    get { self[StaticRenderKey.self] }
    set { self[StaticRenderKey.self] = newValue }
  }
}

// MARK: - Scrollable Stack

/// A vertically scrolling stack that degrades to a static, clipped stack when
/// `isStaticRender` is enabled.
///
/// The static variant pins itself to the height it is offered with a
/// `GeometryReader`. Without that, an over-tall pane reports its *ideal* height
/// to the surrounding `HStack`, which then centres it and lets it bleed over
/// the window's title bar.
public struct ScrollableStack<Content: View>: View {
  @Environment(\.isStaticRender) private var isStaticRender
  private let content: Content
  private let fadeColor: Color

  public init(
    fadeColor: Color = Theme.detailBackground,
    @ViewBuilder content: () -> Content
  ) {
    self.fadeColor = fadeColor
    self.content = content()
  }

  public var body: some View {
    if isStaticRender {
      GeometryReader { proxy in
        VStack(spacing: 0) {
          content
        }
        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        .clipped()
        .overlay(alignment: .bottom) {
          // Scroll affordance: the clipped edge fades into the pane's
          // own background so a truncated pane reads as "more below"
          // instead of as a broken layout.
          LinearGradient(
            colors: [fadeColor.opacity(0), fadeColor],
            startPoint: .top,
            endPoint: .bottom
          )
          .frame(height: 18)
          .allowsHitTesting(false)
        }
      }
    } else {
      ScrollView {
        content
      }
    }
  }
}
