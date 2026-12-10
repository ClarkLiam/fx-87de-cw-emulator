import Foundation

/// Position inside a nested expression: the template item index and slot index at each level.
struct SlotRef: Hashable {
    var item: Int
    var slot: Int
}

struct CursorLocation: Hashable {
    var path: [SlotRef]
    var index: Int
}

struct CalculationError: Error, Equatable {
    enum Kind: Equatable {
        case syntax, math, stack, argument

        var title: String {
            switch self {
            case .syntax: return "Syntaxfehler"
            case .math: return "Mathemat. Fehler"
            case .stack: return "Stapelfehler"
            case .argument: return "Argumentfehler"
            }
        }
    }

    let kind: Kind
    /// Where the cursor goes when the user returns to the expression.
    let location: CursorLocation

    init(kind: Kind, location: CursorLocation) {
        self.kind = kind
        self.location = location
    }

    init(_ kind: Kind) {
        self.kind = kind
        self.location = CursorLocation(path: [], index: 0)
    }
}

/// What a calculation produces.
enum CalculationOutput {
    case value(Value)
    /// Pol( / Rec( results, e.g. r and θ.
    case coordinates(firstName: String, first: Value, secondName: String, second: Value)
    /// ÷R: quotient and remainder.
    case remainder(quotient: Value, remainder: Value)
    /// Verifizieren: Wahr / Falsch.
    case truth(Bool)

    var primaryValue: Value {
        switch self {
        case .value(let value): return value
        case .coordinates(_, let first, _, _): return first
        case .remainder(let quotient, _): return quotient
        case .truth(let truth): return Value(integer: truth ? 1 : 0)
        }
    }
}

final class RandomSource {
    private var state: UInt64

    init(seed: UInt64 = UInt64(Date().timeIntervalSince1970 * 1000)) {
        state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    /// Uniform value in [0, 1).
    func next() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state >> 11) / Double(1 << 53)
    }
}

struct EvaluationContext {
    var angleUnit: AngleUnit = .degree
    var numberFormat: CalculatorSettings.NumberFormat = .norm2
    var answer: Value = .zero
    var variables: [Character: Value] = [:]
    var functionF: [MathItem]?
    var functionG: [MathItem]?
    var random = RandomSource()
    /// Radix in the Basis-N app; nil elsewhere.
    var radix: Int?
    var verifyEnabled = false
    var statistic: ((Int) -> Value?)?
    var estimate: ((Int, Value) -> Value?)?
    /// Value bound to x inside Σ, Π, f( and g(.
    var boundX: Value?
    /// Spreadsheet cell lookup: nil = empty cell; throws for an erroneous cell.
    var cell: ((Int, Int) throws -> Value?)?
}

/// Recursive-descent evaluator following the priority table of the manual (p. 182).
struct Evaluator {
    static let maximumMagnitude = 1e100
    static let minimumMagnitude = 1e-99
    private static let maximumDepth = 30
    private static let maximumFunctionDepth = 8

    private let items: [MathItem]
    private let pathPrefix: [SlotRef]
    private var context: EvaluationContext
    private var position = 0
    private var depth: Int
    private var functionDepth: Int

    private init(items: [MathItem], context: EvaluationContext, pathPrefix: [SlotRef], depth: Int, functionDepth: Int) {
        self.items = items
        self.context = context
        self.pathPrefix = pathPrefix
        self.depth = depth
        self.functionDepth = functionDepth
    }

    // MARK: Entry points

    static func evaluate(_ items: [MathItem], context: EvaluationContext) -> Result<CalculationOutput, CalculationError> {
        var evaluator = Evaluator(items: items, context: context, pathPrefix: [], depth: 0, functionDepth: 0)
        do {
            return .success(try evaluator.evaluateTopLevel())
        } catch let error as CalculationError {
            return .failure(error)
        } catch {
            return .failure(CalculationError(kind: .syntax, location: CursorLocation(path: [], index: items.count)))
        }
    }

    /// Evaluates to a single value (Pol/Rec/÷R/comparisons not allowed).
    static func value(of items: [MathItem], context: EvaluationContext) -> Result<Value, CalculationError> {
        switch evaluate(items, context: context) {
        case .success(.value(let value)): return .success(value)
        case .success: return .failure(CalculationError(kind: .syntax, location: CursorLocation(path: [], index: 0)))
        case .failure(let error): return .failure(error)
        }
    }

    private mutating func evaluateTopLevel() throws -> CalculationOutput {
        guard !items.isEmpty else { throw error(.syntax) }

        // Pol( / Rec( must form the whole expression.
        if case .atom(.function(let function))? = items.first, function == .pol || function == .rec {
            position = 1
            let args = try parseArguments(count: 2...2)
            guard position == items.count else { throw error(.syntax) }
            return try coordinates(function, args[0], args[1])
        }

        // ÷R at the top level.
        if let index = topLevelIndex(of: .remainderDivide) {
            let dividend = try subEvaluate(Array(items[..<index]), offset: 0)
            let divisor = try subEvaluate(Array(items[(index + 1)...]), offset: index + 1)
            position = items.count
            return try remainder(dividend, divisor)
        }

        let hasComparison = items.contains { if case .atom(.comparison) = $0 { return true } else { return false } }
        if hasComparison {
            guard context.verifyEnabled else { throw errorAtFirstComparison() }
            return .truth(try parseComparisonChain())
        }

        let value = try parseLogicOr()
        guard position == items.count else { throw error(.syntax) }
        return .value(value)
    }

    private func topLevelIndex(of atom: Atom) -> Int? {
        var level = 0
        for (index, item) in items.enumerated() {
            guard case .atom(let a) = item else { continue }
            switch a {
            case .openParenthesis, .function, .power, .xRoot: level += 1
            case .closeParenthesis: level -= 1
            default: if a == atom, level == 0 { return index }
            }
        }
        return nil
    }

