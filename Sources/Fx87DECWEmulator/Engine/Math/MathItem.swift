/// Functions entered with their opening parenthesis, e.g. "sin(".
enum FunctionName: String, CaseIterable, Hashable {
    case sin, cos, tan, asin, acos, atan
    case sinh, cosh, tanh, asinh, acosh, atanh
    case sqrt, log, ln, abs, int, intg, rnd, rndFix, gcd, lcm, ranInt
    case pol, rec, sum, product, f, g
    case not, neg
    /// Tabellenk. range functions.
    case sheetMin, sheetMax, sheetMean, sheetSum

    var text: String {
        switch self {
        case .sin: return "sin("
        case .cos: return "cos("
        case .tan: return "tan("
        case .asin: return "sin⁻¹("
        case .acos: return "cos⁻¹("
        case .atan: return "tan⁻¹("
        case .sinh: return "sinh("
        case .cosh: return "cosh("
        case .tanh: return "tanh("
        case .asinh: return "sinh⁻¹("
        case .acosh: return "cosh⁻¹("
        case .atanh: return "tanh⁻¹("
        case .sqrt: return "√("
        case .log: return "log("
        case .ln: return "ln("
        case .abs: return "Abs("
        case .int: return "Int("
        case .intg: return "Intg("
        case .rnd: return "Rnd("
        case .rndFix: return "RndFix("
        case .gcd: return "GCD("
        case .lcm: return "LCM("
        case .ranInt: return "RanInt#("
        case .pol: return "Pol("
        case .rec: return "Rec("
        case .sum: return "Σ("
        case .product: return "Π("
        case .f: return "f("
        case .g: return "g("
        case .not: return "Not("
        case .neg: return "Neg("
        case .sheetMin: return "Min("
        case .sheetMax: return "Max("
        case .sheetMean: return "Mean("
        case .sheetSum: return "Sum("
        }
    }
}

/// Operators written after their operand.
enum PostfixOperator: Hashable {
    case square, reciprocal, factorial, percent
    case degreeUnit, radianUnit, gradianUnit
    case prefix(Character)
    case conversion(Int)

    var text: String {
        switch self {
        case .square: return "²"
        case .reciprocal: return "⁻¹"
        case .factorial: return "!"
        case .percent: return "%"
        case .degreeUnit: return "°"
        case .radianUnit: return "ʳ"
        case .gradianUnit: return "ᵍ"
        case .prefix(let symbol): return String(symbol)
        case .conversion(let index): return UnitConversions.all[index].text
        }
    }
}

enum Comparison: String, CaseIterable, Hashable {
    case equal = "="
    case notEqual = "≠"
    case greater = ">"
    case greaterOrEqual = "≥"
    case less = "<"
    case lessOrEqual = "≤"
}

enum LogicOperator: String, CaseIterable, Hashable {
    case and, or, xor, xnor
}

/// One symbol of the input line.
enum Atom: Hashable {
    /// 0–9, and 10–15 for hexadecimal A–F in Basis-N.
    case digit(Int)
    case decimalPoint
    case add, subtract, multiply, divide
    /// Negative sign (−) from the catalog; always a prefix sign.
    case negative
    case openParenthesis, closeParenthesis, separator
    case ans, pi, euler, random
    case variable(Character)
    case function(FunctionName)
    case postfix(PostfixOperator)
    /// Linear power "^(".
    case power
    /// Linear n-th root "ˣ√(": index on the left.
    case xRoot
    /// Linear fraction bar "⌟".
    case fractionBar
    /// Sexagesimal mark "°".
    case sexagesimal
    case remainderDivide
    case permutation, combination
    case comparison(Comparison)
    case logic(LogicOperator)
    /// Basis-N prefixes d, h, b, o.
    case basePrefix(Character)
    case constant(Int)
    /// Statistics variables such as x̄ (index into StatisticsVariables).
    case statistic(Int)
    /// Display-only text in results (e.g. "Wahr", "R=").
    case label(String)
    /// Spreadsheet cell reference: column 0–4 (A–E), row 0–44; "$" marks absolute parts.
    case cell(column: Int, row: Int, absoluteColumn: Bool, absoluteRow: Bool)
    /// Absolute reference mark typed before resolution into `.cell`.
    case dollar
    /// Range separator in Min(A1:A3).
    case colon

