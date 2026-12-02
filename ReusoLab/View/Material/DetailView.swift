import SwiftUI

struct DetailView: View {
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  let id: UUID
  var zoom: Namespace.ID? = nil
  @State private var chatID: UUID?
  @State private var draft = ""
  @State private var confirmingDelivery = false
  @State private var celebrating = false
  @Environment(\.dismiss) private var dismiss
  @State private var editing: Material?
  @State private var confirmingRemoval = false
  @State private var removing = false
  var item: Material? { viewModel.material(id: id) }

  private func showsMeasurements(_ item: Material) -> Bool {
    let text = item.measurements.trimmingCharacters(in: .whitespacesAndNewlines)
    return !text.isEmpty && text != "Sin indicar"
  }

  private func row(_ icon: String, _ text: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Image(systemName: icon).foregroundStyle(AppTheme.primary).frame(width: 32)
        .accessibilityHidden(true)
      Text(text)
    }
  }

  var body: some View {
    Group {
      if let item {
        ScrollView {
          DetailHero(item: item)
          VStack(alignment: .leading, spacing: 16) {
            HStack {
              Text("\(item.category) · Gratis").foregroundStyle(AppTheme.textSecondary)
              Spacer()
              ReusoStatusBadge(status: item.status)
            }.font(.subheadline.bold())
            Text(item.title).font(.title.bold())
            Text(item.description).foregroundStyle(AppTheme.textSecondary)
            VStack(alignment: .leading, spacing: 12) {
              if showsMeasurements(item) { row("ruler", item.measurements) }
              row("mappin.and.ellipse", item.zone)
              HStack(spacing: 12) {
                ReusoAvatar(name: item.owner, size: 32)
                Text(item.owner)
              }
            }
            if item.mine {
              Text("Coordina la entrega en un punto público del campus o de tu zona.")
                .font(.caption).foregroundStyle(AppTheme.textSecondary)
              statusControl(item)
            } else {
              meetingCard(item)
            }
          }.padding(16)
        }
        .coordinateSpace(name: "detailScroll")
        .safeAreaInset(edge: .bottom, spacing: 0) {
          if !item.mine { actions(item) }
        }
      } else if !removing {
        ReusoEmptyState("Material no encontrado", systemImage: "shippingbox")
      }
    }.sensoryFeedback(.selection, trigger: item?.saved)
      .reusoScreen().reusoNavigationTitle("Material").navigationBarTitleDisplayMode(.inline)
      .reusoHidesBar().navigationBarBackButtonHidden(celebrating)
      .navigationDestination(item: $chatID) { ChatView(id: $0, draft: draft) }
      .overlay {
        if celebrating, let item {
          DeliveryMoment(item: item, count: viewModel.deliveredCount) { celebrating = false }
        }
      }
      .toolbar {
        if let item, item.mine, item.status != "Entregado" {
          ToolbarItem(placement: .topBarTrailing) {
            Menu {
              Button("Editar") { editing = item }
              Button("Borrar publicación", role: .destructive) { confirmingRemoval = true }
            } label: {
              Label("Opciones de publicación", systemImage: "ellipsis.circle")
            }.disabled(viewModel.publicationBusy)
          }
        }
      }
      .sheet(item: $editing) { item in NavigationStack { CreateView(editing: item) } }
      .alert("¿Borrar esta publicación?", isPresented: $confirmingRemoval) {
        Button("Borrar publicación", role: .destructive) {
          removing = true
          Task {
            if await viewModel.removeMaterial(id: id) { dismiss() } else { removing = false }
          }
        }
        Button("Cancelar", role: .cancel) {}
      } message: {
        Text("Dejará de aparecer y se quitará su foto. Los chats que ya existen se conservan.")
      }
      .confirmationDialog("¿Marcar como entregado?", isPresented: $confirmingDelivery, titleVisibility: .visible) {
        Button("Marcar como entregado") { Task { await deliver() } }
      }
      .modifier(ZoomIfNeeded(id: id, zoom: zoom))
  }

  private func meetingCard(_ item: Material) -> some View {
    let suggestion = MeetingSuggestion(mine: viewModel.myDistrict, zone: item.zone)
    return VStack(alignment: .leading, spacing: 8) {
      Text("Punto de encuentro sugerido").font(.subheadline.bold())
      Label(suggestion.place, systemImage: "mappin.circle.fill").font(.headline).foregroundStyle(AppTheme.primary)
      Text(suggestion.reason).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
      if viewModel.myDistrict == nil {
        Picker("Mi distrito", selection: Binding(
          get: { "" }, set: { viewModel.setMyDistrict($0.isEmpty ? nil : $0) })
        ) {
          Text("Elegir mi distrito").tag("")
          ForEach(District.all, id: \.self) { Text($0).tag($0) }
        }.pickerStyle(.menu).tint(AppTheme.primary)
      }
      Text("Es solo una sugerencia: acuerden el lugar entre los dos en el chat.").font(.caption)
        .foregroundStyle(AppTheme.textSecondary)
      Button {
        Task {
          let opened = await viewModel.openChat(for: item)
          draft = suggestion.message
          chatID = opened
        }
      } label: {
        Text("Proponer este lugar").frame(maxWidth: .infinity)
      }.buttonStyle(ReusoSecondaryButtonStyle()).disabled(viewModel.openingChat)
    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(AppTheme.surface)
      .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
      .overlay { RoundedRectangle(cornerRadius: AppTheme.cardRadius).strokeBorder(AppTheme.divider, lineWidth: 1) }
  }

  private func statusControl(_ item: Material) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Estado de tu material").font(.subheadline.bold())
      let busy = viewModel.publicationBusy
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) { statusButtons(item, busy: busy) }
        VStack(spacing: 8) { statusButtons(item, busy: busy) }
      }
    }
  }

  @ViewBuilder
  private func statusButtons(_ item: Material, busy: Bool) -> some View {
    ForEach(["Disponible", "Reservado", "Entregado"], id: \.self) { status in
      if status == "Entregado" && item.status != status {
        HoldToDeliverButton(busy: busy, onConfirm: { confirmingDelivery = true }) {
          Task { await deliver() }
        }
      } else {
        Button {
          Task { await viewModel.setStatus(status, for: id) }
        } label: {
          Text(status).lineLimit(1).frame(maxWidth: .infinity)
        }.buttonStyle(ReusoSecondaryButtonStyle(selected: item.status == status))
          .disabled(busy)
          .accessibilityAddTraits(item.status == status ? .isSelected : [])
      }
    }
  }

  /// Solo celebra si el estado quedó guardado como Entregado.
  private func deliver() async {
    await viewModel.setStatus("Entregado", for: id)
    if viewModel.material(id: id)?.status == "Entregado" { celebrating = true }
  }

  private func actions(_ item: Material) -> some View {
    HStack(spacing: 12) {
      Button {
        Task {
          let opened = await viewModel.openChat(for: item)
          draft = ""
          chatID = opened
        }
      } label: {
        Label("Me interesa", systemImage: "bubble.left").frame(maxWidth: .infinity)
      }.buttonStyle(ReusoPrimaryButtonStyle()).disabled(viewModel.openingChat)
      Button {
        viewModel.toggleSaved(id: id)
      } label: {
        Image(systemName: item.saved ? "bookmark.fill" : "bookmark")
          .symbolEffect(.bounce, value: item.saved)
      }.buttonStyle(ReusoSecondaryButtonStyle(selected: item.saved)).frame(width: 50)
        .accessibilityLabel(item.saved ? "Quitar de guardados" : "Guardar material")
    }.padding(.horizontal, 16).padding(.vertical, 8).background(AppTheme.background)
  }
}

private struct ZoomIfNeeded: ViewModifier {
  let id: UUID
  let zoom: Namespace.ID?
  @ViewBuilder func body(content: Content) -> some View {
    if let zoom { content.reusoZoomDestination(id: id, in: zoom) } else { content }
  }
}