    private func errorAtFirstComparison() -> CalculationError {
        let index = items.firstIndex { if case .atom(.comparison) = $0 { return true } else { return false } } ?? 0
        return CalculationError(kind: .syntax, location: CursorLocation(path: pathPrefix, index: index))
    }

    private func subEvaluate(_ part: [MathItem], offset: Int) throws -> Value {
        var sub = Evaluator(items: part, context: context, pathPrefix: pathPrefix, depth: depth, functionDepth: functionDepth)
        do {
            let value = try sub.parseLogicOr()
            guard sub.position == part.count else { throw sub.error(.syntax) }
            return value
        } catch let failure as CalculationError {
            var location = failure.location
            if location.path.count == pathPrefix.count { location.index += offset }
            throw CalculationError(kind: failure.kind, location: location)
        }
    }

    // MARK: Comparisons and logic

    private mutating func parseComparisonChain() throws -> Bool {
        var lhs = try parseLogicOr()
        var result = true
        var direction = 0 // 1 = <, -1 = >
        var sawEqualityKind = false
        var sawInequality = false
        var steps = 0

        while case .atom(.comparison(let comparison))? = peek {
            position += 1
            let rhs = try parseLogicOr()
            steps += 1
            switch comparison {
            case .less, .lessOrEqual:
                if direction == -1 { throw error(.syntax) }
                direction = 1
                sawInequality = true
            case .greater, .greaterOrEqual:
                if direction == 1 { throw error(.syntax) }
                direction = -1
                sawInequality = true
            case .notEqual:
                if sawEqualityKind && sawInequality { throw error(.syntax) }
                sawEqualityKind = true
            case .equal:
                break
            }
            if sawInequality && sawEqualityKind { throw error(.syntax) }
            result = result && Self.compare(lhs, comparison, rhs)
            lhs = rhs
        }
        guard steps > 0, position == items.count else { throw error(.syntax) }
        return result
    }

    private static func compare(_ a: Value, _ comparison: Comparison, _ b: Value) -> Bool {
        let equal: Bool
        if let ea = a.exact, let eb = b.exact, let difference = ea - eb {
            equal = difference.isZero
        } else {
            equal = abs(a.double - b.double) <= 1e-12 * max(abs(a.double), abs(b.double), 1e-300)
        }
        switch comparison {
        case .equal: return equal
        case .notEqual: return !equal
        case .less: return !equal && a.double < b.double
        case .lessOrEqual: return equal || a.double < b.double
        case .greater: return !equal && a.double > b.double
        case .greaterOrEqual: return equal || a.double > b.double
        }
    }

    private mutating func parseLogicOr() throws -> Value {
        var value = try parseLogicAnd()
        while case .atom(.logic(let op))? = peek, op != .and {
            position += 1
            let rhs = try parseLogicAnd()
            value = try logic(op, value, rhs)
        }
        return value
    }

    private mutating func parseLogicAnd() throws -> Value {
        var value = try parseAdditive()
        while case .atom(.logic(.and))? = peek {
            position += 1
            let rhs = try parseAdditive()
            value = try logic(.and, value, rhs)
        }
        return value
    }

    // MARK: Arithmetic levels

    private mutating func parseAdditive() throws -> Value {
        var value = try parseMultiplicative()
        while case .atom(let atom)? = peek, atom == .add || atom == .subtract {
            position += 1
            let rhs = try parseMultiplicative()
            value = try atom == .add ? add(value, rhs) : subtract(value, rhs)
        }
        return value
    }

    private mutating func parseMultiplicative() throws -> Value {
        var value = try parsePermutation()
        while case .atom(let atom)? = peek, atom == .multiply || atom == .divide {
            position += 1
            let rhs = try parsePermutation()
            value = try atom == .multiply ? multiply(value, rhs) : divide(value, rhs)
        }
        return value
    }

    private mutating func parsePermutation() throws -> Value {
        var value = try parseImplied()
        while case .atom(let atom)? = peek, atom == .permutation || atom == .combination {
            position += 1
            let rhs = try parseImplied()
            value = try permutationOrCombination(value, rhs, combination: atom == .combination)
        }
        return value
    }

    private mutating func parseImplied() throws -> Value {
        var value = try parseConversion()
        while let item = peek, Self.startsFactor(item) {
            let rhs = try parseConversion()
            value = try multiply(value, rhs)
        }
        return value
    }

    private static func startsFactor(_ item: MathItem) -> Bool {
        switch item {
        case .atom(let atom): return atom.startsFactor
        case .template(let template): return template.kind != .power
        }
    }

    private mutating func parseConversion() throws -> Value {
        var value = try parseSigned()
        while case .atom(.postfix(.conversion(let index)))? = peek {
            position += 1
            value = try checked(Value(UnitConversions.all[index].convert(value.double)))
        }
        return value
    }

    private mutating func parseSigned() throws -> Value {
        if case .atom(let atom)? = peek, atom == .subtract || atom == .add || atom == .negative {
            position += 1
            let value = try parseSigned()
            return atom == .add ? value : negate(value)
        }
        return try parseFraction()
    }

    private mutating func parseFraction() throws -> Value {
        var parts = [try parsePostfix()]
        while case .atom(.fractionBar)? = peek {
            position += 1
            parts.append(try parsePostfix())
        }
        switch parts.count {
        case 1: return parts[0]
        case 2: return try divide(parts[0], parts[1])
        case 3: return try mixedFraction(parts[0], parts[1], parts[2])
        default: throw error(.syntax)
        }
    }

