import SwiftUI

/// Planta vectorial que crece con las entregas: semilla, brote, hojas y flor.
struct PlantView: View {
  let deliveries: Int
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// Umbrales de entregas para cada etapa (1 brote, 2 hojas, 4 más hojas, 7 flor).
  static let thresholds = [1, 2, 4, 7]

  /// Crecimiento continuo: 0...4 entre los umbrales 0,1,2,4,7 y, desde 7, sigue subiendo sin pasar de 4.6.
  static func growth(for deliveries: Int) -> Double {
    let n = Double(max(0, deliveries))
    let marks: [Double] = [0] + thresholds.map(Double.init)
    if n >= marks[4] { return 4 + 0.6 * (1 - 1 / (1 + n - marks[4])) }
    let i = marks.lastIndex { $0 <= n }!
    return Double(i) + (n - marks[i]) / (marks[i + 1] - marks[i])
  }

  /// Entregas que faltan para la siguiente etapa; nil si ya tiene flor.
  static func remaining(for deliveries: Int) -> Int? {
    thresholds.first { $0 > deliveries }.map { $0 - deliveries }
  }

  var body: some View {
    PlantCanvas(stage: Self.growth(for: deliveries))
      .animation(reduceMotion ? nil : AppMotion.plantGrow, value: deliveries)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Tu planta, \(deliveries) \(deliveries == 1 ? "entrega" : "entregas")")
  }
}

/// `stage` (0...4.6) es continuo: SwiftUI interpola el crecimiento y cada entrega se nota.
private struct PlantCanvas: View, Animatable {
  var stage: Double
  var animatableData: Double {
    get { stage }
    set { stage = newValue }
  }

  private func leaf(from base: CGPoint, angle: Double, length: CGFloat) -> Path {
    var path = Path()
    let tip = CGPoint(x: base.x + cos(angle) * length, y: base.y + sin(angle) * length)
    let side = CGPoint(x: -sin(angle) * length * 0.35, y: cos(angle) * length * 0.35)
    let mid = CGPoint(x: (base.x + tip.x) / 2, y: (base.y + tip.y) / 2)
    path.move(to: base)
    path.addQuadCurve(to: tip, control: CGPoint(x: mid.x + side.x, y: mid.y + side.y))
    path.addQuadCurve(to: base, control: CGPoint(x: mid.x - side.x, y: mid.y - side.y))
    return path
  }

  var body: some View {
    Canvas { context, size in
      let w = size.width, h = size.height
      let soilY = h * 0.74
      let base = CGPoint(x: w / 2, y: soilY)
      let s = stage

      // Maceta
      var pot = Path()
      pot.move(to: CGPoint(x: w * 0.27, y: soilY))
      pot.addLine(to: CGPoint(x: w * 0.73, y: soilY))
      pot.addLine(to: CGPoint(x: w * 0.65, y: h * 0.98))
      pot.addLine(to: CGPoint(x: w * 0.35, y: h * 0.98))
      pot.closeSubpath()
      context.fill(pot, with: .color(AppTheme.kraft))
      context.stroke(pot, with: .color(AppTheme.warning.opacity(0.5)), lineWidth: 1)
      let soil = Path(ellipseIn: CGRect(x: w * 0.27, y: soilY - h * 0.03, width: w * 0.46, height: h * 0.06))
      context.fill(soil, with: .color(AppTheme.textPrimary))

      // Semilla
      if s < 1 {
        let seed = Path(ellipseIn: CGRect(x: w / 2 - w * 0.07, y: soilY - h * 0.07, width: w * 0.14, height: h * 0.09))
        context.fill(seed, with: .color(AppTheme.secondary.opacity(1 - s)))
      }

      // Tallo
      let stemH = h * 0.44 * min(1, s / 3)
      let top = CGPoint(x: base.x, y: soilY - stemH)
      if stemH > 0 {
        var stem = Path()
        stem.move(to: base)
        stem.addLine(to: top)
        context.stroke(stem, with: .color(AppTheme.primary), style: StrokeStyle(lineWidth: max(2, w * 0.02), lineCap: .round))
      }

      // Hojas en parejas
      for i in 0..<3 {
        let grow = max(0, min(1, s - Double(i)))
        guard grow > 0 else { continue }
        let y = soilY - stemH * (0.35 + 0.25 * Double(i))
        let anchor = CGPoint(x: base.x, y: y)
        let length = w * 0.22 * grow
        let color = i % 2 == 0 ? AppTheme.secondary : AppTheme.primary
        context.fill(leaf(from: anchor, angle: -.pi * 0.85, length: length), with: .color(color))
        context.fill(leaf(from: anchor, angle: -.pi * 0.15, length: length), with: .color(color))
      }

      // Flor
      let bloom = max(0, s - 3)
      if bloom > 0 {
        let r = w * 0.06 * bloom
        for k in 0..<5 {
          let a = Double(k) / 5 * 2 * .pi - .pi / 2
          let c = CGPoint(x: top.x + cos(a) * r * 1.1, y: top.y + sin(a) * r * 1.1)
          let petal = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
          context.fill(petal, with: .color(AppTheme.kraft))
          context.stroke(petal, with: .color(AppTheme.warning.opacity(0.6)), lineWidth: 1)
        }
        let core = Path(ellipseIn: CGRect(x: top.x - r * 0.6, y: top.y - r * 0.6, width: r * 1.2, height: r * 1.2))
        context.fill(core, with: .color(AppTheme.warning))
      }
    }.aspectRatio(1, contentMode: .fit)
  }
}
