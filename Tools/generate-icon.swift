import AppKit

guard CommandLine.arguments.count > 1 else {
    fatalError("Debes indicar la ruta del proyecto.")
}

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let theme = try String(
    contentsOf: root.appendingPathComponent(
        "ReusoLab/View/Style/AppTheme.swift"
    ),
    encoding: .utf8
)

func color(_ token: String) -> NSColor {
    let pattern = "static let \(token) = Color\\(hex: 0x([0-9A-Fa-f]+)\\)"
    let regex = try! NSRegularExpression(pattern: pattern)

    guard let match = regex.firstMatch(
        in: theme,
        range: NSRange(theme.startIndex..., in: theme)
    ),
    let value = UInt32(
        (theme as NSString).substring(with: match.range(at: 1)),
        radix: 16
    ) else {
        fatalError("No se encontró el color \(token) en AppTheme.swift.")
    }

    return NSColor(
        srgbRed: Double((value >> 16) & 255) / 255,
        green: Double((value >> 8) & 255) / 255,
        blue: Double(value & 255) / 255,
        alpha: 1
    )
}

// Contexto RGB opaco de tamaño exacto: 1024 × 1024.
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
    data: nil,
    width: 1024,
    height: 1024,
    bitsPerComponent: 8,
    bytesPerRow: 1024 * 4,
    space: space,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!

context.setFillColor(color("background").cgColor)
context.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))

context.setFillColor(color("kraft").cgColor)
context.fillEllipse(
    in: CGRect(x: 112, y: 112, width: 800, height: 800)
)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(
    cgContext: context,
    flipped: false
)

let symbol = NSImage(
    systemSymbolName: "arrow.3.trianglepath",
    accessibilityDescription: "ReusoLab"
)!

let configuration = NSImage.SymbolConfiguration(
    pointSize: 540,
    weight: .medium
).applying(
    NSImage.SymbolConfiguration(
        paletteColors: [color("primary")]
    )
)

let styled = symbol.withSymbolConfiguration(configuration)!
styled.draw(in: NSRect(x: 232, y: 242, width: 560, height: 540))

NSGraphicsContext.restoreGraphicsState()

let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
let target = root.appendingPathComponent(
    "ReusoLab/Assets.xcassets/AppIcon.appiconset"
)

try FileManager.default.createDirectory(
    at: target,
    withIntermediateDirectories: true
)

try bitmap.representation(using: .png, properties: [:])!
    .write(to: target.appendingPathComponent("AppIcon.png"))

print("Icono generado: 1024 × 1024.")
