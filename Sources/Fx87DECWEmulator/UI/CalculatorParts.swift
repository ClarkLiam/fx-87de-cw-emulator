import SwiftUI

// Calculator parts shared by every model face: housing, LCD, keycaps, palette.

enum KeyStyle {
    /// fx-87DE CW
    case dark, light, shift
    /// fx-87DE X
    case xRound, xFunction, xNumber, xGold
    /// While SHIFT is active: keys showing their SHIFT function, and the lit SHIFT key itself.
    case shifted, shiftActive
}

enum Corner {
    case topLeft, topRight, bottomLeft, bottomRight
}

enum DPadDirection {
    case up, down, left, right
}

enum KeyShape {
    case circle(CGFloat)
    case upperHalfCapsule(CGSize)
    case lowerHalfCapsule(CGSize)
    /// Rounded rectangle; `bigCorner` gets a larger radius (the X's outer corner keys).
    case roundedRect(CGSize, radius: CGFloat, bigCorner: Corner? = nil)
    /// One arm of a diamond-shaped cursor pad. The key frame is the whole pad.
    case dPad(DPadDirection, CGSize)

    var size: CGSize {
        switch self {
        case .circle(let diameter): return CGSize(width: diameter, height: diameter)
        case .upperHalfCapsule(let size), .lowerHalfCapsule(let size): return size
        case .roundedRect(let size, _, _): return size
        case .dPad(_, let size): return size
        }
    }
}

enum KeyGlyph {
    case none
    case text(String, size: CGFloat, italic: Bool = false)
    case symbol(String, size: CGFloat)
    case doubleChevron(up: Bool)
    case fraction
    case power(base: String, exponent: String, size: CGFloat)
    case logBase
    case format
    /// Text that shrinks to fit the keycap (SHIFT legends shown on the key).
    case fitted(String)
}

struct KeySpec: Identifiable {
    /// Stable key identifier, as stored in key bindings.
    let id: String
    let center: CGPoint
    let shape: KeyShape
    let style: KeyStyle
    let glyph: KeyGlyph
    let name: String
    let shiftLegend: String?
    /// Second legend, drawn right-aligned above the key (fx-87DE X: ALPHA letters in red, Basis-N in blue).
    let alphaLegend: String?
    let alphaIsBlue: Bool
    /// Where the glyph sits inside the frame (the d-pad arms are drawn off-centre).
    let glyphOffset: CGSize

    init(_ id: CalculatorKeyID, _ x: CGFloat, _ y: CGFloat, _ shape: KeyShape, _ style: KeyStyle, _ glyph: KeyGlyph, name: String, shift: String? = nil) {
        self.init(id: id.identifier, x, y, shape, style, glyph, name: name, shift: shift)
    }

    init(_ id: FX87DEXKeyID, _ x: CGFloat, _ y: CGFloat, _ shape: KeyShape, _ style: KeyStyle, _ glyph: KeyGlyph, name: String,
         shift: String? = nil, alpha: String? = nil, blue: Bool = false, glyphOffset: CGSize = .zero) {
        self.init(id: id.rawValue, x, y, shape, style, glyph, name: name, shift: shift, alpha: alpha, blue: blue, glyphOffset: glyphOffset)
    }

    private init(id: String, _ x: CGFloat, _ y: CGFloat, _ shape: KeyShape, _ style: KeyStyle, _ glyph: KeyGlyph, name: String,
                 shift: String?, alpha: String? = nil, blue: Bool = false, glyphOffset: CGSize = .zero) {
        self.id = id
        self.center = CGPoint(x: x, y: y)
        self.shape = shape
        self.style = style
        self.glyph = glyph
        self.name = name
        self.shiftLegend = shift
        self.alphaLegend = alpha
        self.alphaIsBlue = blue
        self.glyphOffset = glyphOffset
    }
}

/// Key list of one model, used by the key-binding editor.
struct KeyOption: Identifiable, Hashable {
    let id: String
    let name: String
    /// SHIFT function printed above the key, if any.
    var shiftLegend: String? = nil
}

struct SilkscreenLabel {
    let text: String
    let center: CGPoint
    let color: Color

    init(text: String, center: CGPoint, isShift: Bool) {
        self.init(text: text, center: center, color: isShift ? Palette.shiftLegend : Palette.marking)
    }

    init(text: String, center: CGPoint, color: Color) {
        self.text = text
        self.center = center
        self.color = color
    }
}

