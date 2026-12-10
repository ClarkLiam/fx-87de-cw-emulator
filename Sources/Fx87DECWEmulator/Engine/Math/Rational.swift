import Foundation

/// Exact fraction with overflow-checked 64-bit parts. Always normalised (den > 0, gcd = 1).
struct Rational: Hashable, CustomStringConvertible {
    let numerator: Int
    let denominator: Int

    static let zero = Rational(0)
    static let one = Rational(1)

    init(_ value: Int) {
        numerator = value
        denominator = 1
    }

    /// Returns nil on zero denominator or overflow.
    init?(_ numerator: Int, _ denominator: Int) {
        guard denominator != 0, numerator != Int.min, denominator != Int.min else { return nil }
        let divisor = Rational.gcd(abs(numerator), abs(denominator))
        let sign = denominator < 0 ? -1 : 1
        self.numerator = sign * numerator / max(divisor, 1)
        self.denominator = sign * denominator / max(divisor, 1)
    }

    static func gcd(_ a: Int, _ b: Int) -> Int {
        var (a, b) = (a, b)
        while b != 0 { (a, b) = (b, a % b) }
        return a
    }

    var doubleValue: Double { Double(numerator) / Double(denominator) }
    var isInteger: Bool { denominator == 1 }
    var isZero: Bool { numerator == 0 }
    var isNegative: Bool { numerator < 0 }
    var description: String { denominator == 1 ? "\(numerator)" : "\(numerator)/\(denominator)" }

    static prefix func - (value: Rational) -> Rational {
        Rational(-value.numerator, value.denominator)!
    }

    static func + (lhs: Rational, rhs: Rational) -> Rational? {
        let (a, o1) = lhs.numerator.multipliedReportingOverflow(by: rhs.denominator)
        let (b, o2) = rhs.numerator.multipliedReportingOverflow(by: lhs.denominator)
        let (d, o3) = lhs.denominator.multipliedReportingOverflow(by: rhs.denominator)
        guard !o1, !o2, !o3 else { return nil }
        let (n, o4) = a.addingReportingOverflow(b)
        guard !o4 else { return nil }
        return Rational(n, d)
    }

    static func - (lhs: Rational, rhs: Rational) -> Rational? {
        lhs + (-rhs)
    }

    static func * (lhs: Rational, rhs: Rational) -> Rational? {
        // Cross-reduce first to limit overflow.
        let g1 = max(gcd(abs(lhs.numerator), rhs.denominator), 1)
        let g2 = max(gcd(abs(rhs.numerator), lhs.denominator), 1)
        let (n, o1) = (lhs.numerator / g1).multipliedReportingOverflow(by: rhs.numerator / g2)
        let (d, o2) = (lhs.denominator / g2).multipliedReportingOverflow(by: rhs.denominator / g1)
        guard !o1, !o2 else { return nil }
        return Rational(n, d)
    }

    static func / (lhs: Rational, rhs: Rational) -> Rational? {
        guard !rhs.isZero else { return nil }
        return lhs * Rational(rhs.denominator, rhs.numerator)!
    }

    func power(_ exponent: Int) -> Rational? {
        if exponent < 0 {
            guard !isZero else { return nil }
            return Rational(denominator, numerator)?.power(-exponent)
        }
        var result = Rational.one
        var base = self
        var e = exponent
        while e > 0 {
            if e & 1 == 1 { guard let r = result * base else { return nil }; result = r }
            e >>= 1
            if e > 0 { guard let b = base * base else { return nil }; base = b }
        }
        return result
    }

