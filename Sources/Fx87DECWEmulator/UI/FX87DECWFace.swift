import SwiftUI

// fx-87DE CW face: housing, LCD position and the 48 key targets.

// MARK: - Layout (units are measured from the front-view reference; body = 199 × 413)

enum CWLayout {
    static let bodySize = CGSize(width: 199, height: 413)

    // Column centres
    static let topColumns: [CGFloat] = [25, 54, 84, 114, 143, 172]
    static let numberColumns: [CGFloat] = [25, 62, 99, 136, 172]

    // Row centres
    static let navRow1: CGFloat = 162
    static let navRow2: CGFloat = 188
    static let modeRow: CGFloat = 221
    static let functionRow1: CGFloat = 246
    static let functionRow2: CGFloat = 272
    static let numberRows: [CGFloat] = [302, 333, 363, 393]

    static let navKey: CGFloat = 17
    static let onKey: CGFloat = 15
    static let cursorKey: CGFloat = 19
    static let functionKey: CGFloat = 20.5
    static let numberKey: CGFloat = 25.5
    static let rocker = CGRect(x: 163.5, y: 155, width: 17, height: 44)
}

enum CWKeyMap {
    static let keys: [KeySpec] = {
        let c = CWLayout.topColumns
        let n = CWLayout.numberColumns
        let r = CWLayout.numberRows
        let rocker = CWLayout.rocker
        let halfRocker = CGSize(width: rocker.width, height: rocker.height / 2)
        let fn = KeyShape.circle(CWLayout.functionKey)
        let num = KeyShape.circle(CWLayout.numberKey)
        let digitSize: CGFloat = 12

        return [
            // Navigation band
            KeySpec(.on, c[0], CWLayout.navRow1, .circle(CWLayout.onKey), .dark, .none, name: "On"),
            KeySpec(.home, c[1], CWLayout.navRow1, .circle(CWLayout.navKey), .dark, .symbol("house", size: 7), name: "Home"),
            KeySpec(.settings, c[0], CWLayout.navRow2, .circle(CWLayout.navKey), .dark, .symbol("slider.horizontal.3", size: 7), name: "Settings"),
            KeySpec(.back, c[1], CWLayout.navRow2, .circle(CWLayout.navKey), .dark, .symbol("arrow.uturn.backward", size: 6.5), name: "Back"),
            KeySpec(.cursorUp, c[3], CWLayout.navRow1, .circle(CWLayout.cursorKey), .dark, .symbol("chevron.up", size: 6), name: "Cursor up"),
            KeySpec(.cursorLeft, c[2] - 2, CWLayout.navRow2, .circle(CWLayout.cursorKey), .dark, .symbol("chevron.left", size: 6), name: "Cursor left"),
            KeySpec(.ok, c[3], CWLayout.navRow2, .circle(CWLayout.cursorKey), .dark, .text("OK", size: 6.5), name: "OK"),
            KeySpec(.cursorRight, c[4] + 2, CWLayout.navRow2, .circle(CWLayout.cursorKey), .dark, .symbol("chevron.right", size: 6), name: "Cursor right"),
            KeySpec(.cursorDown, c[3], CWLayout.navRow2 + 27, .circle(CWLayout.cursorKey), .dark, .symbol("chevron.down", size: 6), name: "Cursor down"),
            KeySpec(.pageUp, rocker.midX, rocker.minY + halfRocker.height / 2, .upperHalfCapsule(halfRocker), .dark, .doubleChevron(up: true), name: "Page up"),
            KeySpec(.pageDown, rocker.midX, rocker.maxY - halfRocker.height / 2, .lowerHalfCapsule(halfRocker), .dark, .doubleChevron(up: false), name: "Page down"),

            // Mode band
            KeySpec(.shift, c[0], CWLayout.modeRow, fn, .shift, .symbol("shift", size: 8), name: "Shift"),
            KeySpec(.variable, c[1], CWLayout.modeRow, fn, .light, .text("⇆𝑥", size: 8), name: "Variable"),
            KeySpec(.function, c[2], CWLayout.modeRow, fn, .light, .text("f(𝑥)", size: 7.5), name: "Function"),
            KeySpec(.catalog, c[4], CWLayout.modeRow, fn, .light, .symbol("book", size: 8), name: "Catalog"),
            KeySpec(.tools, c[5], CWLayout.modeRow, fn, .light, .symbol("ellipsis", size: 8), name: "Tools"),

            // Function bands
            KeySpec(.variableX, c[0], CWLayout.functionRow1, fn, .light, .text("𝑥", size: 10, italic: true), name: "x", shift: "QR"),
            KeySpec(.fraction, c[1], CWLayout.functionRow1, fn, .light, .fraction, name: "Fraction", shift: "■▫⁄▫"),
            KeySpec(.squareRoot, c[2], CWLayout.functionRow1, fn, .light, .text("√■", size: 8.5), name: "Square root", shift: "ⁿ√"),
            KeySpec(.power, c[3], CWLayout.functionRow1, fn, .light, .power(base: "■", exponent: "□", size: 8.5), name: "Power", shift: "■⁻¹"),
            KeySpec(.square, c[4], CWLayout.functionRow1, fn, .light, .power(base: "■", exponent: "2", size: 8.5), name: "Square", shift: "log"),
            KeySpec(.logBase, c[5], CWLayout.functionRow1, fn, .light, .logBase, name: "Logarithm with base", shift: "ln"),

            KeySpec(.ans, c[0], CWLayout.functionRow2, fn, .light, .text("Ans", size: 7), name: "Answer"),
            KeySpec(.sin, c[1], CWLayout.functionRow2, fn, .light, .text("sin", size: 7.5), name: "Sine", shift: "sin⁻¹"),
            KeySpec(.cos, c[2], CWLayout.functionRow2, fn, .light, .text("cos", size: 7.5), name: "Cosine", shift: "cos⁻¹"),
            KeySpec(.tan, c[3], CWLayout.functionRow2, fn, .light, .text("tan", size: 7.5), name: "Tangent", shift: "tan⁻¹"),
            KeySpec(.openParenthesis, c[4], CWLayout.functionRow2, fn, .light, .text("(", size: 9), name: "Open parenthesis", shift: "="),
            KeySpec(.closeParenthesis, c[5], CWLayout.functionRow2, fn, .light, .text(")", size: 9), name: "Close parenthesis", shift: ";"),

            // Number bands
            KeySpec(.digit(7), n[0], r[0], num, .light, .text("7", size: digitSize), name: "7", shift: "π"),
            KeySpec(.digit(8), n[1], r[0], num, .light, .text("8", size: digitSize), name: "8", shift: "e"),
            KeySpec(.digit(9), n[2], r[0], num, .light, .text("9", size: digitSize), name: "9"),
            KeySpec(.delete, n[3], r[0], num, .light, .symbol("delete.left.fill", size: 10), name: "Delete", shift: "INS"),
            KeySpec(.allClear, n[4], r[0], num, .light, .text("AC", size: 10), name: "All clear", shift: "OFF"),

            KeySpec(.digit(4), n[0], r[1], num, .light, .text("4", size: digitSize), name: "4", shift: "A"),
            KeySpec(.digit(5), n[1], r[1], num, .light, .text("5", size: digitSize), name: "5", shift: "B"),
            KeySpec(.digit(6), n[2], r[1], num, .light, .text("6", size: digitSize), name: "6", shift: "C"),
            KeySpec(.multiply, n[3], r[1], num, .light, .text("×", size: 13), name: "Multiply"),
            KeySpec(.divide, n[4], r[1], num, .light, .text("÷", size: 13), name: "Divide"),

            KeySpec(.digit(1), n[0], r[2], num, .light, .text("1", size: digitSize), name: "1", shift: "D"),
            KeySpec(.digit(2), n[1], r[2], num, .light, .text("2", size: digitSize), name: "2", shift: "E"),
            KeySpec(.digit(3), n[2], r[2], num, .light, .text("3", size: digitSize), name: "3", shift: "F"),
            KeySpec(.add, n[3], r[2], num, .light, .text("+", size: 13), name: "Add"),
            KeySpec(.subtract, n[4], r[2], num, .light, .text("−", size: 13), name: "Subtract", shift: "(−)"),

            KeySpec(.digit(0), n[0], r[3], num, .light, .text("0", size: digitSize), name: "0", shift: "𝑥"),
            KeySpec(.decimalSeparator, n[1], r[3], num, .light, .text(",", size: digitSize), name: "Decimal comma", shift: "𝑦"),
            KeySpec(.exponent, n[2], r[3], num, .light, .power(base: "×10", exponent: "■", size: 9), name: "Times ten to the power", shift: "𝑧"),
            KeySpec(.format, n[3], r[3], num, .light, .format, name: "Format"),
            KeySpec(.execute, n[4], r[3], num, .light, .text("EXE", size: 8.5), name: "Execute", shift: "≈")
        ]
    }()