struct Housing: View {
    var body: some View {
        GeometryReader { geometry in
            let radius = geometry.size.width * 0.11

            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Palette.shellHighlight, Palette.shell, Palette.shellShadow],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(Palette.shellEdge, lineWidth: geometry.size.width * 0.006)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: radius * 0.9, style: .continuous)
                        .stroke(Color.black.opacity(0.55), lineWidth: geometry.size.width * 0.008)
                        .padding(geometry.size.width * 0.015)
                }
                .shadow(color: .black.opacity(0.45), radius: 24, x: 0, y: 18)
        }
    }
}

struct SolarPanel: View {
    var body: some View {
        GeometryReader { geometry in
            let radius = geometry.size.height * 0.09
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Palette.solarTop, Palette.solarBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(Color.black.opacity(0.8), lineWidth: geometry.size.height * 0.04)
                }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - LCD

struct LCDPanel: View {
    let frame: CalculatorDisplayFrame
    let scale: CGFloat
    /// Vertical offset of the glass inside the bezel, in layout units.
    var glassOffset: CGFloat = -5

    var body: some View {
        let s = scale

        ZStack {
            RoundedRectangle(cornerRadius: 4 * s, style: .continuous)
                .fill(Palette.lcdBezel)

            ZStack {
                Rectangle().fill(Palette.lcd)
                DotMatrix(frame: frame)
                    .frame(width: 152 * s, height: 152 * s * CGFloat(CalculatorDisplayFrame.height) / CGFloat(CalculatorDisplayFrame.width))
            }
            .frame(width: 160 * s, height: 62 * s)
            .clipShape(RoundedRectangle(cornerRadius: 1.5 * s, style: .continuous))
            .offset(y: glassOffset * s)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Calculator display")
        .accessibilityValue(frame == .blank ? "Blank" : "Showing content")
    }
}

struct DotMatrix: View {
    let frame: CalculatorDisplayFrame

    var body: some View {
        Canvas { context, size in
            let columns = CalculatorDisplayFrame.width
            let rows = CalculatorDisplayFrame.height
            let pitchX = size.width / CGFloat(columns)
            let pitchY = size.height / CGFloat(rows)
            let inset = min(pitchX, pitchY) * 0.09

            var inactive = Path()
            var active = Path()

            for row in 0..<rows {
                for column in 0..<columns {
                    let rect = CGRect(
                        x: CGFloat(column) * pitchX + inset,
                        y: CGFloat(row) * pitchY + inset,
                        width: pitchX - inset * 2,
                        height: pitchY - inset * 2
                    )
                    if frame.isActive(row: row, column: column) {
                        active.addRect(rect)
                    } else {
                        inactive.addRect(rect)
                    }
                }
            }

            // Contrast 0–9 (default 5) changes how dark the dots are.
            let level = Double(frame.contrast - CalculatorDisplayFrame.defaultContrast)
            context.fill(inactive, with: .color(Palette.lcdInk.opacity(max(0, 0.045 + level * 0.012))))
            context.fill(active, with: .color(Palette.lcdInk.opacity(min(1, 0.9 + level * 0.025))))
        }
    }
}

// MARK: - Keys

struct ShiftLegend: View {
    let text: String
    let scale: CGFloat
    var color: Color = Palette.shiftLegend

    var body: some View {
        Text(text)
            .font(.system(size: 4.4 * scale, weight: .semibold))
            .foregroundStyle(color)
            .fixedSize()
            .accessibilityHidden(true)
    }
}

struct KeyCap: View {
    let key: KeySpec
    let scale: CGFloat
    var isShifted = false
    let onPress: (String) -> Void

    /// While SHIFT is active, keys with a SHIFT function show it in blue, and SHIFT itself lights up.
    private var showsShiftFunction: Bool { isShifted && key.shiftLegend != nil && key.id != "shift" }
    private var isActiveShiftKey: Bool { isShifted && key.id == "shift" }

    var body: some View {
        Button {
            onPress(key.id)
        } label: {
            Group {
                if showsShiftFunction, let legend = key.shiftLegend {
                    KeyGlyphView(glyph: .fitted(legend), scale: scale)
                        .padding(.horizontal, key.shape.size.width * (isRound ? 0.14 : 0.07) * scale)
                } else {
                    KeyGlyphView(glyph: key.glyph, scale: scale)
                        .offset(x: key.glyphOffset.width * scale, y: key.glyphOffset.height * scale)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(KeyOutline(shape: key.shape))
        }
        .buttonStyle(KeyCapStyle(style: style, shape: key.shape, scale: scale))
        .overlay {
            if isActiveShiftKey {
                KeyOutline(shape: key.shape)
                    .stroke(Palette.shiftGlow, lineWidth: 1.2 * scale)
                    .shadow(color: Palette.shiftGlow, radius: 2.5 * scale)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: 0.12), value: isShifted)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier("calculator-key-\(key.id)")
    }

    private var style: KeyStyle {
        if isActiveShiftKey { return .shiftActive }
        if showsShiftFunction { return .shifted }
        return key.style
    }

    private var isRound: Bool {
        if case .circle = key.shape { return true }
        return false
    }

    private var accessibilityLabel: String {
        if showsShiftFunction, let legend = key.shiftLegend { return "\(legend) (shift \(key.name))" }
        return key.shiftLegend.map { "\(key.name), shift \($0)" } ?? key.name
    }
}

struct KeyGlyphView: View {
    let glyph: KeyGlyph
    let scale: CGFloat

    var body: some View {
        let s = scale

        switch glyph {
        case .none:
            Color.clear

        case .text(let text, let size, let italic):
            Text(text)
                .font(.system(size: size * s, weight: .medium, design: italic ? .serif : .default))
                .italic(italic)
                .lineLimit(1)
                .fixedSize()

        case .symbol(let name, let size):
            Image(systemName: name)
                .font(.system(size: size * s, weight: .semibold))

        case .doubleChevron(let up):
            VStack(spacing: -2.2 * s) {
                Image(systemName: up ? "chevron.up" : "chevron.down")
                Image(systemName: up ? "chevron.up" : "chevron.down")
            }
            .font(.system(size: 5.5 * s, weight: .bold))

        case .fraction:
            VStack(spacing: 0.9 * s) {
                Rectangle().frame(width: 3.6 * s, height: 3.2 * s)
                Rectangle().frame(width: 6 * s, height: 0.8 * s)
                Rectangle().stroke(lineWidth: 0.7 * s).frame(width: 3.6 * s, height: 3.2 * s)
            }

        case .power(let base, let exponent, let size):
            HStack(alignment: .top, spacing: 0.3 * s) {
                Text(base)
                    .font(.system(size: size * s, weight: .medium))
                Text(exponent)
                    .font(.system(size: size * 0.55 * s, weight: .semibold))
                    .offset(y: -1.2 * s)
            }
            .fixedSize()

        case .logBase:
            HStack(alignment: .bottom, spacing: 0.3 * s) {
                Text("log").font(.system(size: 6.5 * s, weight: .medium))
                Text("■").font(.system(size: 3.4 * s)).offset(y: 0.8 * s)
                Text("□").font(.system(size: 6 * s))
            }
            .fixedSize()

        case .fitted(let text):
            Text(text)
                .font(.system(size: 8 * s, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.3)

        case .format:
            ZStack {
                Circle()
                    .trim(from: 0.58, to: 0.92)
                    .stroke(style: StrokeStyle(lineWidth: 0.5 * s, lineCap: .round))
                    .frame(width: 18 * s, height: 18 * s)
                Circle()
                    .trim(from: 0.08, to: 0.42)
                    .stroke(style: StrokeStyle(lineWidth: 0.5 * s, lineCap: .round))
                    .frame(width: 18 * s, height: 18 * s)
                Text("FORMAT")
                    .font(.system(size: 4.6 * s, weight: .heavy))
                    .fixedSize()
            }
        }
    }
}

struct KeyOutline: Shape {
    let shape: KeyShape

    func path(in rect: CGRect) -> Path {
        switch shape {
        case .circle:
            return Circle().path(in: rect)
        case .upperHalfCapsule:
            return HalfCapsule(isUpper: true).path(in: rect)
        case .lowerHalfCapsule:
            return HalfCapsule(isUpper: false).path(in: rect)
        case .roundedRect(let size, let radius, let bigCorner):
            let unit = rect.width / size.width
            return RoundedKeyRect(radius: radius * unit, bigRadius: size.height * 0.55 * unit, bigCorner: bigCorner).path(in: rect)
        case .dPad(let direction, _):
            return DPadArm(direction: direction).path(in: rect)
        }
    }
}

/// One end of a vertical capsule, used for the two halves of the page-scroll rocker.
struct HalfCapsule: Shape {
    let isUpper: Bool

    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2
        let gap: CGFloat = rect.height * 0.03
        var path = Path()

        if isUpper {
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY - gap))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
            path.addArc(center: CGPoint(x: rect.midX, y: rect.minY + radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - gap))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + gap))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - radius))
            path.addArc(center: CGPoint(x: rect.midX, y: rect.maxY - radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + gap))
        }
        path.closeSubpath()
        return path
    }
}