    private mutating func parsePostfix() throws -> Value {
        var value = try parsePrimary()
        while let item = peek {
            switch item {
            case .template(let template) where template.kind == .power:
                let exponent = try slotValue(template, slot: 0, at: position)
                position += 1
                value = try power(value, exponent)
            case .atom(.power):
                position += 1
                let exponent = try parseGroupBody()
                value = try power(value, exponent)
            case .atom(.xRoot):
                position += 1
                let radicand = try parseGroupBody()
                value = try nthRoot(radicand, index: value)
            case .atom(.sexagesimal):
                value = try parseSexagesimal(startingWith: value)
            case .atom(.statistic(let index)) where StatisticsVariables.all[index].kind == .estimator:
                position += 1
                guard let estimate = context.estimate?(index, value) else { throw error(.math) }
                value = try checked(estimate)
            case .atom(.postfix(let op)):
                if case .conversion = op { return value }
                position += 1
                value = try applyPostfix(op, to: value)
            default:
                return value
            }
        }
        return value
    }

    private mutating func parseSexagesimal(startingWith degrees: Value) throws -> Value {
        // d°m°s° — degrees and minutes are required, seconds optional.
        position += 1 // first °
        var parts = [degrees]
        while parts.count < 3, let item = peek, case .atom(let atom) = item, atom.isNumberStart {
            let part = try parseNumberLiteral()
            guard case .atom(.sexagesimal)? = peek else { throw error(.syntax) }
            position += 1
            parts.append(part)
        }
        var total = parts[0]
        for (index, part) in parts.enumerated().dropFirst() {
            let divisor = Value(integer: index == 1 ? 60 : 3600)
            total = try add(total, divide(part, divisor))
        }
        total.isSexagesimal = true
        return total
    }

    private mutating func parsePrimary() throws -> Value {
        guard let item = peek else { throw error(.syntax) }

        if case .template(let template) = item {
            let index = position
            position += 1
            return try evaluateTemplate(template, at: index)
        }

        guard case .atom(let atom) = item else { throw error(.syntax) }
        switch atom {
        case .digit, .decimalPoint:
            return try parseNumberLiteral()
        case .basePrefix(let prefix):
            position += 1
            let radix = ["d": 10, "h": 16, "b": 2, "o": 8][prefix] ?? 10
            return try parseIntegerLiteral(radix: radix)
        case .pi:
            position += 1
            return .pi
        case .euler:
            position += 1
            return Value(M_E)
        case .ans:
            position += 1
            return context.answer
        case .random:
            position += 1
            let thousandths = Int(context.random.next() * 1000)
            return Value(rational: Rational(thousandths, 1000)!)
        case .variable(let name):
            position += 1
            if name == "x", let bound = context.boundX { return bound }
            return context.variables[name] ?? .zero
        case .constant(let index):
            position += 1
            return Value(ScientificConstants.all[index].value)
        case .statistic(let index):
            guard StatisticsVariables.all[index].kind == .value else { throw error(.syntax) }
            position += 1
            guard let value = context.statistic?(index) else { throw error(.math) }
            return value
        case .cell(let column, let row, _, _):
            guard let lookup = context.cell else { throw error(.syntax) }
            position += 1
            do { return try lookup(column, row) ?? .zero } catch { throw self.error(.math) }
        case .openParenthesis:
            position += 1
            return try parseGroupBody()
        case .function(let function):
            position += 1
            return try parseFunction(function)
        default:
            throw error(.syntax)
        }
    }

    // MARK: Numbers

    private mutating func parseNumberLiteral() throws -> Value {
        if let radix = context.radix { return try parseIntegerLiteral(radix: radix) }

        var text = ""
        var sawDecimal = false
        while case .atom(let atom)? = peek {
            if case .digit(let digit) = atom, digit < 10 {
                text.append(String(digit))
            } else if atom == .decimalPoint {
                guard !sawDecimal else { throw error(.syntax) }
                sawDecimal = true
                text.append(".")
            } else {
                break
            }
            position += 1
        }
        guard text != "." else { throw error(.syntax) }
        if let rational = Rational.fromDecimal(text) {
            return try checked(Value(rational: rational, involvesDecimal: sawDecimal))
        }
        guard let double = Double(text) else { throw error(.syntax) }
        return try checked(Value(double, involvesDecimal: sawDecimal))
    }

    private mutating func parseIntegerLiteral(radix: Int) throws -> Value {
        var value = 0
        var count = 0
        while case .atom(.digit(let digit))? = peek {
            guard digit < radix else { throw error(.syntax) }
            let (product, o1) = value.multipliedReportingOverflow(by: radix)
            let (sum, o2) = product.addingReportingOverflow(digit)
            guard !o1, !o2 else { throw error(.math) }
            value = sum
            count += 1
            position += 1
        }
        guard count > 0 else { throw error(.syntax) }
        if case .atom(.decimalPoint)? = peek { throw error(.syntax) }
        if radix != 10 || context.radix != nil {
            // Basis-N literals are 32-bit two's complement patterns.
            let bits = radix == 10 ? value : Int(Int32(truncatingIfNeeded: value))
            guard value <= (radix == 10 ? Int(Int32.max) : Int(UInt32.max)) else { throw error(.math) }
            return Value(integer: bits)
        }
        return Value(integer: value)
    }

    // MARK: Groups and functions

    /// Expression after "(" or "^(": ")" may be omitted at the end of input.
    private mutating func parseGroupBody() throws -> Value {
        try enterNesting()
        defer { depth -= 1 }
        let value = try parseLogicOr()
        try closeGroup()
        return value
    }

    private mutating func enterNesting() throws {
        depth += 1
        guard depth <= Self.maximumDepth else { throw error(.stack) }
    }

    private mutating func closeGroup() throws {
        if case .atom(.closeParenthesis)? = peek {
            position += 1
        } else if position < items.count {
            throw error(.syntax)
        }
    }

