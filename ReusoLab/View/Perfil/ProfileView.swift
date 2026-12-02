import SwiftUI

struct ProfileView: View {
  @EnvironmentObject private var viewModel: ReusoLabViewModel
  @EnvironmentObject private var auth: AuthViewModel
  @AppStorage("profileName") private var demoName = "Estudiante"
  @State private var confirmingLogout = false

  private func stat(_ value: Int, _ label: String) -> some View {
    VStack(spacing: 4) {
      Text("\(value)").font(.title.bold()).monospacedDigit().foregroundStyle(AppTheme.primary)
      Text(label).font(.caption).foregroundStyle(AppTheme.textSecondary)
    }.frame(maxWidth: .infinity).padding(.vertical, 16).background(AppTheme.surface)
      .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
      .overlay {
        RoundedRectangle(cornerRadius: AppTheme.cardRadius).strokeBorder(AppTheme.divider, lineWidth: 1)
      }
      .accessibilityElement(children: .combine)
  }

  private var plantHint: String {
    guard let left = PlantView.remaining(for: viewModel.deliveredCount) else { return "Tu planta ya está en flor." }
    return "Te \(left == 1 ? "falta 1 entrega" : "faltan \(left) entregas") para la siguiente etapa."
  }

  var body: some View {
    Form {
      Section {
        HStack(spacing: 16) {
          ReusoAvatar(name: auth.profile?.full_name ?? demoName, size: 64)
          VStack(alignment: .leading, spacing: 2) {
            Text(auth.profile?.full_name ?? demoName).font(.title2.bold())
            if let profile = auth.profile {
              Text(profile.email).font(.caption).foregroundStyle(AppTheme.textSecondary)
            }
          }
        }.padding(.vertical, 8).alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        if let profile = auth.profile {
          if profile.email.lowercased().hasSuffix("@tecsup.edu.pe") {
            LabeledContent("Institución", value: profile.institution)
          } else {
            LabeledContent("Acceso", value: "Cuenta de demostración")
          }
        } else {
          TextField(
            "Tu nombre en la demo", text: $demoName,
            prompt: Text("Tu nombre en la demo").foregroundStyle(AppTheme.textSecondary))
          Text("Esta demostración no crea una cuenta ni verifica un correo.").font(.caption)
            .foregroundStyle(AppTheme.textSecondary)
        }
      }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      Section {
        HStack(spacing: 16) {
          PlantView(deliveries: viewModel.deliveredCount).frame(width: 96)
          VStack(alignment: .leading, spacing: 4) {
            Text("Tu planta crece con cada entrega").font(.headline)
            Text(plantHint).font(.caption).foregroundStyle(AppTheme.textSecondary)
          }
        }.padding(.vertical, 4)
      }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      Section("Mi distrito") {
        Picker("Distrito", selection: Binding(
          get: { viewModel.myDistrict ?? "" }, set: { viewModel.setMyDistrict($0.isEmpty ? nil : $0) })
        ) {
          Text("Sin elegir").tag("")
          ForEach(District.all, id: \.self) { Text($0).tag($0) }
        }
        Text("Se guarda solo en este iPhone. Nadie más lo ve.").font(.caption)
          .foregroundStyle(AppTheme.textSecondary)
      }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      Section {
        Button(role: .destructive) {
          confirmingLogout = true
        } label: {
          Label(
            auth.isDemo ? "Salir de la demostración" : "Cerrar sesión",
            systemImage: "rectangle.portrait.and.arrow.right"
          ).frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(AppTheme.error)
        }.disabled(auth.isBusy)
        if let message = auth.message {
          Text(message).font(.caption).foregroundStyle(AppTheme.textSecondary)
        }
      } header: {
        // -16: alinea con el borde exterior de las secciones, no con el texto.
        HStack(spacing: 12) {
          stat(viewModel.ownMaterials.count, "Publicados")
          stat(viewModel.deliveredCount, "Entregados")
        }.padding(.horizontal, -16).padding(.bottom, 16).textCase(nil)
      }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
      Section("Acerca de ReusoLab") {
        Text("Materiales académicos con otra oportunidad.")
        Text(
          auth.profile == nil
            ? "En la demostración, las publicaciones, fotos y conversaciones son locales."
            : "Las publicaciones, fotos y conversaciones se guardan en tu cuenta."
        )
        .font(.caption).foregroundStyle(AppTheme.textSecondary)
      }.listRowBackground(AppTheme.surface).listRowSeparatorTint(AppTheme.divider)
    }.reusoHidesBarOnScroll().reusoScreen().reusoNavigationTitle("Mi perfil")
      .confirmationDialog(
        "¿Cerrar esta sesión?", isPresented: $confirmingLogout, titleVisibility: .visible
      ) {
        Button("Cerrar sesión", role: .destructive) { Task { await auth.signOut() } }
      }
  }
}
