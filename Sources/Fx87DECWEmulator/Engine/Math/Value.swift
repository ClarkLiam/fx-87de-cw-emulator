import Foundation

/// Exact forms the calculator can display: a sum of up to two terms qᵢ·√bᵢ (bᵢ squarefree, b = 1 is the
/// rational part), or a rational multiple of π.
enum Exact: Equatable {
    case surds([Int: Rational])
    case pi(Rational)

    static let maximumTerms = 2

    static func rational(_ value: Rational) -> Exact {
        value.isZero ? .surds([:]) : .surds([1: value])
    }

    var rational: Rational? {
        switch self {
        case .surds(let terms):
            if terms.isEmpty { return .zero }
            if terms.count == 1, let value = terms[1] { return value }
            return nil
        case .pi(let q):
            return q.isZero ? .zero : nil
        }
    }

    var isZero: Bool { rational?.isZero == true }

    var doubleValue: Double {
        switch self {
        case .surds(let terms):
            return terms.reduce(0) { $0 + $1.value.doubleValue * Double($1.key).squareRoot() }
        case .pi(let q):
            return q.doubleValue * Double.pi
        }
    }

    /// Terms sorted for display: rational part last, larger radicands first.
    var sortedTerms: [(radicand: Int, coefficient: Rational)] {
        guard case .surds(let terms) = self else { return [] }
        return terms.map { ($0.key, $0.value) }.sorted { lhs, rhs in
            if lhs.radicand == 1 { return false }
            if rhs.radicand == 1 { return true }
            return lhs.radicand > rhs.radicand
        }
    }

    private static func normalised(_ terms: [Int: Rational]) -> Exact? {
        let filtered = terms.filter { !$0.value.isZero }
        guard filtered.count <= maximumTerms else { return nil }
        return .surds(filtered)
    }

    static prefix func - (value: Exact) -> Exact {
        switch value {
        case .surds(let terms): return .surds(terms.mapValues { -$0 })
        case .pi(let q): return .pi(-q)
        }
    }

    static func + (lhs: Exact, rhs: Exact) -> Exact? {
        if lhs.isZero { return rhs }
        if rhs.isZero { return lhs }
        switch (lhs, rhs) {
        case (.surds(let a), .surds(let b)):
            var terms = a
            for (radicand, coefficient) in b {
                if let existing = terms[radicand] {
                    guard let sum = existing + coefficient else { return nil }
                    terms[radicand] = sum
                } else {
                    terms[radicand] = coefficient
                }
            }
            return normalised(terms)
        case (.pi(let a), .pi(let b)):
            return (a + b).map(Exact.pi)
        default:
            return nil
        }
    }

    static func - (lhs: Exact, rhs: Exact) -> Exact? { lhs + (-rhs) }

    static func * (lhs: Exact, rhs: Exact) -> Exact? {
        if lhs.isZero || rhs.isZero { return .surds([:]) }
        switch (lhs, rhs) {
        case (.surds(let a), .surds(let b)):
            var terms: [Int: Rational] = [:]
            for (b1, q1) in a {
                for (b2, q2) in b {
                    let g = IntegerMath.gcd(b1, b2)
                    let (radicand, overflow) = (b1 / g).multipliedReportingOverflow(by: b2 / g)
                    guard !overflow, let product = q1 * q2, let coefficient = product * Rational(g) else { return nil }
                    if let existing = terms[radicand] {
                        guard let sum = existing + coefficient else { return nil }
                        terms[radicand] = sum
                    } else {
                        terms[radicand] = coefficient
                    }
                }
            }
            return normalised(terms)
        case (.pi(let q), let other), (let other, .pi(let q)):
            guard let r = other.rational, let product = q * r else { return nil }
            return .pi(product)
        }
    }

    static func / (lhs: Exact, rhs: Exact) -> Exact? {
        guard !rhs.isZero else { return nil }
        if lhs.isZero { return .surds([:]) }
        switch (lhs, rhs) {
        case (.pi(let a), .pi(let b)):
            return (a / b).map(Exact.rational)
        case (.pi(let a), _):
            guard let r = rhs.rational, let q = a / r else { return nil }
            return .pi(q)
        case (_, .pi):
            return nil
        case (.surds, .surds(let denominatorTerms)):
            if denominatorTerms.count == 1, let (radicand, coefficient) = denominatorTerms.first {
                // x / (q√b) = x · √b / (q·b)
                guard let scale = coefficient * Rational(radicand), let inverse = Rational.one / scale else { return nil }
                let factor: Exact = .surds([radicand: inverse])
                return lhs * factor
            }
            // Two terms: multiply numerator and denominator by the conjugate.
            let sorted = denominatorTerms.sorted { $0.key < $1.key }
            let conjugate: Exact = .surds([sorted[0].key: sorted[0].value, sorted[1].key: -sorted[1].value])
            guard let numerator = lhs * conjugate, let denominator = rhs * conjugate, let r = denominator.rational,
                  !r.isZero else { return nil }
            return numerator / .rational(r)
        }
    }

    func power(_ exponent: Int) -> Exact? {
        guard abs(exponent) <= 64 else {
            if let r = rational { return r.power(exponent).map(Exact.rational) }
            return nil
        }
        if exponent == 0 { return .rational(.one) }
        if exponent < 0 { return power(-exponent).flatMap { Exact.rational(.one) / $0 } }
        if let r = rational { return r.power(exponent).map(Exact.rational) }
        if case .pi = self, exponent > 1 { return nil }
        var result: Exact = .rational(.one)
        for _ in 0..<exponent {
            guard let next = result * self else { return nil }
            result = next
        }
        return result
    }

    /// √ of a non-negative rational.
    static func squareRoot(of value: Rational) -> Exact? {
        guard !value.isNegative else { return nil }
        if value.isZero { return .surds([:]) }
        let (product, overflow) = value.numerator.multipliedReportingOverflow(by: value.denominator)
        guard !overflow, let split = IntegerMath.squareFreeSplit(product),
              let coefficient = Rational(split.outside, value.denominator) else { return nil }
        return .surds([split.inside: coefficient])
    }
}

/// A calculated real value: the double used for decimal output plus an exact form when known.
struct Value {
    var double: Double
    var exact: Exact?
    /// True when a decimal literal (e.g. 0,5) took part: Linear output then prefers decimals.
    var involvesDecimal = false
    /// True when a sexagesimal (d°m°s°) value took part: the result is then shown in d°m's".
    var isSexagesimal = false

    init(_ double: Double, exact: Exact? = nil, involvesDecimal: Bool = false) {
        self.double = double
        self.exact = exact
        self.involvesDecimal = involvesDecimal
    }

    init(rational: Rational, involvesDecimal: Bool = false) {
        self.double = rational.doubleValue
        self.exact = .rational(rational)
        self.involvesDecimal = involvesDecimal
    }

    init(integer: Int) {
        self.init(rational: Rational(integer))
    }

    static let zero = Value(rational: .zero)
    static let one = Value(rational: .one)
    static let pi = Value(Double.pi, exact: .pi(.one))

    var rational: Rational? { exact?.rational }

    var isInteger: Bool {
        if let r = rational { return r.isInteger }
        return double == double.rounded()
    }

    /// The exact form, or a small-denominator rational recognised from the double.
    var exactOrRecognised: Exact? {
        if let exact { return exact }
        return Rational.approximate(double).map(Exact.rational)
    }
}
