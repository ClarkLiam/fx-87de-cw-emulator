import SwiftUI

// fx-87DE X face. Positions are measured from the front photo in Casio's
// "Kurzanleitung zur Bedienung des CASIO FX-87DE X" and expressed in a 200 × 424 unit body.
// Brand wordmarks are omitted, as on the CW face.

enum XLayout {
    static let bodySize = CGSize(width: 200, height: 424)

    static let roundRow: CGFloat = 167
    static let roundColumns: [CGFloat] = [26, 51.8, 147.7, 174]
    static let roundKey: CGFloat = 17.3
    static let labelRow: CGFloat = 152.2

    static let dPadCenter = CGPoint(x: 99.9, y: 176)
    static let dPadSize = CGSize(width: 62, height: 40)

    static let functionColumns: [CGFloat] = [26, 55.4, 85, 114.7, 144.1, 173.7]
    static let functionRows: [CGFloat] = [200.4, 224, 248.4, 272.2]
    static let functionKey = CGSize(width: 24.7, height: 14.5)

    static let numberColumns: [CGFloat] = [28.8, 64.2, 99.9, 135.4, 171.1]
    static let numberRows: [CGFloat] = [301, 329.8, 359.4, 389]
    static let numberKey = CGSize(width: 30.4, height: 19.4)
}

