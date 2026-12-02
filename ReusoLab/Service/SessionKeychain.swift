import Foundation
import Security

/// El token de renovación se almacena en el llavero, no en preferencias ni JSON.
struct SessionKeychain {
  private var query: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "pe.reusolab.auth",
      kSecAttrAccount as String: SupabaseConfiguration.projectURL,
    ]
  }
  func read() throws -> String? {
    var query = query
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let data = item as? Data,
      let token = String(data: data, encoding: .utf8)
    else {
      throw AuthFailure.message("No se pudo leer la sesión del llavero.")
    }
    return token
  }
  func save(_ token: String) throws {
    let data = Data(token.utf8)
    let status = SecItemUpdate(
      query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    if status == errSecItemNotFound {
      var item = query
      item[kSecValueData as String] = data
      item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
      guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else {
        throw AuthFailure.message("No se pudo guardar la sesión de forma segura.")
      }
    } else if status != errSecSuccess {
      throw AuthFailure.message("No se pudo actualizar la sesión del llavero.")
    }
  }
  func clear() throws {
    let status = SecItemDelete(query as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw AuthFailure.message("No se pudo quitar la sesión del llavero. Vuelve a intentarlo.")
    }
  }
}
