import SwiftUI

/// Botón «Mantén para entregar»: el relleno avanza mientras se presiona y soltar antes cancela.
struct HoldToDeliverButton: View {
  let busy: Bool
  let onConfirm: () -> Void  // VoiceOver y Switch Control: abre la confirmación
  let onComplete: () -> Void
  @State private var progress: CGFloat = 0
  @State private var haptics: Task<Void, Never>?

  var body: some View {
    Text("Mantén para entregar").fontWeight(.semibold).lineLimit(1)
      .foregroundStyle(busy ? AppTheme.disabledForeground : AppTheme.textPrimary)
      .frame(maxWidth: .infinity, minHeight: 50).padding(.horizontal, 16)
      .background(busy ? AppTheme.disabledBackground : AppTheme.surface)
      .background(alignment: .leading) {
        AppTheme.secondary.opacity(0.6).scaleEffect(x: progress, anchor: .leading)
      }
      .clipShape(RoundedRectangle(cornerRadius: 14))
      .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(AppTheme.divider) }
      .contentShape(RoundedRectangle(cornerRadius: 14))
      .onLongPressGesture(minimumDuration: AppMotion.holdSeconds, maximumDistance: 20) {
        guard !busy else { return }
        onComplete()
      } onPressingChanged: { pressing in
        haptics?.cancel()
        guard pressing, !busy else {
          withAnimation(AppMotion.press) { progress = 0 }
          return
        }
        withAnimation(.linear(duration: AppMotion.holdSeconds)) { progress = 1 }
        haptics = Task {
          let generator = UIImpactFeedbackGenerator(style: .rigid)
          for step in 1...5 {
            do { try await Task.sleep(for: .seconds(AppMotion.holdSeconds / 5)) } catch { return }
            generator.impactOccurred(intensity: 0.3 + 0.7 * CGFloat(step - 1) / 4)
          }
        }
      }
      .onDisappear { haptics?.cancel() }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Entregado")
      .accessibilityHint("Abre una confirmación para marcar como entregado")
      .accessibilityAddTraits(.isButton)
      .accessibilityAction(.default) { if !busy { onConfirm() } }
  }
}

/// Celebración al entregar: la foto se deshace en hojas que vuelan hasta la planta.
struct DeliveryMoment: View {
  let item: Material
  let count: Int  // entregas ya con esta incluida
  let onDone: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @State private var shown: Int
  @State private var dissolved = false
  @State private var leavesDone = false
  @State private var start = Date()
  @State private var photoRect = CGRect.zero
  @State private var plantRect = CGRect.zero

  private let leafCount = 40

  init(item: Material, count: Int, onDone: @escaping () -> Void) {
    self.item = item
    self.count = count
    self.onDone = onDone
    _shown = State(initialValue: max(0, count - 1))
  }

  /// Hoja i en el instante t: sale de un punto de la foto y llega al centro de la planta.
  private func leafState(_ i: Int, at t: Double) -> (CGPoint, Double, Double)? {
    let flight = AppMotion.leafFlight
    let delay = Double(i) / Double(leafCount) * flight * 0.4
    let p = (t - delay) / (flight * 0.6)
    guard p > 0 else { return nil }
    let k = min(1, p), eased = k * k * (3 - 2 * k)
    let a = Double(i) * 2.399  // reparto sin azar
    let u = (Double(i) * 0.618).truncatingRemainder(dividingBy: 1)
    let v = (Double(i) * 0.755 + 0.3).truncatingRemainder(dividingBy: 1)
    let from = CGPoint(x: photoRect.minX + photoRect.width * u, y: photoRect.minY + photoRect.height * v)
    let to = CGPoint(x: plantRect.midX, y: plantRect.midY)
    let bend = sin(a * 1.7) * 60 * (1 - eased)
    let x = from.x + (to.x - from.x) * eased + bend
    let y = from.y + (to.y - from.y) * eased - sin(.pi * eased) * 30
    return (CGPoint(x: x, y: y), a + eased * 4, k > 0.85 ? (1 - k) / 0.15 : 1)
  }

  private func track(_ rect: Binding<CGRect>) -> some View {
    GeometryReader { proxy in
      let frame = proxy.frame(in: .named("moment"))
      Color.clear.onAppear { rect.wrappedValue = frame }
        .onChange(of: frame) { _, new in rect.wrappedValue = new }
    }
  }

  var body: some View {
    GeometryReader { geo in
      ZStack {
        AppTheme.background
        ScrollView {
          VStack(spacing: 12) {
            MaterialPhoto(item: item).frame(width: 150, height: 150)
              .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
              .background(track($photoRect))
              // Se encoge mientras salen las hojas: la foto se deshace.
              .scaleEffect(dissolved ? 0.05 : 1)
              .opacity(dissolved ? 0 : 1).accessibilityHidden(true)
            PlantView(deliveries: shown).frame(width: 190).background(track($plantRect))
            Text("¡Entregado! Tu planta creció.").font(.title3.bold()).foregroundStyle(AppTheme.textPrimary)
              .multilineTextAlignment(.center)
            Button { onDone() } label: { Text("Listo").frame(maxWidth: .infinity) }
              .buttonStyle(ReusoPrimaryButtonStyle()).frame(maxWidth: 220)
          }.padding(16).frame(maxWidth: .infinity, minHeight: geo.size.height)
        }.scrollBounceBehavior(.basedOnSize)
        if !reduceMotion && !leavesDone && photoRect != .zero && plantRect != .zero {
          TimelineView(.animation) { timeline in
            Canvas { context, _ in
              let t = timeline.date.timeIntervalSince(start)
              for i in 0..<leafCount {
                guard let (point, angle, alpha) = leafState(i, at: t) else { continue }
                var leaf = context
                leaf.translateBy(x: point.x, y: point.y)
                leaf.rotate(by: .radians(angle))
                leaf.opacity = alpha
                leaf.fill(
                  Path(ellipseIn: CGRect(x: -8, y: -4, width: 16, height: 8)),
                  with: .color(AppTheme.leafColors[i % AppTheme.leafColors.count]))
              }
            }
          }.allowsHitTesting(false).accessibilityHidden(true)
        }
      }
    }.coordinateSpace(name: "moment")
    .sensoryFeedback(.success, trigger: start)
    .accessibilityAddTraits(.isModal)
    .task {
      start = Date()
      AccessibilityNotification.Announcement("¡Entregado! Tu planta creció.").post()
      let hold = AppMotion.celebrationHold
      if reduceMotion {
        shown = count
        withAnimation(AppMotion.transition) { dissolved = true }
      } else {
        withAnimation(.easeIn(duration: AppMotion.leafFlight * 0.6)) { dissolved = true }
        try? await Task.sleep(for: .seconds(AppMotion.leafFlight * 0.7))
        guard !Task.isCancelled else { return }
        shown = count
        try? await Task.sleep(for: .seconds(AppMotion.leafFlight * 0.3))
        leavesDone = true
      }
      try? await Task.sleep(for: hold - .seconds(reduceMotion ? 0 : AppMotion.leafFlight))
      guard !Task.isCancelled, !voiceOver else { return }
      onDone()
    }
  }
}
