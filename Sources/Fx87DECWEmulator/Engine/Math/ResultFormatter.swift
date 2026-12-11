import Foundation

/// FORMAT menu conversions.
enum ResultForm: Equatable, CaseIterable {
    case standard, decimal, primeFactors, recurring, improperFraction, mixedFraction, engineering, sexagesimal

    var title: String {
        switch self {
        case .standard: return "Voreinstellung"
        case .decimal: return "Dezimal"
        case .primeFactors: return "Primfaktor"
        case .recurring: return "Periodendarstell."
        case .improperFraction: return "Unechter Bruch"
        case .mixedFraction: return "Gemischter Bruch"
        case .engineering: return "ENG Notation"
        case .sexagesimal: return "Sexagesimal"
        }
    }
}

/// Turns values into displayable items: natural-display templates in Math output,
/// plain atoms (with ⌟ fractions) in Linear output.
enum ResultFormatter {
    static let significantDigits = 10

    struct Decimal: Equatable {
        var mantissa: String
        var exponent: Int?
        /// Decimal prefix symbol shown instead of an exponent.
        var prefix: Character?
    }

    // MARK: Decimal

    static func decimal(_ value: Double, settings: CalculatorSettings, forceNorm1: Bool = false) -> Decimal {
        let format = forceNorm1 ? .norm1 : settings.numberFormat
        if settings.decimalPrefixes, !forceNorm1, value != 0 {
            let engineering = self.engineering(value, settings: settings, shift: 0)
            if let exponent = engineering.exponent, let prefix = DecimalPrefixes.symbol(forExponent: exponent) {
                return Decimal(mantissa: engineering.mantissa, exponent: nil, prefix: prefix)
            }
            if engineering.exponent == 0 || engineering.exponent == nil {
                return Decimal(mantissa: engineering.mantissa, exponent: nil, prefix: nil)
            }
        }
        guard value != 0 else {
            if case .fix(let n) = format { return Decimal(mantissa: localized(String(format: "%.\(n)f", 0.0), settings)) }
            if case .sci(let n) = format {
                let digits = max(n == 0 ? 10 : n, 1)
                return Decimal(mantissa: localized(String(format: "%.\(digits - 1)f", 0.0), settings), exponent: 0)
            }
            return Decimal(mantissa: "0")
        }

        switch format {
        case .fix(let n):
            if abs(value) >= 1e10 { return scientific(value, digits: 10, trim: true, settings: settings) }
            return Decimal(mantissa: localized(String(format: "%.\(n)f", value), settings))
        case .sci(let n):
            return scientific(value, digits: n == 0 ? 10 : n, trim: false, settings: settings)
        case .norm1, .norm2:
            let small = format == .norm1 ? -2 : -9
            let parts = splitScientific(value, digits: significantDigits)
            if parts.exponent < small || parts.exponent >= 10 {
                return scientific(value, digits: significantDigits, trim: true, settings: settings)
            }
            return Decimal(mantissa: positional(parts, settings: settings))
        }
    }

    private static func splitScientific(_ value: Double, digits: Int) -> (negative: Bool, digits: String, exponent: Int) {
        let text = String(format: "%.\(digits - 1)e", value)
        let parts = text.split(separator: "e")
        return (parts[0].hasPrefix("-"), parts[0].filter(\.isNumber), Int(parts[1]) ?? 0)
    }

    private static func positional(_ parts: (negative: Bool, digits: String, exponent: Int), settings: CalculatorSettings) -> String {
        let digits = parts.digits
        var integer: String
        var fraction: String
        if parts.exponent < 0 {
            integer = "0"
            fraction = String(repeating: "0", count: -parts.exponent - 1) + digits
        } else {
            integer = String(digits.prefix(parts.exponent + 1))
            if integer.count < parts.exponent + 1 { integer += String(repeating: "0", count: parts.exponent + 1 - integer.count) }
            fraction = String(digits.dropFirst(parts.exponent + 1))
        }
        while fraction.hasSuffix("0") { fraction.removeLast() }
        var text = settings.digitSeparator ? grouped(integer) : integer
        if !fraction.isEmpty { text += "," + fraction }
        return (parts.negative ? "−" : "") + text
    }

