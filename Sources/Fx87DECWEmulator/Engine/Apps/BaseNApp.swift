/// Basis-N: 32-bit integer calculations in decimal, hexadecimal, binary or octal.
final class BaseNApp: CalculateApp {
    static let modes: [(radix: Int, title: String)] = [(10, "Dezimal"), (16, "Hexadezimal"), (2, "Binär"), (8, "Oktal")]
    private var modeIndex = 0

    override var radix: Int? { Self.modes[modeIndex].radix }

    override init(core: CalculatorCore) {
        super.init(core: core)
        editor = MathEditor(isLinear: true)
    }

    override func settingsChanged(core: CalculatorCore) {}

    /// FORMAT cycles Dezimal → Hexadezimal → Binär → Oktal (and converts a shown result).
    override func formatKeyPressed(core: CalculatorCore) {
        modeIndex = (modeIndex + 1) % Self.modes.count
    }

    override func catalogItems(core: CalculatorCore) -> [MenuItem] {
        [
            .submenu("Logikoperatoren") {
                [
                    .insert("Neg", [.function(.neg)]),
                    .insert("Not", [.function(.not)]),
                    .insert("and", [.logic(.and)]),
                    .insert("or", [.logic(.or)]),
                    .insert("xor", [.logic(.xor)]),
                    .insert("xnor", [.logic(.xnor)])
                ]
            },
            .submenu("Basispräfix") {
                [
                    .insert("Dezimal(d)", [.basePrefix("d")]),
                    .insert("Hexadezimal(h)", [.basePrefix("h")]),
                    .insert("Binär(b)", [.basePrefix("b")]),
                    .insert("Oktal(o)", [.basePrefix("o")])
                ]
            },
            .submenu("Hex-Wert") {
                (10...15).map { digit in .insert(Atom.digit(digit).text, [.digit(digit)]) }
            }
        ]
    }

    override func toolsItems(core: CalculatorCore) -> [MenuItem] {
        [.action("Rückgängig machen") { [weak self] _ in self?.shownIndex = nil; self?.editor.undo() }]
    }

    /// Text of a 32-bit value in the given radix (two's complement for non-decimal bases).
    static func text(_ value: Value, radix: Int) -> String {
        let integer = Int32(truncatingIfNeeded: Int(value.double.rounded(.towardZero)))
        if radix == 10 { return String(integer) }
        let digits = String(UInt32(bitPattern: integer), radix: radix).uppercased()
        let width = radix == 2 ? 32 : radix == 8 ? 11 : 8
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    override func resultItems(_ entry: Entry, core: CalculatorCore) -> [MathItem] {
        ResultFormatter.textItems(Self.text(entry.output.primaryValue, radix: radix ?? 10))
    }

    override func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let title = "[\(Self.modes[modeIndex].title)]"
        canvas.drawRightAligned(title, right: PixelCanvas.width - 12, y: 0)
        if let entry = shownEntry {
            var inputEditor = MathEditor(isLinear: true, items: entry.input)
            inputEditor.moveToEnd()
            ExpressionInput.draw(inputEditor, canvas: &canvas, top: 10, showCursor: false)
            let text = Self.text(entry.output.primaryValue, radix: radix ?? 10)
            if radix == 2 {
                // 32 bits as two lines of four groups.
                let groups = stride(from: 0, to: 32, by: 4).map { start in
                    String(text[text.index(text.startIndex, offsetBy: start)..<text.index(text.startIndex, offsetBy: start + 4)])
                }
                canvas.drawRightAligned(groups[0..<4].joined(separator: " "), right: PixelCanvas.width - 2, y: 36)
                canvas.drawRightAligned(groups[4..<8].joined(separator: " "), right: PixelCanvas.width - 2, y: 47)
            } else {
                canvas.drawRightAligned(text, right: PixelCanvas.width - 2, y: 47, font: .regular)
            }
        } else {
            ExpressionInput.draw(editor, canvas: &canvas, top: 10)
        }
    }
}
