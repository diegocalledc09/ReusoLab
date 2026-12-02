import SwiftUI

extension Date {
  /// «Hoy», «Ayer» o la fecha.
  var reusoDayLabel: String {
    let calendar = Calendar.current
    if calendar.isDateInToday(self) { return "Hoy" }
    if calendar.isDateInYesterday(self) { return "Ayer" }
    return formatted(date: .abbreviated, time: .omitted)
  }
  /// Hora si es de hoy; si no, «Ayer» o la fecha.
  var reusoListLabel: String {
    Calendar.current.isDateInToday(self)
      ? formatted(date: .omitted, time: .shortened) : reusoDayLabel
  }
}

struct ChatsView: View {
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  @State private var openID: UUID?
  var body: some View {
    List {
      if let notice = viewModel.chatNotice {
        Text(notice).font(.caption).foregroundStyle(AppTheme.textSecondary)
      }
      ForEach(viewModel.conversations) { chat in
        NavigationLink {
          ChatView(id: chat.id)
        } label: {
          let unread = viewModel.isUnread(chat)
          HStack(spacing: 12) {
            ReusoAvatar(name: chat.person, size: 44)
            VStack(alignment: .leading, spacing: 3) {
              HStack {
                Text(chat.person).font(.headline).fontWeight(unread ? .heavy : .semibold).lineLimit(1)
                if unread {
                  Circle().fill(AppTheme.primary).frame(width: 10, height: 10).accessibilityHidden(true)
                }
                Spacer()
                if let date = chat.messages.last?.date {
                  Text(date.reusoListLabel).font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                }
              }
              Text(chat.title).font(.caption.weight(.semibold)).lineLimit(1)
              Text(chat.messages.last?.body
                ?? (chat.ownsMaterial ? "Le interesa tu material" : "Aún no hay mensajes")).font(.subheadline)
                .fontWeight(unread ? .semibold : .regular)
                .foregroundStyle(unread ? AppTheme.textPrimary : AppTheme.textSecondary).lineLimit(1)
            }
          }.padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            .accessibilityValue(unread ? "sin leer" : "")
        }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      }
    }.navigationDestination(item: $openID) { ChatView(id: $0) }
      .onChange(of: viewModel.pendingChatID, initial: true) { _, id in
        guard let id else { return }
        viewModel.pendingChatID = nil
        openID = id
      }
      .reusoHidesBarOnScroll().overlay {
      if viewModel.conversations.isEmpty {
        ReusoEmptyState(
          "Una conversación, otra oportunidad", systemImage: "bubble.left.and.bubble.right",
          description: Text("Abre un material y pulsa Me interesa."))
      }
    }.reusoScreen().reusoNavigationTitle("Mensajes")
      .task { await viewModel.loadConversations() }
      .refreshable { await viewModel.loadConversations() }
  }
}
