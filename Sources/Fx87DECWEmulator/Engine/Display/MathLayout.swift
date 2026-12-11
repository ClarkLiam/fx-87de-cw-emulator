/// Lays out and draws expressions in natural display (fractions stacked, roots with a bar, raised exponents).
/// Baseline convention: a 7-row glyph occupies rows baseline-7 … baseline-1.
struct MathLayout {
    struct Box: Equatable {
        var width: Int
        var ascent: Int
        var descent: Int

        var height: Int { ascent + descent }
    }

    struct CursorRect: Equatable {
        var x: Int
        var top: Int
        var height: Int
    }

    private static let glyphHeight = 7
    private static let advance = PixelFont.regular.advance
    private static let placeholder = Box(width: advance, ascent: glyphHeight, descent: 0)

    // MARK: Measuring

    static func measure(_ list: [MathItem]) -> Box {
        var box = Box(width: 0, ascent: glyphHeight, descent: 0)
        for item in list {
            let b = measure(item)
            box.width += b.width
            box.ascent = max(box.ascent, b.ascent)
            box.descent = max(box.descent, b.descent)
        }
        return box
    }

    private static func slot(_ list: [MathItem]) -> Box {
        list.isEmpty ? placeholder : measure(list)
    }

    static func measure(_ item: MathItem) -> Box {
        switch item {
        case .atom(let atom):
            return Box(width: atom.text.count * advance, ascent: glyphHeight, descent: 0)
        case .template(let template):
            let s = template.slots.map(slot)
            switch template.kind {
            case .fraction:
                return fractionBox(s[0], s[1])
            case .mixedFraction:
                let f = fractionBox(s[1], s[2])
                return Box(width: s[0].width + f.width, ascent: max(s[0].ascent, f.ascent), descent: max(s[0].descent, f.descent))
            case .squareRoot:
                return Box(width: s[0].width + 4, ascent: s[0].ascent + 2, descent: s[0].descent)
            case .nthRoot:
                let root = Box(width: s[1].width + 4, ascent: s[1].ascent + 2, descent: s[1].descent)
                return Box(width: s[0].width + root.width - 1, ascent: max(root.ascent, 4 + s[0].ascent), descent: root.descent)
            case .power:
                return Box(width: s[0].width, ascent: 5 + s[0].ascent, descent: max(0, s[0].descent - 5))
            case .logBase:
                let parens = 2 * advance
                return Box(width: 3 * advance + s[0].width + parens + s[1].width,
                           ascent: max(glyphHeight, s[1].ascent), descent: max(3 + s[0].descent, s[1].descent, s[0].height - 4))
            case .absolute:
                return Box(width: s[0].width + 4, ascent: s[0].ascent + 1, descent: s[0].descent + 1)
            case .summation, .product:
                let column = sumColumnWidth(upper: s[2], lower: s[1])
                let body = s[0].width + 2 * advance
                return Box(width: column + body, ascent: max(8 + s[2].height, s[0].ascent),
                           descent: max(2 + s[1].height, s[0].descent))
            case .recurring:
                return Box(width: s[0].width + s[1].width, ascent: glyphHeight + 2, descent: 0)
            }
        }
    }

    private static func fractionBox(_ numerator: Box, _ denominator: Box) -> Box {
        let barLength = max(numerator.width, denominator.width) + 1
        return Box(width: barLength + 2, ascent: 5 + numerator.descent + numerator.ascent,
                   descent: max(0, denominator.ascent - 2 + denominator.descent))
    }

    private static func sumColumnWidth(upper: Box, lower: Box) -> Int {
        max(advance, upper.width, 2 * advance + lower.width)
    }

    // MARK: Drawing

    /// Draws `list` with its left edge at x and baseline at `baseline`. When `cursor` lies in this
    /// expression, its rectangle is returned via `cursorRect`.
    static func draw(_ list: [MathItem], x: Int, baseline: Int, canvas: inout PixelCanvas,
                     cursor: CursorLocation? = nil, cursorRect: inout CursorRect?) {
        drawList(list, path: [], x: x, baseline: baseline, canvas: &canvas, cursor: cursor, cursorRect: &cursorRect, isSlot: false)
    }

    static func draw(_ list: [MathItem], x: Int, baseline: Int, canvas: inout PixelCanvas) {
        var unused: CursorRect?
        draw(list, x: x, baseline: baseline, canvas: &canvas, cursor: nil, cursorRect: &unused)
    }

    private static func drawList(_ list: [MathItem], path: [SlotRef], x: Int, baseline: Int, canvas: inout PixelCanvas,
                                 cursor: CursorLocation?, cursorRect: inout CursorRect?, isSlot: Bool) {
        let box = isSlot ? slot(list) : measure(list)
        let isCursorList = cursor?.path == path

        if list.isEmpty, isSlot {
            canvas.strokeRect(x: x, y: baseline - glyphHeight, width: advance - 1, height: glyphHeight, dotted: true)
            if isCursorList { cursorRect = CursorRect(x: x, top: baseline - glyphHeight, height: glyphHeight) }
            return
        }

        var cx = x
        for (index, item) in list.enumerated() {
            if isCursorList, cursor?.index == index {
                cursorRect = CursorRect(x: cx - 1, top: baseline - box.ascent, height: box.height)
            }
            drawItem(item, path: path, index: index, x: cx, baseline: baseline, canvas: &canvas, cursor: cursor, cursorRect: &cursorRect)
            cx += measure(item).width
        }
        if isCursorList, cursor?.index == list.count {
            cursorRect = CursorRect(x: cx - 1, top: baseline - box.ascent, height: box.height)
        }
    }

