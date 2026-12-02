import SwiftUI

/// Marca «Brote circular» dibujada en un lienzo de 100x100; se anima con `progress` y las hojas.
struct ReusoLogo: View {
  /// 0...1: trazado del arco y del tallo, respectivamente.
  var progress: CGFloat = 1
  var stemProgress: CGFloat = 1
  /// 0...1: escala de cada hoja desde su base (permite rebote).
  var leftLeaf: CGFloat = 1
  var rightLeaf: CGFloat = 1
  /// Balanceo de las hojas alrededor de su base.
  var sway: Angle = .zero
  var background = false

  var body: some View {
    GeometryReader { proxy in
      let side = min(proxy.size.width, proxy.size.height)
      ZStack {
        if background {
          RoundedRectangle(cornerRadius: side * 0.22, style: .continuous).fill(AppTheme.primary)
        }
        ZStack {
          LogoArc().trim(from: 0, to: progress)
            .stroke(AppTheme.kraft, style: StrokeStyle(lineWidth: 7, lineCap: .round))
          LogoStem().trim(from: 0, to: stemProgress)
            .stroke(AppTheme.surface, style: StrokeStyle(lineWidth: 5, lineCap: .round))
          LogoLeaf(kind: .left, scale: leftLeaf, angle: sway.radians).fill(AppTheme.secondary)
          LogoLeaf(kind: .right, scale: rightLeaf, angle: -sway.radians).fill(AppTheme.surface)
        }
        // Centro óptico del dibujo (bbox 22,15 a 78,95) y margen cuando lleva fondo.
        .frame(width: 100, height: 100)
        .offset(x: 50 - 50.2, y: 50 - 55.3)
        .scaleEffect(background ? 0.72 : 1)
        .scaleEffect(side / 100)
        .frame(width: side, height: side)
      }
      .frame(width: side, height: side)
      .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
    }
    .aspectRatio(1, contentMode: .fit)
    .accessibilityHidden(true)
  }
}

/// Casi un círculo de radio 27 con el hueco arriba a la derecha (SVG "M76 56A27 27 0 1 1 61 37", y+7).
private struct LogoArc: Shape {
  func path(in rect: CGRect) -> Path {
    let s = rect.width / 100
    let center = CGPoint(x: 49.5, y: 68.5), r = 27.0
    let start = atan2(-5.5, 26.5)
    let end = atan2(-24.5, 11.5) + 2 * Double.pi
    let steps = 4, step = (end - start) / Double(steps)
    let k = 4.0 / 3.0 * tan(step / 4)
    func point(_ a: Double, _ d: Double = 0) -> CGPoint {
      CGPoint(x: (center.x + r * cos(a) - d * r * sin(a)) * s, y: (center.y + r * sin(a) + d * r * cos(a)) * s)
    }
    var p = Path()
    p.move(to: point(start))
    for i in 0..<steps {
      let a = start + step * Double(i), b = a + step
      p.addCurve(to: point(b), control1: point(a, k), control2: point(b, -k))
    }
    return p
  }
}

private struct LogoStem: Shape {
  func path(in rect: CGRect) -> Path {
    let s = rect.width / 100
    var p = Path()
    p.move(to: CGPoint(x: 50 * s, y: 69 * s))
    p.addLine(to: CGPoint(x: 50 * s, y: 40 * s))
    return p
  }
}

private struct LogoLeaf: Shape {
  enum Kind { case left, right }
  let kind: Kind
  var scale: CGFloat
  var angle: Double
  var animatableData: AnimatablePair<CGFloat, Double> {
    get { AnimatablePair(scale, angle) }
    set { scale = newValue.first; angle = newValue.second }
  }

  func path(in rect: CGRect) -> Path {
    let s = rect.width / 100
    var p = Path()
    let base: CGPoint
    switch kind {
    case .left:
      base = CGPoint(x: 50, y: 50)
      p.move(to: CGPoint(x: 50, y: 50))
      p.addCurve(to: CGPoint(x: 25, y: 25), control1: CGPoint(x: 32, y: 50), control2: CGPoint(x: 24, y: 38))
      p.addCurve(to: CGPoint(x: 50, y: 50), control1: CGPoint(x: 41, y: 25), control2: CGPoint(x: 50, y: 34))
    case .right:
      base = CGPoint(x: 50, y: 42)
      p.move(to: CGPoint(x: 50, y: 42))
      p.addCurve(to: CGPoint(x: 77, y: 15), control1: CGPoint(x: 50, y: 25), control2: CGPoint(x: 60, y: 16))
      p.addCurve(to: CGPoint(x: 50, y: 42), control1: CGPoint(x: 78, y: 33), control2: CGPoint(x: 67, y: 42))
    }
    p.closeSubpath()
    let t = CGAffineTransform(translationX: base.x, y: base.y)
      .rotated(by: angle).scaledBy(x: max(scale, 0), y: max(scale, 0))
      .translatedBy(x: -base.x, y: -base.y)
    return p.applying(t).applying(CGAffineTransform(scaleX: s, y: s))
  }
}
