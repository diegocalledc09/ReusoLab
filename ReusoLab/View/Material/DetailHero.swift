import CoreImage
import CoreMotion
import SwiftUI

/// Foto grande con estiramiento al jalar, recorte con parallax y tinte suave de fondo.
struct DetailHero: View {
  let item: Material
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @State private var photo: UIImage?
  @State private var cutout: UIImage?
  @State private var tint: CGImage?
  @State private var loadedKey: PhotoKey?

  private nonisolated static let height: CGFloat = 340

  private func layer(_ image: UIImage) -> some View {
    // Misma construcción para foto y recorte: así quedan alineados.
    Color.clear.overlay { Image(uiImage: image).resizable().scaledToFill() }.clipped()
  }

  var body: some View {
    ZStack(alignment: .top) {
      if let tint {
        Image(decorative: tint, scale: 1).resizable().frame(height: Self.height + 180)
          .opacity(0.25)
          .mask(LinearGradient(colors: [AppTheme.textPrimary, .clear], startPoint: .top, endPoint: .bottom))
          .accessibilityHidden(true)
      }
      ZStack {
        if let photo {
          layer(photo)
          if let cutout {
            TiltedCutout(active: !reduceMotion && scenePhase == .active) {
              layer(cutout).scaleEffect(1.04)
                .shadow(color: AppTheme.stickerShadow, radius: 10, y: 6)
            }
          }
        } else {
          MaterialPhoto(item: item)
        }
      }
      .frame(height: Self.height)
      .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: AppTheme.cardRadius, bottomTrailingRadius: AppTheme.cardRadius))
      // Al jalar hacia abajo la foto se escala desde su borde inferior sin re-renderizar la vista.
      .visualEffect { content, proxy in
        let pull = max(0, proxy.frame(in: .named("detailScroll")).minY)
        return content.scaleEffect((Self.height + pull) / Self.height, anchor: .bottom)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Foto de \(item.title)")
    }
    .frame(height: Self.height, alignment: .top)
    .task(id: PhotoKey(id: item.id, url: item.photoURL, data: item.photo?.hashValue)) { await load(PhotoKey(id: item.id, url: item.photoURL, data: item.photo?.hashValue)) }
  }

  private struct PhotoKey: Hashable {
    let id: UUID
    let url: URL?
    let data: Int?
  }

  private func load(_ key: PhotoKey) async {
    // Al volver del chat la misma foto ya está cargada: no parpadea.
    if loadedKey == key { return }
    photo = nil; cutout = nil; tint = nil
    var data = item.photo
    if data == nil, let url = item.photoURL {
      data = try? await PublicationService.photoData(from: url)
    }
    guard !Task.isCancelled, let data, let image = UIImage(data: data) else { return }
    photo = image
    tint = await Task.detached { Self.averageColor(of: image) }.value
    guard !Task.isCancelled else { return }
    let result = await SubjectCutoutService.cutout(from: data)
    guard !Task.isCancelled else { return }
    cutout = result
    loadedKey = key
  }

  private nonisolated static func averageColor(of image: UIImage) -> CGImage? {
    guard let input = CIImage(image: image) else { return nil }
    let average = input.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: input.extent)])
    return CIContext().createCGImage(average, from: CGRect(x: 0, y: 0, width: 1, height: 1))
  }
}

/// Aísla el desplazamiento a 30 Hz: solo esta subvista se vuelve a dibujar.
private struct TiltedCutout<Content: View>: View {
  let active: Bool
  @ViewBuilder let content: Content
  @StateObject private var tilt = HeroTilt()

  var body: some View {
    content.offset(tilt.offset)
      .onAppear { if active { tilt.start() } }
      .onChange(of: active) { _, on in if on { tilt.start() } else { tilt.stop() } }
      .onDisappear { tilt.stop() }
  }
}

/// Inclinación del teléfono a 30 Hz, filtrada y relativa a la postura inicial.
private final class HeroTilt: ObservableObject {
  @Published var offset = CGSize.zero
  private let manager = CMMotionManager()
  private var reference: CMAttitude?

  func start() {
    guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
    manager.deviceMotionUpdateInterval = 1.0 / 30
    reference = nil
    manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
      guard let self, let attitude = motion?.attitude else { return }
      guard let reference else { reference = attitude.copy() as? CMAttitude; return }
      attitude.multiply(byInverseOf: reference)
      let limit = AppMotion.parallaxDistance
      let target = CGSize(
        width: max(-limit, min(limit, CGFloat(attitude.roll) / 0.35 * limit)),
        height: max(-limit, min(limit, CGFloat(attitude.pitch) / 0.35 * limit)))
      offset = CGSize(
        width: offset.width + (target.width - offset.width) * 0.2,
        height: offset.height + (target.height - offset.height) * 0.2)
    }
  }

  func stop() {
    manager.stopDeviceMotionUpdates()
    reference = nil
    offset = .zero
  }

  deinit { manager.stopDeviceMotionUpdates() }
}
