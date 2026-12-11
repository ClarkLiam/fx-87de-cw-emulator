/// Shared key handling for every screen that edits an expression.
enum ExpressionInput {
    /// What a key enters in Math or Linear input.
    static func insertion(for event: KeyEvent, math: Bool, radix: Int? = nil) -> Insertion? {
        if let radix { return baseNInsertion(for: event, radix: radix) }
        switch (event.key, event.shifted) {
        case (.digit(7), true): return .atoms([.pi])
        case (.digit(8), true): return .atoms([.euler])
        case (.digit(4), true): return .atoms([.variable("A")])
        case (.digit(5), true): return .atoms([.variable("B")])
        case (.digit(6), true): return .atoms([.variable("C")])
        case (.digit(1), true): return .atoms([.variable("D")])
        case (.digit(2), true): return .atoms([.variable("E")])
        case (.digit(3), true): return .atoms([.variable("F")])
        case (.digit(0), true): return .atoms([.variable("x")])
        case (.digit(let d), false): return .atoms([.digit(d)])
        case (.decimalSeparator, false): return .atoms([.decimalPoint])
        case (.decimalSeparator, true): return .atoms([.variable("y")])
        case (.exponent, false):
            return math ? .atoms([.multiply, .digit(1), .digit(0)]) : .atoms([.multiply, .digit(1), .digit(0), .power])
        case (.exponent, true): return .atoms([.variable("z")])
        case (.add, false): return .atoms([.add])
        case (.subtract, false): return .atoms([.subtract])
        case (.subtract, true): return .atoms([.negative])
        case (.multiply, false): return .atoms([.multiply])
        case (.divide, false): return .atoms([.divide])
        case (.openParenthesis, false): return .atoms([.openParenthesis])
        case (.openParenthesis, true): return .atoms([.comparison(.equal)])
        case (.closeParenthesis, false): return .atoms([.closeParenthesis])
        case (.closeParenthesis, true): return .atoms([.separator])
        case (.variableX, false): return .atoms([.variable("x")])
        case (.fraction, false): return math ? .template(.fraction) : .atoms([.fractionBar])
        case (.fraction, true): return math ? .template(.mixedFraction) : .atoms([.fractionBar])
        case (.squareRoot, false): return math ? .template(.squareRoot) : .atoms([.function(.sqrt)])
        case (.squareRoot, true): return math ? .template(.nthRoot) : .atoms([.xRoot])
        case (.power, false): return math ? .template(.power) : .atoms([.power])
        case (.power, true): return .atoms([.postfix(.reciprocal)])
        case (.square, false): return .atoms([.postfix(.square)])
        case (.square, true): return .atoms([.function(.log)])
        case (.logBase, false): return math ? .template(.logBase) : .atoms([.function(.log)])
        case (.logBase, true): return .atoms([.function(.ln)])
        case (.ans, false): return .atoms([.ans])
        case (.sin, false): return .atoms([.function(.sin)])
        case (.sin, true): return .atoms([.function(.asin)])
        case (.cos, false): return .atoms([.function(.cos)])
        case (.cos, true): return .atoms([.function(.acos)])
        case (.tan, false): return .atoms([.function(.tan)])
        case (.tan, true): return .atoms([.function(.atan)])
        default: return nil
        }
    }

    /// Basis-N: digits up to the radix, A–F via SHIFT 4…3 in hexadecimal.
    private static func baseNInsertion(for event: KeyEvent, radix: Int) -> Insertion? {
        switch (event.key, event.shifted) {
        case (.digit(let d), false): return d < radix ? .atoms([.digit(d)]) : nil
        case (.digit(let d), true):
            let hex: [Int: Int] = [4: 10, 5: 11, 6: 12, 1: 13, 2: 14, 3: 15]
            guard radix == 16, let value = hex[d] else { return nil }
            return .atoms([.digit(value)])
        case (.add, false): return .atoms([.add])
        case (.subtract, false): return .atoms([.subtract])
        case (.multiply, false): return .atoms([.multiply])
        case (.divide, false): return .atoms([.divide])
        case (.openParenthesis, false): return .atoms([.openParenthesis])
        case (.closeParenthesis, false): return .atoms([.closeParenthesis])
        case (.ans, false): return .atoms([.ans])
        default: return nil
        }
    }

