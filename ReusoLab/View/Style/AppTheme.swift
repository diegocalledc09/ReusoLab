import SwiftUI
import UIKit

/// ReusoLab Natural: única fuente de colores, superficies y estilos compartidos.
/// Los tonos suaves son fondos; nunca se utilizan como texto sobre papel.
enum AppTheme {
  static let primary = Color(hex: 0x447A39)
  static let secondary = Color(hex: 0xA3B88C)
  static let kraft = Color(hex: 0xD9BC91)
  static let background = Color(hex: 0xF5F1E6)
  static let surface = Color(hex: 0xFFFCF5)
  static let textPrimary = Color(hex: 0x24452C)
  static let stickerOutline = surface
  static let stickerShadow = textPrimary.opacity(0.28)
  static let leafColors = [primary, secondary, kraft]
  static let textSecondary = Color(hex: 0x53614F)
  static let onPrimary = Color(hex: 0xFFFFFF)
  static let onKraft = textPrimary
  static let border = Color(hex: 0x76846B)
  static let divider = Color(hex: 0xD6D8C9)
  static let error = Color(hex: 0xA12F28)
  static let warning = Color(hex: 0x78501F)
  static let success = primary
  static let inputBackground = surface
  static let chipBackground = kraft
  static let tabBarBackground = surface
  static let disabledBackground = Color(hex: 0xDFE3D6)
  static let disabledForeground = textSecondary
  static let outgoingMessage = Color(hex: 0xE0E9D6)
  static let incomingMessage = surface
  static let placeholderGradient = [secondary.opacity(0.55), kraft.opacity(0.6)]
  static let pressedOpacity = 0.8
  static let floatingShadow = textPrimary.opacity(0.16)
  static let imageOutline = Color.black.opacity(0.08)
  static let cardShadow = textPrimary.opacity(0.09)
  static let cardRadius: CGFloat = 18
  static let badgeAvailable = primary
  static let badgeReserved = warning
  static let badgeDelivered = Color(hex: 0x535753)
  static let floatingBorder = divider.opacity(0.8)

  /// Apariencia de controles nativos usados por SwiftUI y UIKit.
  @MainActor static func configureNativeAppearance() {
    let navigation = UINavigationBarAppearance()
    navigation.configureWithOpaqueBackground()
    navigation.backgroundColor = UIColor(background)
    navigation.titleTextAttributes = [.foregroundColor: UIColor(textPrimary)]
    navigation.largeTitleTextAttributes = [.foregroundColor: UIColor(textPrimary)]
    navigation.shadowColor = UIColor(divider)
    UINavigationBar.appearance().standardAppearance = navigation
    UINavigationBar.appearance().scrollEdgeAppearance = navigation
    UINavigationBar.appearance().compactAppearance = navigation
    UINavigationBar.appearance().tintColor = UIColor(primary)

    let tab = UITabBarAppearance()
    tab.configureWithOpaqueBackground()
    tab.backgroundColor = UIColor(tabBarBackground)
    tab.shadowColor = UIColor(divider)
    for item in [
      tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance,
    ] {
      item.normal.iconColor = UIColor(textSecondary)
      item.normal.titleTextAttributes = [.foregroundColor: UIColor(textSecondary)]
      item.selected.iconColor = UIColor(primary)
      item.selected.titleTextAttributes = [.foregroundColor: UIColor(primary)]
    }
    UITabBar.appearance().standardAppearance = tab
    UITabBar.appearance().scrollEdgeAppearance = tab
    UITabBar.appearance().unselectedItemTintColor = UIColor(textSecondary)

    UISegmentedControl.appearance().selectedSegmentTintColor = UIColor(primary)
    UISegmentedControl.appearance().backgroundColor = UIColor(surface)
    UISegmentedControl.appearance().setTitleTextAttributes(
      [.foregroundColor: UIColor(textPrimary)], for: .normal)
    UISegmentedControl.appearance().setTitleTextAttributes(
      [.foregroundColor: UIColor(onPrimary)], for: .selected)
    UITableView.appearance().backgroundColor = UIColor(background)
    UITableViewCell.appearance().backgroundColor = UIColor(surface)
    UISearchTextField.appearance().backgroundColor = UIColor(inputBackground)
    UISearchTextField.appearance().textColor = UIColor(textPrimary)
    UIPageControl.appearance().currentPageIndicatorTintColor = UIColor(primary)
    UIPageControl.appearance().pageIndicatorTintColor = UIColor(secondary)
  }

