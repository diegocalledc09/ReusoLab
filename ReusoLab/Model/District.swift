import Foundation

/// Distritos de Arequipa metropolitana y detección del distrito en el texto de la zona.
enum District {
  static let all = [
    "Alto Selva Alegre", "Cayma", "Cercado", "Cerro Colorado", "Characato", "Jacobo Hunter",
    "José Luis Bustamante y Rivero", "Mariano Melgar", "Miraflores", "Paucarpata", "Sabandía", "Sachaca",
    "Socabaya", "Tiabaya", "Uchumayo", "Yanahuara", "Yura",
  ]
  static let separator = " · "
  static let maxZoneLength = 200

  /// Sin tildes ni mayúsculas, con las palabras separadas por un solo espacio.
  private static func words(_ text: String) -> String {
    text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
      .components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
  }

  /// Zona publicada: «Distrito · punto».
  static func zone(district: String, point: String) -> String {
    district + separator + point.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Un solo distrito, o nil si no hay ninguno o hay más de uno. «Arequipa» no equivale a Cercado.
  static func detect(_ zone: String) -> String? {
    if let head = zone.components(separatedBy: separator).first, head != zone,
      let match = all.first(where: { words($0) == words(head) }) { return match }
    let text = " \(words(zone)) "
    let found = all.filter { text.contains(" \(words($0)) ") }
    return found.count == 1 ? found[0] : nil
  }

  /// Texto después de «Distrito · »; sin separador, la zona tal cual.
  static func point(_ zone: String) -> String {
    guard let range = zone.range(of: separator) else { return zone }
    return String(zone[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  static func isNearby(_ zone: String, to district: String?) -> Bool {
    district != nil && detect(zone) == district
  }
}

/// Lugar sugerido para el encuentro. Es solo una sugerencia: las dos personas deciden.
struct MeetingSuggestion: Equatable {
  let place: String
  let reason: String
  let isNearby: Bool
  /// Borrador para el chat; «Un punto público de X» pasa a minúscula dentro de la frase.
  var message: String {
    "¿Nos encontramos en \(place.hasPrefix("Un punto") ? "u" + place.dropFirst() : place)?"
  }

  init(mine: String?, zone: String) {
    guard let mine else {
      (place, reason, isNearby) = ("Tecsup", "Elige tu distrito para ver si coincide con el del material.", false)
      return
    }
    guard let theirs = District.detect(zone) else {
      (place, reason, isNearby) = ("Tecsup", "La zona del material no indica el distrito; la U es un punto seguro y conocido.", false)
      return
    }
    guard theirs == mine else {
      (place, reason, isNearby) = ("Tecsup", "Están en distritos diferentes; la U es un punto seguro y conocido.", false)
      return
    }
    let point = District.point(zone)
    let concrete = !point.isEmpty && point.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
      != mine.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
    (place, reason, isNearby) = (concrete ? point : "Un punto público de \(mine)", "Los dos están en \(mine).", true)
  }
}
