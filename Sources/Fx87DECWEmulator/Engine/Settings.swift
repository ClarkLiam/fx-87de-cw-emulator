/// Calculator settings (SETTINGS menu). Defaults follow the manual (marked ◆ there).
struct CalculatorSettings: Equatable {
    enum InputOutput: Equatable, CaseIterable {
        case mathMath, mathDecimal, linearLinear, linearDecimal

        var title: String {
            switch self {
            case .mathMath: return "Mathe -> Mathe"
            case .mathDecimal: return "Mathe -> Dezimal"
            case .linearLinear: return "Linear -> Linear"
            case .linearDecimal: return "Linear -> Dezim."
            }
        }

        var isMathInput: Bool { self == .mathMath || self == .mathDecimal }
        var isDecimalOutput: Bool { self == .mathDecimal || self == .linearDecimal }
    }

    enum NumberFormat: Equatable {
        case fix(Int)
        case sci(Int)
        case norm1
        case norm2

        var indicator: String? {
            switch self {
            case .fix: return "FIX"
            case .sci: return "SCI"
            default: return nil
            }
        }
    }

    enum FractionResult: Equatable { case mixed, improper }
    enum FontSize: Equatable { case normal, small }

    var inputOutput: InputOutput = .mathMath
    var angleUnit: AngleUnit = .degree
    var numberFormat: NumberFormat = .norm2
    var decimalPrefixes = false
    var fractionResult: FractionResult = .improper
    var digitSeparator = false
    var contrast = 5
    var autoPowerOffMinutes = 10
    var multilineFont: FontSize = .normal
    var qrVersion = 11

    static let contrastRange = 0...9
}

enum AngleUnit: Equatable, CaseIterable {
    case degree, radian, gradian

    var indicator: String {
        switch self {
        case .degree: return "D"
        case .radian: return "R"
        case .gradian: return "G"
        }
    }

    var title: String {
        switch self {
        case .degree: return "Gradmaß (D)"
        case .radian: return "Bogenmaß (R)"
        case .gradian: return "Gon (G)"
        }
    }

    /// Size of a quarter turn in this unit.
    var quarterTurn: Double {
        switch self {
        case .degree: return 90
        case .radian: return Double.pi / 2
        case .gradian: return 100
        }
    }
}
