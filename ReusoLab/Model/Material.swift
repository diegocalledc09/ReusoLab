import Foundation

struct Material: Identifiable, Codable {
  var id = UUID()
  var title: String
  var category: String
  var description: String
  var measurements: String
  var zone: String
  var distance: Double?
  var owner: String
  var icon: String
  var status = "Disponible"
  var saved = false
  var mine = false
  var photo: Data? = nil
  var photoURL: URL? = nil
  var ownerID: UUID? = nil
}