/// Rounded rectangle with one optionally larger corner (macOS 13 has no UnevenRoundedRectangle).
struct RoundedKeyRect: Shape {
    let radius: CGFloat
    let bigRadius: CGFloat
    let bigCorner: Corner?

    func path(in rect: CGRect) -> Path {
        func r(_ corner: Corner) -> CGFloat { min(corner == bigCorner ? bigRadius : radius, rect.width / 2, rect.height / 2) }
        let tl = r(.topLeft), tr = r(.topRight), bl = r(.bottomLeft), br = r(.bottomRight)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr), radius: tr, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
        path.addArc(center: CGPoint(x: rect.maxX - br, y: rect.maxY - br), radius: br, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
        path.addArc(center: CGPoint(x: rect.minX + bl, y: rect.maxY - bl), radius: bl, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
        path.addArc(center: CGPoint(x: rect.minX + tl, y: rect.minY + tl), radius: tl, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// The diamond cursor pad split along its diagonals into four arms, with a hollow centre.
struct DiamondPad: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

struct DPadArm: Shape {
    let direction: DPadDirection
    /// Fraction of the way from the centre where the hollow ends.
    var hollow: CGFloat = 0.38
    /// Gap between neighbouring arms, as a fraction of the pad width.
    var gap: CGFloat = 0.025

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let w = rect.width
        let top = CGPoint(x: rect.midX, y: rect.minY)
        let right = CGPoint(x: rect.maxX, y: rect.midY)
        let bottom = CGPoint(x: rect.midX, y: rect.maxY)
        let left = CGPoint(x: rect.minX, y: rect.midY)
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }

        let (apex, first, second): (CGPoint, CGPoint, CGPoint)
        switch direction {
        case .up: (apex, first, second) = (top, mid(left, top), mid(top, right))
        case .right: (apex, first, second) = (right, mid(top, right), mid(right, bottom))
        case .down: (apex, first, second) = (bottom, mid(right, bottom), mid(bottom, left))
        case .left: (apex, first, second) = (left, mid(bottom, left), mid(left, top))
        }
        func toward(_ p: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: c.x + (p.x - c.x) * t, y: c.y + (p.y - c.y) * t) }
        // Pull the two diagonal edges towards the apex to open a gap between arms.
        func pulled(_ p: CGPoint) -> CGPoint {
            let dx = apex.x - p.x, dy = apex.y - p.y
            let length = max((dx * dx + dy * dy).squareRoot(), 0.001)
            let g = gap * w
            return CGPoint(x: p.x + dx / length * g, y: p.y + dy / length * g)
        }

        var path = Path()
        path.move(to: pulled(first))
        path.addLine(to: apex)
        path.addLine(to: pulled(second))
        path.addLine(to: pulled(toward(second, hollow)))
        path.addQuadCurve(to: pulled(toward(first, hollow)), control: toward(apex, hollow * 1.15))
        path.closeSubpath()
        return path
    }
}

struct KeyCapStyle: ButtonStyle {
    let style: KeyStyle
    let shape: KeyShape
    let scale: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let outline = KeyOutline(shape: shape)