enum XKeyMap {
    static let keys: [KeySpec] = {
        let f = XLayout.functionColumns
        let fr = XLayout.functionRows
        let n = XLayout.numberColumns
        let nr = XLayout.numberRows
        let round = KeyShape.circle(XLayout.roundKey)
        func fn(_ corner: Corner? = nil) -> KeyShape { .roundedRect(XLayout.functionKey, radius: 3.5, bigCorner: corner) }
        func num(_ corner: Corner? = nil) -> KeyShape { .roundedRect(XLayout.numberKey, radius: 4, bigCorner: corner) }
        let pad = XLayout.dPadCenter
        let padSize = XLayout.dPadSize
        let t: CGFloat = 7.5   // function key text size
        let d: CGFloat = 12    // digit size
        let x = "𝑥"

        return [
            // Top band
            KeySpec(.shift, XLayout.roundColumns[0], XLayout.roundRow, round, .xRound, .none, name: "Shift"),
            KeySpec(.alpha, XLayout.roundColumns[1], XLayout.roundRow, round, .xRound, .none, name: "Alpha"),
            KeySpec(.menu, XLayout.roundColumns[2], XLayout.roundRow, round, .xRound, .none, name: "Menu", shift: "SETUP"),
            KeySpec(.on, XLayout.roundColumns[3], XLayout.roundRow, round, .xRound, .none, name: "On"),

            KeySpec(.cursorUp, pad.x, pad.y, .dPad(.up, padSize), .xRound, .none, name: "Cursor up"),
            KeySpec(.cursorDown, pad.x, pad.y, .dPad(.down, padSize), .xRound, .none, name: "Cursor down"),
            KeySpec(.cursorLeft, pad.x, pad.y, .dPad(.left, padSize), .xRound, .none, name: "Cursor left"),
            KeySpec(.cursorRight, pad.x, pad.y, .dPad(.right, padSize), .xRound, .none, name: "Cursor right"),

            KeySpec(.optn, f[0], fr[0], fn(.topLeft), .xFunction, .text("OPTN", size: 7), name: "Option", shift: "QR"),
            KeySpec(.calc, f[1], fr[0], fn(), .xFunction, .text("CALC", size: 7), name: "Calc", shift: "="),
            KeySpec(.summation, f[4], fr[0], fn(), .xFunction, .text("Σ▪", size: t), name: "Summation"),
            KeySpec(.variableX, f[5], fr[0], fn(.topRight), .xFunction, .text(x, size: 10, italic: true), name: "x", shift: ":"),

            // Function rows
            KeySpec(.fraction, f[0], fr[1], fn(), .xFunction, .fraction, name: "Fraction", shift: "▪▫⁄▫", alpha: "÷R"),
            KeySpec(.squareRoot, f[1], fr[1], fn(), .xFunction, .text("√▪", size: t), name: "Square root", shift: "∛▪"),
            KeySpec(.square, f[2], fr[1], fn(), .xFunction, .power(base: x, exponent: "2", size: 9), name: "Square", shift: "\(x)³", alpha: "DEC", blue: true),
            KeySpec(.power, f[3], fr[1], fn(), .xFunction, .power(base: x, exponent: "▪", size: 9), name: "Power", shift: "▪√▫", alpha: "HEX", blue: true),
            KeySpec(.logBase, f[4], fr[1], fn(), .xFunction, .logBase, name: "Logarithm with base", shift: "10▪", alpha: "BIN", blue: true),
            KeySpec(.ln, f[5], fr[1], fn(), .xFunction, .text("ln", size: t), name: "Natural logarithm", shift: "e▪", alpha: "OCT", blue: true),

            KeySpec(.negative, f[0], fr[2], fn(), .xFunction, .text("(−)", size: t), name: "Negative", shift: "log", alpha: "A"),
            KeySpec(.degMinSec, f[1], fr[2], fn(), .xFunction, .text("° ’ ”", size: t), name: "Degrees minutes seconds", shift: "FACT", alpha: "B"),
            KeySpec(.reciprocal, f[2], fr[2], fn(), .xFunction, .power(base: x, exponent: "−1", size: 9), name: "Reciprocal", shift: "\(x)!", alpha: "C"),
            KeySpec(.sin, f[3], fr[2], fn(), .xFunction, .text("sin", size: t), name: "Sine", shift: "sin⁻¹", alpha: "D"),
            KeySpec(.cos, f[4], fr[2], fn(), .xFunction, .text("cos", size: t), name: "Cosine", shift: "cos⁻¹", alpha: "E"),
            KeySpec(.tan, f[5], fr[2], fn(), .xFunction, .text("tan", size: t), name: "Tangent", shift: "tan⁻¹", alpha: "F"),

            KeySpec(.sto, f[0], fr[3], fn(.bottomLeft), .xFunction, .text("STO", size: t), name: "Store", shift: "RECALL"),
            KeySpec(.eng, f[1], fr[3], fn(), .xFunction, .text("ENG", size: t), name: "Engineering", shift: "←"),
            KeySpec(.openParenthesis, f[2], fr[3], fn(), .xFunction, .text("(", size: 9), name: "Open parenthesis", shift: "Abs"),
            KeySpec(.closeParenthesis, f[3], fr[3], fn(), .xFunction, .text(")", size: 9), name: "Close parenthesis", shift: ";", alpha: x),
            KeySpec(.standardToDecimal, f[4], fr[3], fn(), .xFunction, .text("S⇔D", size: t), name: "Standard to decimal", shift: "a b/c⇔d/c", alpha: "𝑦"),
            KeySpec(.memoryPlus, f[5], fr[3], fn(.bottomRight), .xFunction, .text("M+", size: t), name: "Memory plus", shift: "M−", alpha: "M"),

            // Number rows
            KeySpec(.digit7, n[0], nr[0], num(.topLeft), .xNumber, .text("7", size: d), name: "7", shift: "CONST"),
            KeySpec(.digit8, n[1], nr[0], num(), .xNumber, .text("8", size: d), name: "8", shift: "CONV"),
            KeySpec(.digit9, n[2], nr[0], num(), .xNumber, .text("9", size: d), name: "9", shift: "RESET"),
            KeySpec(.delete, n[3], nr[0], num(), .xGold, .text("DEL", size: 9.5), name: "Delete", shift: "INS", alpha: "UNDO"),
            KeySpec(.allClear, n[4], nr[0], num(.topRight), .xGold, .text("AC", size: 9.5), name: "All clear", shift: "OFF"),

            KeySpec(.digit4, n[0], nr[1], num(), .xNumber, .text("4", size: d), name: "4"),
            KeySpec(.digit5, n[1], nr[1], num(), .xNumber, .text("5", size: d), name: "5"),
            KeySpec(.digit6, n[2], nr[1], num(), .xNumber, .text("6", size: d), name: "6"),
            KeySpec(.multiply, n[3], nr[1], num(), .xNumber, .text("×", size: 13), name: "Multiply", shift: "nPr", alpha: "GCD"),
            KeySpec(.divide, n[4], nr[1], num(), .xNumber, .text("÷", size: 13), name: "Divide", shift: "nCr", alpha: "LCM"),

            KeySpec(.digit1, n[0], nr[2], num(), .xNumber, .text("1", size: d), name: "1"),
            KeySpec(.digit2, n[1], nr[2], num(), .xNumber, .text("2", size: d), name: "2"),
            KeySpec(.digit3, n[2], nr[2], num(), .xNumber, .text("3", size: d), name: "3"),
            KeySpec(.add, n[3], nr[2], num(), .xNumber, .text("+", size: 13), name: "Add", shift: "Pol", alpha: "Int"),
            KeySpec(.subtract, n[4], nr[2], num(), .xNumber, .text("−", size: 13), name: "Subtract", shift: "Rec", alpha: "Intg"),

            KeySpec(.digit0, n[0], nr[3], num(.bottomLeft), .xNumber, .text("0", size: d), name: "0", shift: "Rnd", alpha: "RndFix"),
            KeySpec(.decimalSeparator, n[1], nr[3], num(), .xNumber, .text(",", size: d), name: "Decimal comma", shift: "Ran#", alpha: "RanInt"),
            KeySpec(.exponent, n[2], nr[3], num(), .xNumber, .power(base: "×10", exponent: x, size: 9.5), name: "Times ten to the power", shift: "π", alpha: "e"),
            KeySpec(.ans, n[3], nr[3], num(), .xNumber, .text("Ans", size: 10), name: "Answer", shift: "%"),
            KeySpec(.equals, n[4], nr[3], num(.bottomRight), .xNumber, .text("=", size: 13), name: "Equals", shift: "≈")
        ]
    }()