    /// Applies editing keys (insertions, DEL, INS, cursor) to an editor. Returns true if handled.
    static func handleEditing(_ event: KeyEvent, editor: inout MathEditor, radix: Int? = nil) -> Bool {
        switch (event.key, event.shifted) {
        case (.delete, false):
            editor.deleteBackward()
        case (.delete, true):
            editor.toggleInsertCapture()
        case (.cursorLeft, _):
            editor.moveLeft()
        case (.cursorRight, _):
            editor.moveRight()
        case (.cursorUp, _):
            return editor.moveVertically(up: true)
        case (.cursorDown, _):
            return editor.moveVertically(up: false)
        default:
            guard let insertion = insertion(for: event, math: !editor.isLinear, radix: radix) else { return false }
            apply(insertion, to: &editor)
        }
        return true
    }

    static func apply(_ insertion: Insertion, to editor: inout MathEditor) {
        switch insertion {
        case .atoms(let atoms):
            editor.insert(atoms: atoms)
            // ×10ˣ in Math input: × 1 0 followed by an exponent box.
            if !editor.isLinear, atoms == [.multiply, .digit(1), .digit(0)] {
                editor.insert(.power)
            }
        case .template(let kind):
            if editor.isLinear {
                editor.insert(atoms: linearAtoms(for: kind))
            } else {
                editor.insert(kind)
            }
        }
    }

    /// Linear spelling of a template (used when a template is requested in Linear input).
    static func linearAtoms(for kind: TemplateKind) -> [Atom] {
        switch kind {
        case .fraction, .mixedFraction: return [.fractionBar]
        case .squareRoot: return [.function(.sqrt)]
        case .nthRoot: return [.xRoot]
        case .power: return [.power]
        case .logBase: return [.function(.log)]
        case .absolute: return [.function(.abs)]
        case .summation: return [.function(.sum)]
        case .product: return [.function(.product)]
        case .recurring: return []
        }
    }

    // MARK: Drawing

    /// Draws an editor in a horizontal band, scrolling so the cursor stays visible.
    /// `top` is the first row available; returns the bottom row used.
    @discardableResult
    static func draw(_ editor: MathEditor, canvas: inout PixelCanvas, x: Int = 1, top: Int, width: Int = PixelCanvas.width - 2,
                     showCursor: Bool = true) -> Int {
        let items = editor.root
        let box = MathLayout.measure(items)
        let baseline = top + box.ascent
        var offset = 0
        if showCursor {
            var scratch = PixelCanvas()
            var rect: MathLayout.CursorRect?
            MathLayout.draw(items, x: 0, baseline: baseline, canvas: &scratch, cursor: editor.cursor, cursorRect: &rect)
            if let rect, rect.x > width - 3 { offset = rect.x - (width - 3) }
        }
        let previousClip = canvas.clip
        canvas.clip = (x, top, width, max(box.height, 7) + 1)
        var rect: MathLayout.CursorRect?
        MathLayout.draw(items, x: x - offset, baseline: baseline, canvas: &canvas, cursor: showCursor ? editor.cursor : nil, cursorRect: &rect)
        if showCursor, let rect {
            let cursorX = max(rect.x, x)
            canvas.fillRect(x: cursorX, y: rect.top, width: editor.overwrite ? 5 : 1, height: rect.height)
        }
        canvas.clip = previousClip
        if offset > 0 { canvas.draw("◀", x: 0, y: baseline - 7, font: .regular) }
        if box.width - offset > width { canvas.draw("▶", x: PixelCanvas.width - 5, y: baseline - 7) }
        return baseline + box.descent
    }

    /// Draws result items right-aligned with the bottom edge at `bottom`.
    static func drawResult(_ items: [MathItem], canvas: inout PixelCanvas, bottom: Int = PixelCanvas.height - 2) {
        let box = MathLayout.measure(items)
        let baseline = bottom - box.descent
        let x = max(1, PixelCanvas.width - 1 - box.width)
        MathLayout.draw(items, x: x, baseline: baseline, canvas: &canvas)
        if box.width > PixelCanvas.width - 2 {
            canvas.fillRect(x: PixelCanvas.width - 6, y: baseline - 7, width: 6, height: 7, on: false)
            canvas.draw("▶", x: PixelCanvas.width - 5, y: baseline - 7)
        }
    }
}
