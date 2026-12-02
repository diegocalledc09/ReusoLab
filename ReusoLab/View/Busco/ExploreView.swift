import SwiftUI

struct ExploreView: View {
  @StateObject private var filters = ExploreViewModel()
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var choosingDistrict = false
  @Namespace private var zoom
  var results: [Material] { filters.results(in: viewModel.materials, district: viewModel.myDistrict) }
  /// Con un solo resultado la tarjeta ocupa todo el ancho.
  private var columns: [GridItem] {
    Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: results.count == 1 ? 1 : 2)
  }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        Group {
          if let notice = viewModel.cloudNotice {
            Text(notice).font(.caption).foregroundStyle(AppTheme.textSecondary)
          }
          Text("Lo que sobra hoy, sirve mañana.").font(.title2.bold())
          searchField
        }.padding(.horizontal, 16)
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 8) {
            Button {
              if filters.nearbyOnly { filters.nearbyOnly = false }
              else if viewModel.myDistrict == nil { choosingDistrict = true }
              else { filters.nearbyOnly = true }
            } label: {
              Label("En mi distrito", systemImage: "mappin.and.ellipse")
            }.buttonStyle(ReusoChipStyle(selected: filters.nearbyOnly))
              .accessibilityAddTraits(filters.nearbyOnly ? .isSelected : [])
            ForEach(MaterialCategory.all, id: \.self) { item in
              Button(item) { filters.category = item }
                .buttonStyle(ReusoChipStyle(selected: filters.category == item))
                .accessibilityAddTraits(filters.category == item ? .isSelected : [])
            }
          }.padding(.horizontal, 16)
        }
        HStack(spacing: 8) {
          Text(results.count == 1 ? "1 material" : "\(results.count) materiales")
            .font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textSecondary)
          if viewModel.isLoading {
            ProgressView().controlSize(.small).accessibilityLabel("Actualizando publicaciones")
          }
        }.padding(.horizontal, 16).frame(minHeight: 20)
        if results.isEmpty {
          VStack(spacing: 8) {
            ReusoEmptyState(
              filters.isFiltering ? "Sin resultados" : "Aún no hay materiales", systemImage: "leaf",
              description: Text(
                nearbyEmpty ? "Aún no hay materiales en \(viewModel.myDistrict ?? "tu distrito")."
                  : filters.isFiltering
                  ? "Prueba otra búsqueda o quita los filtros."
                  : "Cuando alguien publique, lo verás aquí."))
            if filters.isFiltering {
              Button("Quitar filtros") { filters.clear() }
                .buttonStyle(ReusoSecondaryButtonStyle())
            }
          }.padding(.horizontal, 16)
        }
        LazyVGrid(columns: columns, spacing: 12) {
          ForEach(results) { item in
            NavigationLink {
              DetailView(id: item.id, zoom: zoom)
            } label: {
              MaterialCard(
                item: item,
                nearby: viewModel.myDistrict.map { District.isNearby(item.zone, to: $0) },
                photoHeight: results.count == 1 ? 240 : 130,
                reservesTitleSpace: results.count != 1
              ).reusoZoomSource(id: item.id, in: zoom)
            }.buttonStyle(ReusoPressButtonStyle())
          }
        }.padding(.horizontal, 16)
          .animation(reduceMotion ? nil : AppMotion.filter, value: results.map(\.id))
      }.padding(.vertical, 16)
    }.reusoHidesBarOnScroll()
      .reusoScreen().reusoNavigationTitle("ReusoLab").refreshable { await viewModel.reload() }
      .onChange(of: viewModel.myDistrict, initial: true) { _, district in filters.sync(district: district) }
      .sheet(isPresented: $choosingDistrict) { districtSheet }
  }

  /// El filtro «En mi distrito» es lo único que dejó la lista vacía.
  private var nearbyEmpty: Bool {
    filters.nearbyOnly && filters.query.isEmpty && filters.category == "Todos" && viewModel.myDistrict != nil
  }

  private var districtSheet: some View {
    NavigationStack {
      List(District.all, id: \.self) { district in
        Button {
          viewModel.setMyDistrict(district)
          filters.nearbyOnly = true
          choosingDistrict = false
        } label: {
          Text(district).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(AppTheme.textPrimary).listRowBackground(AppTheme.surface)
      }.scrollContentBackground(.hidden).reusoScreen().reusoNavigationTitle("¿En qué distrito estás?")
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { choosingDistrict = false }.buttonStyle(.automatic) } }
    }.presentationDetents([.medium, .large])
  }

  private var searchField: some View {
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass").foregroundStyle(AppTheme.primary)
        .accessibilityHidden(true)
      TextField(
        "Buscar materiales", text: $filters.query,
        prompt: Text("Madera, cables, sensores…").foregroundStyle(AppTheme.textSecondary)
      )
      .textFieldStyle(.plain).submitLabel(.search)
      .accessibilityLabel("Buscar materiales")
      if !filters.query.isEmpty {
        Button {
          filters.query = ""
        } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(AppTheme.textSecondary)
            .frame(width: 44, height: 44)
        }.accessibilityLabel("Borrar búsqueda")
      }
    }.padding(.leading, 12).frame(minHeight: 44)
      .background(AppTheme.inputBackground)
      .clipShape(RoundedRectangle(cornerRadius: 12))
      .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
  }
}
