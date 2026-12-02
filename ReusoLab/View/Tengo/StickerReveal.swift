import SwiftUI

struct StickerReveal: View {
  let photo: Data
  let cutout: UIImage?
  let processing: Bool
  let onReveal: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @State private var original = false
  @State private var scanned = false
  @State private var scanFinished = false
  @State private var revealed = false
  @State private var raised = false

  private var showingSticker: Bool { revealed && !original }

  private var usesScan: Bool { !reduceMotion && !reduceTransparency }
  private var ready: Bool { !processing && (scanFinished || !usesScan) }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if let image = UIImage(data: photo) {
        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240)
          .opacity(showingSticker ? 0 : 1)
          .background {
            if let cutout, showingSticker {
              MaterialSticker(image: cutout, raised: raised && !reduceMotion)
                .scaleEffect(raised && !reduceMotion ? AppMotion.raisedStickerScale : 1)
                .offset(y: raised && !reduceMotion ? -AppMotion.stickerLift : 0)
            }
          }
          .overlay {
            if usesScan && !scanFinished && !revealed {
              GeometryReader { proxy in
                let width = proxy.size.width
                LinearGradient(colors: [AppTheme.surface.opacity(0), AppTheme.surface.opacity(0.6),
                                        AppTheme.surface.opacity(0)],
                               startPoint: .leading, endPoint: .trailing)
                  .frame(width: width / 3)
                  .offset(x: scanned ? width : -width / 3)
              }
              .clipped()
              .accessibilityHidden(true)
              .allowsHitTesting(false)
            }
          }
          .frame(maxWidth: .infinity)
          .background(AppTheme.kraft)
          .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(showingSticker ? "Recorte del material" : "Foto original del material")
      }
      if revealed {
        Button(original ? "Ver recorte" : "Ver foto original") {
          withAnimation(AppMotion.imageFade) { original.toggle() }
        }
        .font(.caption.weight(.semibold))
        .buttonStyle(ReusoLinkButtonStyle())
      }
    }
    .onDisappear { scanned = false }
    .task(id: usesScan) {
      guard usesScan, !scanFinished, !revealed else { return }
      scanned = false
      withAnimation(AppMotion.scan) { scanned = true }
      do { try await Task.sleep(for: .seconds(AppMotion.scanSeconds)) } catch { return }
      scanFinished = true
    }
    .task(id: ready) {
      guard ready, cutout != nil, !revealed else { return }
      withAnimation(AppMotion.imageFade) { revealed = true }
      onReveal()
      guard !reduceMotion else { return }
      do { try await Task.sleep(for: .seconds(AppMotion.imageFadeSeconds)) } catch { return }
      guard !reduceMotion, !original else { return }
      withAnimation(AppMotion.transition) { raised = true } completion: {
        withAnimation(AppMotion.lift) { raised = false }
      }
    }
  }
}

struct MaterialSticker: View {
  let image: UIImage
  var raised = false
  var body: some View {
    let subject = Image(uiImage: image)
    subject.resizable().scaledToFit()
      .background {
        subject.renderingMode(.template).resizable().scaledToFit()
          .foregroundStyle(AppTheme.stickerOutline)
          .shadow(color: AppTheme.stickerOutline, radius: 0, x: -2)
          .shadow(color: AppTheme.stickerOutline, radius: 0, x: 2)
          .shadow(color: AppTheme.stickerOutline, radius: 0, y: -2)
          .shadow(color: AppTheme.stickerOutline, radius: 0, y: 2)
      }
      .shadow(color: AppTheme.stickerShadow, radius: raised ? 9 : 3, y: raised ? 10 : 3)
      .accessibilityHidden(true)
  }
}