    static let keyOptions: [KeyOption] = keys.map { KeyOption(id: $0.id, name: $0.name, shiftLegend: $0.shiftLegend) }

    static let labels: [SilkscreenLabel] = {
        let c = CWLayout.topColumns
        return [
            SilkscreenLabel(text: "ON", center: CGPoint(x: c[0], y: 149), isShift: false),
            SilkscreenLabel(text: "HOME", center: CGPoint(x: c[1], y: 149), isShift: false),
            SilkscreenLabel(text: "SETTINGS", center: CGPoint(x: c[0], y: 175.5), isShift: false),
            SilkscreenLabel(text: "SHIFT", center: CGPoint(x: c[0], y: 206.5), isShift: true),
            SilkscreenLabel(text: "VARIABLE", center: CGPoint(x: c[1], y: 206.5), isShift: false),
            SilkscreenLabel(text: "FUNCTION", center: CGPoint(x: c[2], y: 206.5), isShift: false),
            SilkscreenLabel(text: "CATALOG", center: CGPoint(x: c[4], y: 206.5), isShift: false),
            SilkscreenLabel(text: "TOOLS", center: CGPoint(x: c[5], y: 206.5), isShift: false)
        ]
    }()
}

// MARK: - Body

struct FX87DECWFace: View {
    let scale: CGFloat
    let displayFrame: CalculatorDisplayFrame
    var isShifted = false
    let onKeyPress: (String) -> Void

