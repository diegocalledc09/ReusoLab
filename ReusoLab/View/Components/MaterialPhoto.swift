import SwiftUI
import UIKit

struct MaterialPhoto: View {
  let item: Material
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var body: some View {
    // El gradiente manda el tamaño: la imagen va en overlay y se recorta.
    LinearGradient(
      colors: AppTheme.placeholderGradient,
      startPoint: .topLeading, endPoint: .bottomTrailing
    ).overlay {
      if let data = item.photo, let photo = UIImage(data: data) {
        Image(uiImage: photo).resizable().scaledToFill()
      } else if let url = item.photoURL {
        AsyncImage(
          url: url, transaction: Transaction(animation: reduceMotion ? nil : AppMotion.imageFade)
        ) { phase in
          if let image = phase.image { image.resizable().scaledToFill().transition(.opacity) }
          else if phase.error != nil {
            Image(systemName: "photo.badge.exclamationmark").foregroundStyle(AppTheme.textSecondary)
          } else { ProgressView().tint(AppTheme.primary) }
        }
      } else {
        Image(systemName: item.icon).font(.system(size: 44)).foregroundStyle(AppTheme.primary)
      }
    }.clipped().contentShape(Rectangle())
  }
}
