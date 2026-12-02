import Foundation

/// Únicamente URL y clave PÚBLICA. Nunca colocar service_role ni sb_secret aquí.
enum SupabaseConfiguration {
  static let projectURL = "https://kkrfaskycksrpthraupf.supabase.co"
  static let publishableKey = "sb_publishable_DnMkq3Qboy8l57LaJRB0cA_AD39zWnB"
  static let allowedDomains = [
        "gmail.com",
        "tecsup.edu.pe"
    ]


  static var isConfigured: Bool {
    guard let url = URL(string: projectURL), url.scheme == "https", url.host != nil else {
      return false
    }
    return !publishableKey.isEmpty && !publishableKey.hasPrefix("sb_secret_")
  }
  static func normalizedEmail(_ value: String) -> String {
    value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  }
  static func accepts(_ value: String) -> Bool {
    let email = normalizedEmail(value)
    let parts = email.split(separator: "@", omittingEmptySubsequences: false)
    return parts.count == 2 && !parts[0].isEmpty && !email.contains(where: { $0.isWhitespace })
      && allowedDomains.contains(String(parts[1]))
  }
}
