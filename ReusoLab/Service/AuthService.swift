import Foundation

enum AuthFailure: LocalizedError {
  case unregisteredEmail
  case message(String)
  var errorDescription: String? {
    switch self {
    case .unregisteredEmail: return "Correo no registrado."
    case .message(let value): return value
    }
  }
}

/// Cliente REST de Supabase Auth. La autorización real se aplica en el servidor.
struct AuthService {
  var transport: URLSession = .shared

  private static let googleTokenPath = "/auth/v1/token?grant_type=id_token"

  private func request(
    path: String, method: String = "POST", body: [String: Any]? = nil,
    token: String? = nil
  ) async throws -> Data {
    guard SupabaseConfiguration.isConfigured,
      let url = URL(string: SupabaseConfiguration.projectURL + path)
    else {
      throw AuthFailure.message("Falta conectar el proyecto de Supabase.")
    }
    var request = URLRequest(url: url)
    request.httpMethod = method
    request.timeoutInterval = 25
    request.setValue(SupabaseConfiguration.publishableKey, forHTTPHeaderField: "apikey")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
    if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body) }
    let (data, response) = try await transport.data(for: request)
    guard let response = response as? HTTPURLResponse else {
      throw AuthFailure.message("Respuesta no válida del servidor.")
    }
    guard (200...299).contains(response.statusCode) else {
      if response.statusCode == 429 {
        throw AuthFailure.message("Demasiados intentos. Espera un minuto y vuelve a probar.")
      }
      let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
      let code = payload?["error_code"] as? String ?? payload?["code"] as? String ?? ""
      let detail = (payload?["msg"] as? String ?? payload?["message"] as? String ?? "").lowercased()
      if path == Self.googleTokenPath {
        let reason = (payload?["error_description"] as? String ?? detail).lowercased()
        let disabledProvider = reason.contains("provider")
          && (reason.contains("not enabled") || reason.contains("disabled"))
        if code == "provider_disabled" || disabledProvider {
          throw AuthFailure.message("El acceso con Google está desactivado. Usa tu correo para ingresar.")
        }
        if code == "email_address_not_authorized" || reason.contains("institutional email")
          || reason.contains("domain") {
          throw AuthFailure.message("Este correo no está permitido. Elige otra cuenta.")
        }
        if response.statusCode >= 500 || reason.contains("database") {
          throw AuthFailure.message("No pudimos abrir tu cuenta. Comprueba que tu correo esté permitido y vuelve a intentarlo.")
        }
        if response.statusCode == 400 || response.statusCode == 401 || response.statusCode == 403 {
          throw AuthFailure.message("No pudimos verificar tu cuenta de Google. Vuelve a elegirla.")
        }
        throw AuthFailure.message("No pudimos ingresar con Google. Inténtalo de nuevo.")
      }
      if path == "/auth/v1/otp", body?["create_user"] as? Bool == false,
        code == "user_not_found" || (response.statusCode == 422 && detail == "signups not allowed for otp") {
        throw AuthFailure.unregisteredEmail
      }
      if code == "otp_expired" {
        throw AuthFailure.message("El código es incorrecto o ha caducado. Solicita otro.")
      }
      if response.statusCode == 401 {
        throw AuthFailure.message("La sesión caducó. Vuelve a ingresar con tu correo.")
      }
      if path == "/auth/v1/otp" {
        throw AuthFailure.message("No pudimos enviarte el código. Inténtalo de nuevo en unos minutos.")
      }
      throw AuthFailure.message("No pudimos completar la solicitud. Inténtalo de nuevo.")
    }
    return data
  }

  func signInWithGoogle(idToken: String, accessToken: String, nonce: String) async throws -> AuthSession {
    do {
      let data = try await request(path: Self.googleTokenPath, body: [
        "provider": "google", "id_token": idToken, "access_token": accessToken, "nonce": nonce
      ])
      return try JSONDecoder().decode(AuthSession.self, from: data)
    } catch let failure as AuthFailure {
      throw failure
    } catch {
      throw AuthFailure.message("No pudimos completar el ingreso con Google. Vuelve a intentarlo.")
    }
  }

  func sendCode(email: String, name: String, registering: Bool) async throws {
    guard SupabaseConfiguration.accepts(email) else {
      throw AuthFailure.message("Usa tu correo @tecsup.edu.pe.")
    }
    var body: [String: Any] = ["email": email, "create_user": registering]
    if registering { body["data"] = ["full_name": name] }
    _ = try await request(path: "/auth/v1/otp", body: body)
  }
  func verify(email: String, code: String) async throws -> AuthSession {
    let data = try await request(
      path: "/auth/v1/verify", body: ["email": email, "token": code, "type": "email"])
    return try JSONDecoder().decode(AuthSession.self, from: data)
  }
  func refresh(token: String) async throws -> AuthSession {
    let data = try await request(
      path: "/auth/v1/token?grant_type=refresh_token", body: ["refresh_token": token])
    return try JSONDecoder().decode(AuthSession.self, from: data)
  }
  func profile(session: AuthSession) async throws -> UserProfile {
    guard let email = session.user.email, session.user.email_confirmed_at != nil,
      SupabaseConfiguration.accepts(email)
    else { throw AuthFailure.message("El correo institucional aún no está verificado.") }
    let id = session.user.id.uuidString
    let data = try await request(
      path: "/rest/v1/profiles?id=eq.\(id)&select=id,full_name,email,institution", method: "GET",
      token: session.access_token)
    let profiles = try JSONDecoder().decode([UserProfile].self, from: data)
    guard let profile = profiles.first, profile.id == session.user.id,
      profile.email.lowercased() == email.lowercased()
    else {
      throw AuthFailure.message(
        "No se encontró tu perfil. Revisa que la base de datos de usuarios esté configurada.")
    }
    return profile
  }
  func signOut(token: String) async throws {
    _ = try await request(path: "/auth/v1/logout?scope=local", token: token)
  }
}