    private static func scientific(_ value: Double, digits: Int, trim: Bool, settings: CalculatorSettings) -> Decimal {
        let parts = splitScientific(value, digits: digits)
        var tail = String(parts.digits.dropFirst())
        if trim { while tail.hasSuffix("0") { tail.removeLast() } }
        let mantissa = (parts.negative ? "−" : "") + String(parts.digits.prefix(1)) + (tail.isEmpty ? "" : "," + tail)
        return Decimal(mantissa: mantissa, exponent: parts.exponent)
    }

    static func engineering(_ value: Double, settings: CalculatorSettings, shift: Int) -> Decimal {
        guard value != 0 else { return Decimal(mantissa: "0", exponent: 0) }
        let parts = splitScientific(value, digits: significantDigits)
        var exponent = Int((Double(parts.exponent) / 3).rounded(.down)) * 3 + shift * 3
        exponent = max(min(exponent, 99), -99)
        let mantissaValue = Double(String(format: "%.9e", value))! / pow(10, Double(exponent))
        var text = String(format: "%.12f", abs(mantissaValue))
        if text.contains(".") {
            while text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
        }
        // Keep at most 10 significant digits.
        let significant = text.filter(\.isNumber).drop { $0 == "0" }.count
        if significant > significantDigits, let dot = text.firstIndex(of: ".") {
            let integerDigits = text.distance(from: text.startIndex, to: dot)
            let decimals = max(0, significantDigits - integerDigits)
            text = String(format: "%.\(decimals)f", abs(mantissaValue))
            while text.contains("."), text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
        }
        text = text.replacingOccurrences(of: ".", with: ",")
        return Decimal(mantissa: (value < 0 ? "−" : "") + text, exponent: exponent)
    }

    private static func localized(_ text: String, _ settings: CalculatorSettings) -> String {
        var t = text.replacingOccurrences(of: "-", with: "−")
        if settings.digitSeparator {
            let negative = t.hasPrefix("−")
            if negative { t.removeFirst() }
            let parts = t.split(separator: ".", omittingEmptySubsequences: false)
            t = grouped(String(parts[0])) + (parts.count > 1 ? "," + parts[1] : "")
            return (negative ? "−" : "") + t
        }
        return t.replacingOccurrences(of: ".", with: ",")
    }

    private static func grouped(_ integer: String) -> String {
        var result = ""
        for (offset, character) in integer.reversed().enumerated() {
            if offset > 0, offset % 3 == 0 { result.append(".") }
            result.append(character)
        }
        return String(result.reversed())
    }

    static func decimalItems(_ decimal: Decimal) -> [MathItem] {
        var items = textItems(decimal.mantissa)
        if let exponent = decimal.exponent {
            items += [.atom(.multiply), .atom(.digit(1)), .atom(.digit(0))]
            items.append(.template(Template(.power, slots: [textItems(exponent < 0 ? "−\(-exponent)" : "\(exponent)")])))
        }
        if let prefix = decimal.prefix {
            items.append(.atom(.postfix(.prefix(prefix))))
        }
        return items
    }

    /// Converts display text to atoms (digits, comma, minus; anything else as labels).
    static func textItems(_ text: String) -> [MathItem] {
        text.map { character -> MathItem in
            if let digit = character.wholeNumberValue, character.isASCII { return .atom(.digit(digit)) }
            switch character {
            case ",": return .atom(.decimalPoint)
            case "−": return .atom(.subtract)
            default: return .atom(.label(String(character)))
            }
        }
    }

    // MARK: Results

    /// Display items for a value in the requested form, or nil if the form does not apply.
    static func items(for value: Value, form: ResultForm, settings: CalculatorSettings, engineeringShift: Int = 0) -> [MathItem]? {
        let math = settings.inputOutput.isMathInput
        switch form {
        case .standard:
            if value.isSexagesimal { return sexagesimalItems(value.double) }
            if settings.inputOutput.isDecimalOutput { return decimalItems(decimal(value.double, settings: settings)) }
            if let exact = exactItems(value, settings: settings, allowSurds: math) { return exact }
            return decimalItems(decimal(value.double, settings: settings))
        case .decimal:
            return decimalItems(decimal(value.double, settings: settings))
        case .improperFraction, .mixedFraction:
            guard let r = value.exactOrRecognised?.rational, !r.isInteger,
                  let items = fractionItems(r, mixed: form == .mixedFraction, math: math) else { return nil }
            return items
        case .primeFactors:
            return primeFactorItems(value)
        case .recurring:
            guard math, let r = value.exactOrRecognised?.rational, !r.isInteger else { return nil }
            return recurringItems(r)
        case .engineering:
            return decimalItems(engineering(value.double, settings: settings, shift: engineeringShift)) + [.atom(.label("◀▶"))].prefix(0)
        case .sexagesimal:
            guard abs(value.double) < 1e10 else { return nil }
            return sexagesimalItems(value.double)
        }
    }