    private mutating func parseArguments(count: ClosedRange<Int>) throws -> [Value] {
        try enterNesting()
        defer { depth -= 1 }
        var args = [try parseLogicOr()]
        while case .atom(.separator)? = peek {
            position += 1
            args.append(try parseLogicOr())
        }
        try closeGroup()
        guard count.contains(args.count) else { throw error(.syntax) }
        return args
    }

    /// Raw argument expressions (for Σ, Π, which bind x).
    private mutating func parseRawArguments() throws -> [[MathItem]] {
        var args: [[MathItem]] = [[]]
        var level = 0
        while position < items.count {
            let item = items[position]
            if case .atom(let atom) = item {
                switch atom {
                case .openParenthesis, .function, .power, .xRoot: level += 1
                case .closeParenthesis:
                    if level == 0 { position += 1; return args }
                    level -= 1
                case .separator where level == 0:
                    args.append([])
                    position += 1
                    continue
                default: break
                }
            }
            args[args.count - 1].append(item)
            position += 1
        }
        return args
    }

    private mutating func parseFunction(_ function: FunctionName) throws -> Value {
        switch function {
        case .sum, .product:
            let start = position
            let args = try parseRawArguments()
            guard args.count == 3 else { throw CalculationError(kind: .syntax, location: CursorLocation(path: pathPrefix, index: start)) }
            let from = try subEvaluate(args[1], offset: start)
            let to = try subEvaluate(args[2], offset: start)
            return try summation(args[0], from: from, to: to, product: function == .product)
        case .f, .g:
            let args = try parseArguments(count: 1...1)
            return try applyDefinedFunction(function == .f ? context.functionF : context.functionG, to: args[0])
        case .log:
            let args = try parseArguments(count: 1...2)
            return args.count == 2 ? try logarithm(base: args[0], args[1]) : try logarithm(base: Value(integer: 10), args[0])
        case .gcd, .lcm, .rndFix, .ranInt:
            let args = try parseArguments(count: 2...2)
            return try twoArgumentFunction(function, args[0], args[1])
        case .pol, .rec:
            throw error(.syntax) // only valid as the whole expression
        case .sheetMin, .sheetMax, .sheetMean, .sheetSum:
            let start = position
            let args = try parseRawArguments()
            guard let lookup = context.cell, args.count == 1, args[0].count == 3,
                  case .atom(.cell(let c1, let r1, _, _)) = args[0][0], case .atom(.colon) = args[0][1],
                  case .atom(.cell(let c2, let r2, _, _)) = args[0][2] else {
                throw CalculationError(kind: .syntax, location: CursorLocation(path: pathPrefix, index: start))
            }
            var values: [Value] = []
            for column in min(c1, c2)...max(c1, c2) {
                for row in min(r1, r2)...max(r1, r2) {
                    let value: Value?
                    do { value = try lookup(column, row) } catch { throw self.error(.math) }
                    if let value { values.append(value) }
                }
            }
            guard !values.isEmpty else { throw error(.math) }
            switch function {
            case .sheetMin: return values.min { $0.double < $1.double }!
            case .sheetMax: return values.max { $0.double < $1.double }!
            default:
                var total = Value.zero
                for value in values { total = try add(total, value) }
                return function == .sheetSum ? total : try divide(total, Value(integer: values.count))
            }
        default:
            let args = try parseArguments(count: 1...1)
            return try applyFunction(function, args[0])
        }
    }

    // MARK: Templates

    private mutating func slotValue(_ template: Template, slot: Int, at index: Int) throws -> Value {
        let ref = SlotRef(item: index, slot: slot)
        guard !template.slots[slot].isEmpty else {
            throw CalculationError(kind: .syntax, location: CursorLocation(path: pathPrefix + [ref], index: 0))
        }
        var sub = Evaluator(items: template.slots[slot], context: context, pathPrefix: pathPrefix + [ref],
                            depth: depth + 1, functionDepth: functionDepth)
        guard sub.depth <= Self.maximumDepth else { throw error(.stack) }
        let value = try sub.parseLogicOr()
        guard sub.position == template.slots[slot].count else { throw sub.error(.syntax) }
        return value
    }

    private mutating func evaluateTemplate(_ template: Template, at index: Int) throws -> Value {
        switch template.kind {
        case .fraction:
            return try divide(slotValue(template, slot: 0, at: index), slotValue(template, slot: 1, at: index))
        case .mixedFraction:
            return try mixedFraction(slotValue(template, slot: 0, at: index), slotValue(template, slot: 1, at: index),
                                     slotValue(template, slot: 2, at: index))
        case .squareRoot:
            return try squareRoot(slotValue(template, slot: 0, at: index))
        case .nthRoot:
            return try nthRoot(slotValue(template, slot: 1, at: index), index: slotValue(template, slot: 0, at: index))
        case .logBase:
            return try logarithm(base: slotValue(template, slot: 0, at: index), slotValue(template, slot: 1, at: index))
        case .absolute:
            return try applyFunction(.abs, slotValue(template, slot: 0, at: index))
        case .summation, .product:
            let from = try slotValue(template, slot: 1, at: index)
            let to = try slotValue(template, slot: 2, at: index)
            guard !template.slots[0].isEmpty else {
                throw CalculationError(kind: .syntax, location: CursorLocation(path: pathPrefix + [SlotRef(item: index, slot: 0)], index: 0))
            }
            return try summation(template.slots[0], from: from, to: to, product: template.kind == .product)
        case .recurring:
            return try recurringDecimal(template, at: index)
        case .power:
            throw CalculationError(kind: .syntax, location: CursorLocation(path: pathPrefix, index: index))
        }
    }