  /// La cámara y el selector de fotos conservan el visor y controles internos de Apple.
  @MainActor static func styleCamera(_ controller: UIImagePickerController) {
    controller.overrideUserInterfaceStyle = .light
    controller.view.tintColor = UIColor(primary)
    controller.navigationBar.tintColor = UIColor(primary)
  }
}

extension Color {
  fileprivate init(hex: UInt32) {
    self.init(
      .sRGB, red: Double((hex >> 16) & 255) / 255,
      green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1)
  }
}

struct ReusoScreenStyle: ViewModifier {
  func body(content: Content) -> some View {
    content
      .foregroundStyle(AppTheme.textPrimary)
      .tint(AppTheme.primary)
      .scrollContentBackground(.hidden)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(AppTheme.background.ignoresSafeArea())
      .toolbarBackground(AppTheme.background, for: .navigationBar)
      .toolbarBackground(.visible, for: .navigationBar)
      .toolbarColorScheme(.light, for: .navigationBar)
      .presentationBackground(AppTheme.background)
      .preferredColorScheme(.light)
  }
}

extension View {
  func reusoScreen() -> some View { modifier(ReusoScreenStyle()) }
  func reusoFieldError(_ invalid: Bool) -> some View {
    overlay {
      if invalid {
        RoundedRectangle(cornerRadius: 12).strokeBorder(AppTheme.error, lineWidth: 2)
          .padding(.horizontal, -10).padding(.vertical, -8)
          .allowsHitTesting(false)
      }
    }
  }

  func reusoNavigationTitle(_ title: String) -> some View {
    navigationTitle(title).navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .principal) {
          Text(title).font(.headline).foregroundStyle(AppTheme.textPrimary)
        }
      }
  }
}

struct ReusoPrimaryButtonStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isEnabled) private var isEnabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.fontWeight(.semibold)
      .foregroundStyle(isEnabled ? AppTheme.onPrimary : AppTheme.disabledForeground)
      .padding(.horizontal, 16)
      .frame(minWidth: 44, minHeight: 50)
      .background(isEnabled ? AppTheme.primary : AppTheme.disabledBackground)
      .clipShape(RoundedRectangle(cornerRadius: 14))
      .opacity(configuration.isPressed ? AppTheme.pressedOpacity : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? AppMotion.pressedScale : 1)
      .animation(reduceMotion ? nil : AppMotion.press, value: configuration.isPressed)
  }
}

struct ReusoSecondaryButtonStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isEnabled) private var isEnabled
  var selected = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(
        !isEnabled
          ? AppTheme.disabledForeground : selected ? AppTheme.onPrimary : AppTheme.textPrimary
      )
      .padding(.horizontal, 16).frame(minWidth: 44, minHeight: 50)
      .background(
        !isEnabled
          ? AppTheme.disabledBackground : selected ? AppTheme.primary : AppTheme.surface
      )
      .clipShape(RoundedRectangle(cornerRadius: 14))
      .overlay {
        if !selected {
          RoundedRectangle(cornerRadius: 14).strokeBorder(AppTheme.divider)
        }
      }
      .opacity(configuration.isPressed ? AppTheme.pressedOpacity : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? AppMotion.pressedScale : 1)
      .animation(reduceMotion ? nil : AppMotion.press, value: configuration.isPressed)
  }
}

