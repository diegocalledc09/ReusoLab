import PhotosUI
import SwiftUI
import UIKit

struct CreateView: View {
  @StateObject private var form: CreateMaterialViewModel
  @State private var confirmDiscard = false
  @State private var saveFeedback: String?

  init(editing: Material? = nil) {
    _form = StateObject(wrappedValue: CreateMaterialViewModel(editing: editing))
  }
  @EnvironmentObject private var auth: AuthViewModel
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  @Environment(\.dismiss) private var dismiss
  @State private var selection: PhotosPickerItem?
  @State private var camera = false
  @State private var preview = false
  @State private var confirmed = false
  @State private var created = false
  @State private var processedPhoto: Data?
  @State private var sticker: UIImage?
  @State private var lastHapticPhoto: Data?
  @State private var stickerLanded = false
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @State private var photoError = false
  @State private var showErrors = false
  @State private var shake = 0
  @FocusState private var focus: Field?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  private enum Field { case title, description, point }
  private var missing: [String] {
    [(form.titleValid, "título"), (form.descriptionValid, "descripción"), (form.districtValid, "distrito"),
     (form.pointValid, "punto de entrega"), (!form.zoneTooLong, "zona más corta (máximo \(District.maxZoneLength) caracteres)")]
      .filter { !$0.0 }.map(\.1)
  }
  private var saveLabel: String {
    if form.editing != nil { return viewModel.isPublishing ? "Guardando…" : "Guardar cambios" }
    return viewModel.isPublishing ? "Publicando…" : "Publicar material"
  }

  private func saveConfirmedDraft() async {
    saveFeedback = nil
    let saved: Bool
    if form.editing != nil {
      saved = await viewModel.updateMaterial(form.draft, newPhoto: form.photo)
    } else {
      saved = await viewModel.publish(form.draft)
    }
    guard saved else {
      saveFeedback = viewModel.error ?? "Reintenta cuando termine la operación en curso."
      viewModel.error = nil
      return
    }
    preview = false
    withAnimation(reduceMotion ? AppMotion.imageFade : AppMotion.selection) { created = true }
  }