    private func recurringDecimal(_ template: Template, at index: Int) throws -> Value {
        func digits(_ slot: [MathItem]) -> String? {
            var text = ""
            for item in slot {
                guard case .atom(let atom) = item else { return nil }
                switch atom {
                case .digit(let d) where d < 10: text.append(String(d))
                case .decimalPoint: text.append(".")
                default: return nil
                }
            }
            return text
        }
        let syntax = CalculationError(kind: .syntax, location: CursorLocation(path: pathPrefix, index: index))
        guard let fixed = digits(template.slots[0]), let repeating = digits(template.slots[1]),
              !repeating.isEmpty, !repeating.contains("."), fixed.filter({ $0 == "." }).count <= 1 else { throw syntax }
        let parts = fixed.split(separator: ".", omittingEmptySubsequences: false)
        let integerPart = parts.first.map(String.init) ?? ""
        let fixedFraction = parts.count > 1 ? String(parts[1]) : ""
        guard let all = Int((integerPart.isEmpty ? "0" : integerPart) + fixedFraction + repeating),
              let head = Int((integerPart.isEmpty ? "0" : integerPart) + fixedFraction),
              repeating.count + fixedFraction.count <= 15 else { throw syntax }
        let k = fixedFraction.count
        let r = repeating.count
        let denominator = Int(pow(10.0, Double(k))) * (Int(pow(10.0, Double(r))) - 1)
        guard let value = Rational(all - head, denominator) else { throw syntax }
        return Value(rational: value)
    }

    private func summation(_ expression: [MathItem], from: Value, to: Value, product: Bool) throws -> Value {
        guard from.isInteger, to.isInteger, abs(from.double) < 1e10, abs(to.double) < 1e10, from.double <= to.double else {
            throw error(.math)
        }
        let start = Int(from.double)
        let end = Int(to.double)
        guard end - start <= 1_000_000 else { throw error(.math) }
        var total = product ? Value.one : Value.zero
        var inner = context
        for x in start...end {
            inner.boundX = Value(integer: x)
            var sub = Evaluator(items: expression, context: inner, pathPrefix: pathPrefix, depth: depth + 1, functionDepth: functionDepth)
            let term = try sub.parseLogicOr()
            guard sub.position == expression.count else { throw sub.error(.syntax) }
            total = try product ? multiply(total, term) : add(total, term)
        }
        return total
    }

    private func applyDefinedFunction(_ definition: [MathItem]?, to argument: Value) throws -> Value {
        guard let definition, !definition.isEmpty else { throw error(.math) }
        guard functionDepth < Self.maximumFunctionDepth else { throw error(.stack) }
        var inner = context
        inner.boundX = argument
        var sub = Evaluator(items: definition, context: inner, pathPrefix: pathPrefix, depth: depth + 1, functionDepth: functionDepth + 1)
        do {
            let value = try sub.parseLogicOr()
            guard sub.position == definition.count else { throw error(.syntax) }
            return value
        } catch let failure as CalculationError {
            throw CalculationError(kind: failure.kind, location: CursorLocation(path: pathPrefix, index: position))
        }
    }

    // MARK: Arithmetic

    func checked(_ value: Value) throws -> Value {
        guard value.double.isFinite, abs(value.double) < Self.maximumMagnitude else { throw error(.math) }
        var result = value
        if abs(value.double) < Self.minimumMagnitude, value.double != 0 {
            result = Value.zero
        }
        if let radix = context.radix {
            guard result.isInteger, result.double >= Double(Int32.min), result.double <= Double(Int32.max) else {
                throw error(.math)
            }
            _ = radix
        }
        return result
    }

    private func combine(_ a: Value, _ b: Value, double: Double, exact: Exact?) throws -> Value {
        var result = Value(double, exact: exact, involvesDecimal: a.involvesDecimal || b.involvesDecimal)
        result.isSexagesimal = a.isSexagesimal || b.isSexagesimal
        if let exact { result.double = exact.doubleValue.isFinite ? exact.doubleValue : double }
        return try checked(result)
    }

    func add(_ a: Value, _ b: Value) throws -> Value {
        try combine(a, b, double: a.double + b.double, exact: a.exact.flatMap { ea in b.exact.flatMap { ea + $0 } })
    }

    func subtract(_ a: Value, _ b: Value) throws -> Value {
        try combine(a, b, double: a.double - b.double, exact: a.exact.flatMap { ea in b.exact.flatMap { ea - $0 } })
    }

    func multiply(_ a: Value, _ b: Value) throws -> Value {
        if context.radix != nil {
            return try checked(Value(integer: Int(Int32(truncatingIfNeeded: Int(a.double) &* Int(b.double)))))
        }
        return try combine(a, b, double: a.double * b.double, exact: a.exact.flatMap { ea in b.exact.flatMap { ea * $0 } })
    }

    func divide(_ a: Value, _ b: Value) throws -> Value {
        guard b.double != 0 || b.exact?.isZero == false else { throw error(.math) }
        if b.exact?.isZero == true { throw error(.math) }
        if context.radix != nil {
            return try checked(Value(integer: Int(a.double) / Int(b.double)))
        }
        return try combine(a, b, double: a.double / b.double, exact: a.exact.flatMap { ea in b.exact.flatMap { ea / $0 } })
    }

    func negate(_ a: Value) -> Value {
        var result = a
        result.double = -a.double
        result.exact = a.exact.map { -$0 }
        return result
    }

    private func mixedFraction(_ whole: Value, _ numerator: Value, _ denominator: Value) throws -> Value {
        let fraction = try divide(numerator, denominator)
        return whole.double < 0 ? try subtract(whole, fraction) : try add(whole, fraction)
    }

