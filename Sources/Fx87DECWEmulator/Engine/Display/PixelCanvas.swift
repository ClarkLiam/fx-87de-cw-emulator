/// Mutable pixel buffer used to compose a `CalculatorDisplayFrame`.
struct PixelCanvas {
    static let width = CalculatorDisplayFrame.width
    static let height = CalculatorDisplayFrame.height

    private(set) var pixels = Array(repeating: false, count: width * height)
    /// Drawing is limited to this rectangle (x, y, width, height).
    var clip = (x: 0, y: 0, width: width, height: height)

    func frame(contrast: Int) -> CalculatorDisplayFrame {
        CalculatorDisplayFrame(pixels: pixels, contrast: contrast)
    }

    func isSet(_ x: Int, _ y: Int) -> Bool {
        guard x >= 0, x < Self.width, y >= 0, y < Self.height else { return false }
        return pixels[y * Self.width + x]
    }

    mutating func set(_ x: Int, _ y: Int, _ on: Bool = true) {
        guard x >= clip.x, x < clip.x + clip.width, y >= clip.y, y < clip.y + clip.height,
              x >= 0, x < Self.width, y >= 0, y < Self.height else { return }
        pixels[y * Self.width + x] = on
    }

    mutating func fillRect(x: Int, y: Int, width: Int, height: Int, on: Bool = true) {
        guard width > 0, height > 0 else { return }
        for row in y..<(y + height) {
            for column in x..<(x + width) {
                set(column, row, on)
            }
        }
    }

    mutating func invertRect(x: Int, y: Int, width: Int, height: Int) {
        guard width > 0, height > 0 else { return }
        for row in y..<(y + height) {
            for column in x..<(x + width) where column >= clip.x && column < clip.x + clip.width {
                set(column, row, !isSet(column, row))
            }
        }
    }

    mutating func strokeRect(x: Int, y: Int, width: Int, height: Int, dotted: Bool = false) {
        for column in x..<(x + width) where !dotted || (column - x) % 2 == 0 {
            set(column, y)
            set(column, y + height - 1)
        }
        for row in y..<(y + height) where !dotted || (row - y) % 2 == 0 {
            set(x, row)
            set(x + width - 1, row)
        }
    }

    mutating func horizontalLine(x: Int, y: Int, length: Int) {
        fillRect(x: x, y: y, width: length, height: 1)
    }

    mutating func verticalLine(x: Int, y: Int, length: Int) {
        fillRect(x: x, y: y, width: 1, height: length)
    }

    mutating func line(from start: (Int, Int), to end: (Int, Int)) {
        var (x0, y0) = start
        let (x1, y1) = end
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var err = dx + dy
        while true {
            set(x0, y0)
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x0 += sx }
            if e2 <= dx { err += dx; y0 += sy }
        }
    }

    static func textWidth(_ text: String, font: PixelFont = .regular, scale: Int = 1) -> Int {
        guard !text.isEmpty else { return 0 }
        return (text.count * font.advance - 1) * scale
    }

    /// Draws text with its top-left corner at (x, y). Returns the x position after the text.
    @discardableResult
    mutating func draw(_ text: String, x: Int, y: Int, font: PixelFont = .regular, scale: Int = 1, inverted: Bool = false) -> Int {
        var cursorX = x
        for character in text {
            let rows = font.glyph(for: character)
            for (rowIndex, row) in rows.enumerated() {
                for (columnIndex, bit) in row.enumerated() where bit == "#" {
                    for dy in 0..<scale {
                        for dx in 0..<scale {
                            set(cursorX + columnIndex * scale + dx, y + rowIndex * scale + dy, !inverted)
                        }
                    }
                }
            }
            cursorX += font.advance * scale
        }
        return cursorX
    }

    mutating func drawCentered(_ text: String, y: Int, font: PixelFont = .regular, inverted: Bool = false) {
        draw(text, x: (Self.width - Self.textWidth(text, font: font)) / 2, y: y, font: font, inverted: inverted)
    }

    mutating func drawRightAligned(_ text: String, right: Int, y: Int, font: PixelFont = .regular) {
        draw(text, x: right - Self.textWidth(text, font: font), y: y, font: font)
    }
}
