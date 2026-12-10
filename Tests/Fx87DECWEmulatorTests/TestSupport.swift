import XCTest
@testable import Fx87DECWEmulator

/// Key shorthand for tests:
/// digits, "," decimal, + - * ÷, ( ), "/" fraction, "r" √, "q" x², "^" power, "s" "c" "t" sin cos tan,
/// "L" log base, "E" ×10ˣ, "A" Ans, "x" x, "S" SHIFT, "D" DEL, "<" ">" "u" "d" cursor ←→↑↓,
/// "C" AC, "=" EXE, "O" OK, "K" CATALOG, "T" TOOLS, "V" VARIABLE, "F" FUNCTION, "M" FORMAT, "H" HOME,
/// "G" SETTINGS, "B" BACK, "P" page down.
func key(for character: Character) -> CalculatorKeyID {
    if let digit = character.wholeNumberValue { return .digit(digit) }
    switch character {
    case ",": return .decimalSeparator
    case "+": return .add
    case "-": return .subtract
    case "*": return .multiply
    case "÷": return .divide
    case "/": return .fraction
    case "(": return .openParenthesis
    case ")": return .closeParenthesis
    case "S": return .shift
    case "r": return .squareRoot
    case "q": return .square
    case "^": return .power
    case "s": return .sin
    case "c": return .cos
    case "t": return .tan
    case "L": return .logBase
    case "E": return .exponent
    case "A": return .ans
    case "x": return .variableX
    case "D": return .delete
    case "<": return .cursorLeft
    case ">": return .cursorRight
    case "u": return .cursorUp
    case "d": return .cursorDown
    case "C": return .allClear
    case "=": return .execute
    case "O": return .ok
    case "K": return .catalog
    case "T": return .tools
    case "V": return .variable
    case "F": return .function
    case "M": return .format
    case "H": return .home
    case "G": return .settings
    case "B": return .back
    case "P": return .pageDown
    default: fatalError("Unknown test key \(character)")
    }
}

extension CalculatorCore {
    @discardableResult
    func type(_ keys: String) -> CalculatorCore {
        for character in keys where character != " " { press(key(for: character)) }
        return self
    }

    var calculate: CalculateApp { screens.first as! CalculateApp }

    /// Text of the currently shown result (linear spelling), or the error title.
    var resultText: String? {
        if let error = topScreen as? ErrorScreen { return error.error.kind.title }
        guard let entry = calculate.shownEntry else { return nil }
        return calculate.resultItems(entry, core: self).linearText
    }

    func set(_ mode: CalculatorSettings.InputOutput) -> CalculatorCore {
        setInputOutput(mode)
        return self
    }
}

func makeCore(_ mode: CalculatorSettings.InputOutput = .mathMath) -> CalculatorCore {
    CalculatorCore(randomSeed: 42).set(mode)
}

/// Runs keys + EXE on a fresh calculator and returns the shown result.
func result(_ keys: String, _ mode: CalculatorSettings.InputOutput = .linearDecimal) -> String {
    makeCore(mode).type(keys + "=").resultText ?? "<none>"
}
