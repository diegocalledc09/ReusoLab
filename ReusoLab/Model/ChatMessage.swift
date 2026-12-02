import Foundation

struct ChatMessage: Identifiable, Codable, Equatable {
  var id = UUID()
  var body: String
  var outgoing: Bool
  var date = Date()
}
