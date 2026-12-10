import XCTest
@testable import Fx87DECWEmulator

final class AppTests: XCTestCase {
    private func open(_ kind: AppKind, _ mode: CalculatorSettings.InputOutput = .linearDecimal) -> CalculatorCore {
        let core = makeCore(mode)
        core.openApp(kind)
        return core
    }

    // MARK: Basis-N

    func testBaseNModesAndTwosComplement() {
        let core = open(.baseN)
        core.type("15=")
        XCTAssertEqual(core.resultText, "15")
        core.type("M")
        XCTAssertEqual(core.resultText, "0000000F")
        core.type("M")
        XCTAssertEqual(core.resultText, "00000000000000000000000000001111")
        core.type("M")
        XCTAssertEqual(core.resultText, "00000000017")
        XCTAssertEqual(BaseNApp.text(Value(integer: -1), radix: 16), "FFFFFFFF")
        XCTAssertEqual(BaseNApp.text(Value(7.9), radix: 10), "7")
    }

    // MARK: Statistik

    func testOneVariableStatistics() {
        var data = StatisticsData()
        data.rows = [1, 2, 3, 4, 5].map { StatisticsData.Row(x: $0) }
        func v(_ symbol: String) -> Double? { data.value(of: StatisticsVariables.index(of: symbol))?.double }
        XCTAssertEqual(v("x̄"), 3)
        XCTAssertEqual(v("n"), 5)
        XCTAssertEqual(v("σx")!, 2.0.squareRoot(), accuracy: 1e-12)
        XCTAssertEqual(v("sx")!, 2.5.squareRoot(), accuracy: 1e-12)
        XCTAssertEqual(v("Q1"), 1.5)
        XCTAssertEqual(v("Med"), 3)
        XCTAssertEqual(v("Q3"), 4.5)
    }

    func testRegressions() {
        var data = StatisticsData()
        data.kind = .twoVariable
        data.rows = [1, 2, 3, 4].map { StatisticsData.Row(x: $0, y: 2 * $0 + 1) }
        let linear = data.coefficients(.linear)!
        XCTAssertEqual(linear.a, 2, accuracy: 1e-12)
        XCTAssertEqual(linear.b, 1, accuracy: 1e-12)
        XCTAssertEqual(linear.r!, 1, accuracy: 1e-12)

        data.rows = [-1, 0, 1, 2].map { StatisticsData.Row(x: $0, y: $0 * $0) }
        let quadratic = data.coefficients(.quadratic)!
        XCTAssertEqual(quadratic.a, 1, accuracy: 1e-9)
        XCTAssertEqual(quadratic.b, 0, accuracy: 1e-9)
        XCTAssertEqual(quadratic.c!, 0, accuracy: 1e-9)

        data.rows = [1, 2, 3].map { StatisticsData.Row(x: $0, y: 3 * pow(2, $0)) }
        let ab = data.coefficients(.abExponential)!
        XCTAssertEqual(ab.a, 3, accuracy: 1e-9)
        XCTAssertEqual(ab.b, 2, accuracy: 1e-9)
        data.regression = .abExponential
        XCTAssertEqual(data.estimate(StatisticsVariables.index(of: "ŷ"), Value(integer: 4))!.double, 48, accuracy: 1e-9)
    }

    func testStatisticsEditorFlow() {
        let core = open(.statistics)
        core.type("O")            // 1-Variable
        core.type("1=2=3=")
        XCTAssertEqual(core.statisticsData.rows.map(\.x), [1, 2, 3])
        core.type("uD")           // delete row 3
        XCTAssertEqual(core.statisticsData.rows.count, 2)
        core.type("OO")           // OK menu → 1-Var Ergebnisse
        XCTAssertTrue(core.topScreen is ResultListScreen)
        let mean = core.statisticsData.value(of: StatisticsVariables.index(of: "x̄"))!.double
        XCTAssertEqual(mean, 1.5)
    }

    // MARK: Verteilung

    func testDistributionMath() {
        XCTAssertEqual(DistributionMath.normalPD(x: 36, mu: 35, sigma: 2)!, 0.1760326634, accuracy: 1e-10)
        XCTAssertEqual(DistributionMath.binomialCD(k: 2, n: 5, p: 0.5)!, 0.5, accuracy: 1e-12)
        XCTAssertEqual(DistributionMath.binomialPD(k: 5, n: 5, p: 0.5)!, 1.0 / 32, accuracy: 1e-12)
        XCTAssertEqual(DistributionMath.poissonPD(k: 2, mu: 3)!, 0.2240418077, accuracy: 1e-10)
        XCTAssertEqual(DistributionMath.inverseStandardCD(0.975)!, 1.959963985, accuracy: 1e-8)
        XCTAssertEqual(DistributionMath.normalCD(lower: -1, upper: 1, mu: 0, sigma: 1)!, 0.6826894921, accuracy: 1e-9)
        XCTAssertNil(DistributionMath.normalPD(x: 0, mu: 0, sigma: 0))
    }

    func testNormalDensityFlow() {
        let core = open(.distribution)
        core.type("ddO")          // Normal-V. Dichte
        core.type("36=35=2=O")    // x, μ, σ, Ausführen
        XCTAssertTrue(core.topScreen is ResultListScreen)
        XCTAssertEqual(core.answer.double, 0.1760326634, accuracy: 1e-10)
    }

    // MARK: Wertetab.