    func power(_ base: Value, _ exponent: Value) throws -> Value {
        if base.double == 0 {
            guard exponent.double > 0 else { throw error(.math) }
            return .zero
        }
        if let e = exponent.rational {
            if e.isInteger, let exact = base.exact?.power(e.numerator) {
                return try combine(base, exponent, double: pow(base.double, exponent.double), exact: exact)
            }
            if e.denominator == 2, let r = base.rational, !r.isNegative,
               let powered = r.power(e.numerator), let root = Exact.squareRoot(of: powered) {
                return try combine(base, exponent, double: pow(base.double, exponent.double), exact: root)
            }
        }
        if base.double < 0 {
            if exponent.isInteger {
                return try combine(base, exponent, double: pow(base.double, exponent.double), exact: nil)
            }
            // Odd roots of negative bases, e.g. (−8)^(1/3)
            let inverse = 1 / exponent.double
            let rounded = inverse.rounded()
            guard abs(inverse - rounded) < 1e-9, Int(rounded) % 2 != 0 else { throw error(.math) }
            return try combine(base, exponent, double: -pow(-base.double, exponent.double), exact: nil)
        }
        return try combine(base, exponent, double: pow(base.double, exponent.double), exact: nil)
    }

    func squareRoot(_ value: Value) throws -> Value {
        guard value.double >= 0 || value.exact?.isZero == true else { throw error(.math) }
        let exact = value.rational.flatMap(Exact.squareRoot(of:))
        var result = Value(max(value.double, 0).squareRoot(), exact: exact, involvesDecimal: value.involvesDecimal)
        if let exact { result.double = exact.doubleValue }
        return try checked(result)
    }

    private func nthRoot(_ radicand: Value, index: Value) throws -> Value {
        guard index.double != 0 else { throw error(.math) }
        if index.rational == Rational(2) { return try squareRoot(radicand) }
        if radicand.double < 0 {
            guard index.isInteger, Int(index.double) % 2 != 0 else { throw error(.math) }
            return try checked(Value(-pow(-radicand.double, 1 / index.double)))
        }
        return try checked(Value(pow(radicand.double, 1 / index.double)))
    }

    private func logarithm(base: Value, _ argument: Value) throws -> Value {
        guard base.double > 0, base.double != 1, argument.double > 0 else { throw error(.math) }
        if base.rational == Rational(10), let r = argument.rational, r.numerator > 0 {
            // Exact powers of ten.
            var n = r.numerator, d = r.denominator, exponent = 0
            while n % 10 == 0 && n > 1 { n /= 10; exponent += 1 }
            while d % 10 == 0 && d > 1 { d /= 10; exponent -= 1 }
            if n == 1, d == 1 { return Value(integer: exponent) }
        }
        return try checked(Value(Foundation.log(argument.double) / Foundation.log(base.double)))
    }

    private func applyPostfix(_ op: PostfixOperator, to value: Value) throws -> Value {
        switch op {
        case .square:
            return try multiply(value, value)
        case .reciprocal:
            return try divide(.one, value)
        case .factorial:
            return try factorial(value)
        case .percent:
            return try divide(value, Value(integer: 100))
        case .degreeUnit:
            return try convertAngle(value, from: .degree)
        case .radianUnit:
            return try convertAngle(value, from: .radian)
        case .gradianUnit:
            return try convertAngle(value, from: .gradian)
        case .prefix(let symbol):
            guard let exponent = DecimalPrefixes.exponent(of: symbol) else { throw error(.syntax) }
            let factor = Rational(10).power(exponent).map { Value(rational: $0) } ?? Value(pow(10, Double(exponent)))
            return try multiply(value, factor)
        case .conversion(let index):
            return try checked(Value(UnitConversions.all[index].convert(value.double)))
        }
    }

    private func convertAngle(_ value: Value, from unit: AngleUnit) throws -> Value {
        let target = context.angleUnit
        guard unit != target else { return value }
        // Degrees as exact rational where possible.
        var degreesExact: Rational?
        switch unit {
        case .degree: degreesExact = value.rational
        case .radian: if case .pi(let q)? = value.exact { degreesExact = q * Rational(180) } else if value.exact?.isZero == true { degreesExact = .zero }
        case .gradian: degreesExact = value.rational.flatMap { $0 * Rational(9, 10)! }
        }
        let degrees = value.double / unit.quarterTurn * 90
        if let d = degreesExact {
            switch target {
            case .degree: return Value(rational: d)
            case .radian: return try checked(Value(d.doubleValue * Double.pi / 180, exact: (d / Rational(180)).map(Exact.pi)))
            case .gradian: return (d * Rational(10, 9)!).map { Value(rational: $0) } ?? Value(d.doubleValue * 10 / 9)
            }
        }
        return try checked(Value(degrees / 90 * target.quarterTurn))
    }

    private func factorial(_ value: Value) throws -> Value {
        guard value.isInteger, value.double >= 0, value.double <= 69 else { throw error(.math) }
        let n = Int(value.double)
        var exact = 1
        var overflow = false
        var double = 1.0
        if n > 0 {
            for k in 1...n {
                double *= Double(k)
                if !overflow {
                    let (p, o) = exact.multipliedReportingOverflow(by: k)
                    overflow = o
                    exact = p
                }
            }
        }
        return try checked(overflow ? Value(double) : Value(integer: exact))
    }

    private func permutationOrCombination(_ nValue: Value, _ rValue: Value, combination: Bool) throws -> Value {
        guard nValue.isInteger, rValue.isInteger, nValue.double >= 0, rValue.double >= 0,
              rValue.double <= nValue.double, nValue.double < 1e10 else { throw error(.math) }
        let n = Int(nValue.double)
        var r = Int(rValue.double)
        if combination { r = min(r, n - r) }
        var double = 1.0
        var exact: Int? = 1
        if r > 0 {
            for k in 0..<r {
                double *= Double(n - k)
                if combination { double /= Double(k + 1) }
                if let e = exact {
                    let (p, o) = e.multipliedReportingOverflow(by: n - k)
                    exact = o ? nil : (combination ? p / (k + 1) : p)
                }
                guard double < Self.maximumMagnitude else { throw error(.math) }
            }
        }
        if let exact { return Value(integer: exact) }
        return try checked(Value(double.rounded()))
    }