    /// FORMAT menu entries that apply to a value.
    static func availableForms(for value: Value, settings: CalculatorSettings) -> [ResultForm] {
        var forms: [ResultForm] = [.standard, .decimal]
        if primeFactorItems(value) != nil { forms.append(.primeFactors) }
        if items(for: value, form: .recurring, settings: settings) != nil { forms.append(.recurring) }
        if items(for: value, form: .improperFraction, settings: settings) != nil {
            forms += [.improperFraction, .mixedFraction]
        }
        forms.append(.engineering)
        if abs(value.double) < 1e10 { forms.append(.sexagesimal) }
        return forms
    }

    // MARK: Exact forms

    private static func exactItems(_ value: Value, settings: CalculatorSettings, allowSurds: Bool) -> [MathItem]? {
        // Linear output prefers decimals once a decimal literal took part.
        if !allowSurds, value.involvesDecimal { return nil }
        guard let exact = value.exactOrRecognised else { return nil }
        switch exact {
        case .pi(let q):
            guard allowSurds, abs(q.numerator) < 1000, q.denominator < 1000 else { return nil }
            var numerator: [MathItem] = abs(q.numerator) == 1 ? [] : textItems(String(abs(q.numerator)))
            numerator.append(.atom(.pi))
            let sign: [MathItem] = q.isNegative ? [.atom(.subtract)] : []
            if q.denominator == 1 { return sign + numerator }
            return sign + [.template(Template(.fraction, slots: [numerator, textItems(String(q.denominator))]))]
        case .surds:
            if let r = exact.rational {
                if r.isInteger {
                    guard abs(r.numerator) < 10_000_000_000 else { return nil }
                    return decimalItems(decimal(r.doubleValue, settings: settings))
                }
                return fractionItems(r, mixed: settings.fractionResult == .mixed, math: allowSurds)
            }
            guard allowSurds else { return nil }
            var items: [MathItem] = []
            for (offset, term) in exact.sortedTerms.enumerated() {
                guard let termItems = surdTermItems(radicand: term.radicand, coefficient: term.coefficient) else { return nil }
                if offset > 0 {
                    items.append(.atom(term.coefficient.isNegative ? .subtract : .add))
                } else if term.coefficient.isNegative {
                    items.append(.atom(.subtract))
                }
                items += termItems
            }
            return items
        }
    }

    /// |q|·√b as a√b or a√b / c (sign handled by the caller).
    private static func surdTermItems(radicand: Int, coefficient: Rational) -> [MathItem]? {
        let a = abs(coefficient.numerator)
        let c = coefficient.denominator
        if radicand == 1 {
            guard a < 100, c < 100 else { return nil }
            return c == 1 ? textItems(String(a)) : [.template(Template(.fraction, slots: [textItems(String(a)), textItems(String(c))]))]
        }
        guard a >= 1, a < 100, radicand > 1, radicand < 1000, c < 100 else { return nil }
        var numerator: [MathItem] = a == 1 ? [] : textItems(String(a))
        numerator.append(.template(Template(.squareRoot, slots: [textItems(String(radicand))])))
        return c == 1 ? numerator : [.template(Template(.fraction, slots: [numerator, textItems(String(c))]))]
    }

    private static func digitCount(_ n: Int) -> Int { String(abs(n)).count }