    var body: some View {
        let s = scale

        ZStack(alignment: .topLeading) {
            Housing()

            Text("fx-87DE CW")
                .font(.system(size: 5.2 * s, weight: .heavy))
                .foregroundStyle(Palette.marking)
                .fixedSize()
                .position(x: 40 * s, y: 41 * s)

            SolarPanel()
                .frame(width: 87 * s, height: 38 * s)
                .position(x: 132.5 * s, y: 29 * s)

            LCDPanel(frame: displayFrame, scale: s)
                .frame(width: 168 * s, height: 78 * s)
                .position(x: 98.5 * s, y: 97 * s)

            CursorPadPlate()
                .fill(Palette.cursorPlate)
                .frame(width: 70 * s, height: 64 * s)
                .position(x: 114 * s, y: 188.5 * s)

            Capsule(style: .continuous)
                .fill(Palette.cursorPlate)
                .frame(width: (CWLayout.rocker.width + 3) * s, height: (CWLayout.rocker.height + 3) * s)
                .position(x: CWLayout.rocker.midX * s, y: CWLayout.rocker.midY * s)

            ForEach(Array(CWKeyMap.labels.enumerated()), id: \.offset) { item in
                Text(item.element.text)
                    .font(.system(size: 3.6 * s, weight: .heavy))
                    .tracking(0.1 * s)
                    .foregroundStyle(item.element.color)
                    .fixedSize()
                    .position(x: item.element.center.x * s, y: item.element.center.y * s)
                    .accessibilityHidden(true)
            }

            ForEach(CWKeyMap.keys) { key in
                if let legend = key.shiftLegend {
                    ShiftLegend(text: legend, scale: s)
                        .position(
                            x: (key.center.x - key.shape.size.width / 2 + 1) * s,
                            y: (key.center.y - key.shape.size.height / 2 - 3.5) * s
                        )
                }

                KeyCap(key: key, scale: s, isShifted: isShifted, onPress: onKeyPress)
                    .frame(width: key.shape.size.width * s, height: key.shape.size.height * s)
                    .position(x: key.center.x * s, y: key.center.y * s)
            }
        }
        .frame(width: CWLayout.bodySize.width * s, height: CWLayout.bodySize.height * s)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("fx-87DE CW calculator")
    }
}

/// Cross-shaped dark plate behind the cursor keys.
struct CursorPadPlate: Shape {
    func path(in rect: CGRect) -> Path {
        let barThickness = rect.height * 0.42
        var path = Path()
        path.addRoundedRect(
            in: CGRect(x: rect.minX, y: rect.midY - barThickness / 2 - rect.height * 0.08, width: rect.width, height: barThickness),
            cornerSize: CGSize(width: barThickness / 2, height: barThickness / 2),
            style: .continuous
        )
        path.addRoundedRect(
            in: CGRect(x: rect.midX - barThickness / 2, y: rect.minY, width: barThickness, height: rect.height),
            cornerSize: CGSize(width: barThickness / 2, height: barThickness / 2),
            style: .continuous
        )
        return path
    }
}
