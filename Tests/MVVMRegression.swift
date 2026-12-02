import Foundation

@main
struct MVVMRegression {
    @MainActor static func main() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let service = LocalDataService(url: directory.appendingPathComponent("test.json"))
        let model = ReusoLabViewModel(service: service)
        precondition(model.materials.count == 5)
        let filters = ExploreViewModel()
        filters.query = "madera"
        precondition(filters.results(in: model.materials).count == 1)
        filters.query = "zzzz"
        precondition(filters.results(in: model.materials).isEmpty && filters.isFiltering)
        filters.clear()
        precondition(!filters.isFiltering)
        filters.category = "Electrónica"
        precondition(filters.results(in: model.materials).count == 2)

        let original = model.materials[0]
        model.toggleSaved(id: original.id)
        await model.setStatus("Entregado", for: original.id)
        precondition(model.material(id: original.id)?.status == "Disponible")
        var own = original
        own.id = UUID()
        own.mine = true
        own.saved = false
        _ = await model.publish(own)
        await model.setStatus("Reservado", for: own.id)
        precondition(!filters.results(in: model.materials).contains { $0.id == own.id })
        await model.setStatus("Entregado", for: own.id)
        precondition(model.deliveredCount == 1)
        let chatID = await model.openChat(for: original)!
        let again = await model.openChat(for: original)
        precondition(again == chatID)
        let blank = await model.send("  \n", to: chatID)
        let tooLong = await model.send(String(repeating: "a", count: 2001), to: chatID)
        precondition(!blank && !tooLong && model.error != nil)
        model.error = nil
        let first = await model.send("  Hola  ", to: chatID)
        let second = await model.send("Disponible", to: chatID)
        precondition(first && second)
        let restored = ReusoLabViewModel(service: service)
        precondition(restored.materials.count == 6)
        precondition(restored.savedMaterials.count == 1)
        precondition(restored.deliveredCount == 1)
        precondition(restored.conversation(id: chatID)?.messages.first?.body == "Hola")
        precondition(restored.conversation(id: chatID)?.messages.last?.body == "Disponible")
        precondition(restored.error == nil)
        // Con chat remoto los chats locales ni se ven ni se pierden al guardar.
        let remoteChats = ChatService(userID: UUID(), token: { "test" })
        let withChats = ReusoLabViewModel(service: service, chats: remoteChats)
        precondition(withChats.conversations.isEmpty)
        withChats.toggleSaved(id: original.id)
        let afterSave = ReusoLabViewModel(service: service)
        precondition(afterSave.conversation(id: chatID)?.messages.count == 2)
        try unreadChecks(service: service, materialID: original.id)
        try districtChecks(directory: directory)
        await editChecks(directory: directory)
        print("PASS: edición, retiro, distritos, búsqueda, categorías, quitar filtros, guardados, estados, chat y persistencia MVVM.")
    }

    @MainActor static func editChecks(directory: URL) async {
        let service = LocalDataService(url: directory.appendingPathComponent("edit.json"))
        let model = ReusoLabViewModel(service: service)
        let other = model.materials.first { !$0.mine }!
        var draft = other
        draft.mine = true
        draft.title = "Planchas de cartón"
        let editedOther = await model.updateMaterial(draft, newPhoto: nil)
        let removedOther = await model.removeMaterial(id: other.id)
        precondition(!editedOther && !removedOther && model.material(id: other.id)?.title == other.title)

        draft.id = UUID()
        _ = await model.publish(draft)
        await model.setStatus("Reservado", for: draft.id)
        model.toggleSaved(id: draft.id)
        draft.title = "Cartón corrugado"
        let photo = Data([42])
        let edited = await model.updateMaterial(draft, newPhoto: photo)
        let stored = ReusoLabViewModel(service: service).material(id: draft.id)!
        precondition(edited && stored.title == draft.title && stored.saved && stored.photo == photo)
        precondition(stored.status == "Reservado")
        let editedAgain = await model.updateMaterial(draft, newPhoto: nil)
        precondition(editedAgain && model.material(id: draft.id)?.photo == photo)
        await model.setStatus("Entregado", for: draft.id)
        draft.title = "Otro título"
        let editedDelivered = await model.updateMaterial(draft, newPhoto: nil)
        let removedDelivered = await model.removeMaterial(id: draft.id)
        precondition(!editedDelivered && !removedDelivered && model.material(id: draft.id)?.title == stored.title)

        await model.setStatus("Disponible", for: draft.id)
        let chat = await model.openChat(for: stored)!
        let removed = await model.removeMaterial(id: draft.id)
        let restored = ReusoLabViewModel(service: service)
        precondition(removed && restored.material(id: draft.id) == nil && restored.conversation(id: chat) != nil)
        precondition(restored.material(id: other.id)?.title == other.title && restored.savedMaterials.allSatisfy { $0.id != draft.id })
        let sent = await restored.send("Gracias", to: chat)
        precondition(sent)

        precondition(District.editingFields("Cayma · Plaza · puerta") == ("Cayma", "Plaza · puerta"))
        precondition(District.editingFields("Comisaría de Sachaca") == ("Sachaca", "Comisaría de Sachaca"))
        precondition(District.editingFields("Campus · entrada norte") == ("", "Campus · entrada norte"))
    }

    @MainActor static func unreadChecks(service: LocalDataService, materialID: UUID) throws {
        let me = UUID()
        let chats = ChatService(userID: me, token: { "test" })
        let t0 = Date(timeIntervalSince1970: 1_000)
        func incoming(_ at: Double) -> ChatMessage { ChatMessage(body: "Hola", outgoing: false, date: t0.addingTimeInterval(at)) }
        var theirs = Conversation(materialID: materialID, title: "Mouse", person: "Diego", messages: [incoming(10)], isOwner: true, createdAt: t0)
        let mine = Conversation(materialID: materialID, title: "Cable", person: "Ana",
            messages: [ChatMessage(body: "Hola", outgoing: true, date: t0.addingTimeInterval(10))], isOwner: false, createdAt: t0)
        let interest = Conversation(materialID: materialID, title: "Lámpara", person: "Luis", isOwner: true, createdAt: t0.addingTimeInterval(5))
        let requesterEmpty = Conversation(materialID: materialID, title: "Silla", person: "Eva", isOwner: false, createdAt: t0)
        let model = ReusoLabViewModel(service: service, chats: chats)
        model.applyConversations([theirs, mine, interest, requesterEmpty])
        precondition(model.isUnread(theirs) && !model.isUnread(mine))
        precondition(model.isUnread(interest) && !model.isUnread(requesterEmpty))
        precondition(model.unreadCount == 2)
        precondition(model.banner?.text == "Tienes 2 conversaciones nuevas")
        // Mismo mensaje: no se anuncia otra vez; un mensaje ajeno posterior sí.
        model.dismissBanner()
        model.applyConversations([theirs, mine, interest, requesterEmpty])
        precondition(model.banner == nil)
        model.markSeen(theirs.id)
        precondition(!model.isUnread(model.conversation(id: theirs.id)!) && model.unreadCount == 1)
        theirs.messages.append(incoming(20))
        model.applyConversations([theirs])
        precondition(model.isUnread(model.conversation(id: theirs.id)!))
        precondition(model.banner?.text == "Diego te escribió por Mouse")
        // Con el chat abierto se marca vista sola y no hay aviso.
        model.dismissBanner()
        model.setViewing(theirs.id)
        theirs.messages.append(incoming(30))
        model.applyConversations([theirs])
        precondition(!model.isUnread(model.conversation(id: theirs.id)!) && model.banner == nil)
        precondition(model.conversation(id: theirs.id)?.messages.count == 3)
        // Persistencia: las fechas vistas sobreviven a guardar y a reiniciar; JSON viejo sin campos nuevos carga.
        model.markSeen(interest.id)
        model.toggleSaved(id: model.materials[0].id)
        let again = ReusoLabViewModel(service: service, chats: chats)
        again.applyConversations([theirs, interest])
        precondition(!again.isUnread(theirs) && !again.isUnread(interest))
        let other = ReusoLabViewModel(service: service, chats: ChatService(userID: UUID(), token: { "test" }))
        other.applyConversations([theirs])
        precondition(other.isUnread(theirs))
        let old = #"{"materials":[],"conversations":[{"id":"\#(UUID())","materialID":"\#(UUID())","title":"T","person":"P","messages":[]}]}"#
        let decoded = try JSONDecoder().decode(LocalData.self, from: Data(old.utf8))
        precondition(decoded.seen == nil && decoded.conversations[0].isOwner == nil && !decoded.conversations[0].ownsMaterial)
    }

    @MainActor static func districtChecks(directory: URL) throws {
        precondition(District.detect("Yanahuara") == "Yanahuara")
        precondition(District.detect("PLAZA de Sabandía") == "Sabandía" && District.detect("sabandia") == "Sabandía")
        precondition(District.detect("Comisaría de Sachaca") == "Sachaca")
        precondition(District.detect("Cayma · Plaza de Socabaya") == "Cayma")
        precondition(District.detect("Cayma y Yanahuara") == nil)
        precondition(District.detect("Arequipa") == nil && District.detect("Cono Norte · Arequipa") == nil)
        precondition(District.detect("Cusp") == nil && District.detect("Cercados") == nil)
        precondition(District.point("Cayma · Plaza") == "Plaza" && District.point("Comisaría") == "Comisaría")
        // Reglas de la sugerencia.
        let same = MeetingSuggestion(mine: "Cayma", zone: "Cayma · Plaza de Armas")
        precondition(same.place == "Plaza de Armas" && same.reason == "Los dos están en Cayma." && same.isNearby)
        let vague = MeetingSuggestion(mine: "Cayma", zone: "Cayma")
        precondition(vague.place == "Un punto público de Cayma" && vague.isNearby)
        precondition(MeetingSuggestion(mine: "Cayma", zone: "Cayma · Cayma").place == "Un punto público de Cayma")
        precondition(vague.message == "¿Nos encontramos en un punto público de Cayma?")
        precondition(same.message == "¿Nos encontramos en Plaza de Armas?")
        let far = MeetingSuggestion(mine: "Cayma", zone: "Yanahuara")
        precondition(far.place == "Tecsup" && !far.isNearby && !far.reason.contains("cerca"))
        precondition(MeetingSuggestion(mine: nil, zone: "Yanahuara").place == "Tecsup")
        let unknown = MeetingSuggestion(mine: "Cayma", zone: "Cono Norte")
        precondition(unknown.place == "Tecsup" && !unknown.isNearby && unknown.reason.contains("no indica"))
        // Filtro y orden estable.
        func item(_ title: String, _ zone: String) -> Material {
            Material(title: title, category: "Maquetas", description: "d", measurements: "m", zone: zone, owner: "o", icon: "i")
        }
        let list = [item("a", "Yura"), item("b", "Cayma · Plaza"), item("c", "Yura"), item("d", "Cayma")]
        let explore = ExploreViewModel()
        precondition(explore.results(in: list).map(\.title) == ["a", "b", "c", "d"])
        precondition(explore.results(in: list, district: "Cayma").map(\.title) == ["b", "d", "a", "c"])
        explore.nearbyOnly = true
        precondition(explore.isFiltering && explore.results(in: list, district: "Cayma").map(\.title) == ["b", "d"])
        explore.sync(district: nil)
        precondition(!explore.nearbyOnly && !explore.isFiltering)
        // Mi distrito: por cuenta, persiste, JSON viejo carga y no se comparte.
        let service = LocalDataService(url: directory.appendingPathComponent("district.json"))
        let demo = ReusoLabViewModel(service: service)
        precondition(demo.myDistrict == nil)
        demo.setMyDistrict("Nombre falso")
        precondition(demo.myDistrict == nil)
        demo.setMyDistrict("Cayma")
        precondition(ReusoLabViewModel(service: service).myDistrict == "Cayma")
        let me = UUID()
        let mine = ReusoLabViewModel(service: service, chats: ChatService(userID: me, token: { "test" }))
        precondition(mine.myDistrict == nil)
        mine.setMyDistrict("Yura")
        precondition(ReusoLabViewModel(service: service, chats: ChatService(userID: me, token: { "test" })).myDistrict == "Yura")
        precondition(ReusoLabViewModel(service: service, chats: ChatService(userID: UUID(), token: { "test" })).myDistrict == nil)
        precondition(ReusoLabViewModel(service: service).myDistrict == "Cayma")
        let old = try JSONDecoder().decode(LocalData.self, from: Data(#"{"materials":[],"conversations":[]}"#.utf8))
        precondition(old.districts == nil)
    }
}