    private func twoArgumentFunction(_ function: FunctionName, _ a: Value, _ b: Value) throws -> Value {
        switch function {
        case .gcd, .lcm:
            guard a.isInteger, b.isInteger, abs(a.double) < 1e10, abs(b.double) < 1e10 else { throw error(.math) }
            let x = Int(a.double), y = Int(b.double)
            if function == .gcd { return Value(integer: IntegerMath.gcd(x, y)) }
            guard let l = IntegerMath.lcm(x, y) else { throw error(.math) }
            return Value(integer: l)
        case .rndFix:
            guard b.isInteger, b.double >= 0, b.double <= 9 else { throw error(.math) }
            return try checked(roundedValue(a, decimals: Int(b.double)))
        case .ranInt:
            guard a.isInteger, b.isInteger, a.double <= b.double, abs(a.double) < 1e10, abs(b.double) < 1e10 else { throw error(.math) }
            let low = Int(a.double), high = Int(b.double)
            return Value(integer: low + Int(context.random.next() * Double(high - low + 1)))
        default:
            throw error(.syntax)
        }
    }

    private func roundedValue(_ value: Value, decimals: Int) -> Value {
        let text = String(format: "%.\(decimals)f", value.double)
        if let r = Rational.fromDecimal(text.replacingOccurrences(of: "-", with: "")) {
            return Value(rational: value.double < 0 ? -r : r)
        }
        return Value(Double(text) ?? value.double)
    }

    private func applyFunction(_ function: FunctionName, _ x: Value) throws -> Value {
        switch function {
        case .sin, .cos, .tan:
            return try trigonometric(function, x)
        case .asin, .acos:
            guard abs(x.double) <= 1 + 1e-15 else { throw error(.math) }
            if let exact = inverseTrigExact(function, x) { return exact }
            let radians = function == .asin ? Foundation.asin(max(-1, min(1, x.double))) : Foundation.acos(max(-1, min(1, x.double)))
            return try checked(Value(radians / (Double.pi / 2) * context.angleUnit.quarterTurn))
        case .atan:
            if let exact = inverseTrigExact(function, x) { return exact }
            return try checked(Value(Foundation.atan(x.double) / (Double.pi / 2) * context.angleUnit.quarterTurn))
        case .sinh: return try checked(Value(Foundation.sinh(x.double)))
        case .cosh: return try checked(Value(Foundation.cosh(x.double)))
        case .tanh: return try checked(Value(Foundation.tanh(x.double)))
        case .asinh: return try checked(Value(Foundation.asinh(x.double)))
        case .acosh:
            guard x.double >= 1 else { throw error(.math) }
            return try checked(Value(Foundation.acosh(x.double)))
        case .atanh:
            guard abs(x.double) < 1 else { throw error(.math) }
            return try checked(Value(Foundation.atanh(x.double)))
        case .sqrt:
            return try squareRoot(x)
        case .ln:
            guard x.double > 0 else { throw error(.math) }
            if x.rational == .one { return .zero }
            return try checked(Value(Foundation.log(x.double)))
        case .log:
            return try logarithm(base: Value(integer: 10), x)
        case .abs:
            return x.double < 0 ? negate(x) : x
        case .int:
            if let r = x.rational { return Value(integer: r.numerator / r.denominator) }
            return try checked(Value(x.double.rounded(.towardZero)))
        case .intg:
            if let r = x.rational {
                let q = r.numerator / r.denominator
                return Value(integer: (r.numerator < 0 && r.numerator % r.denominator != 0) ? q - 1 : q)
            }
            return try checked(Value(x.double.rounded(.down)))
        case .rnd:
            switch context.numberFormat {
            case .fix(let n): return roundedValue(x, decimals: n)
            case .sci(let n): return Value(Double(String(format: "%.\(max(n, 1) - 1)e", x.double)) ?? x.double)
            case .norm1, .norm2:
                if x.rational != nil { return x }
                return Value(Double(String(format: "%.9e", x.double)) ?? x.double)
            }
        case .not:
            return try checked(Value(integer: Int(~Int32(truncatingIfNeeded: Int(x.double)))))
        case .neg:
            return try checked(Value(integer: Int(Int32(truncatingIfNeeded: -Int(x.double)))))
        default:
            throw error(.syntax)
        }
    }

    // MARK: Trigonometry

    /// sin of multiples of 15° in [0°, 90°].
    private static let sineTable: [Exact] = [
        .surds([:]),
        .surds([6: Rational(1, 4)!, 2: Rational(-1, 4)!]),
        .rational(Rational(1, 2)!),
        .surds([2: Rational(1, 2)!]),
        .surds([3: Rational(1, 2)!]),
        .surds([6: Rational(1, 4)!, 2: Rational(1, 4)!]),
        .rational(.one)
    ]

    private func degreesExact(_ x: Value) -> Rational? {
        switch context.angleUnit {
        case .degree: return x.rational
        case .radian:
            if x.exact?.isZero == true { return .zero }
            if case .pi(let q)? = x.exact { return q * Rational(180) }
            return nil
        case .gradian: return x.rational.flatMap { $0 * Rational(9, 10)! }
        }
    }

    private static func sineExact(degrees: Rational) -> Exact? {
        guard let steps = degrees / Rational(15), steps.isInteger else { return nil }
        let k = ((steps.numerator % 24) + 24) % 24
        switch k {
        case 0...6: return sineTable[k]
        case 7...12: return sineTable[12 - k]
        case 13...18: return -sineTable[k - 12]
        default: return -sineTable[24 - k]
        }
    }

