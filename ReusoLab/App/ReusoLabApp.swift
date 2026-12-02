import SwiftUI
import GoogleSignIn

@main
struct ReusoLabApp: App {

  @StateObject private var auth = AuthViewModel()

  init() { AppTheme.configureNativeAppearance() }

  var body: some Scene {
    WindowGroup {
      AuthGateView()
        .environmentObject(auth)
        .onOpenURL { url in _ = GIDSignIn.sharedInstance.handle(url) }
        .preferredColorScheme(.light)
        .tint(AppTheme.primary)
        .foregroundStyle(AppTheme.textPrimary)
        .buttonStyle(ReusoLinkButtonStyle())
        .reusoScreen()
    }
  }
}
