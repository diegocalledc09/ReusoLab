import SwiftUI

/// Duraciones e intensidades compartidas; los colores siguen en AppTheme.
enum AppMotion {
  static let scanSeconds: TimeInterval = 0.9
  static let scan = Animation.easeInOut(duration: scanSeconds)
  static let lift = Animation.spring(response: 0.5, dampingFraction: 0.7)
  static let parallax = Animation.interactiveSpring(response: 0.3, dampingFraction: 0.8)
  static let parallaxDistance: CGFloat = 8
  static let holdSeconds: TimeInterval = 1.2
  static let leafFlight: TimeInterval = 1.6
  static let plantGrow = Animation.spring(response: 0.9, dampingFraction: 0.7)
  static let celebrationHold = Duration.seconds(3.2)
  static let stickerLift: CGFloat = 18
  static let press = Animation.easeOut(duration: 0.12)
  static let transition = Animation.easeInOut(duration: 0.24)
  static let selection = Animation.spring(response: 0.34, dampingFraction: 0.82)
  static let error = Animation.linear(duration: 0.34)
  static let bar = Animation.spring(response: 0.28, dampingFraction: 0.9)
  static let filter = Animation.easeInOut(duration: 0.2)
  static let imageFadeSeconds: TimeInterval = 0.18
  static let imageFade = Animation.easeOut(duration: imageFadeSeconds)
  static let raisedStickerScale: CGFloat = 1.06
  static let stickerDrop: CGFloat = 46
  static let stickerTilt = Angle.degrees(-6)
  static let pressedScale: CGFloat = 0.96
  static let shakeDistance: CGFloat = 6
  static let successHold = Duration.seconds(1.4)
  static let bannerHold = Duration.seconds(6)
  /// Intervalo para buscar mensajes nuevos con la app abierta.
  static let chatPoll = Duration.seconds(20)
  // Splash de arranque.
  static let splashDrawSeconds: TimeInterval = 0.65
  static let splashDraw = Animation.linear(duration: splashDrawSeconds)
  static let splashStemStart = Duration.seconds(splashDrawSeconds * 0.6)
  static let splashStem = Animation.easeOut(duration: 0.45)
  static let splashLeavesStart = Duration.milliseconds(620)
  static let splashLeaf = Animation.spring(response: 0.45, dampingFraction: 0.55)
  static let splashLeafStagger = Duration.milliseconds(140)
  static let splashTotal = Duration.seconds(2)
  static let splashReducedHold = Duration.milliseconds(600)
  static let splashExitSeconds: TimeInterval = 0.65
  static let splashExit = Animation.easeInOut(duration: splashExitSeconds)
  static let splashFade = Animation.easeOut(duration: 0.25)
  static let splashExitScale: CGFloat = 3
  static let splashSway = Animation.easeInOut(duration: 1.1)
  static let splashSwayAngle = Angle.degrees(5)
}

private struct ErrorShake: GeometryEffect {
  var progress: CGFloat
  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }
  func effectValue(size: CGSize) -> ProjectionTransform {
    ProjectionTransform(CGAffineTransform(
      translationX: AppMotion.shakeDistance * sin(progress * .pi * 6), y: 0))
  }
}

private struct ErrorFeedback: ViewModifier {
  let trigger: Int
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: CGFloat = 0
  func body(content: Content) -> some View {
    content
      .modifier(ErrorShake(progress: reduceMotion ? 0 : progress))
      .onChange(of: trigger) { _, _ in
        guard !reduceMotion else { return }
        withAnimation(AppMotion.error) { progress += 1 }
      }
  }
}

struct ReusoPressButtonStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed && !reduceMotion ? AppMotion.pressedScale : 1)
      .opacity(configuration.isPressed ? AppTheme.pressedOpacity : 1)
      .animation(reduceMotion ? nil : AppMotion.press, value: configuration.isPressed)
  }
}

extension View {
  func reusoErrorFeedback(trigger: Int) -> some View {
    modifier(ErrorFeedback(trigger: trigger))
  }
}

final class ReusoBarState: ObservableObject {
  @Published var hiddenByScroll = false
  @Published private(set) var pushed: Set<UUID> = []

  fileprivate func enter(_ token: UUID) { pushed.insert(token) }
  fileprivate func leave(_ token: UUID) { pushed.remove(token) }
}

private struct PushedBarVisibility: ViewModifier {
  @EnvironmentObject private var bar: ReusoBarState
  @State private var token = UUID()

  func body(content: Content) -> some View {
    content
      .onAppear { bar.enter(token) }
      .onDisappear { bar.leave(token) }
  }
}

@available(iOS 18.0, *)
private struct ScrollBarVisibility: ViewModifier {
  @EnvironmentObject private var bar: ReusoBarState
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @State private var anchor: CGFloat?
  @State private var scrolling = false
  @State private var visible = false

  func body(content: Content) -> some View {
    content
      .onAppear { visible = true }
      .onDisappear {
        visible = false
        scrolling = false
        anchor = nil
      }
      .onScrollPhaseChange { _, phase in
        scrolling = phase == .interacting || phase == .decelerating
        if !scrolling { anchor = nil }
      }
      .onScrollGeometryChange(for: CGFloat.self) { geometry in
        let insets = geometry.contentInsets
        // containerSize ya excluye los insets: sumarlos sobrestima el final y el rebote lo muestra.
        let end = max(0, geometry.contentSize.height - geometry.containerSize.height)
        return min(end, max(0, geometry.contentOffset.y + insets.top))
      } action: { previous, current in
        guard visible, !voiceOver, bar.pushed.isEmpty else { return }
        if current == 0 {
          anchor = nil
          if bar.hiddenByScroll { bar.hiddenByScroll = false }
          return
        }
        guard scrolling else { return }
        // Acumula movimientos lentos desde el último cambio de dirección.
        let origin = anchor ?? previous
        if bar.hiddenByScroll {
          anchor = max(origin, current)
          if origin - current >= 12 {
            bar.hiddenByScroll = false
            anchor = current
          }
        } else {
          anchor = min(origin, current)
          if current - origin >= 12 {
            bar.hiddenByScroll = true
            anchor = current
          }
        }
      }
  }
}

extension View {
  @ViewBuilder func reusoHidesBarOnScroll() -> some View {
    if #available(iOS 18.0, *) { modifier(ScrollBarVisibility()) } else { self }
  }

  func reusoHidesBar() -> some View { modifier(PushedBarVisibility()) }

  func reusoZoomSource(id: UUID, in namespace: Namespace.ID) -> some View {
    modifier(ReusoZoom(id: id, namespace: namespace, source: true))
  }

  func reusoZoomDestination(id: UUID, in namespace: Namespace.ID) -> some View {
    modifier(ReusoZoom(id: id, namespace: namespace, source: false))
  }
}

private struct ReusoZoom: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let id: UUID
  let namespace: Namespace.ID
  let source: Bool

  @ViewBuilder func body(content: Content) -> some View {
    if #available(iOS 18.0, *), !reduceMotion {
      if source {
        content.matchedTransitionSource(id: id, in: namespace)
      } else {
        content.navigationTransition(.zoom(sourceID: id, in: namespace))
      }
    } else { content }
  }
}
