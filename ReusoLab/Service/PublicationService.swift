import Foundation

/// Publicaciones REST y fotos privadas. El token se obtiene de la sesión vigente.
@MainActor
struct PublicationService {
  let userID: UUID
  let token: () async throws -> String
  private let bucket = "material-photos"

  private func request(_ path: String, method: String = "GET", body: Data? = nil,
                       contentType: String = "application/json", prefer: String? = nil) async throws -> Data {
    var request = URLRequest(url: URL(string: SupabaseConfiguration.projectURL + path)!)
    request.httpMethod = method
    request.httpBody = body
    request.timeoutInterval = 40
    request.setValue(SupabaseConfiguration.publishableKey, forHTTPHeaderField: "apikey")
    request.setValue("Bearer \(try await token())", forHTTPHeaderField: "Authorization")
    if body != nil { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
    if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
    if contentType == "image/jpeg" { request.setValue("true", forHTTPHeaderField: "x-upsert") }
    let (data, response) = try await URLSession.shared.data(for: request)
    guard let response = response as? HTTPURLResponse else {
      throw AuthFailure.message("No se recibió respuesta del servidor.")
    }
    guard (200...299).contains(response.statusCode) else {
      let detail: String
      switch response.statusCode {
      case 401: detail = "Tu sesión caducó. Vuelve a ingresar."
      case 403 where method == "PATCH": detail = "El servidor no autorizó el cambio. Comprueba los permisos y que esté instalada la migración 005."
      case 403: detail = "No tienes permiso para esta operación."
      case 413: detail = "La foto debe ocupar menos de 5 MB."
      default: detail = "No se pudo guardar o cargar la publicación (\(response.statusCode)). Revisa tu conexión y los datos."
      }
      throw AuthFailure.message(detail)
    }
    return data
  }

  struct Row: Codable {
    var id: UUID
    var owner_id: UUID
    var owner_name: String?
    var title: String
    var category: String
    var description: String
    var measurements: String
    var zone: String
    var status: String
    var photo_path: String?
  }

  func list() async throws -> [Material] {
    var rows: [Row] = []
    var offset = 0
    while true {
      let data = try await request("/rest/v1/materials?select=*&status=neq.Retirado&order=created_at.desc,id.desc&limit=100&offset=\(offset)")
      let page = try JSONDecoder().decode([Row].self, from: data)
      rows += page
      if page.count < 100 { break }
      offset += page.count
    }
    var result: [Material] = []
    for row in rows { result.append(await material(row)) }
    return result
  }

  private func material(_ row: Row) async -> Material {
    var item = Material(id: row.id, title: row.title, category: row.category,
      description: row.description, measurements: row.measurements, zone: row.zone,
      distance: nil, owner: row.owner_name ?? "Estudiante",
      icon: row.category == "Electrónica" ? "cpu.fill" : "shippingbox.fill",
      status: row.status, mine: row.owner_id == userID, ownerID: row.owner_id)
    if let path = row.photo_path {
      // A missing photo must not hide an otherwise valid publication.
      if let data = try? await request("/storage/v1/object/sign/\(bucket)/\(path)", method: "POST",
            body: JSONSerialization.data(withJSONObject: ["expiresIn": 3600])),
         let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
         let signed = object["signedURL"] as? String {
        item.photoURL = URL(string: signed.hasPrefix("https://") ? signed : SupabaseConfiguration.projectURL + "/storage/v1" + signed)
      }
    }
    return item
  }

  private func existing(_ id: UUID) async throws -> Row? {
    let data = try await request("/rest/v1/materials?id=eq.\(id.uuidString.lowercased())&select=*")
    return try JSONDecoder().decode([Row].self, from: data).first
  }

  func publish(_ item: Material) async throws -> Material {
    // Stable draft UUID makes retry safe after a lost server response.
    if let row = try await existing(item.id) { return await material(row) }
    let path = item.photo == nil ? nil : photoPath(item.id)
    if let photo = item.photo, let path {
      guard photo.count <= 5_242_880 else { throw AuthFailure.message("La foto supera 5 MB.") }
      _ = try await request("/storage/v1/object/\(bucket)/\(path)", method: "POST", body: photo, contentType: "image/jpeg")
    }
    let row = Row(id: item.id, owner_id: userID, owner_name: nil, title: item.title,
      category: item.category, description: item.description, measurements: item.measurements,
      zone: item.zone, status: "Disponible", photo_path: path)
    do {
      _ = try await request("/rest/v1/materials?on_conflict=id", method: "POST",
        body: JSONEncoder().encode(row), prefer: "resolution=ignore-duplicates,return=minimal")
    } catch {
      // A timeout may mean INSERT succeeded: only clean up after confirming no row exists.
      if let confirmed = try? await existing(item.id) { return await material(confirmed) }
      throw error
    }
    guard let stored = try await existing(item.id) else {
      throw AuthFailure.message("No se pudo confirmar la publicación. Reintenta sin cerrar el formulario.")
    }
    return await material(stored)
  }

  /// Descarga una foto desde una URL ya firmada, sin cabeceras de sesión.
  nonisolated static func photoData(from url: URL) async throws -> Data {
    let (data, response) = try await URLSession.shared.data(from: url)
    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
      throw AuthFailure.message("No se pudo descargar la foto.")
    }
    return data
  }

