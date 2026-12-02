import Foundation

struct Conversation: Identifiable, Codable, Equatable {
  var id = UUID()
  var materialID: UUID
  var title: String
  var person: String
  var messages: [ChatMessage] = []
  /// Opcionales para que el JSON local anterior siga leyéndose. Sin rol = interesado.
  var isOwner: Bool?
  var createdAt: Date?

  var ownsMaterial: Bool { isOwner ?? false }
}