    var text: String {
        switch self {
        case .digit(let value): return value < 10 ? String(value) : String(Character(UnicodeScalar(55 + value)!))
        case .decimalPoint: return ","
        case .add: return "+"
        case .subtract: return "−"
        case .multiply: return "×"
        case .divide: return "÷"
        case .negative: return "-"
        case .openParenthesis: return "("
        case .closeParenthesis: return ")"
        case .separator: return ";"
        case .ans: return "Ans"
        case .pi: return "π"
        case .euler: return "e"
        case .random: return "Ran#"
        case .variable(let name): return String(name)
        case .function(let function): return function.text
        case .postfix(let op): return op.text
        case .power: return "^("
        case .xRoot: return "ˣ√("
        case .fractionBar: return "⌟"
        case .sexagesimal: return "°"
        case .remainderDivide: return "÷R"
        case .permutation: return "P"
        case .combination: return "C"
        case .comparison(let comparison): return comparison.rawValue
        case .logic(let op): return " \(op.rawValue) "
        case .basePrefix(let prefix): return String(prefix)
        case .constant(let index): return ScientificConstants.all[index].symbol
        case .statistic(let index): return StatisticsVariables.all[index].symbol
        case .label(let text): return text
        case .cell(let column, let row, let absoluteColumn, let absoluteRow):
            return (absoluteColumn ? "$" : "") + String(Character(UnicodeScalar(65 + column)!)) + (absoluteRow ? "$" : "") + String(row + 1)
        case .dollar: return "$"
        case .colon: return ":"
        }
    }

    /// Whether this atom can begin a factor (for implied multiplication).
    var startsFactor: Bool {
        switch self {
        case .digit, .decimalPoint, .openParenthesis, .function, .ans, .pi, .euler, .random,
             .variable, .constant, .statistic, .basePrefix, .cell, .dollar:
            return true
        default:
            return false
        }
    }

    /// Tokens that continue from Ans when typed straight after a result.
    var continuesFromAnswer: Bool {
        switch self {
        case .add, .subtract, .multiply, .divide, .power, .fractionBar, .remainderDivide,
             .permutation, .combination, .xRoot, .sexagesimal, .logic:
            return true
        case .postfix(let op):
            if case .conversion = op { return true }
            if case .prefix = op { return false }
            return true
        default:
            return false
        }
    }
}

enum TemplateKind: Hashable {
    case fraction        // [numerator, denominator]
    case mixedFraction   // [whole, numerator, denominator]
    case squareRoot      // [radicand]
    case nthRoot         // [index, radicand]
    case power           // [exponent] — superscript after the preceding item
    case logBase         // [base, argument]
    case absolute        // [content]
    case summation       // [expression, from, to]
    case product         // [expression, from, to]
    case recurring       // [fixed digits, repeating digits]

    var slotCount: Int {
        switch self {
        case .fraction, .nthRoot, .logBase, .recurring: return 2
        case .mixedFraction, .summation, .product: return 3
        case .squareRoot, .power, .absolute: return 1
        }
    }

    /// Slot that receives an operand captured with INS.
    var captureSlot: Int {
        switch self {
        case .nthRoot, .logBase: return 1
        default: return 0
        }
    }
}

struct Template: Hashable {
    var kind: TemplateKind
    var slots: [[MathItem]]

    init(_ kind: TemplateKind, slots: [[MathItem]]? = nil) {
        self.kind = kind
        self.slots = slots ?? Array(repeating: [], count: kind.slotCount)
    }
}

/// An entry of an expression: a single symbol or a natural-display template with slots.
indirect enum MathItem: Hashable {
    case atom(Atom)
    case template(Template)

    var atom: Atom? {
        if case .atom(let atom) = self { return atom }
        return nil
    }
}

extension Array where Element == MathItem {
    init(atoms: [Atom]) {
        self = atoms.map { .atom($0) }
    }

    /// Single-line text form (templates written in their Linear spelling).
    var linearText: String {
        map { item -> String in
            switch item {
            case .atom(let atom):
                return atom.text
            case .template(let template):
                let s = template.slots.map(\.linearText)
                switch template.kind {
                case .fraction: return "\(s[0])⌟\(s[1])"
                case .mixedFraction: return "\(s[0])⌟\(s[1])⌟\(s[2])"
                case .squareRoot: return "√(\(s[0]))"
                case .nthRoot: return "\(s[0])ˣ√(\(s[1]))"
                case .power: return "^(\(s[0]))"
                case .logBase: return "log(\(s[0]);\(s[1]))"
                case .absolute: return "Abs(\(s[0]))"
                case .summation: return "Σ(\(s[0]);\(s[1]);\(s[2]))"
                case .product: return "Π(\(s[0]);\(s[1]);\(s[2]))"
                case .recurring: return "\(s[0])[\(s[1])]"
                }
            }
        }.joined()
    }

    var containsTemplates: Bool {
        contains { if case .template = $0 { return true } else { return false } }
    }
}
