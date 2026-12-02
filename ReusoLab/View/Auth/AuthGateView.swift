import SwiftUI

struct AuthGateView: View {
  @EnvironmentObject private var auth: AuthViewModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  /// Solo arranque en frío: el estado vive con la vista, no se repite al volver de segundo plano.
  @State private var showSplash = true
  var body: some View {
    ZStack {
      content
        .allowsHitTesting(!showSplash)
        .accessibilityHidden(showSplash)
      if showSplash {
        SplashView(restoring: auth.restoring) { showSplash = false }
      }
    }
    .task { await auth.restore() }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { Task { await auth.refreshIfNeeded() } }
    }
  }

  private var content: some View {
    Group {
      if auth.restoring {
        AppTheme.background.ignoresSafeArea()
      } else if let profile = auth.profile {
        AccountContentView(userID: profile.id, displayName: profile.full_name, auth: auth).id(profile.id)
          .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.98)))
      } else if auth.isDemo {
        AccountContentView(userID: nil, displayName: nil, auth: auth)
      } else {
        LoginView()
      }
    }
    // Sin animar el perfil mientras el splash cubre: evita una doble transición.
    .animation(reduceMotion || showSplash ? nil : AppMotion.transition, value: auth.profile?.id)
  }
}

/// Cada sesión obtiene su propio estado y archivo local; el demo conserva su archivo anterior.
private struct AccountContentView: View {
  @StateObject private var viewModel: ReusoLabViewModel
  init(userID: UUID?, displayName: String?, auth: AuthViewModel) {
    let service: LocalDataService
    if let userID {
      service = LocalDataService(
        url: URL.documentsDirectory.appending(path: "reusolab-cloud-\(userID.uuidString).json"))
    } else {
      service = LocalDataService()
    }
    _viewModel = StateObject(
      wrappedValue: ReusoLabViewModel(service: service, displayName: displayName,
        remote: userID.map { id in PublicationService(userID: id, token: { try await auth.accessToken() }) },
        chats: userID.map { id in ChatService(userID: id, token: { try await auth.accessToken() }) }))
  }
  var body: some View {
    RootView().environmentObject(viewModel)
      .task { await viewModel.reload() }
      .alert(
        "Aviso",
        isPresented: Binding(
          get: { viewModel.error != nil }, set: { if !$0 { viewModel.error = nil } })
      ) {
        Button("Entendido") { viewModel.error = nil }
      } message: {
        Text(viewModel.error ?? "")
      }
  }
}
