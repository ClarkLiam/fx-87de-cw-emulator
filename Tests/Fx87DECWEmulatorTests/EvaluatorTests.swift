import XCTest
@testable import Fx87DECWEmulator

final class EvaluatorTests: XCTestCase {
    private func evaluate(_ atoms: [Atom], _ context: EvaluationContext = EvaluationContext()) -> CalculationOutput? {
        try? Evaluator.evaluate([MathItem](atoms: atoms), context: context).get()
    }

    private func value(_ atoms: [Atom], _ context: EvaluationContext = EvaluationContext()) -> Double? {
        evaluate(atoms, context)?.primaryValue.double
    }

    private func digits(_ text: String) -> [Atom] {
        text.map { $0 == "," ? .decimalPoint : .digit($0.wholeNumberValue!) }
    }

    func testCatalogFunctions() {
        XCTAssertEqual(value([.function(.gcd)] + digits("28") + [.separator] + digits("35")), 7)
        XCTAssertEqual(value([.function(.lcm)] + digits("9") + [.separator] + digits("15")), 45)
        XCTAssertEqual(value([.function(.int), .subtract] + digits("3,5")), -3)
        XCTAssertEqual(value([.function(.intg), .subtract] + digits("3,5")), -4)
        XCTAssertEqual(value([.function(.rndFix)] + digits("1,23456") + [.separator, .digit(4)]), 1.2346)
        XCTAssertEqual(value(digits("10") + [.permutation, .digit(4)]), 5040)
        XCTAssertEqual(value(digits("10") + [.combination, .digit(4)]), 210)
        XCTAssertEqual(value([.openParenthesis, .digit(5), .add, .digit(3), .closeParenthesis, .postfix(.factorial)]), 40320)
        XCTAssertEqual(value(digits("150") + [.multiply] + digits("20") + [.postfix(.percent)]), 30)
        XCTAssertEqual(value(digits("660") + [.divide] + digits("880") + [.postfix(.percent)]), 75)
        XCTAssertEqual(value([.function(.sinh), .digit(1)])!, 1.175201194, accuracy: 1e-9)
        XCTAssertEqual(value(digits("999") + [.postfix(.prefix("k")), .add] + digits("25") + [.postfix(.prefix("k"))]), 1_024_000)
    }

    func testSumAndProduct() {
        let sum: [Atom] = [.function(.sum), .variable("x"), .add, .digit(1), .separator, .digit(1), .separator, .digit(5), .closeParenthesis]
        XCTAssertEqual(value(sum), 20)
        let product: [Atom] = [.function(.product), .variable("x"), .add, .digit(1), .separator, .digit(1), .separator, .digit(5)]
        XCTAssertEqual(value(product), 720)
    }

    func testRemainderAndCoordinates() {
        guard case .remainder(let q, let r)? = evaluate([.digit(5), .remainderDivide, .digit(2)]) else { return XCTFail() }
        XCTAssertEqual(q.double, 2)
        XCTAssertEqual(r.double, 1)

        let pol: [Atom] = [.function(.pol), .function(.sqrt), .digit(2), .closeParenthesis, .separator, .function(.sqrt), .digit(2)]
        guard case .coordinates(_, let radius, _, let theta)? = evaluate(pol) else { return XCTFail() }
        XCTAssertEqual(radius.double, 2, accuracy: 1e-12)
        XCTAssertEqual(theta.double, 45, accuracy: 1e-12)
    }

    func testSexagesimalAndAngleUnits() {
        // 2°20°30° + 0°9°30° = 2,5
        let atoms: [Atom] = [.digit(2), .sexagesimal] + digits("20") + [.sexagesimal] + digits("30") + [.sexagesimal, .add,
                             .digit(0), .sexagesimal, .digit(9), .sexagesimal] + digits("30") + [.sexagesimal]
        XCTAssertEqual(value(atoms)!, 2.5, accuracy: 1e-12)
        // (π/2)ʳ in degrees = 90
        XCTAssertEqual(value([.openParenthesis, .pi, .divide, .digit(2), .closeParenthesis, .postfix(.radianUnit)])!, 90, accuracy: 1e-12)
    }

    func testUnitConversion() {
        let index = UnitConversions.all.firstIndex { $0.from == "cm" && $0.to == "in" }!
        XCTAssertEqual(value([.digit(5), .postfix(.conversion(index))])!, 1.968503937, accuracy: 1e-9)
    }

    func testRecurringDecimalTemplate() {
        // 3,0[21] + 0,[312] — values as exact fractions
        let a = MathItem.template(Template(.recurring, slots: [[MathItem](atoms: digits("3,0")), [MathItem](atoms: digits("21"))]))
        guard case .value(let v)? = try? Evaluator.evaluate([a], context: EvaluationContext()).get() else { return XCTFail() }
        XCTAssertEqual(v.rational, Rational(2991, 990))
    }

    func testBaseNLogic() {
        var context = EvaluationContext()
        context.radix = 2
        XCTAssertEqual(value(digits("1010") + [.logic(.and)] + digits("1100"), context), 8)
        XCTAssertEqual(value([.function(.not)] + digits("1010"), context), -11)
    }

    func testPrimeFactorLimits() {
        let factors = IntegerMath.factorize(2_036_162)
        XCTAssertEqual(factors.factors.map(\.prime), [2])
        XCTAssertEqual(factors.remainder, 1_018_081)
    }

    func testQRCodeHasFinderPatterns() {
        for version in [3, 11] {
            let code = QRCode(text: StartScreen.url, version: version)!
            XCTAssertEqual(code.size, version * 4 + 17)
            XCTAssertTrue(code.isDark(0, 0))
            XCTAssertFalse(code.isDark(1, 1))
            XCTAssertTrue(code.isDark(2, 2))
        }
    }

    func testFontCoversAllMenuTextAndAtoms() {
        var texts: [String] = []
        func collect(_ items: [MenuItem]) {
            for item in items {
                texts.append(item.title)
                if case .submenu(let make) = item.kind { collect(make()) }
            }
        }
        collect(SettingsMenuScreen.items())
        collect(CatalogMenus.common(math: true))
        collect(CatalogMenus.common(math: false))
        texts += FunctionName.allCases.map(\.text)
        texts += CalculationError.Kind.allTitles
        texts += AppKind.allCases.map(\.title)
        texts += ResultForm.allCases.map(\.title)
        texts += StatisticsVariables.all.map(\.symbol)
        for text in texts {
            for character in text {
                XCTAssertNotNil(PixelFont.regular.glyphs[character], "Missing glyph '\(character)' in \(text)")
            }
        }
    }
}

extension CalculationError.Kind {
    static var allTitles: [String] { [Self.syntax, .math, .stack, .argument].map(\.title) }
}
