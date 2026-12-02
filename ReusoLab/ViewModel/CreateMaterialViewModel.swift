import Combine
import Foundation
import UIKit

/// Borrador editable, validación y preparación de la fotografía.
@MainActor
final class CreateMaterialViewModel: ObservableObject {
  @Published var title = "" { didSet { titleRevision += 1 } }
  @Published var category = "Maquetas" { didSet { categoryRevision += 1 } }
  @Published var description = "" { didSet { descriptionRevision += 1 } }
  @Published var measurements = ""
  @Published var district = ""
  @Published var point = ""
  @Published var photo: Data?
  @Published var automaticAnalysis = true
  @Published private(set) var isAnalyzing = false
  @Published private(set) var aiMessage: String?
  @Published private(set) var aiFailed = false
  @Published private(set) var retryNumber = 0
  private var titleRevision = 0
  private var categoryRevision = 0
  private var descriptionRevision = 0
  private var analysisID = UUID()
  private var previousSuggestion: MaterialSuggestion?
  private var completedPhoto: Data?
  private var attemptedPhoto: Data?
  private var attemptedRetry = -1

  let editing: Material?

  init(editing: Material? = nil) {
    self.editing = editing
    guard let editing else { return }
    title = editing.title
    category = editing.category
    description = editing.description
    measurements = editing.measurements
    (district, point) = District.editingFields(editing.zone)
  }

  var hasUnsavedChanges: Bool {
    guard let editing else { return false }
    let initial = District.editingFields(editing.zone)
    return title != editing.title || category != editing.category || description != editing.description
      || measurements != editing.measurements || district != initial.district || point != initial.point || photo != nil
  }

  struct AnalysisKey: Equatable {
    let photo: Data?
    let enabled: Bool
    let retry: Int
  }
  var analysisKey: AnalysisKey {
    AnalysisKey(photo: photo, enabled: automaticAnalysis, retry: retryNumber)
  }
  func retryAnalysis() { retryNumber += 1 }

  func analyzePhoto(auth: AuthViewModel) async {
    guard editing == nil else { return }
    let operation = UUID()
    analysisID = operation
    isAnalyzing = false
    guard automaticAnalysis, let input = photo else {
      aiMessage = nil
      aiFailed = false
      return
    }
    guard input != completedPhoto else { return }
    guard input != attemptedPhoto || attemptedRetry != retryNumber else { return }
    attemptedPhoto = input
    attemptedRetry = retryNumber
    let revisions = (titleRevision, categoryRevision, descriptionRevision)
    let mayFillTitle = title.isEmpty || title == previousSuggestion?.title
    let mayFillDescription = description.isEmpty || description == previousSuggestion?.description
    let mayFillCategory = categoryRevision == 0 || category == previousSuggestion?.category
    isAnalyzing = true
    aiMessage = nil
    aiFailed = false
    defer { if analysisID == operation { isAnalyzing = false } }
    do {
      let token = try await auth.accessToken()
      try Task.checkCancellation()
      let result = try await MaterialAIService().analyze(photo: input, accessToken: token)
      try Task.checkCancellation()
      guard analysisID == operation, photo == input, automaticAnalysis else { return }
      guard result.identifiable else {
        aiMessage = "No pude identificar el material con claridad. Prueba otra foto o completa los campos. " + result.notes
        aiFailed = true
        return
      }
      if mayFillTitle && titleRevision == revisions.0 { title = result.title }
      if mayFillCategory && categoryRevision == revisions.1 { category = result.category }
      if mayFillDescription && descriptionRevision == revisions.2 { description = result.description }
      previousSuggestion = result
      completedPhoto = input
      aiMessage = "Sugerencias listas. Conservamos tus ediciones; revisa los datos antes de publicar. " + result.notes
    } catch {
      guard analysisID == operation else { return }
      if Task.isCancelled {
        attemptedPhoto = nil
        return
      }
      aiFailed = true
      aiMessage = error.localizedDescription
    }
  }

  private func filled(_ text: String) -> Bool {
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }
  var titleValid: Bool { filled(title) }
  var descriptionValid: Bool { filled(description) }
  var districtValid: Bool { !district.isEmpty }
  var pointValid: Bool { filled(point) }
  /// Zona publicada: «Distrito · punto».
  var zone: String { District.zone(district: district, point: point) }
  var zoneTooLong: Bool { zone.count > District.maxZoneLength }
  var zoneValid: Bool { districtValid && pointValid && !zoneTooLong }
  var valid: Bool { titleValid && descriptionValid && zoneValid }
  private let publicationID = UUID()
  var draft: Material {
    Material(
      id: editing?.id ?? publicationID, title: title, category: category, description: description,
      measurements: measurements.isEmpty ? "Sin indicar" : measurements, zone: zone, distance: nil,
      owner: "Tú", icon: category == "Electrónica" ? "cpu.fill" : "shippingbox.fill",
      status: editing?.status ?? "Disponible", mine: true, photo: photo ?? editing?.photo, photoURL: editing?.photoURL)
  }
  func setPhoto(_ image: UIImage) {
    guard image.size.width > 0, image.size.height > 0 else { return }
    let targetBytes = 250_000
    let format = UIGraphicsImageRendererFormat()
    // One output pixel per point, independent of the iPhone's Retina scale.
    format.scale = 1
    format.opaque = true
    var smallest: Data?
    // Keep enough detail for connectors and labels; the size target is not a hard limit.
    for longestSide: CGFloat in [1200, 1000, 800] {
      let ratio = min(1, longestSide / max(image.size.width, image.size.height))
      let size = CGSize(width: max(1, (image.size.width * ratio).rounded()),
                        height: max(1, (image.size.height * ratio).rounded()))
      let resized = UIGraphicsImageRenderer(size: size, format: format).image { context in
        // Flatten transparency on white for JPEG; this is image processing, not UI styling.
        context.cgContext.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(origin: .zero, size: size))
        image.draw(in: CGRect(origin: .zero, size: size))
      }
      for quality: CGFloat in [0.8, 0.7, 0.6, 0.5] {
        guard let data = resized.jpegData(compressionQuality: quality) else { continue }
        if smallest == nil || data.count < smallest!.count { smallest = data }
        if data.count <= targetBytes {
          photo = data
          return
        }
      }
    }
    if let smallest { photo = smallest }
  }

}
