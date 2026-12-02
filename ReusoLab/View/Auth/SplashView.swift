import SwiftUI
import UIKit

/// Pantalla de arranque en frío: el primer frame es el verde liso del launch screen.
/// Cuando termina la animación y `restoring` es false, el verde se cierra hacia el centro.
struct SplashView: View {
  let restoring: Bool
  let onFinish: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var drawn: CGFloat = 0
  @State private var stem: CGFloat = 0
  @State private var leftLeaf: CGFloat = 0
  @State private var rightLeaf: CGFloat = 0
  @State private var showName = false
  @State private var animationDone = false
  @State private var leaving = false

  private var waiting: Bool { animationDone && restoring }

  var body: some View {
    GeometryReader { proxy in
      let diagonal = hypot(proxy.size.width, proxy.size.height)
      ZStack {
        AppTheme.primary
          .mask {
            // El círculo inicial cubre las esquinas; al cerrarse revela lo de abajo.
            Circle().frame(width: leaving && !reduceMotion ? 0 : diagonal, height: leaving && !reduceMotion ? 0 : diagonal)
          }
        VStack(spacing: 20) {
          logo
            .frame(width: 140, height: 140)
            .scaleEffect(leaving && !reduceMotion ? AppMotion.splashExitScale : 1)
          VStack(spacing: 6) {
            Text("ReusoLab").font(.largeTitle.bold())
            Text("Recuperando sesión…").font(.subheadline)
              .opacity(waiting ? 1 : 0)
          }
          .foregroundStyle(AppTheme.onPrimary)
          .opacity(showName ? 1 : 0)
        }
        .opacity(leaving ? 0 : 1)
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .ignoresSafeArea()
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(waiting ? "Recuperando sesión…" : "ReusoLab")
    .accessibilityAddTraits(.updatesFrequently)
    .opacity(reduceMotion && leaving ? 0 : 1)
    .task { try? await play() }
    .onChange(of: animationDone && !restoring) { _, ready in
      if ready { finish() }
    }
    .onChange(of: waiting) { _, isWaiting in
      guard isWaiting else { return }
      AccessibilityNotification.Announcement("Recuperando sesión").post()
    }
  }

  @ViewBuilder private var logo: some View {
    if waiting && !reduceMotion {
      PhaseAnimator([false, true]) { tilted in
        ReusoLogo(sway: tilted ? AppMotion.splashSwayAngle : .zero)
      } animation: { _ in AppMotion.splashSway }
    } else {
      ReusoLogo(progress: drawn, stemProgress: stem, leftLeaf: leftLeaf, rightLeaf: rightLeaf)
    }
  }

  private func play() async throws {
    if reduceMotion {
      drawn = 1; stem = 1; leftLeaf = 1; rightLeaf = 1; showName = true
      try await Task.sleep(for: AppMotion.splashReducedHold)
    } else {
      let started = ContinuousClock.now
      withAnimation(AppMotion.splashDraw) { drawn = 1 }
      try await Task.sleep(until: started + AppMotion.splashStemStart)
      withAnimation(AppMotion.splashStem) { stem = 1 }
      try await Task.sleep(until: started + AppMotion.splashLeavesStart)
      UIImpactFeedbackGenerator(style: .soft).impactOccurred()
      withAnimation(AppMotion.splashLeaf) { leftLeaf = 1 }
      try await Task.sleep(for: AppMotion.splashLeafStagger)
      withAnimation(AppMotion.splashLeaf) { rightLeaf = 1 }
      withAnimation(AppMotion.splashFade) { showName = true }
      try await Task.sleep(until: started + AppMotion.splashTotal)
    }
    guard !Task.isCancelled else { return }
    animationDone = true
  }

  private func finish() {
    guard !leaving else { return }
    withAnimation(reduceMotion ? AppMotion.splashFade : AppMotion.splashExit) {
      leaving = true
    } completion: {
      onFinish()
    }
  }
}
