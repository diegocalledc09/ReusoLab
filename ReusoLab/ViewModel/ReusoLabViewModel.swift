import Combine
import Foundation

/// Aviso superior de conversaciones nuevas.
struct ChatBanner: Identifiable, Equatable {
  let id = UUID()
  let text: String
  let chatIDs: [UUID]
}

/// Estado compartido y acciones de materiales y conversaciones.
/// Las vistas solicitan acciones; la persistencia se delega al servicio.
@MainActor
final class ReusoLabViewModel: ObservableObject {
  @Published private(set) var materials: [Material] = []
  @Published private(set) var conversations: [Conversation] = []
  @Published var error: String?
  @Published private(set) var banner: ChatBanner?
  /// Chat que el usuario tiene abierto en primer plano.
  private(set) var viewingChatID: UUID?
  /// Al tocar el aviso: la pestaña Mensajes abre este chat.
  @Published var pendingChatID: UUID?
  @Published private var seenDates: [String: [String: Date]] = [:]
  @Published private var districts: [String: String] = [:]
  private var announced: Set<String> = []
  private var loadTask: Task<Void, Never>?

  private let service: LocalDataService
  private let displayName: String?
  private let remote: PublicationService?
  @Published private(set) var isLoading = false
  @Published private(set) var isPublishing = false
  @Published private(set) var updatingStatus = false
  @Published private(set) var cloudNotice: String?
  @Published private(set) var openingChat = false
  @Published private(set) var sendingChat = false
  @Published private(set) var chatNotice: String?
  private var savedIDs: Set<UUID> = []
  private let chats: ChatService?
  /// Chats de prueba del JSON: con chat remoto no se muestran, pero save() los conserva intactos.
  private var localConversations: [Conversation] = []
  private var pendingSend: (chat: UUID, body: String, messageID: UUID)?
  static let maxMessageLength = 2000

  init(service: LocalDataService = LocalDataService(), displayName: String? = nil, remote: PublicationService? = nil,
       chats: ChatService? = nil) {
    self.remote = remote
    self.chats = chats
    self.displayName = displayName
    self.service = service
    do {
      if let data = try service.load() {
        materials = data.materials
        savedIDs = Set(data.materials.filter(\.saved).map(\.id))
        seenDates = data.seen ?? [:]
        districts = data.districts ?? [:]
        if remote != nil { cloudNotice = "Copia local: desliza hacia abajo para actualizar." }
        if chats == nil { conversations = data.conversations } else { localConversations = data.conversations }
      } else {
        materials = remote == nil ? DemoData.samples : []
      }
    } catch {
      self.error =
        "No se pudieron recuperar los datos locales. No se sobrescribirán hasta guardar un cambio."
    }
  }

  func reload() async {
    guard let remote, !isLoading, !isPublishing, !updatingStatus else { return }
    isLoading = true
    defer { isLoading = false }
    do {
      let fetched = try await remote.list()
      materials = fetched.map { item in
        var result = item
        result.saved = savedIDs.contains(item.id)
        return result
      }
      cloudNotice = nil
      save()
    } catch {
      cloudNotice = "No se pudo actualizar. Los datos visibles pueden estar desactualizados."
      self.error = error.localizedDescription
    }
  }

  var ownMaterials: [Material] { materials.filter(\.mine) }
  var savedMaterials: [Material] { materials.filter(\.saved) }
  var deliveredCount: Int { ownMaterials.filter { $0.status == "Entregado" }.count }

  func material(id: UUID) -> Material? { materials.first { $0.id == id } }
  func conversation(id: UUID) -> Conversation? { conversations.first { $0.id == id } }

  /// Mi distrito por cuenta (en la demo, una clave fija). No va a Supabase.
  var myDistrict: String? { districts[account ?? "demo"] }

  func setMyDistrict(_ district: String?) {
    guard district == nil || District.all.contains(district!) else { return }
    districts[account ?? "demo"] = district
    save()
  }

  @discardableResult private func save() -> Bool {
    do { try service.save(LocalData(materials: materials, conversations: chats == nil ? conversations : localConversations,
      seen: seenDates, districts: districts))
      return true
    } catch {
      self.error = "No se pudieron guardar los cambios: \(error.localizedDescription)"
      return false
    }
  }

  func publish(_ material: Material) async -> Bool {
    guard !isPublishing, !isLoading, !updatingStatus else { return false }
    isPublishing = true
    defer { isPublishing = false }
    do {
      var ownedMaterial: Material
      if let remote { ownedMaterial = try await remote.publish(material) }
      else {
        ownedMaterial = material
        if let displayName { ownedMaterial.owner = displayName }
      }
      materials.removeAll { $0.id == ownedMaterial.id }
      materials.insert(ownedMaterial, at: 0)
      save()
      return true
    } catch {
      self.error = error.localizedDescription
      return false
    }
  }

  var publicationBusy: Bool { isPublishing || isLoading || updatingStatus }