    private static func drawItem(_ item: MathItem, path: [SlotRef], index: Int, x: Int, baseline: Int, canvas: inout PixelCanvas,
                                 cursor: CursorLocation?, cursorRect: inout CursorRect?) {
        switch item {
        case .atom(let atom):
            canvas.draw(atom.text, x: x, y: baseline - glyphHeight)
        case .template(let template):
            let s = template.slots.map(slot)
            func drawSlot(_ slotIndex: Int, _ sx: Int, _ sb: Int) {
                drawList(template.slots[slotIndex], path: path + [SlotRef(item: index, slot: slotIndex)], x: sx, baseline: sb,
                         canvas: &canvas, cursor: cursor, cursorRect: &cursorRect, isSlot: true)
            }

            switch template.kind {
            case .fraction, .mixedFraction:
                let mixed = template.kind == .mixedFraction
                if mixed { drawSlot(0, x, baseline) }
                let (n, d) = mixed ? (1, 2) : (0, 1)
                let f = fractionGeometry(s[n], s[d], x: x + (mixed ? s[0].width : 0), baseline: baseline)
                canvas.horizontalLine(x: f.barX, y: f.barY, length: f.barLength)
                drawSlot(n, f.numeratorX, f.numeratorBaseline)
                drawSlot(d, f.denominatorX, f.denominatorBaseline)
            case .squareRoot:
                drawRoot(radicand: s[0], x: x, baseline: baseline, canvas: &canvas)
                drawSlot(0, x + 4, baseline)
            case .nthRoot:
                drawSlot(0, x, baseline - 4 - s[0].descent)
                let rootX = x + s[0].width - 1
                drawRoot(radicand: s[1], x: rootX, baseline: baseline, canvas: &canvas)
                drawSlot(1, rootX + 4, baseline)
            case .power:
                drawSlot(0, x, baseline - 5)
            case .logBase:
                canvas.draw("log", x: x, y: baseline - glyphHeight)
                let baseX = x + 3 * advance
                drawSlot(0, baseX, baseline + 3)
                let parenX = baseX + s[0].width
                canvas.draw("(", x: parenX, y: baseline - glyphHeight)
                drawSlot(1, parenX + advance, baseline)
                canvas.draw(")", x: parenX + advance + s[1].width, y: baseline - glyphHeight)
            case .absolute:
                let top = baseline - s[0].ascent - 1
                let height = s[0].height + 2
                canvas.verticalLine(x: x, y: top, length: height)
                drawSlot(0, x + 2, baseline)
                canvas.verticalLine(x: x + 2 + s[0].width, y: top, length: height)
            case .summation, .product:
                let column = sumColumnWidth(upper: s[2], lower: s[1])
                canvas.draw(template.kind == .summation ? "Σ" : "Π", x: x + (column - advance) / 2, y: baseline - glyphHeight)
                drawSlot(2, x + (column - s[2].width) / 2, baseline - glyphHeight - 1 - s[2].descent)
                let lowerWidth = 2 * advance + s[1].width
                let lowerX = x + (column - lowerWidth) / 2
                let lowerBaseline = baseline + 2 + s[1].ascent
                canvas.draw("x=", x: lowerX, y: lowerBaseline - glyphHeight)
                drawSlot(1, lowerX + 2 * advance, lowerBaseline)
                let bodyX = x + column
                canvas.draw("(", x: bodyX, y: baseline - glyphHeight)
                drawSlot(0, bodyX + advance, baseline)
                canvas.draw(")", x: bodyX + advance + s[0].width, y: baseline - glyphHeight)
            case .recurring:
                drawSlot(0, x, baseline)
                drawSlot(1, x + s[0].width, baseline)
                canvas.horizontalLine(x: x + s[0].width, y: baseline - glyphHeight - 2, length: max(s[1].width - 1, 1))
            }
        }
    }

    private static func fractionGeometry(_ n: Box, _ d: Box, x: Int, baseline: Int)
        -> (barX: Int, barY: Int, barLength: Int, numeratorX: Int, numeratorBaseline: Int, denominatorX: Int, denominatorBaseline: Int) {
        let barLength = max(n.width, d.width) + 1
        let bar = baseline - 4
        return (x, bar, barLength, x + 1 + (barLength - 1 - n.width) / 2, bar - 1 - n.descent,
                x + 1 + (barLength - 1 - d.width) / 2, bar + 2 + d.ascent)
    }

    private static func drawRoot(radicand: Box, x: Int, baseline: Int, canvas: inout PixelCanvas) {
        let top = baseline - radicand.ascent - 2
        canvas.set(x, baseline - 4)
        canvas.set(x + 1, baseline - 3)
        canvas.set(x + 1, baseline - 2)
        canvas.set(x + 1, baseline - 1)
        canvas.verticalLine(x: x + 2, y: top, length: baseline + radicand.descent - top)
        canvas.horizontalLine(x: x + 2, y: top, length: radicand.width + 1)
    }
}