        configuration.label
            .foregroundStyle(foreground)
            .background {
                outline
                    .fill(
                        LinearGradient(
                            colors: [top, bottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        outline.stroke(Color.black.opacity(0.65), lineWidth: 0.5 * scale)
                    }
                    .shadow(
                        color: .black.opacity(pressed ? 0.2 : 0.5),
                        radius: (pressed ? 0.3 : 0.9) * scale,
                        x: 0,
                        y: (pressed ? 0.3 : 1.1) * scale
                    )
            }
            .brightness(pressed ? -0.08 : 0)
            .scaleEffect(pressed ? 0.95 : 1)
            .offset(y: pressed ? 0.6 * scale : 0)
            .animation(.easeOut(duration: 0.08), value: pressed)
    }

    private var top: Color {
        switch style {
        case .dark: return Palette.darkKeyTop
        case .light: return Palette.lightKeyTop
        case .shift: return Palette.shiftKeyTop
        case .xRound: return Palette.xRoundTop
        case .xFunction: return Palette.xFunctionTop
        case .xNumber: return Palette.xNumberTop
        case .xGold: return Palette.xGoldTop
        case .shifted: return Palette.shiftedKeyTop
        case .shiftActive: return Palette.shiftActiveTop
        }
    }

    private var bottom: Color {
        switch style {
        case .dark: return Palette.darkKey
        case .light: return Palette.lightKey
        case .shift: return Palette.shiftKey
        case .xRound: return Palette.xRound
        case .xFunction: return Palette.xFunction
        case .xNumber: return Palette.xNumber
        case .xGold: return Palette.xGold
        case .shifted: return Palette.shiftedKey
        case .shiftActive: return Palette.shiftActive
        }
    }

    private var foreground: Color {
        switch style {
        case .dark: return Palette.darkKeyInk
        case .light: return Palette.lightKeyInk
        case .shift: return Palette.shiftKeyInk
        case .xRound, .xFunction, .xNumber: return Palette.xKeyInk
        case .xGold: return Palette.xGoldInk
        case .shifted, .shiftActive: return Color.white
        }
    }
}

// MARK: - Palette

enum Palette {
    static let window = Color(red: 0.08, green: 0.09, blue: 0.11)
    static let shell = Color(red: 0.16, green: 0.165, blue: 0.175)
    static let shellHighlight = Color(red: 0.21, green: 0.215, blue: 0.225)
    static let shellShadow = Color(red: 0.12, green: 0.125, blue: 0.13)
    static let shellEdge = Color(red: 0.32, green: 0.33, blue: 0.34)
    static let marking = Color(red: 0.90, green: 0.90, blue: 0.88)
    static let solarTop = Color(red: 0.17, green: 0.07, blue: 0.06)
    static let solarBottom = Color(red: 0.10, green: 0.04, blue: 0.04)
    static let lcd = Color(red: 0.83, green: 0.86, blue: 0.84)
    static let lcdInk = Color(red: 0.08, green: 0.09, blue: 0.09)
    static let lcdBezel = Color(red: 0.07, green: 0.075, blue: 0.08)
    static let cursorPlate = Color(red: 0.07, green: 0.07, blue: 0.075)
    static let darkKeyTop = Color(red: 0.19, green: 0.195, blue: 0.20)
    static let darkKey = Color(red: 0.11, green: 0.115, blue: 0.12)
    static let darkKeyInk = Color(red: 0.62, green: 0.63, blue: 0.64)
    static let lightKeyTop = Color(red: 0.90, green: 0.90, blue: 0.89)
    static let lightKey = Color(red: 0.80, green: 0.80, blue: 0.79)
    static let lightKeyInk = Color(red: 0.10, green: 0.10, blue: 0.11)
    static let shiftKeyTop = Color(red: 0.20, green: 0.38, blue: 0.92)
    static let shiftKey = Color(red: 0.10, green: 0.25, blue: 0.75)
    static let shiftKeyInk = Color(red: 0.72, green: 0.80, blue: 1.0)
    static let shiftLegend = Color(red: 0.36, green: 0.50, blue: 0.85)

