import SwiftUI

struct MaterialCard: View {
  let item: Material
  /// nil: no se muestra la etiqueta. false: reserva su espacio para igualar las tarjetas de la cuadrícula.
  var nearby: Bool? = nil
  var photoHeight: CGFloat = 130
  var reservesTitleSpace = true
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      MaterialPhoto(item: item).frame(height: photoHeight).overlay(alignment: .topTrailing) {
        Text("GRATIS").font(.caption2.bold()).padding(7).background(AppTheme.kraft).foregroundStyle(
          AppTheme.onKraft
        ).clipShape(Capsule()).padding(8)
      }
      VStack(alignment: .leading, spacing: 6) {
        Text(item.category.uppercased()).font(.caption2.bold()).foregroundStyle(
          AppTheme.textSecondary
        ).lineLimit(1)
        Text(item.title).font(.subheadline.bold()).foregroundStyle(AppTheme.textPrimary)
          .lineLimit(2, reservesSpace: reservesTitleSpace)
        HStack(spacing: 4) {
          Image(systemName: "mappin.and.ellipse").accessibilityHidden(true)
          Text(item.zone).lineLimit(1)
        }.font(.caption2).foregroundStyle(AppTheme.textSecondary)
        if let nearby, nearby || reservesTitleSpace {
          Label("Cerca de ti", systemImage: "location.fill").font(.caption2.bold())
            .foregroundStyle(AppTheme.primary).lineLimit(1)
            .opacity(nearby ? 1 : 0).accessibilityHidden(!nearby)
        }
      }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
    }.background(AppTheme.surface)
      .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
      .overlay {
        RoundedRectangle(cornerRadius: AppTheme.cardRadius)
          .strokeBorder(AppTheme.imageOutline, lineWidth: 1)
      }
      .shadow(color: AppTheme.cardShadow, radius: 8, x: 0, y: 2)
  }
}
