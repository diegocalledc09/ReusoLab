import Foundation

struct MaterialSuggestion: Decodable {
  let identifiable: Bool
  let title: String
  let category: String
  let description: String
  let notes: String
}

/// Calls the authenticated Edge Function. Provider credentials never enter iOS.
struct MaterialAIService {
  func analyze(photo: Data, accessToken: String) async throws -> MaterialSuggestion {
    guard photo.count <= 1_000_000 else {
      throw AuthFailure.message("Esta foto es demasiado grande para analizar. Selecciona otra o completa los datos manualmente.")
    }
    guard let url = URL(string: SupabaseConfiguration.projectURL + "/functions/v1/analyze-material") else {
      throw AuthFailure.message("Falta configurar la conexión a Supabase.")
    }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.timeoutInterval = 65
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(SupabaseConfiguration.publishableKey, forHTTPHeaderField: "apikey")
    request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    request.httpBody = try JSONSerialization.data(withJSONObject: ["imageBase64": photo.base64EncodedString()])
    let (data, response) = try await URLSession.shared.data(for: request)
    guard let http = response as? HTTPURLResponse else {
      throw AuthFailure.message("No se recibió respuesta de la IA.")
    }
    guard (200...299).contains(http.statusCode) else {
      let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
      let detail = payload?["error"] as? String
      let fallback: String
      switch http.statusCode {
      case 401: fallback = "No se pudo validar la sesión para la IA. Vuelve a ingresar; si persiste, revisa la configuración de la función."
      case 404: fallback = "No se encontró la función analyze-material en Supabase."
      case 429: fallback = "Se alcanzó el límite de IA. Inténtalo más tarde."
      default: fallback = "No se pudo analizar la foto (\(http.statusCode)). Puedes completar el formulario manualmente."
      }
      throw AuthFailure.message(detail ?? fallback)
    }
    let suggestion = try JSONDecoder().decode(MaterialSuggestion.self, from: data)
    guard MaterialCategory.all.dropFirst().contains(suggestion.category),
      suggestion.title.count <= 160, suggestion.description.count <= 1000,
      suggestion.notes.count <= 500,
      !suggestion.identifiable || (!suggestion.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && !suggestion.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    else { throw AuthFailure.message("La IA devolvió datos incompletos. Reintenta o escribe los datos.") }
    return suggestion
  }
}