  private func editableIndex(_ id: UUID) -> Int? {
    guard !publicationBusy else {
      error = "Espera a que termine la operación en curso."
      return nil
    }
    guard let index = materials.firstIndex(where: { $0.id == id && $0.mine &&
      ["Disponible", "Reservado"].contains($0.status) }) else {
      error = "Solo puedes cambiar tus publicaciones disponibles o reservadas."
      return nil
    }
    return index
  }

  func updateMaterial(_ item: Material, newPhoto: Data?) async -> Bool {
    guard let index = editableIndex(item.id) else { return false }
    isPublishing = true
    defer { isPublishing = false }
    do {
      var updated = materials[index]
      if let remote {
        updated = try await remote.update(item, newPhoto: newPhoto)
      } else {
        updated.title = item.title
        updated.description = item.description
        updated.category = item.category
        updated.icon = item.category == "Electrónica" ? "cpu.fill" : "shippingbox.fill"
        updated.measurements = item.measurements
        updated.zone = item.zone
        if let newPhoto { updated.photo = newPhoto }
      }
      let original = materials[index]
      updated.saved = original.saved
      materials[index] = updated
      let previousChats = conversations
      if chats == nil {
        for i in conversations.indices where conversations[i].materialID == item.id {
          conversations[i].title = updated.title
        }
      }
      if !save(), remote == nil {
        materials[index] = original
        conversations = previousChats
        return false
      }
      return true
    } catch {
      self.error = error.localizedDescription
      return false
    }
  }

  func removeMaterial(id: UUID) async -> Bool {
    guard let index = editableIndex(id) else { return false }
    isPublishing = true
    defer { isPublishing = false }
    do {
      if let remote { try await remote.remove(id: id) }
      let original = materials.remove(at: index)
      if !save(), remote == nil {
        materials.insert(original, at: index)
        return false
      }
      savedIDs.remove(id)
      return true
    } catch {
      self.error = error.localizedDescription
      return false
    }
  }

  func toggleSaved(id: UUID) {
    guard let index = materials.firstIndex(where: { $0.id == id }) else { return }
    materials[index].saved.toggle()
    if materials[index].saved { savedIDs.insert(id) } else { savedIDs.remove(id) }
    save()
  }

  func setStatus(_ status: String, for id: UUID) async {
    guard !updatingStatus, !isPublishing, !isLoading, ["Disponible", "Reservado", "Entregado"].contains(status),
      materials.contains(where: { $0.id == id && $0.mine }) else { return }
    updatingStatus = true
    defer { updatingStatus = false }
    do {
      if let remote { try await remote.setStatus(status, id: id) }
      if let index = materials.firstIndex(where: { $0.id == id }) {
        materials[index].status = status
        save()
      }
    } catch { self.error = error.localizedDescription }
  }

  private func isCancellation(_ error: Error) -> Bool {
    error is CancellationError || (error as? URLError)?.code == .cancelled
  }

  /// Une por id y ordena por fecha: una respuesta tardía nunca borra mensajes más nuevos.
  private func merged(_ old: [ChatMessage], _ new: [ChatMessage]) -> [ChatMessage] {
    var byID = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
    for message in new { byID[message.id] = message }
    return byID.values.sorted { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }
  }

  /// Sin peticiones solapadas: quien llega con otra en curso espera a esa. `quiet` no deja aviso de error.
  func loadConversations(quiet: Bool = false) async {
    guard chats != nil else { return }
    if let running = loadTask { await running.value; return }
    let task = Task { [self] in
      await fetchConversations(quiet: quiet)
      loadTask = nil
    }
    loadTask = task
    await task.value
  }

  private func fetchConversations(quiet: Bool) async {
    guard let chats else { return }
    do {
      applyConversations(try await chats.conversations())
      if !quiet { chatNotice = nil }
    } catch where !isCancellation(error) {
      if !quiet { chatNotice = "No se pudieron actualizar los mensajes." }
    } catch {}
  }

  /// Mezcla lo recibido con lo cargado (conserva mensajes viejos) y no publica si nada cambió.
  func applyConversations(_ fetched: [Conversation]) {
    var result = fetched.map { item -> Conversation in
      var item = item
      if let old = conversation(id: item.id) { item.messages = merged(old.messages, item.messages) }
      return item
    }
    result += conversations.filter { old in !fetched.contains { $0.id == old.id } }
    if result != conversations { conversations = result }
    if let viewingChatID { markSeen(viewingChatID) }
    announceNew()
  }

  // MARK: No leídas (shortcut: solo con la app abierta; un push real necesita APNs)

  private var account: String? { chats?.userID.uuidString }

  func isUnread(_ chat: Conversation) -> Bool {
    guard let account else { return false }
    let seen = seenDates[account]?[chat.id.uuidString]
    if let last = chat.messages.last {
      return !last.outgoing && (seen.map { last.date > $0 } ?? true)
    }
    guard chat.ownsMaterial, let created = chat.createdAt else { return false }
    return seen.map { created > $0 } ?? true
  }

