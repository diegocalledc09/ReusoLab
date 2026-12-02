import SwiftUI

struct OwnView: View {
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  @State private var creating = false
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        if viewModel.isLoading { ProgressView("Actualizando publicaciones…") }
        if let notice = viewModel.cloudNotice {
          Text(notice).font(.caption).foregroundStyle(AppTheme.textSecondary)
        }
        Text("Haz espacio.\nComparte posibilidades.").font(.title.bold())
        Text("Publica lo que ya no usas. Todo se regala.")
          .foregroundStyle(AppTheme.textSecondary)
        Button {
          creating = true
        } label: {
          Label("Ofrecer un material", systemImage: "plus.circle").frame(maxWidth: .infinity)
        }.buttonStyle(ReusoPrimaryButtonStyle()).disabled(viewModel.publicationBusy)
        ForEach(viewModel.ownMaterials) { item in
          NavigationLink {
            DetailView(id: item.id)
          } label: {
            HStack(spacing: 12) {
              MaterialPhoto(item: item).frame(width: 64, height: 64)
                .opacity(item.status == "Entregado" ? 0.5 : 1)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay {
                  RoundedRectangle(cornerRadius: 12).strokeBorder(AppTheme.imageOutline, lineWidth: 1)
                }
              VStack(alignment: .leading, spacing: 6) {
                Text(item.title).font(.subheadline.bold()).foregroundStyle(AppTheme.textPrimary)
                  .lineLimit(2)
                ReusoStatusBadge(status: item.status)
              }
              Spacer(minLength: 0)
              Image(systemName: "chevron.right").foregroundStyle(AppTheme.textSecondary)
                .accessibilityHidden(true)
            }.padding(12).background(AppTheme.surface)
              .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
              .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cardRadius)
                  .strokeBorder(AppTheme.imageOutline, lineWidth: 1)
              }
          }.buttonStyle(ReusoPressButtonStyle())
        }
        if viewModel.ownMaterials.isEmpty {
          ReusoEmptyState(
            "Tu próxima segunda oportunidad", systemImage: "shippingbox",
            description: Text("Los materiales que publiques aparecerán aquí."))
        }
      }.padding(16)
    }.reusoHidesBarOnScroll()
      .reusoScreen().reusoNavigationTitle("Tengo").refreshable { await viewModel.reload() }
      .sheet(isPresented: $creating) {
        NavigationStack { CreateView() }
      }
  }
}