    static func fractionItems(_ r: Rational, mixed: Bool, math: Bool) -> [MathItem]? {
        let whole = r.numerator / r.denominator
        let remainder = abs(r.numerator % r.denominator)
        // The mixed form, including separators, must fit in 10 digits.
        let mixedLength = (whole != 0 ? digitCount(whole) + 1 : 0) + digitCount(remainder) + digitCount(r.denominator) + 1
        guard mixedLength <= 10 || (!mixed && digitCount(r.numerator) + digitCount(r.denominator) + 1 <= 10) else { return nil }
        guard mixedLength <= 10 else { return nil }
        let sign: [MathItem] = r.isNegative ? [.atom(.subtract)] : []

        if mixed, whole != 0 {
            if math {
                return sign + [.template(Template(.mixedFraction, slots: [textItems(String(abs(whole))), textItems(String(remainder)),
                                                                          textItems(String(r.denominator))]))]
            }
            return sign + textItems(String(abs(whole))) + [.atom(.fractionBar)] + textItems(String(remainder))
                + [.atom(.fractionBar)] + textItems(String(r.denominator))
        }
        if math {
            return sign + [.template(Template(.fraction, slots: [textItems(String(abs(r.numerator))), textItems(String(r.denominator))]))]
        }
        return sign + textItems(String(abs(r.numerator))) + [.atom(.fractionBar)] + textItems(String(r.denominator))
    }

    private static func primeFactorItems(_ value: Value) -> [MathItem]? {
        guard value.isInteger, value.double >= 2, value.double < 1e10 else { return nil }
        let n = Int(value.double)
        let (factors, remainder) = IntegerMath.factorize(n)
        var items: [MathItem] = []
        for (offset, factor) in factors.enumerated() {
            if offset > 0 { items.append(.atom(.multiply)) }
            items += textItems(String(factor.prime))
            if factor.exponent > 1 {
                items.append(.template(Template(.power, slots: [textItems(String(factor.exponent))])))
            }
        }
        if remainder > 1 {
            if !items.isEmpty { items.append(.atom(.multiply)) }
            items += [.atom(.openParenthesis)] + textItems(String(remainder)) + [.atom(.closeParenthesis)]
        }
        return items
    }

    private static func recurringItems(_ r: Rational) -> [MathItem]? {
        var remainder = abs(r.numerator) % r.denominator
        let integerPart = abs(r.numerator) / r.denominator
        var digits: [Int] = []
        var seen: [Int: Int] = [:]
        while remainder != 0, seen[remainder] == nil {
            seen[remainder] = digits.count
            remainder *= 10
            digits.append(remainder / r.denominator)
            remainder %= r.denominator
            if digits.count > 90 { return nil }
        }
        guard remainder != 0, let start = seen[remainder] else { return nil } // terminating decimal
        let fixed = String(integerPart) + "," + digits[..<start].map(String.init).joined()
        let repeating = digits[start...].map(String.init).joined()
        let sign: [MathItem] = r.isNegative ? [.atom(.subtract)] : []
        return sign + [.template(Template(.recurring, slots: [textItems(fixed), textItems(repeating)]))]
    }

    static func sexagesimalItems(_ value: Double) -> [MathItem] {
        var total = abs(value) * 3600
        total = (total * 1e6).rounded() / 1e6
        let degrees = Int(total / 3600)
        let minutes = Int((total - Double(degrees) * 3600) / 60)
        var seconds = total - Double(degrees) * 3600 - Double(minutes) * 60
        seconds = (seconds * 100).rounded() / 100
        var secondsText = String(format: "%.2f", seconds)
        while secondsText.hasSuffix("0") { secondsText.removeLast() }
        if secondsText.hasSuffix(".") { secondsText.removeLast() }
        secondsText = secondsText.replacingOccurrences(of: ".", with: ",")
        let text = (value < 0 ? "−" : "") + "\(degrees)°\(minutes)'\(secondsText)\""
        return textItems(text)
    }

    // MARK: Whole outputs

    static func outputItems(_ output: CalculationOutput, form: ResultForm, settings: CalculatorSettings,
                            engineeringShift: Int = 0) -> [MathItem] {
        switch output {
        case .value(let value):
            return items(for: value, form: form, settings: settings, engineeringShift: engineeringShift)
                ?? items(for: value, form: .standard, settings: settings)!
        case .coordinates(let firstName, let first, let secondName, let second):
            return textItems("\(firstName)=") + items(for: first, form: .standard, settings: settings)!
                + [.atom(.separator)] + textItems("\(secondName)=") + items(for: second, form: .standard, settings: settings)!
        case .remainder(let quotient, let remainder):
            return items(for: quotient, form: .standard, settings: settings)! + textItems(";R=")
                + items(for: remainder, form: .standard, settings: settings)!
        case .truth(let truth):
            return textItems(truth ? "Wahr" : "Falsch")
        }
    }
}