struct ReusoLinkButtonStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isEnabled) private var isEnabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(
        !isEnabled
          ? AppTheme.disabledForeground
          : configuration.role == .destructive ? AppTheme.error : AppTheme.primary
      )
      .frame(minWidth: 44, minHeight: 44)
      .contentShape(Rectangle())
      .opacity(configuration.isPressed ? AppTheme.pressedOpacity : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? AppMotion.pressedScale : 1)
      .animation(reduceMotion ? nil : AppMotion.press, value: configuration.isPressed)
  }
}

struct ReusoTextFieldStyle: TextFieldStyle {
  func _body(configuration: TextField<Self._Label>) -> some View {
    configuration.foregroundStyle(AppTheme.textPrimary)
      .padding(12).frame(minHeight: 44)
      .background(AppTheme.inputBackground)
      .clipShape(RoundedRectangle(cornerRadius: 12))
      .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
  }
}

/// Estado vacío sin colores secundarios implícitos del sistema.
struct ReusoEmptyState: View {
  let title: String
  let systemImage: String
  var description: Text?
  init(_ title: String, systemImage: String, description: Text? = nil) {
    self.title = title
    self.systemImage = systemImage
    self.description = description
  }
  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: systemImage).font(.system(size: 40)).foregroundStyle(AppTheme.primary)
      Text(title).font(.title3.bold()).foregroundStyle(AppTheme.textPrimary)
      if let description { description.font(.subheadline).foregroundStyle(AppTheme.textSecondary) }
    }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(24)
  }
}

struct ReusoChipStyle: ButtonStyle {
  let selected: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(selected ? AppTheme.onPrimary : AppTheme.textPrimary)
      .padding(.horizontal, 14)
      .frame(minWidth: 44, minHeight: 44)
      .background(selected ? AppTheme.primary : AppTheme.surface, in: Capsule())
      .overlay { if !selected { Capsule().strokeBorder(AppTheme.divider) } }
      .contentShape(Capsule())
      .scaleEffect(configuration.isPressed && !reduceMotion ? AppMotion.pressedScale : 1)
      .opacity(configuration.isPressed ? AppTheme.pressedOpacity : 1)
      .animation(reduceMotion ? nil : AppMotion.press, value: configuration.isPressed)
      .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

struct ReusoStatusBadge: View {
  let status: String

  private var appearance: (color: Color, icon: String) {
    switch status {
    case "Disponible": (AppTheme.badgeAvailable, "circle.fill")
    case "Reservado": (AppTheme.badgeReserved, "clock")
    case "Entregado": (AppTheme.badgeDelivered, "checkmark.circle")
    default: (AppTheme.textSecondary, "info.circle")
    }
  }

  var body: some View {
    HStack(spacing: 4) {
      Image(systemName: appearance.icon).imageScale(appearance.icon == "circle.fill" ? .small : .medium)
        .font(appearance.icon == "circle.fill" ? .system(size: 7) : .caption)
        .accessibilityHidden(true)
      Text(status)
    }
      .font(.caption.weight(.semibold))
      .foregroundStyle(appearance.color)
      .padding(.horizontal, 10).padding(.vertical, 5)
      .background(appearance.color.opacity(0.08), in: Capsule())
  }
}

struct ReusoAvatar: View {
  let name: String
  var size: CGFloat = 44

  private var initials: String {
    let words = name.split(whereSeparator: { $0.isWhitespace })
    guard let first = words.first?.first else { return "" }
    let last = words.count > 1 ? words.last?.first : nil
    return [first, last].compactMap { $0 }.map(String.init).joined().uppercased()
  }

  var body: some View {
    ZStack {
      Circle().fill(AppTheme.outgoingMessage)
      if initials.isEmpty {
        Image(systemName: "person")
      } else {
        Text(initials).font(.headline).lineLimit(1).minimumScaleFactor(0.5)
          .padding(4)
      }
    }
    .frame(width: size, height: size)
    .foregroundStyle(AppTheme.textPrimary)
    .accessibilityHidden(true)
  }
}