    // SHIFT active
    static let shiftedKeyTop = Color(red: 0.33, green: 0.52, blue: 0.98)
    static let shiftedKey = Color(red: 0.16, green: 0.34, blue: 0.84)
    static let shiftActiveTop = Color(red: 0.42, green: 0.62, blue: 1.0)
    static let shiftActive = Color(red: 0.20, green: 0.42, blue: 0.98)
    static let shiftGlow = Color(red: 0.55, green: 0.75, blue: 1.0)

    // fx-87DE X
    static let xRoundTop = Color(red: 0.24, green: 0.24, blue: 0.25)
    static let xRound = Color(red: 0.09, green: 0.09, blue: 0.10)
    static let xFunctionTop = Color(red: 0.27, green: 0.27, blue: 0.28)
    static let xFunction = Color(red: 0.19, green: 0.19, blue: 0.20)
    static let xNumberTop = Color(red: 0.20, green: 0.20, blue: 0.21)
    static let xNumber = Color(red: 0.12, green: 0.12, blue: 0.13)
    static let xKeyInk = Color(red: 0.90, green: 0.90, blue: 0.90)
    static let xGoldTop = Color(red: 0.93, green: 0.78, blue: 0.33)
    static let xGold = Color(red: 0.80, green: 0.62, blue: 0.16)
    static let xGoldInk = Color(red: 0.16, green: 0.15, blue: 0.13)
    static let xShiftLegend = Color(red: 0.80, green: 0.70, blue: 0.42)
    static let xAlphaLegend = Color(red: 0.86, green: 0.22, blue: 0.38)
    static let xBlueLegend = Color(red: 0.30, green: 0.58, blue: 0.88)
    static let xMarking = Color(red: 0.92, green: 0.92, blue: 0.92)
    static let xDPadPlate = Color(red: 0.06, green: 0.06, blue: 0.065)
}
