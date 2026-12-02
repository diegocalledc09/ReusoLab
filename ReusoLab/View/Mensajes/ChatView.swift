import SwiftUI

struct ChatView: View {
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  let id: UUID
  @State private var text: String
  init(id: UUID, draft: String = "") {
    self.id = id
    // El borrador solo se pone al abrir; después el texto es del usuario.
    _text = State(initialValue: draft)
  }
  var chat: Conversation? { viewModel.conversation(id: id) }
  private var animation: Animation? { reduceMotion ? nil : AppMotion.transition }
  private func send(_ body: String, clearsField: Bool) {
    Task {
      if await viewModel.send(body, to: id), clearsField,
        text.trimmingCharacters(in: .whitespacesAndNewlines) == body.trimmingCharacters(in: .whitespacesAndNewlines)
      { text = "" }
    }
  }
  /// «¿Nos encontramos en …?» con el lugar sugerido, si el material sigue a la vista.
  private var meetingText: String? {
    guard let chat, !chat.ownsMaterial, let item = viewModel.material(id: chat.materialID) else { return nil }
    return MeetingSuggestion(mine: viewModel.myDistrict, zone: item.zone).message
  }
  /// Mensajes seguidos del mismo autor, con menos de 5 minutos entre sí, forman un grupo.
  private static func sameGroup(_ a: ChatMessage?, _ b: ChatMessage?) -> Bool {
    guard let a, let b else { return false }
    return a.outgoing == b.outgoing && b.date.timeIntervalSince(a.date) < 300
      && Calendar.current.isDate(a.date, inSameDayAs: b.date)
  }
  var body: some View {
    VStack(spacing: 0) {
      if let person = chat?.person {
        Text("Conversación con \(person)").font(.caption).foregroundStyle(AppTheme.textSecondary).padding(.top, 8)
      }
      if let notice = viewModel.chatNotice {
        Text(notice).font(.caption).foregroundStyle(AppTheme.textSecondary).padding(.top, 4)
      }
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(spacing: 0) {
            let messages = chat?.messages ?? []
            ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
              let previous = index > 0 ? messages[index - 1] : nil
              let next = index + 1 < messages.count ? messages[index + 1] : nil
              let startsGroup = !Self.sameGroup(previous, message)
              let endsGroup = !Self.sameGroup(message, next)
              if previous == nil || !Calendar.current.isDate(previous!.date, inSameDayAs: message.date) {
                Text(message.date.reusoDayLabel).font(.caption)
                  .foregroundStyle(AppTheme.textSecondary)
                  .frame(maxWidth: .infinity).padding(.vertical, 12)
              }
              HStack {
                if message.outgoing { Spacer(minLength: 48) }
                VStack(alignment: message.outgoing ? .trailing : .leading, spacing: 2) {
                  Text(message.body).padding(.horizontal, 12).padding(.vertical, 10).background(
                    message.outgoing ? AppTheme.outgoingMessage : AppTheme.incomingMessage
                  ).clipShape(RoundedRectangle(cornerRadius: 16))
                  if endsGroup {
                    Text(message.date.formatted(date: .omitted, time: .shortened)).font(.caption2)
                      .foregroundStyle(AppTheme.textSecondary)
                  }
                }
                if !message.outgoing { Spacer(minLength: 48) }
              }.padding(.top, startsGroup && previous != nil ? 8 : 2).id(message.id)
                .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .bottom)))
            }
          }.padding(.horizontal, 16).padding(.vertical, 8).animation(animation, value: chat?.messages.count)
        }.defaultScrollAnchor(.bottom).onChange(of: chat?.messages.count) { _, _ in
          if let last = chat?.messages.last {
            withAnimation(animation) { proxy.scrollTo(last.id, anchor: .bottom) }
          }
        }
      }.overlay {
        if chat?.messages.isEmpty ?? true {
          Text(chat?.ownsMaterial == true
            ? "A \(chat?.person ?? "la persona") le interesa \(chat?.title ?? "tu material"). Escríbele."
            : "Saluda a \(chat?.person ?? "la persona") y pregunta por \(chat?.title ?? "el material").")
            .font(.subheadline).foregroundStyle(AppTheme.textSecondary)
            .multilineTextAlignment(.center).padding(32)
        }
      }
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 8) {
          ForEach(
            chat?.ownsMaterial == true
              ? ["Sí, sigue disponible", "¿Cuándo puedes recogerlo?", "Nos vemos en el campus", "Ya está reservado"]
              : ["¿Sigue disponible?", "¿Qué medidas tiene?", meetingText ?? "¿Podemos vernos en el campus?"],
            id: \.self
          ) { message in
            Button(message) {
              if message == meetingText { text = message } else { send(message, clearsField: false) }
            }
              .buttonStyle(ReusoChipStyle(selected: false)).font(.subheadline)
              .disabled(viewModel.sendingChat)
          }
        }.padding(.horizontal, 16)
      }
      HStack(spacing: 8) {
        TextField(
          "Escribe un mensaje", text: $text,
          prompt: Text("Escribe un mensaje").foregroundStyle(AppTheme.textSecondary)
        ).textFieldStyle(ReusoTextFieldStyle())
        let canSend = !viewModel.sendingChat
          && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        Button {
          send(text, clearsField: true)
        } label: {
          Image(systemName: "arrow.up").font(.headline.weight(.bold))
            .foregroundStyle(canSend ? AppTheme.onPrimary : AppTheme.disabledForeground)
            .frame(width: 44, height: 44)
            .background(canSend ? AppTheme.primary : AppTheme.disabledBackground)
            .clipShape(Circle())
        }.buttonStyle(ReusoPressButtonStyle()).accessibilityLabel("Enviar mensaje")
          .disabled(!canSend)
      }.padding(.horizontal, 16).padding(.vertical, 8)
    }.reusoScreen().reusoNavigationTitle(chat?.title ?? "Conversación")
      .reusoHidesBar()
      .navigationBarTitleDisplayMode(.inline)
      .onChange(of: scenePhase, initial: true) { _, phase in
        viewModel.setViewing(id, active: phase == .active)
      }
      .onDisappear { viewModel.setViewing(id, active: false) }
      .task {
        while !Task.isCancelled {
          await viewModel.refreshMessages(in: id)
          try? await Task.sleep(for: .seconds(4))
        }
      }
  }
}