    private func trigonometric(_ function: FunctionName, _ x: Value) throws -> Value {
        let quarters = x.double / context.angleUnit.quarterTurn
        guard abs(quarters) < 1e10 else { throw error(.math) }

        if let degrees = degreesExact(x) {
            let sine = Self.sineExact(degrees: degrees)
            let cosine = (degrees + Rational(90)).flatMap(Self.sineExact)
            if let sine, let cosine {
                switch function {
                case .sin: return Value(sine.doubleValue, exact: sine)
                case .cos: return Value(cosine.doubleValue, exact: cosine)
                default:
                    guard !cosine.isZero else { throw error(.math) }
                    if let tangent = sine / cosine { return try checked(Value(tangent.doubleValue, exact: tangent)) }
                }
            }
        }

        let nearest = quarters.rounded()
        let radians = quarters * Double.pi / 2
        var sine = Foundation.sin(radians)
        var cosine = Foundation.cos(radians)
        if abs(quarters - nearest) < 1e-12 * max(1, abs(quarters)) {
            let k = ((Int(nearest.truncatingRemainder(dividingBy: 4)) % 4) + 4) % 4
            sine = [0, 1, 0, -1][k]
            cosine = [1, 0, -1, 0][k]
        }
        switch function {
        case .sin: return try checked(Value(sine))
        case .cos: return try checked(Value(cosine))
        default:
            guard cosine != 0 else { throw error(.math) }
            return try checked(Value(sine / cosine))
        }
    }

    private func inverseTrigExact(_ function: FunctionName, _ x: Value) -> Value? {
        guard let target = x.exact else { return nil }
        var degrees: Rational?
        switch function {
        case .asin, .acos:
            for (k, value) in Self.sineTable.enumerated() {
                if value == target { degrees = Rational(15 * k); break }
                if -value == target { degrees = Rational(-15 * k); break }
            }
            if function == .acos, let d = degrees { degrees = Rational(90) - d }
        case .atan:
            for k in -5...5 {
                guard let s = Self.sineExact(degrees: Rational(15 * k)),
                      let c = Self.sineExact(degrees: Rational(15 * k + 90)), let t = s / c else { continue }
                if t == target { degrees = Rational(15 * k); break }
            }
        default:
            return nil
        }
        guard let d = degrees else { return nil }
        switch context.angleUnit {
        case .degree: return Value(rational: d)
        case .radian:
            guard let q = d / Rational(180) else { return nil }
            return Value(q.doubleValue * Double.pi, exact: .pi(q))
        case .gradian:
            return (d * Rational(10, 9)!).map { Value(rational: $0) }
        }
    }

    // MARK: Special results

    private func coordinates(_ function: FunctionName, _ a: Value, _ b: Value) throws -> CalculationOutput {
        if function == .pol {
            guard a.double != 0 || b.double != 0 else { throw error(.math) }
            let r = try squareRoot(add(multiply(a, a), multiply(b, b)))
            var theta = Value(Foundation.atan2(b.double, a.double) / (Double.pi / 2) * context.angleUnit.quarterTurn)
            if let exact = exactAngle(x: a, y: b) { theta = exact }
            return .coordinates(firstName: "r", first: try checked(r), secondName: "θ", second: try checked(theta))
        }
        let sine = try trigonometric(.sin, b)
        let cosine = try trigonometric(.cos, b)
        return .coordinates(firstName: "x", first: try multiply(a, cosine), secondName: "y", second: try multiply(a, sine))
    }

    private func exactAngle(x: Value, y: Value) -> Value? {
        guard let ex = x.exact, let ey = y.exact else { return nil }
        if ex.isZero {
            return y.double > 0 ? angleValue(degrees: Rational(90)) : angleValue(degrees: Rational(-90))
        }
        guard let ratio = ey / ex, let base = inverseTrigExact(.atan, Value(ratio.doubleValue, exact: ratio)),
              let baseDegrees = degreesExact(base) else { return nil }
        var degrees = baseDegrees
        if x.double < 0 { degrees = (y.double >= 0 ? degrees + Rational(180) : degrees - Rational(180)) ?? degrees }
        return angleValue(degrees: degrees)
    }

    private func angleValue(degrees: Rational) -> Value? {
        switch context.angleUnit {
        case .degree: return Value(rational: degrees)
        case .radian:
            guard let q = degrees / Rational(180) else { return nil }
            return Value(q.doubleValue * Double.pi, exact: .pi(q))
        case .gradian: return (degrees * Rational(10, 9)!).map { Value(rational: $0) }
        }
    }

    private func remainder(_ dividend: Value, _ divisor: Value) throws -> CalculationOutput {
        guard divisor.double != 0 else { throw error(.math) }
        let quotient = (dividend.double / divisor.double).rounded(.towardZero)
        let rest = dividend.double - quotient * divisor.double
        guard dividend.isInteger, divisor.isInteger, abs(dividend.double) < 1e10, abs(divisor.double) < 1e10,
              quotient >= 0, rest >= 0 else {
            return .value(try divide(dividend, divisor))
        }
        return .remainder(quotient: Value(integer: Int(quotient)), remainder: Value(integer: Int(rest)))
    }

    private func logic(_ op: LogicOperator, _ a: Value, _ b: Value) throws -> Value {
        guard a.isInteger, b.isInteger else { throw error(.math) }
        let x = Int32(truncatingIfNeeded: Int(a.double))
        let y = Int32(truncatingIfNeeded: Int(b.double))
        let result: Int32
        switch op {
        case .and: result = x & y
        case .or: result = x | y
        case .xor: result = x ^ y
        case .xnor: result = ~(x ^ y)
        }
        return Value(integer: Int(result))
    }

    // MARK: Helpers

    private var peek: MathItem? {
        position < items.count ? items[position] : nil
    }

    func error(_ kind: CalculationError.Kind) -> CalculationError {
        CalculationError(kind: kind, location: CursorLocation(path: pathPrefix, index: min(position, items.count)))
    }
}

extension Atom {
    var isNumberStart: Bool {
        switch self {
        case .digit, .decimalPoint: return true
        default: return false
        }
    }
}
