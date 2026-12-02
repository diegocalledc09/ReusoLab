import Foundation

struct LocalData: Codable {
  var materials: [Material]
  var conversations: [Conversation]
  /// Cuenta -> conversación -> fecha (del servidor) del último elemento visto. Opcional por compatibilidad.
  var seen: [String: [String: Date]]?
  /// Cuenta -> distrito elegido. Solo vive en este iPhone. Opcional por compatibilidad.
  var districts: [String: String]?
}
