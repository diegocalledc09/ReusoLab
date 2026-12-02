import Foundation

@MainActor
struct ChatService {
  let userID: UUID
  let token: () async throws -> String

  private struct MessageRow: Decodable {
    let id: UUID
    let sender_id: UUID
    let body: String
    let created_at: Date

    func message(for userID: UUID) -> ChatMessage {
      ChatMessage(id: id, body: body, outgoing: sender_id == userID, date: created_at)
    }
  }

  private struct ThreadRow: Decodable {
    struct Publication: Decodable {
      let title: String
      let owner_name: String
    }

    let id: UUID
    let material_id: UUID
    let requester_id: UUID
    let requester_name: String
    let created_at: Date
    let materials: Publication
    let messages: [MessageRow]

    var lastActivity: Date { messages.first?.created_at ?? created_at }
  }

  private func request(_ path: String, insert: [String: String]? = nil) async throws -> Data {
    guard let url = URL(string: SupabaseConfiguration.projectURL + "/rest/v1/" + path) else {
      throw AuthFailure.message("La dirección del servicio de chat no es válida.")
    }
    var request = URLRequest(url: url)
    request.timeoutInterval = 40
    request.setValue(SupabaseConfiguration.publishableKey, forHTTPHeaderField: "apikey")
    request.setValue("Bearer \(try await token())", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if let insert {
      request.httpMethod = "POST"
      request.httpBody = try JSONEncoder().encode(insert)
      request.setValue("resolution=ignore-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
    }
    try Task.checkCancellation()
    let (data, response): (Data, URLResponse)
    do {
      (data, response) = try await URLSession.shared.data(for: request)
    } catch let error as URLError where error.code == .cancelled {
      throw CancellationError()
    }
    try Task.checkCancellation()
    guard let response = response as? HTTPURLResponse else {
      throw AuthFailure.message("No se recibió respuesta del servidor.")
    }
    switch response.statusCode {
    case 200...299: return data
    case 401: throw AuthFailure.message("Tu sesión caducó. Vuelve a ingresar.")
    case 403: throw AuthFailure.message("No tienes permiso para esta operación.")
    default: throw AuthFailure.message("No se pudo cargar o guardar el chat (\(response.statusCode)). Revisa tu conexión y los datos.")
    }
  }

  private func rows<T: Decodable>(_ type: T.Type, path: String) async throws -> [T] {
    let data = try await request(path)
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let value = try decoder.singleValueContainer().decode(String.self)
      if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(value) {
        return date
      }
      return try Date.ISO8601FormatStyle().parse(value)
    }
    do {
      return try decoder.decode([T].self, from: data)
    } catch {
      throw AuthFailure.message("No se pudo interpretar la respuesta del chat.")
    }
  }

  func conversations() async throws -> [Conversation] {
    let select = "id,material_id,requester_id,requester_name,created_at,materials(title,owner_name),messages(id,sender_id,body,created_at)"
    let path = "conversations?select=\(select)&messages.order=created_at.desc,id.desc&messages.limit=1&order=id.asc"
    var threads: [ThreadRow] = []
    while true {
      let cursor = threads.last.map { "&id=gt.\($0.id)" } ?? ""
      let page = try await rows(ThreadRow.self, path: path + "&limit=100" + cursor)
      threads += page
      if page.count < 100 { break }
    }
    return threads.sorted {
      if $0.lastActivity == $1.lastActivity { return $0.id.uuidString < $1.id.uuidString }
      return $0.lastActivity > $1.lastActivity
    }.map { row in
      Conversation(id: row.id, materialID: row.material_id, title: row.materials.title,
        person: row.requester_id == userID ? row.materials.owner_name : row.requester_name,
        messages: row.messages.map { $0.message(for: userID) },
        isOwner: row.requester_id != userID, createdAt: row.created_at)
    }
  }

  func messages(in id: UUID) async throws -> [ChatMessage] {
    // shortcut: solo mostramos los 200 mensajes más recientes hasta incorporar paginación del historial.
    let path = "messages?conversation_id=eq.\(id)&select=id,sender_id,body,created_at&order=created_at.desc,id.desc&limit=200"
    let latest = try await rows(MessageRow.self, path: path)
    return latest.reversed().map { $0.message(for: userID) }
  }

  private struct ThreadID: Decodable { let id: UUID }

  func open(_ material: Material) async throws -> UUID {
    let path = "conversations?select=id&material_id=eq.\(material.id)&requester_id=eq.\(userID)&limit=1"
    if let existing = try await rows(ThreadID.self, path: path).first { return existing.id }
    guard let ownerID = material.ownerID else {
      throw AuthFailure.message("Falta el propietario de la publicación.")
    }
    _ = try await request("conversations?on_conflict=material_id,requester_id",
      insert: ["material_id": material.id.uuidString, "owner_id": ownerID.uuidString])
    guard let stored = try await rows(ThreadID.self, path: path).first else {
      throw AuthFailure.message("No se pudo confirmar la conversación. Vuelve a intentarlo.")
    }
    return stored.id
  }

  func send(_ body: String, messageID: UUID, to id: UUID) async throws {
    _ = try await request("messages?on_conflict=id",
      insert: ["id": messageID.uuidString, "conversation_id": id.uuidString, "body": body])
  }
}
