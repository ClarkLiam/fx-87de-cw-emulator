// Frontend/backend contract types. See docs/frontend-backend-contract.md.
// Pure Swift: no SwiftUI dependency.

/// Stable identifier for every physical key target on the fx-87DE CW.
enum CalculatorKeyID: Hashable {
    case on, home, settings, back, pageUp, pageDown
    case cursorUp, cursorDown, cursorLeft, cursorRight, ok
    case shift, variable, function, catalog, tools
    case variableX, fraction, squareRoot, power, square, logBase
    case ans, sin, cos, tan, openParenthesis, closeParenthesis
    case digit(Int), delete, allClear, multiply, divide, add, subtract
    case decimalSeparator, exponent, format, execute

    var identifier: String {
        switch self {
        case .digit(let value): return "digit\(value)"
        default: return String(describing: self)
        }
    }

    /// Every physical key of the fx-87DE CW.
    static let allKeys: [CalculatorKeyID] = [
        .on, .home, .settings, .back, .pageUp, .pageDown,
        .cursorUp, .cursorDown, .cursorLeft, .cursorRight, .ok,
        .shift, .variable, .function, .catalog, .tools,
        .variableX, .fraction, .squareRoot, .power, .square, .logBase,
        .ans, .sin, .cos, .tan, .openParenthesis, .closeParenthesis
    ] + (0...9).map { .digit($0) } + [
        .delete, .allClear, .multiply, .divide, .add, .subtract,
        .decimalSeparator, .exponent, .format, .execute
    ]

    private static let byIdentifier = Dictionary(uniqueKeysWithValues: allKeys.map { ($0.identifier, $0) })

    /// Looks a key up by its stable identifier (as stored in key bindings).
    init?(identifier: String) {
        guard let key = Self.byIdentifier[identifier] else { return nil }
        self = key
    }
}

/// Immutable monochrome LCD frame: 192 × 63 pixels, row-major.
struct CalculatorDisplayFrame: Equatable {
    static let width = 192
    static let height = 63
    static let blank = CalculatorDisplayFrame(pixels: Array(repeating: false, count: width * height))
    static let defaultContrast = 5

    let pixels: [Bool]
    /// Display contrast setting (0–9). The renderer maps it to ink darkness.
    let contrast: Int

    init(pixels: [Bool], contrast: Int = CalculatorDisplayFrame.defaultContrast) {
        precondition(pixels.count == Self.width * Self.height, "Display frame must contain 192 × 63 pixels")
        self.pixels = pixels
        self.contrast = contrast
    }

    var isBlank: Bool { !pixels.contains(true) }

    func isActive(row: Int, column: Int) -> Bool {
        pixels[row * Self.width + column]
    }
}