  private func showPreview() {
    guard form.valid else {
      showErrors = true
      shake += 1
      focus = !form.titleValid ? .title : !form.descriptionValid ? .description : !form.pointValid ? .point : nil
      return
    }
    confirmed = false
    saveFeedback = nil
    preview = true
  }
  var body: some View {
    Form {
      Section("Foto") {
        if let photo = form.photo {
          StickerReveal(photo: photo, cutout: processedPhoto == photo ? sticker : nil,
                        processing: processedPhoto != photo) {
            guard form.photo == photo, lastHapticPhoto != photo else { return }
            lastHapticPhoto = photo
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
          }.id(photo)
          Text("El recorte es solo una vista. Se publica la foto original.")
            .font(.caption).foregroundStyle(AppTheme.textSecondary)
          Text("Foto lista · \(photo.count / 1000) KB")
            .font(.caption).foregroundStyle(AppTheme.textSecondary)
        } else if let item = form.editing, item.photo != nil || item.photoURL != nil {
          MaterialPhoto(item: item).frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
            .accessibilityLabel("Foto actual")
        }
        PhotosPicker(selection: $selection, matching: .images) {
          Label("Elegir fotografía", systemImage: "photo")
        }
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
          Button {
            camera = true
          } label: {
            Label("Tomar foto", systemImage: "camera")
          }
        }
      }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      if form.editing == nil {
        Section("Ayuda con IA") {
          Toggle("Rellenar al elegir una foto", isOn: $form.automaticAnalysis)
          Text("Solo con esta opción activa, la foto se envía a Gemini (IA de Google) para sugerir título, categoría y descripción. Si la desactivas, no se envía. Tú corriges lo que quieras.")
            .font(.caption).foregroundStyle(AppTheme.textSecondary)
          if form.isAnalyzing {
            ProgressView("Analizando el material…").tint(AppTheme.primary)
          }
          if let message = form.aiMessage {
            Text(message).font(.caption)
              .foregroundStyle(form.aiFailed ? AppTheme.error : AppTheme.textSecondary)
          }
          if form.aiFailed && form.automaticAnalysis {
            Button("Reintentar análisis") { form.retryAnalysis() }
              .disabled(form.isAnalyzing || form.photo == nil)
          }
        }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      }
      Section("Datos") {
        TextField(
          "Título *", text: $form.title,
          prompt: Text("Título *").foregroundStyle(AppTheme.textSecondary)
        ).focused($focus, equals: .title).reusoFieldError(showErrors && !form.titleValid)
        Picker("Categoría", selection: $form.category) {
          ForEach(Array(MaterialCategory.all.dropFirst()), id: \.self) { Text($0) }
        }
        TextField(
          "Descripción y estado *", text: $form.description,
          prompt: Text("Descripción y estado *").foregroundStyle(AppTheme.textSecondary),
          axis: .vertical
        ).lineLimit(3...6).focused($focus, equals: .description)
          .reusoFieldError(showErrors && !form.descriptionValid)
        TextField(
          "Medidas aproximadas · opcional", text: $form.measurements,
          prompt: Text("Medidas aproximadas · opcional").foregroundStyle(AppTheme.textSecondary))
        Picker("Distrito *", selection: $form.district) {
          Text("Elige un distrito").tag("")
          ForEach(District.all, id: \.self) { Text($0).tag($0) }
        }.reusoFieldError(showErrors && !form.districtValid)
        TextField(
          "Punto público de entrega *", text: $form.point,
          prompt: Text("Punto público de entrega *").foregroundStyle(AppTheme.textSecondary)
        ).focused($focus, equals: .point).reusoFieldError(showErrors && !(form.pointValid && !form.zoneTooLong))
        Text("Usa un punto público, no tu dirección exacta.")
          .font(.caption).foregroundStyle(AppTheme.textSecondary)
        LabeledContent("Modalidad", value: "Gratis")
      }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      Section {
        VStack(spacing: 8) {
          Button {
            showPreview()
          } label: {
            Text("Ver vista previa").frame(maxWidth: .infinity)
          }.buttonStyle(ReusoPrimaryButtonStyle()).disabled(form.isAnalyzing)
            .reusoErrorFeedback(trigger: shake)
          if showErrors && !form.valid {
            Text("Falta: \(missing.joined(separator: ", ")).").font(.caption)
              .foregroundStyle(AppTheme.error)
          }
        }
      }.listRowBackground(AppTheme.background)
    }.reusoScreen().reusoNavigationTitle(form.editing == nil ? "Ofrecer material" : "Editar material").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancelar") {
            if form.hasUnsavedChanges && !created { confirmDiscard = true } else { dismiss() }
          }.buttonStyle(.automatic)
        }
      }
      .interactiveDismissDisabled(form.hasUnsavedChanges && !created)
      .alert("¿Descartar cambios?", isPresented: $confirmDiscard) {
        Button("Descartar cambios", role: .destructive) { dismiss() }
        Button("Seguir editando", role: .cancel) {}
      }
      .task(id: form.photo) { [photo = form.photo] in
        guard let photo, processedPhoto != photo else { return }
        let result = await SubjectCutoutService.cutout(from: photo)
        guard !Task.isCancelled, form.photo == photo else { return }
        sticker = result
        processedPhoto = photo
      }
      .onAppear { if form.editing == nil, form.district.isEmpty, let mine = viewModel.myDistrict { form.district = mine } }
      .task(id: form.analysisKey) { await form.analyzePhoto(auth: auth) }
      .onChange(of: selection) { _, item in
        Task {
          do {
            guard let data = try await item?.loadTransferable(type: Data.self),
              let image = UIImage(data: data)
            else {
              photoError = true
              return
            }
            guard selection == item else { return }
            confirmed = false
            form.setPhoto(image)
          } catch { photoError = true }
        }
      }
      .sheet(isPresented: $camera) { CameraPicker { confirmed = false; form.setPhoto($0) }.ignoresSafeArea() }
      .sheet(isPresented: $preview) {
        NavigationStack {
          ScrollView {
            VStack(alignment: .leading, spacing: 20) {
              MaterialPhoto(item: form.draft).frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
                .overlay {
                  RoundedRectangle(cornerRadius: AppTheme.cardRadius)
                    .strokeBorder(AppTheme.imageOutline, lineWidth: 1)
                }
              Text(form.title).font(.title.bold())
              Text(form.description)
              if form.draft.measurements != "Sin indicar" {
                Label(form.draft.measurements, systemImage: "ruler")
              }
              Label(form.zone, systemImage: "location")
              Text("Gratis").foregroundStyle(AppTheme.primary)
              Toggle("He revisado los datos y su exactitud", isOn: $confirmed)
              Button {
                Task { await saveConfirmedDraft() }
              } label: {
                Text(saveLabel).frame(maxWidth: .infinity)
              }.buttonStyle(ReusoPrimaryButtonStyle()).disabled(!confirmed || viewModel.publicationBusy)
              if let saveFeedback {
                Text(saveFeedback).font(.caption).foregroundStyle(AppTheme.error)
              }
            }.padding()
          }.reusoScreen().reusoNavigationTitle("Vista previa").toolbar {
            Button("Volver") { preview = false }.buttonStyle(.automatic)
              .disabled(viewModel.isPublishing)
          }
        }
        .interactiveDismissDisabled(viewModel.isPublishing)
      }
      .overlay { if created { success } }
      .sensoryFeedback(.success, trigger: created)
      .task(id: created) {
        guard created else { return }
        if voiceOver {
          AccessibilityNotification.Announcement(form.editing == nil ? "¡Material publicado! Lo verás en Tengo." : "Cambios guardados").post()
          return
        }
        try? await Task.sleep(for: AppMotion.successHold)
        if !Task.isCancelled { dismiss() }
      }
      .alert("No se pudo cargar la foto", isPresented: $photoError) {
        Button("Entendido", role: .cancel) {}
      } message: {
        Text("Prueba con otra imagen o continúa sin fotografía.")
      }
  }

  private var success: some View {
    GeometryReader { geometry in
      ScrollView {
        VStack(spacing: 12) {
          if form.editing == nil, processedPhoto == form.photo, let sticker {
            let size = min(180, geometry.size.height * 0.34, max(0, geometry.size.width - 80))
            MaterialSticker(image: sticker)
              .frame(width: size, height: size)
              .rotationEffect(stickerLanded || reduceMotion ? .zero : AppMotion.stickerTilt)
              .offset(y: stickerLanded || reduceMotion ? 0 : -AppMotion.stickerDrop)
              .opacity(stickerLanded ? 1 : 0)
              .padding(12)
              .background(AppTheme.kraft, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius))
              .overlay(alignment: .bottomTrailing) {
                Image(systemName: "checkmark.circle.fill").font(.title)
                  .foregroundStyle(AppTheme.primary, AppTheme.surface)
                  .background(AppTheme.surface, in: Circle()).padding(8)
              }
              .onAppear {
                withAnimation(reduceMotion ? AppMotion.imageFade : AppMotion.lift) {
                  stickerLanded = true
                }
              }
              .accessibilityHidden(true)
          } else {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 64))
              .foregroundStyle(AppTheme.primary).accessibilityHidden(true)
          }
          Text(form.editing == nil ? "¡Material publicado!" : "Cambios guardados").font(.title3.bold())
          if form.editing == nil { Text("Lo verás en Tengo.").foregroundStyle(AppTheme.textSecondary) }
          Button("Listo") { dismiss() }.buttonStyle(ReusoPrimaryButtonStyle())
        }
        .padding(24).frame(maxWidth: .infinity)
        .frame(minHeight: geometry.size.height)
      }
    }
    .background(AppTheme.background)
    .transition(.opacity)
    .accessibilityElement(children: .contain)
  }
}