  private func patch(_ id: UUID, fields: [String: Any], editableOnly: Bool = false) async throws -> Row {
    var path = "/rest/v1/materials?id=eq.\(id)&owner_id=eq.\(userID)"
    if editableOnly { path += "&status=in.(Disponible,Reservado)" }
    let data = try await request(path, method: "PATCH",
      body: JSONSerialization.data(withJSONObject: fields), prefer: "return=representation")
    guard let row = try JSONDecoder().decode([Row].self, from: data).first else {
      throw AuthFailure.message("No se encontró una publicación propia que admita este cambio.")
    }
    return row
  }

  func update(_ item: Material, newPhoto: Data?) async throws -> Material {
    if let newPhoto, newPhoto.count > 5_242_880 { throw AuthFailure.message("La foto supera 5 MB.") }
    var row = try await patch(item.id, fields: ["title": item.title, "category": item.category,
      "description": item.description, "measurements": item.measurements, "zone": item.zone], editableOnly: true)
    guard let newPhoto else { return await material(row) }
    let path = photoPath(item.id)
    do {
      _ = try await request("/storage/v1/object/\(bucket)/\(path)", method: "POST", body: newPhoto, contentType: "image/jpeg")
      if row.photo_path == nil {
        row = try await patch(item.id, fields: ["photo_path": path], editableOnly: true)
      }
    } catch {
      throw AuthFailure.message("Los textos se guardaron. No se pudo confirmar la foto y la anterior pudo cambiar. Reintenta sin cerrar. \(error.localizedDescription)")
    }
    var result = await material(row)
    // Una firma generada en el mismo segundo puede coincidir con la anterior.
    result.photoURL = result.photoURL?.appending(queryItems: [URLQueryItem(name: "v", value: UUID().uuidString)])
    result.photo = newPhoto
    return result
  }

  private func photoPath(_ id: UUID) -> String {
    "\(userID.uuidString.lowercased())/\(id.uuidString.lowercased()).jpg"
  }

  func remove(id: UUID) async throws {
    _ = try await patch(id, fields: ["status": "Retirado", "photo_path": NSNull()])
    // Shortcut: si Storage falla, queda un objeto sin referencia. El retiro ya es definitivo.
    _ = try? await request("/storage/v1/object/\(bucket)/\(photoPath(id))", method: "DELETE")
  }

  func setStatus(_ status: String, id: UUID) async throws {
    _ = try await patch(id, fields: ["status": status])
  }
}