    static let keyOptions: [KeyOption] = keys.map { KeyOption(id: $0.id, name: $0.name, shiftLegend: $0.shiftLegend) }

    static let labels: [SilkscreenLabel] = {
        let c = XLayout.roundColumns
        let y = XLayout.labelRow
        return [
            SilkscreenLabel(text: "SHIFT", center: CGPoint(x: c[0], y: y), color: Palette.xShiftLegend),
            SilkscreenLabel(text: "ALPHA", center: CGPoint(x: c[1], y: y), color: Palette.xAlphaLegend),
            SilkscreenLabel(text: "MENU", center: CGPoint(x: c[2] - 6.5, y: y), color: Palette.xMarking),
            SilkscreenLabel(text: "SETUP", center: CGPoint(x: c[2] + 7.5, y: y), color: Palette.xShiftLegend),
            SilkscreenLabel(text: "ON", center: CGPoint(x: c[3], y: y), color: Palette.xMarking)
        ]
    }()
}

struct FX87DEXFace: View {
    let scale: CGFloat
    let displayFrame: CalculatorDisplayFrame
    var isShifted = false
    let onKeyPress: (String) -> Void

    var body: some View {
        let s = scale

        ZStack(alignment: .topLeading) {
            Housing()

            Text("fx-87DE X")
                .font(.system(size: 5.6 * s, weight: .medium))
                .foregroundStyle(Palette.xMarking)
                .fixedSize()
                .position(x: 46 * s, y: 38 * s)

            SolarPanel()
                .frame(width: 91 * s, height: 38 * s)
                .position(x: 132 * s, y: 31.3 * s)

            LCDPanel(frame: displayFrame, scale: s, glassOffset: -1)
                .frame(width: 174 * s, height: 75 * s)
                .position(x: 100 * s, y: 94.2 * s)

            DiamondPad()
                .fill(Palette.xDPadPlate)
                .overlay { DiamondPad().stroke(Palette.xDPadPlate, style: StrokeStyle(lineWidth: 4 * s, lineJoin: .round)) }
                .frame(width: (XLayout.dPadSize.width + 3) * s, height: (XLayout.dPadSize.height + 3) * s)
                .position(x: XLayout.dPadCenter.x * s, y: XLayout.dPadCenter.y * s)

            ForEach(Array(XKeyMap.labels.enumerated()), id: \.offset) { item in
                Text(item.element.text)
                    .font(.system(size: 3.9 * s, weight: .heavy))
                    .foregroundStyle(item.element.color)
                    .fixedSize()
                    .position(x: item.element.center.x * s, y: item.element.center.y * s)
                    .accessibilityHidden(true)
            }

            ForEach(XKeyMap.keys) { key in
                legends(for: key, scale: s)

                KeyCap(key: key, scale: s, isShifted: isShifted, onPress: onKeyPress)
                    .frame(width: key.shape.size.width * s, height: key.shape.size.height * s)
                    .position(x: key.center.x * s, y: key.center.y * s)
            }
        }
        .frame(width: XLayout.bodySize.width * s, height: XLayout.bodySize.height * s)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("fx-87DE X calculator")
    }

    /// SHIFT legend left-aligned and ALPHA / Basis-N legend right-aligned above the key.
    @ViewBuilder
    private func legends(for key: KeySpec, scale s: CGFloat) -> some View {
        if case .roundedRect(let size, _, _) = key.shape, key.shiftLegend != nil || key.alphaLegend != nil {
            let isNumber = size.height > XLayout.functionKey.height
            let y = key.center.y - size.height / 2 - (isNumber ? 4.2 : 3.6)
            HStack(spacing: 0) {
                if let shift = key.shiftLegend {
                    ShiftLegend(text: shift, scale: s, color: Palette.xShiftLegend)
                }
                Spacer(minLength: 1 * s)
                if let alpha = key.alphaLegend {
                    ShiftLegend(text: alpha, scale: s, color: key.alphaIsBlue ? Palette.xBlueLegend : Palette.xAlphaLegend)
                }
            }
            .frame(width: (size.width + 1) * s)
            .position(x: key.center.x * s, y: y * s)
        }
    }
}
