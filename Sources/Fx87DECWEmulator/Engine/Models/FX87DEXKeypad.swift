// fx-87DE X keypad: key identifiers and the adapter that drives the shared engine.
// Pure Swift: no SwiftUI dependency.

/// Every physical key target on the fx-87DE X (measured from the Casio quick guide's front photo).
enum FX87DEXKeyID: String, CaseIterable {
    case shift, alpha, menu, on
    case cursorUp, cursorDown, cursorLeft, cursorRight
    case optn, calc, summation, variableX
    case fraction, squareRoot, square, power, logBase, ln
    case negative, degMinSec, reciprocal, sin, cos, tan
    case sto, eng, openParenthesis, closeParenthesis, standardToDecimal, memoryPlus
    case digit7, digit8, digit9, delete, allClear
    case digit4, digit5, digit6, multiply, divide
    case digit1, digit2, digit3, add, subtract
    case digit0, decimalSeparator, exponent, ans, equals
}

/// Translates fx-87DE X key presses (with its own SHIFT and ALPHA layers) into fx-87DE CW engine keys.
///
/// The engine is the fx-87DE CW's, so only X functions that exist on the CW are connected.
/// X-only functions (CALC, ENG, M+, CONST, CONV, …) are accepted and ignored.
final class FX87DEXAdapter {
    private(set) var isAlpha = false

    func press(_ key: FX87DEXKeyID, core: CalculatorCore) {
        guard core.isOn else {
            if key == .on { core.press(.on) }
            return
        }

        switch key {
        case .shift:
            setAlpha(false, core: core)
            core.press(.shift)
            return
        case .alpha:
            if core.isShifted { core.press(.shift) }
            setAlpha(!isAlpha, core: core)
            return
        default:
            break
        }

        let shifted = core.isShifted
        let alpha = isAlpha
        // Clear the engine's SHIFT state; each sequence sets it again where it needs it.
        if shifted { core.press(.shift) }
        setAlpha(false, core: core)

        for engineKey in Self.sequence(for: key, shifted: shifted, alpha: alpha) {
            core.press(engineKey)
        }
    }

    private func setAlpha(_ value: Bool, core: CalculatorCore) {
        isAlpha = value
        core.showsAlphaIndicator = value
    }

    /// Engine key sequence for an X key on its primary, SHIFT or ALPHA layer. Empty means not supported.
    static func sequence(for key: FX87DEXKeyID, shifted: Bool, alpha: Bool) -> [CalculatorKeyID] {
        if alpha { return alphaSequence(for: key) }
        if shifted { return shiftSequence(for: key) }
        return primarySequence(for: key)
    }

    private static func primarySequence(for key: FX87DEXKeyID) -> [CalculatorKeyID] {
        switch key {
        case .shift, .alpha: return []
        case .menu: return [.home]
        case .on: return [.on]
        case .cursorUp: return [.cursorUp]
        case .cursorDown: return [.cursorDown]
        case .cursorLeft: return [.cursorLeft]
        case .cursorRight: return [.cursorRight]
        case .optn: return [.tools]
        case .calc, .summation: return []
        case .variableX: return [.variableX]
        case .fraction: return [.fraction]
        case .squareRoot: return [.squareRoot]
        case .square: return [.square]
        case .power: return [.power]
        case .logBase: return [.logBase]
        case .ln: return [.shift, .logBase]
        case .negative: return [.shift, .subtract]
        case .degMinSec: return []
        case .reciprocal: return [.shift, .power]
        case .sin: return [.sin]
        case .cos: return [.cos]
        case .tan: return [.tan]
        case .sto: return [.variable]
        case .eng: return []
        case .openParenthesis: return [.openParenthesis]
        case .closeParenthesis: return [.closeParenthesis]
        case .standardToDecimal: return [.format]
        case .memoryPlus: return []
        case .digit0: return [.digit(0)]
        case .digit1: return [.digit(1)]
        case .digit2: return [.digit(2)]
        case .digit3: return [.digit(3)]
        case .digit4: return [.digit(4)]
        case .digit5: return [.digit(5)]
        case .digit6: return [.digit(6)]
        case .digit7: return [.digit(7)]
        case .digit8: return [.digit(8)]
        case .digit9: return [.digit(9)]
        case .delete: return [.delete]
        case .allClear: return [.allClear]
        case .multiply: return [.multiply]
        case .divide: return [.divide]
        case .add: return [.add]
        case .subtract: return [.subtract]
        case .decimalSeparator: return [.decimalSeparator]
        case .exponent: return [.exponent]
        case .ans: return [.ans]
        case .equals: return [.execute]
        }
    }

    private static func shiftSequence(for key: FX87DEXKeyID) -> [CalculatorKeyID] {
        switch key {
        case .menu: return [.settings]                                // SETUP
        case .optn: return [.shift, .variableX]                       // QR
        case .calc: return [.shift, .openParenthesis]                 // =
        case .fraction: return [.shift, .fraction]                    // mixed fraction
        case .square: return [.power, .digit(3), .cursorRight]        // x³
        case .power: return [.shift, .squareRoot]                     // ⁿ√
        case .logBase: return [.digit(1), .digit(0), .power]          // 10^■
        case .ln: return [.shift, .digit(8), .power]                  // e^■
        case .negative: return [.shift, .square]                      // log
        case .sin: return [.shift, .sin]
        case .cos: return [.shift, .cos]
        case .tan: return [.shift, .tan]
        case .sto: return [.variable]                                 // RECALL
        case .closeParenthesis: return [.shift, .closeParenthesis]    // ;
        case .delete: return [.shift, .delete]                        // INS
        case .allClear: return [.shift, .allClear]                    // OFF
        case .exponent: return [.shift, .digit(7)]                    // π
        case .equals: return [.shift, .execute]                       // ≈
        case .cursorUp, .cursorDown, .cursorLeft, .cursorRight: return primarySequence(for: key)
        default: return []
        }
    }

    private static func alphaSequence(for key: FX87DEXKeyID) -> [CalculatorKeyID] {
        switch key {
        case .negative: return [.shift, .digit(4)]                    // A
        case .degMinSec: return [.shift, .digit(5)]                   // B
        case .reciprocal: return [.shift, .digit(6)]                  // C
        case .sin: return [.shift, .digit(1)]                         // D
        case .cos: return [.shift, .digit(2)]                         // E
        case .tan: return [.shift, .digit(3)]                         // F
        case .closeParenthesis: return [.shift, .digit(0)]            // x
        case .standardToDecimal: return [.shift, .decimalSeparator]   // y
        case .exponent: return [.shift, .digit(8)]                    // e
        case .cursorUp, .cursorDown, .cursorLeft, .cursorRight: return primarySequence(for: key)
        default: return []
        }
    }
}
