import SwiftUI
import UIKit

struct RootView: View {
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  @Environment(\.scenePhase) private var scenePhase
  @State private var selected = 0
  @State private var keyboardVisible = false
  @StateObject private var bar = ReusoBarState()
  @State private var barHeight: CGFloat = 0
  @Namespace private var tabSelection
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  private let outerRadius: CGFloat = 30
  private let barPadding: CGFloat = 7
  private var innerRadius: CGFloat { outerRadius - barPadding }
  private var reservesBarSpace: Bool { !keyboardVisible && bar.pushed.isEmpty }
  private var hiddenByScroll: Bool { !voiceOver && bar.hiddenByScroll }
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  private let tabs = [
    ("Busco", "magnifyingglass", "magnifyingglass.circle.fill"), ("Tengo", "shippingbox", "shippingbox.fill"),
    ("Guardados", "bookmark", "bookmark.fill"), ("Mensajes", "bubble.left.and.bubble.right", "bubble.left.and.bubble.right.fill"),
    ("Perfil", "person.crop.circle", "person.crop.circle.fill"),
  ]
  var body: some View {
    TabView(selection: $selected) {
      tabRoot { ExploreView() }.tag(0).toolbar(.hidden, for: .tabBar)
      tabRoot { OwnView() }.tag(1).toolbar(.hidden, for: .tabBar)
      tabRoot { SavedView() }.tag(2).toolbar(.hidden, for: .tabBar)
      tabRoot { ChatsView() }.tag(3).toolbar(.hidden, for: .tabBar)
      tabRoot { ProfileView() }.tag(4).toolbar(.hidden, for: .tabBar)
    }
    .overlay(alignment: .bottom) {
      if reservesBarSpace {
        floatingBar
          .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)
          .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
          .offset(y: hiddenByScroll && !reduceMotion ? barHeight : 0)
          .opacity(hiddenByScroll ? 0 : 1)
          .allowsHitTesting(!hiddenByScroll)
          .accessibilityHidden(hiddenByScroll)
          .animation(reduceMotion ? nil : AppMotion.bar, value: hiddenByScroll)
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
      keyboardVisible = true
    }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
      keyboardVisible = false
    }
    .overlay(alignment: .top) { bannerView }
    .animation(reduceMotion ? nil : AppMotion.bar, value: viewModel.banner)
    .sensoryFeedback(.impact(weight: .light), trigger: viewModel.banner?.id) { _, new in new != nil }
    // Solo con la app abierta: se cancela al pasar a segundo plano y se reanuda al volver.
    .task(id: scenePhase) {
      guard scenePhase == .active else { return }
      while !Task.isCancelled {
        await viewModel.loadConversations(quiet: true)
        try? await Task.sleep(for: AppMotion.chatPoll)
      }
    }
    .task(id: viewModel.banner?.id) {
      guard let banner = viewModel.banner else { return }
      AccessibilityNotification.Announcement(banner.text).post()
      guard !voiceOver else { return }
      try? await Task.sleep(for: AppMotion.bannerHold)
      if !Task.isCancelled { viewModel.dismissBanner() }
    }
    .onChange(of: viewModel.pendingChatID) { _, id in
      if id != nil { selected = 3 }
    }
    .environmentObject(bar)
    .onChange(of: selected) { _, _ in bar.hiddenByScroll = false }
    .onChange(of: voiceOver) { _, enabled in
      if enabled { bar.hiddenByScroll = false }
    }
    .sensoryFeedback(.selection, trigger: selected)
    .reusoScreen()
  }

  @ViewBuilder private var bannerView: some View {
    if let banner = viewModel.banner {
      HStack(spacing: 0) {
        Button {
          viewModel.openFromBanner()
          selected = 3
        } label: {
          HStack(spacing: 10) {
            Image(systemName: "bubble.left.and.bubble.right.fill").foregroundStyle(AppTheme.primary)
            Text(banner.text).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
              .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(.leading, 14).frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityHint("Abre Mensajes")
        Button { viewModel.dismissBanner() } label: {
          Image(systemName: "xmark").font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textSecondary)
            .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel("Cerrar aviso")
      }
      .padding(.vertical, 2)
      .background(RoundedRectangle(cornerRadius: 18).fill(AppTheme.surface))
      .overlay { RoundedRectangle(cornerRadius: 18).stroke(AppTheme.floatingBorder, lineWidth: 1) }
      .shadow(color: AppTheme.floatingShadow, radius: 14, x: 0, y: 5)
      .frame(maxWidth: 560).padding(.horizontal, 16).padding(.top, 8)
      .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
      .accessibilityElement(children: .contain)
    }
  }

  private func tabRoot<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    NavigationStack {
      content().safeAreaPadding(.bottom, reservesBarSpace ? barHeight : 0)
    }
  }

  private var floatingBar: some View {
    HStack(spacing: 2) {
      ForEach(tabs.indices, id: \.self) { index in
        Button {
          bar.hiddenByScroll = false
          guard selected != index else { return }
          withAnimation(reduceMotion ? nil : AppMotion.selection) { selected = index }
        } label: {
          VStack(spacing: 5) {
            Image(systemName: selected == index ? tabs[index].2 : tabs[index].1).font(.title3)
              .scaleEffect(selected == index && !reduceMotion ? 1.08 : 1)
              .overlay(alignment: .topTrailing) {
                if index == 3, viewModel.unreadCount > 0 {
                  Text(viewModel.unreadCount > 9 ? "9+" : "\(viewModel.unreadCount)")
                    .font(.system(size: 11, weight: .bold)).monospacedDigit().lineLimit(1)
                    .foregroundStyle(AppTheme.onPrimary)
                    .padding(.horizontal, 4).frame(minWidth: 17, minHeight: 17)
                    .background(Capsule().fill(AppTheme.error))
                    .fixedSize().offset(x: 11, y: -6)
                }
              }
            Text(tabs[index].0).font(.caption2.weight(selected == index ? .semibold : .regular))
              .lineLimit(1).minimumScaleFactor(0.7)
          }
          .foregroundStyle(selected == index ? AppTheme.primary : AppTheme.textSecondary)
          .frame(maxWidth: .infinity).frame(minHeight: 54).padding(.vertical, 3)
          .background {
            if selected == index {
              if reduceMotion {
                RoundedRectangle(cornerRadius: innerRadius).fill(AppTheme.outgoingMessage)
              } else {
                RoundedRectangle(cornerRadius: innerRadius).fill(AppTheme.outgoingMessage)
                  .matchedGeometryEffect(id: "selectedTab", in: tabSelection)
              }
            }
          }
          .contentShape(RoundedRectangle(cornerRadius: innerRadius))
        }
        .buttonStyle(ReusoPressButtonStyle())
        .accessibilityLabel(index == 3 && viewModel.unreadCount > 0
          ? "\(tabs[index].0), \(viewModel.unreadCount) sin leer" : tabs[index].0)
        .accessibilityAddTraits(selected == index ? .isSelected : [])
      }
    }
    .padding(barPadding)
    .background {
      if reduceTransparency {
        RoundedRectangle(cornerRadius: outerRadius).fill(AppTheme.tabBarBackground)
      } else {
        RoundedRectangle(cornerRadius: outerRadius).fill(.regularMaterial)
          .overlay {
            RoundedRectangle(cornerRadius: outerRadius).fill(AppTheme.tabBarBackground.opacity(0.85))
          }
      }
    }
    .overlay { RoundedRectangle(cornerRadius: outerRadius).stroke(AppTheme.floatingBorder, lineWidth: 1) }
    .shadow(color: AppTheme.floatingShadow, radius: 14, x: 0, y: 5)
    .frame(maxWidth: 560)
    .dynamicTypeSize(...DynamicTypeSize.xLarge)
  }
}
