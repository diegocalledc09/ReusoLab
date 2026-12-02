import Combine
import Foundation

/// Filtros de la sección Busco.
@MainActor
final class ExploreViewModel: ObservableObject {
  @Published var query = ""
  @Published var category = "Todos"
  @Published var nearbyOnly = false
  var isFiltering: Bool { !query.isEmpty || category != "Todos" || nearbyOnly }
  func clear() {
    query = ""
    category = "Todos"
    nearbyOnly = false
  }
  /// Sin distrito no puede quedar un filtro «En mi distrito» invisible.
  func sync(district: String?) { if district == nil { nearbyOnly = false } }
  func results(in materials: [Material], district: String? = nil) -> [Material] {
    let found = materials.filter {
      !$0.mine && $0.status == "Disponible" && (category == "Todos" || $0.category == category)
        && (query.isEmpty || "\($0.title) \($0.description)".localizedStandardContains(query))
        && (!nearbyOnly || district == nil || District.isNearby($0.zone, to: district))
    }
    // Cercanos primero; filter conserva el orden de cada grupo.
    return found.filter { District.isNearby($0.zone, to: district) } + found.filter { !District.isNearby($0.zone, to: district) }
  }
}
