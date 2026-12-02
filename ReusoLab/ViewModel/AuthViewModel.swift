import Combine
import Foundation

@MainActor
final class AuthViewModel: ObservableObject {
  @Published var email = "" { didSet { if email != oldValue { clearRegistrationHint() } } }
  @Published var name = ""
  @Published var code = ""
  @Published var registering = false { didSet { if registering != oldValue { clearRegistrationHint() } } }
  @Published private(set) var profile: UserProfile?
  @Published private(set) var pendingEmail: String?
  @Published private(set) var isBusy = false
  @Published private(set) var isConnectingGoogle = false
  @Published private(set) var restoring = true
  @Published private(set) var isDemo = false
  @Published var message: String?
  @Published private(set) var messageIsError = false
  @Published private(set) var requestErrorEvent = 0
  @Published private(set) var verificationErrorEvent = 0
  @Published private(set) var resendAfter = Date.distantPast
  @Published private(set) var suggestRegistration = false

  private func clearRegistrationHint() {
    guard suggestRegistration else { return }
    suggestRegistration = false
    message = nil
    messageIsError = false
  }

  private var pendingRegistration = false
  private var pendingName = ""
  private let service = AuthService()
  private let keychain = SessionKeychain()
  private var session: AuthSession?
  private var tokenRefresh: Task<AuthSession, Error>?
  private var refreshAfter = Date.distantPast

  var configured: Bool { SupabaseConfiguration.isConfigured }
  var canRequest: Bool {
    configured && SupabaseConfiguration.accepts(email)
      && (!registering
        || (2...80).contains(name.trimmingCharacters(in: .whitespacesAndNewlines).count))
      && !isBusy
  }
  var canVerify: Bool {
    (6...10).contains(code.count) && code.allSatisfy { $0.isASCII && $0.isNumber } && !isBusy
  }

  func restore() async {
    guard !isBusy else { return }
    guard configured else {
      restoring = false
      return
    }
    isBusy = true
    defer {
      isBusy = false
      restoring = false
    }
    do {
      guard let token = try keychain.read() else { return }
      try await accept(try await service.refresh(token: token))
    } catch {
      message =
        "No pudimos recuperar la sesión. Puedes volver a ingresar. \(error.localizedDescription)"
    }
  }

  private func accept(_ next: AuthSession) async throws {
    // Guardar inmediatamente el token rotado para no perderlo si falla la carga del perfil.
    try keychain.save(next.refresh_token)
    let userProfile = try await service.profile(session: next)
    session = next
    refreshAfter = Date().addingTimeInterval(max(0, next.expires_in - 60))
    profile = userProfile
    isDemo = false
    pendingEmail = nil
    code = ""
    message = nil
    messageIsError = false
  }

  typealias GoogleCredentials = (idToken: String, accessToken: String, nonce: String)

  func signInWithGoogle(credentials: @MainActor () async throws -> GoogleCredentials?) async {
    guard !isBusy, configured else { return }
    isBusy = true
    isConnectingGoogle = true
    clearRegistrationHint()
    message = nil
    messageIsError = false
    defer {
      isConnectingGoogle = false
      isBusy = false
    }
    do {
      guard let tokens = try await credentials() else { return }
      let next = try await service.signInWithGoogle(
        idToken: tokens.idToken, accessToken: tokens.accessToken, nonce: tokens.nonce)
      do {
        try await accept(next)
      } catch {
        throw AuthFailure.message("No pudimos abrir tu perfil. Vuelve a ingresar.")
      }
    } catch {
      message = (error as? AuthFailure)?.errorDescription ?? "No pudimos ingresar con Google. Inténtalo de nuevo."
      messageIsError = true
      requestErrorEvent += 1
    }
  }

  func requestCode(resend: Bool = false) async {
    clearRegistrationHint()
    guard !isBusy, configured else { return }
    guard Date() >= resendAfter else {
      message = "Espera antes de solicitar otro código."
      return
    }
    let target = resend ? pendingEmail ?? "" : SupabaseConfiguration.normalizedEmail(email)
    let isRegistration = resend ? pendingRegistration : registering
    let fullName = resend ? pendingName : name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard SupabaseConfiguration.accepts(target),
      !isRegistration || (2...80).contains(fullName.count)
    else {
      message = "Revisa el correo institucional y tu nombre."
      return
    }
    isBusy = true
    message = nil
    messageIsError = false
    defer { isBusy = false }
    do {
      try await service.sendCode(email: target, name: fullName, registering: isRegistration)
      pendingEmail = target
      pendingRegistration = isRegistration
      pendingName = fullName
      code = ""
      resendAfter = Date().addingTimeInterval(60)
      message = "Solicitud enviada. Revisa tu correo y la carpeta de spam."
    } catch AuthFailure.unregisteredEmail {
      guard !resend, !registering, target == SupabaseConfiguration.normalizedEmail(email) else { return }
      suggestRegistration = true
      message = AuthFailure.unregisteredEmail.localizedDescription
      messageIsError = true
      requestErrorEvent += 1
    } catch {
      message = error.localizedDescription
      messageIsError = true
      requestErrorEvent += 1
    }
  }

  func verify() async {
    guard canVerify, let target = pendingEmail else { return }
    isBusy = true
    message = nil
    messageIsError = false
    defer { isBusy = false }
    do { try await accept(try await service.verify(email: target, code: code)) } catch {
      message = error.localizedDescription
      messageIsError = true
      verificationErrorEvent += 1
    }
  }
  func changeEmail() {
    pendingEmail = nil
    code = ""
    message = nil
    messageIsError = false
  }
  func exploreDemo() {
    isDemo = true
    message = nil
    messageIsError = false
  }

  func accessToken() async throws -> String {
    guard let current = session, profile != nil else {
      throw AuthFailure.message("Inicia sesión para acceder a publicaciones.")
    }
    if Date() < refreshAfter { return current.access_token }
    let task: Task<AuthSession, Error>
    if let existing = tokenRefresh { task = existing }
    else {
      task = Task { try await service.refresh(token: current.refresh_token) }
      tokenRefresh = task
    }
    defer { tokenRefresh = nil }
    let next = try await task.value
    guard session?.user.id == current.user.id, profile != nil else {
      throw AuthFailure.message("La sesión cambió. Vuelve a ingresar.")
    }
    try keychain.save(next.refresh_token)
    session = next
    refreshAfter = Date().addingTimeInterval(max(0, next.expires_in - 60))
    return next.access_token
  }

  func refreshIfNeeded() async {
    guard profile != nil, Date() >= refreshAfter, !isBusy else { return }
    do { _ = try await accessToken() }
    catch { message = error.localizedDescription }
  }

  func signOut() async {
    guard !isBusy else { return }
    isBusy = true
    defer { isBusy = false }
    do { try keychain.clear() } catch {
      message = error.localizedDescription
      return
    }
    let token = session?.access_token
    session = nil
    profile = nil
    isDemo = false
    pendingEmail = nil
    email = ""
    name = ""
    code = ""
    message = nil
    messageIsError = false
    if let token {
      do { try await service.signOut(token: token) } catch {
        message =
          "Sesión eliminada de este dispositivo. No se pudo confirmar el cierre remoto; requiere conexión."
      }
    }
  }
}