    /// Exact value of a decimal string like "12.5" or "0.125".
    static func fromDecimal(_ text: String) -> Rational? {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return nil }
        let integerPart = parts[0].isEmpty ? "0" : String(parts[0])
        let fractionPart = parts.count == 2 ? String(parts[1]) : ""
        guard fractionPart.count <= 18, integerPart.count <= 18 else { return nil }
        guard let whole = Int(integerPart + fractionPart) else { return nil }
        var denominator = 1
        for _ in 0..<fractionPart.count {
            let (d, overflow) = denominator.multipliedReportingOverflow(by: 10)
            guard !overflow else { return nil }
            denominator = d
        }
        return Rational(whole, denominator)
    }

    /// Best rational approximation with denominator ≤ maxDenominator, if it matches within tolerance.
    static func approximate(_ value: Double, maxDenominator: Int = 10_000, relativeTolerance: Double = 1e-13) -> Rational? {
        guard value.isFinite, abs(value) < 1e15 else { return nil }
        if value == value.rounded(), abs(value) < 9e15 { return Rational(Int(value)) }
        var x = abs(value)
        var (h0, h1) = (0, 1)
        var (k0, k1) = (1, 0)
        for _ in 0..<40 {
            let a = floor(x)
            guard a < 1e15 else { break }
            let ai = Int(a)
            let (h2, k2) = (ai * h1 + h0, ai * k1 + k0)
            guard k2 <= maxDenominator else { break }
            (h0, h1, k0, k1) = (h1, h2, k1, k2)
            let candidate = Double(h1) / Double(k1)
            if abs(candidate - abs(value)) <= relativeTolerance * max(abs(value), 1e-300) {
                return Rational(value < 0 ? -h1 : h1, k1)
            }
            let frac = x - a
            guard frac > 1e-18 else { break }
            x = 1 / frac
        }
        return nil
    }
}

/// Integer helpers used by exact arithmetic and number theory functions.
enum IntegerMath {
    /// Splits n ≥ 1 into (outside, inside) with n = outside² · inside and inside squarefree.
    static func squareFreeSplit(_ n: Int) -> (outside: Int, inside: Int)? {
        guard n >= 1, n <= 1_000_000_000_000 else { return nil }
        var inside = n
        var outside = 1
        var factor = 2
        while factor * factor <= inside {
            let square = factor * factor
            while inside % square == 0 {
                inside /= square
                outside *= factor
            }
            factor += factor == 2 ? 1 : 2
            if factor > 1_000_000 { return nil }
        }
        return (outside, inside)
    }

    static func gcd(_ a: Int, _ b: Int) -> Int { Rational.gcd(abs(a), abs(b)) }

    static func lcm(_ a: Int, _ b: Int) -> Int? {
        guard a != 0, b != 0 else { return 0 }
        let (r, overflow) = (abs(a) / gcd(a, b)).multipliedReportingOverflow(by: abs(b))
        return overflow ? nil : r
    }

    /// Prime factors with exponents, trial division up to `limit`; any remaining cofactor is returned separately.
    static func factorize(_ n: Int, limit: Int = 999) -> (factors: [(prime: Int, exponent: Int)], remainder: Int) {
        var value = n
        var factors: [(Int, Int)] = []
        var p = 2
        while p <= limit, p * p <= value {
            var exponent = 0
            while value % p == 0 {
                value /= p
                exponent += 1
            }
            if exponent > 0 { factors.append((p, exponent)) }
            p += p == 2 ? 1 : 2
        }
        // A cofactor with no prime factor ≤ 999 that is below 1009² is prime; larger ones are left unfactored
        // (manual: a factor ≥ 1018081, or two factors with more than three digits).
        if value > 1, value < 1_018_081 {
            if let index = factors.firstIndex(where: { $0.0 == value }) {
                factors[index].1 += 1
            } else {
                factors.append((value, 1))
            }
            value = 1
        }
        return (factors, value)
    }

    static func isPrime(_ n: Int) -> Bool {
        guard n >= 2 else { return false }
        if n < 4 { return true }
        if n % 2 == 0 { return false }
        var d = 3
        while d * d <= n {
            if n % d == 0 { return false }
            d += 2
        }
        return true
    }
}
