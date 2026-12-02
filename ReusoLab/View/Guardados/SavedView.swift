import SwiftUI

struct SavedView: View {
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  var body: some View {
    List {
      ForEach(viewModel.savedMaterials) { item in
        NavigationLink {
          DetailView(id: item.id)
        } label: {
          HStack(spacing: 12) {
            MaterialPhoto(item: item).frame(width: 56, height: 56)
              .clipShape(RoundedRectangle(cornerRadius: 12))
              .overlay {
                RoundedRectangle(cornerRadius: 12).strokeBorder(AppTheme.imageOutline, lineWidth: 1)
              }
            VStack(alignment: .leading, spacing: 4) {
              Text(item.title).font(.subheadline.bold()).lineLimit(2)
              ReusoStatusBadge(status: item.status)
              HStack(spacing: 4) {
                Image(systemName: "mappin.and.ellipse").accessibilityHidden(true)
                Text(item.zone).lineLimit(1)
              }.font(.caption).foregroundStyle(AppTheme.textSecondary)
            }
          }.padding(.vertical, 4)
        }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      }
    }.reusoHidesBarOnScroll().overlay {
      if viewModel.savedMaterials.isEmpty {
        ReusoEmptyState(
          "Tus favoritos, a mano", systemImage: "bookmark",
          description: Text("Guarda materiales desde su detalle."))
      }
    }.reusoScreen().reusoNavigationTitle("Guardados")
  }
}