  var unreadCount: Int { conversations.filter(isUnread).count }

  /// Guarda la fecha del servidor del último elemento; solo escribe a disco si cambió.
  func markSeen(_ id: UUID) {
    guard let account, let chat = conversation(id: id),
      let stamp = chat.messages.last?.date ?? chat.createdAt else { return }
    if let old = seenDates[account]?[id.uuidString], old >= stamp { return }
    seenDates[account, default: [:]][id.uuidString] = stamp
    if let banner, banner.chatIDs == [id] { self.banner = nil }
    save()
  }

  func setViewing(_ id: UUID, active: Bool = true) {
    if active {
      viewingChatID = id
      markSeen(id)
    } else if viewingChatID == id {
      viewingChatID = nil
    }
  }

  func dismissBanner() { banner = nil }

  func openFromBanner() {
    guard let banner else { return }
    pendingChatID = banner.chatIDs.count == 1 ? banner.chatIDs.first : nil
    self.banner = nil
  }

  private func announceNew() {
    let fresh = conversations.filter { isUnread($0) && $0.id != viewingChatID }
      .map { ($0, "\($0.id)|\($0.messages.last?.id.uuidString ?? "interes")") }
      .filter { !announced.contains($0.1) }
    guard !fresh.isEmpty else { return }
    announced.formUnion(fresh.map(\.1))
    let text: String
    if fresh.count == 1, let chat = fresh.first?.0 {
      text = chat.messages.isEmpty
        ? "A \(chat.person) le interesa \(chat.title)" : "\(chat.person) te escribió por \(chat.title)"
    } else {
      text = "Tienes \(fresh.count) conversaciones nuevas"
    }
    banner = ChatBanner(text: text, chatIDs: fresh.map(\.0.id))
  }

  func refreshMessages(in id: UUID) async {
    guard let chats else { return }
    do {
      let fetched = try await chats.messages(in: id)
      if let index = conversations.firstIndex(where: { $0.id == id }) {
        conversations[index].messages = merged(conversations[index].messages, fetched)
      }
      if viewingChatID == id { markSeen(id) }
      chatNotice = nil
    } catch where !isCancellation(error) {
      chatNotice = "No se pudo actualizar la conversación."
    } catch {}
  }

  func openChat(for material: Material) async -> UUID? {
    guard !openingChat else { return nil }
    if let chat = conversations.first(where: { $0.materialID == material.id }) { return chat.id }
    guard let chats else {
      guard self.material(id: material.id) != nil else { return nil }
      let chat = Conversation(materialID: material.id, title: material.title, person: material.owner)
      conversations.append(chat)
      save()
      return chat.id
    }
    openingChat = true
    defer { openingChat = false }
    if material.status != "Disponible" {
      // Puede existir un chat en el servidor que aún no se cargó.
      await loadConversations()
      if let chat = conversations.first(where: { $0.materialID == material.id }) { return chat.id }
      error = "Solo se puede abrir un chat de materiales Disponibles. Este material está \(material.status.lowercased())."
      return nil
    }
    do {
      let id = try await chats.open(material)
      if conversation(id: id) == nil { await loadConversations() }
      if conversation(id: id) == nil {
        conversations.append(Conversation(id: id, materialID: material.id, title: material.title, person: material.owner))
      }
      return id
    } catch where !isCancellation(error) {
      self.error = error.localizedDescription
      return nil
    } catch { return nil }
  }

  func send(_ body: String, to id: UUID) async -> Bool {
    let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !sendingChat, conversations.contains(where: { $0.id == id }) else { return false }
    guard trimmed.count <= Self.maxMessageLength else {
      error = "El mensaje es demasiado largo (máximo \(Self.maxMessageLength) caracteres)."
      return false
    }
    guard let chats else {
      conversations[conversations.firstIndex { $0.id == id }!].messages.append(ChatMessage(body: trimmed, outgoing: true))
      save()
      return true
    }
    sendingChat = true
    defer { sendingChat = false }
    // Un reintento del mismo texto tras un fallo reutiliza el id para que el servidor no duplique.
    let messageID = pendingSend.flatMap { $0.chat == id && $0.body == trimmed ? $0.messageID : nil } ?? UUID()
    pendingSend = (id, trimmed, messageID)
    do {
      try await chats.send(trimmed, messageID: messageID, to: id)
    } catch {
      if !isCancellation(error) { self.error = error.localizedDescription }
      return false
    }
    pendingSend = nil
    await refreshMessages(in: id)
    return true
  }
}


// La demo y el formulario comparten el formato histórico «Distrito · punto».
extension District {
  static func editingFields(_ zone: String) -> (district: String, point: String) {
    let district = detect(zone) ?? ""
    if let head = zone.components(separatedBy: separator).first, head != zone,
       all.contains(where: { $0.compare(head, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) {
      return (district, point(zone))
    }
    return (district, zone)
  }
}