    func testValueTable() {
        let core = makeCore(.linearDecimal)
        core.functionF = [.atom(.variable("x")), .atom(.add), .atom(.digit(1))]
        core.openApp(.table)
        let table = core.screens.first as! TableApp
        XCTAssertEqual(table.xs.map(\.double), [1, 2, 3, 4, 5])
        XCTAssertEqual(table.cellText(0, 1, core: core), "2")
        XCTAssertEqual(table.cellText(4, 1, core: core), "6")
        XCTAssertEqual(core.variables["x"]?.double, 5)
        core.type("ddddd+")       // new row 6 = 5 + step
        XCTAssertEqual(table.xs.last?.double, 6)
        core.type("uD")
        XCTAssertEqual(table.xs.count, 5)
    }

    // MARK: Tabellenk.

    func testSpreadsheetFormulasCopyAndFill() {
        let core = open(.spreadsheet)
        core.type("7*5=7*6=S42+7=")            // A1..A3 constants (A3 uses A2)
        XCTAssertEqual(core.spreadsheet.value(0, 2)??.double, 49)
        core.type("uuu>S(S41+7=")                // B1: =A1+7
        XCTAssertEqual(core.spreadsheet.value(1, 0)??.double, 42)
        core.type("u")
        core.type("TdO")                          // Kopieren&Einfügen
        core.type("dO")                           // paste into B2 → =A2+7
        XCTAssertEqual(core.spreadsheet.value(1, 1)??.double, 49)
        core.type("C")

        // Auto recalculation follows a changed constant.
        core.type("<uO")                          // edit A1
        XCTAssertNotNil(core.topScreen as? SpreadsheetApp)
        core.type("C1=")                          // cancel edit, then enter 1 into A1
        XCTAssertEqual(core.spreadsheet.value(1, 0)??.double, 8)

        // Range function and circular reference.
        let sum: [MathItem] = [.atom(.function(.sheetSum)), .atom(.cell(column: 0, row: 0, absoluteColumn: false, absoluteRow: false)),
                               .atom(.colon), .atom(.cell(column: 0, row: 2, absoluteColumn: false, absoluteRow: false)), .atom(.closeParenthesis)]
        core.spreadsheet.set(.formula(sum), 0, 3, base: core.evaluationContext())
        XCTAssertEqual(core.spreadsheet.value(0, 3)??.double, 1 + 42 + 49)
        core.spreadsheet.set(.formula([.atom(.cell(column: 0, row: 4, absoluteColumn: false, absoluteRow: false))]), 0, 4, base: core.evaluationContext())
        XCTAssertNotNil(core.spreadsheet.value(0, 4))
        XCTAssertNil(core.spreadsheet.value(0, 4)!)
    }

    func testSpreadsheetFillWithFormula() {
        let core = open(.spreadsheet)
        core.type("7*5=7*6=S42+7=uuu>")
        core.type("TdddO")                        // Mit Formel füllen
        XCTAssertTrue(core.topScreen is SpreadsheetFillScreen)
        core.type("2S41-3d")                      // Formel = 2A1-3
        core.type("DS53dO")                       // Zellen: B1:B3, Bestätigen
        XCTAssertEqual((0..<3).map { core.spreadsheet.value(1, $0)??.double }, [67, 81, 95])
    }

    func testSpreadsheetReferenceHelpers() {
        let typed: [MathItem] = [.atom(.dollar), .atom(.variable("C")), .atom(.digit(1)), .atom(.digit(2)), .atom(.add), .atom(.variable("A")), .atom(.dollar), .atom(.digit(3))]
        let resolved = SpreadsheetData.resolveCells(typed)
        XCTAssertEqual(resolved, [.atom(.cell(column: 2, row: 11, absoluteColumn: true, absoluteRow: false)), .atom(.add),
                                  .atom(.cell(column: 0, row: 2, absoluteColumn: false, absoluteRow: true))])
        let shifted = SpreadsheetData.shift(resolved, columns: 1, rows: 2)!
        XCTAssertEqual(shifted.linearText, "$C14+B$3")
        XCTAssertNil(SpreadsheetData.shift(resolved, columns: -1, rows: -20))
    }

    // MARK: Mathebox

    func testDiceSimulationIsReproducibleWithSameResult() {
        func run() -> (CalculatorCore, CalculatorDisplayFrame) {
            let core = open(.mathBox)
            core.type("O")                        // Würfelwurf
            core.type("d100=")                    // Versuche 100
            core.type("OdO")                      // Gleiches Erg #1
            core.type("dO")                       // Ausführen
            core.type("dO")                       // Rel. Häufigkeit
            return (core, core.displayFrame)
        }
        let (core, first) = run()
        let frequency = core.topScreen as? FrequencyScreen
        XCTAssertEqual(frequency?.totalCount, 100)
        XCTAssertEqual(run().1, first)
    }

    func testNumberLineAndCircle() {
        let core = open(.mathBox)
        core.type("ddO")                          // Zahlengerade
        core.type("OdO")                          // A: x≤a
        core.type("S-1,5=O")                      // a = -1,5, Bestätigen
        core.type("dddO")                         // Ausführen
        XCTAssertTrue(core.topScreen is NumberLineScreen)
        XCTAssertEqual(NumberLineEntry(relation: .lessOrEqual, a: -1.5, b: 0).text(core: core), "x≤−1,5")
        core.type("BBdO")                         // back to the menu, Kreis
        core.type("d45=135=O")
        XCTAssertTrue(core.topScreen is CircleScreen)
        XCTAssertFalse(core.displayFrame.isBlank)
    }
}
