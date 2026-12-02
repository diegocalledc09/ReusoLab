import CryptoKit
import SwiftUI
import GoogleSignIn
import UIKit

struct LoginView: View {
  @EnvironmentObject private var auth: AuthViewModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @FocusState private var editingName: Bool

  private var googleConfigured: Bool {
    guard let id = Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String,
      id.hasSuffix(".apps.googleusercontent.com"),
      let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]]
    else { return false }
    let scheme = id.components(separatedBy: ".").reversed().joined(separator: ".")
    return types.contains { ($0["CFBundleURLSchemes"] as? [String])?.contains(scheme) == true }
  }

  @MainActor private func googleCredentials() async throws -> AuthViewModel.GoogleCredentials? {
    let google = GIDSignIn.sharedInstance
    defer { google.signOut() }
    guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
      .first(where: { $0.activationState == .foregroundActive }),
      var presenter = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
    else { throw AuthFailure.message("Vuelve a abrir el formulario.") }
    while let sheet = presenter.presentedViewController { presenter = sheet }

    let nonce = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0).base64EncodedString() }
    let hash = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
    do {
      let result = try await google.signIn(
        withPresenting: presenter, hint: nil, additionalScopes: nil, nonce: hash)
      guard let email = result.user.profile?.email, SupabaseConfiguration.accepts(email) else {
        throw AuthFailure.message("Usa una cuenta de Gmail o Tecsup.")
      }
      guard let idToken = result.user.idToken?.tokenString, !idToken.isEmpty else {
        throw AuthFailure.message("No pudimos verificar tu cuenta de Google. Vuelve a elegirla.")
      }
      return (idToken, result.user.accessToken.tokenString, nonce)
    } catch let error as NSError where error.domain == kGIDSignInErrorDomain
      && error.code == GIDSignInError.canceled.rawValue {
      return nil
    }
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          ReusoLogo(background: true).frame(width: 72, height: 72)
            .opacity(auth.isBusy && !reduceMotion ? 0.6 : 1)
            .animation(reduceMotion ? nil : AppMotion.filter, value: auth.isBusy)
          .padding(.top, 24)
          Text("ReusoLab").font(.largeTitle.bold())
          if let email = auth.pendingEmail {
            Label("Revisa tu correo", systemImage: "envelope.badge").font(.headline)
            Text("Introduce el código enviado a \(email).")
            TextField(
              "Código de verificación", text: $auth.code,
              prompt: Text("Código de verificación").foregroundStyle(AppTheme.textSecondary)
            )
            .keyboardType(.numberPad).textContentType(.oneTimeCode)
            .textFieldStyle(ReusoTextFieldStyle()).accessibilityIdentifier("auth.code")
            .reusoErrorFeedback(trigger: auth.verificationErrorEvent)
            Button {
              Task { await auth.verify() }
            } label: {
              HStack(spacing: 8) {
                if auth.isBusy { ProgressView().tint(AppTheme.disabledForeground) }
                Text(auth.isBusy ? "Verificando…" : "Verificar e ingresar")
              }.frame(maxWidth: .infinity)
            }.buttonStyle(ReusoPrimaryButtonStyle()).disabled(!auth.canVerify)
            TimelineView(.periodic(from: .now, by: 1)) { context in
              let seconds = max(0, Int(ceil(auth.resendAfter.timeIntervalSince(context.date))))
              Button(seconds > 0 ? "Reenviar en \(seconds) s" : "Reenviar código") {
                Task { await auth.requestCode(resend: true) }
              }.disabled(seconds > 0 || auth.isBusy)
            }
            Button("Usar otro correo") { auth.changeEmail() }.disabled(auth.isBusy)
          } else {
            Picker("Acceso", selection: $auth.registering) {
              Text("Ingresar").tag(false)
              Text("Crear cuenta").tag(true)
            }.pickerStyle(.segmented).disabled(auth.isBusy)
            if googleConfigured {
              Button {
                Task { await auth.signInWithGoogle(credentials: googleCredentials) }
              } label: {
                Text(auth.isConnectingGoogle ? "Conectando…" : "Continuar con Google")
                  .frame(maxWidth: .infinity)
              }
              .buttonStyle(ReusoSecondaryButtonStyle())
              .disabled(auth.isBusy || !auth.configured)
              HStack {
                Rectangle().fill(AppTheme.textSecondary).frame(height: 1)
                Text("o usa tu correo").font(.caption).fixedSize(horizontal: true, vertical: false)
                Rectangle().fill(AppTheme.textSecondary).frame(height: 1)
              }.foregroundStyle(AppTheme.textSecondary)
            }
            if auth.registering {
              TextField(
                "Nombre completo", text: $auth.name,
                prompt: Text("Nombre completo").foregroundStyle(AppTheme.textSecondary)
              )
              .focused($editingName).textContentType(.name).textFieldStyle(ReusoTextFieldStyle())
              .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
            TextField(
              "Correo electrónico", text: $auth.email,
              prompt: Text("Correo electrónico").foregroundStyle(AppTheme.textSecondary)
            )
            .textContentType(.emailAddress).keyboardType(.emailAddress)
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .textFieldStyle(ReusoTextFieldStyle()).accessibilityIdentifier("auth.email")
            .reusoErrorFeedback(trigger: auth.requestErrorEvent)
            if auth.suggestRegistration, let message = auth.message {
              VStack(alignment: .leading, spacing: 8) {
                Label(message, systemImage: "person.crop.circle.badge.questionmark")
                  .foregroundStyle(AppTheme.error)
                Button("Crear cuenta con este correo") {
                  auth.registering = true
                  editingName = true
                }
              }
              .font(.callout).padding(12).frame(maxWidth: .infinity, alignment: .leading)
              .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14))
              .transition(.opacity)
            }
            Text(
              "Usa " + SupabaseConfiguration.allowedDomains.map { "@" + $0 }.joined(separator: " o ")
                + ". El correo no acredita matrícula vigente."
            ).font(.caption).foregroundStyle(AppTheme.textSecondary)
            Button {
              Task { await auth.requestCode() }
            } label: {
              Label(auth.isBusy && !auth.isConnectingGoogle ? "Enviando…" : "Enviar código", systemImage: "envelope").frame(maxWidth: .infinity)
            }.buttonStyle(ReusoPrimaryButtonStyle()).disabled(!auth.canRequest)
          }

          if let message = auth.message, !auth.suggestRegistration {
            Label(message, systemImage: auth.messageIsError ? "exclamationmark.circle" : "info.circle")
              .font(.callout)
              .foregroundStyle(auth.messageIsError ? AppTheme.error : AppTheme.textSecondary)
              .padding(12).frame(maxWidth: .infinity, alignment: .leading)
              .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14))
              .transition(.opacity)
              .accessibilityIdentifier("auth.message")
          }
          if !auth.configured {
            Label("Conexión pendiente", systemImage: "network.slash").font(.headline)
          }
        }.padding(24)
          .animation(reduceMotion ? nil : AppMotion.transition, value: auth.registering)
          .animation(reduceMotion ? nil : AppMotion.transition, value: auth.pendingEmail != nil)
          .animation(reduceMotion ? nil : AppMotion.transition, value: auth.message)
          .sensoryFeedback(.error, trigger: auth.requestErrorEvent)
          .sensoryFeedback(.error, trigger: auth.verificationErrorEvent)
      }.reusoScreen().navigationBarTitleDisplayMode(.inline)
    }
  }
}
