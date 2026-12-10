import XCTest
@testable import Fx87DECWEmulator

final class CalculateTests: XCTestCase {
    // MARK: Decimal output (Linear -> Dezim.)

    func testBasicArithmetic() {
        XCTAssertEqual(result("1+2*3"), "7")
        XCTAssertEqual(result("(1+2)*3"), "9")
        XCTAssertEqual(result("10÷4"), "2,5")
        XCTAssertEqual(result("1÷3"), "0,3333333333")
        XCTAssertEqual(result("2÷3"), "0,6666666667")
        XCTAssertEqual(result("1÷200"), "0,005")
        XCTAssertEqual(result("7*8-4*5"), "36")
    }

    func testPriorities() {
        XCTAssertEqual(result("-2q"), "−4")
        XCTAssertEqual(result("(-2)q"), "4")
        XCTAssertEqual(result("6÷2(1+2)"), "1")            // implied × binds tighter than ÷
        XCTAssertEqual(result("2S7"), "6,283185307")
        XCTAssertEqual(result("4*s30)*(30+10*3"), "120")   // manual p. 30
    }

    func testPowersRootsLogs() {
        XCTAssertEqual(result("(5q)^3"), "15625")
        XCTAssertEqual(result("(1+1)^2+2"), "16")
        XCTAssertEqual(result("5Sr32"), "2")              // 5 ˣ√(32)
        XCTAssertEqual(result("Sq1000"), "3")             // log(1000)
        XCTAssertEqual(result("Sq2S)16"), "4")            // log(2;16)
        XCTAssertEqual(result("SL90"), "4,49980967")      // ln 90
        XCTAssertEqual(result("1,23E3"), "1230")          // ×10^(
        XCTAssertEqual(result("10S^"), "0,1")
    }

    func testTrigonometry() {
        XCTAssertEqual(result("s30"), "0,5")
        XCTAssertEqual(result("s180"), "0")
        XCTAssertEqual(result("t45"), "1")
        XCTAssertEqual(result("Ss0,5"), "30")
    }

    func testNumberFormatsNorm2AndScientific() {
        XCTAssertEqual(result("1E10)"), "1×10^(10)")
        XCTAssertEqual(result("1÷7000"), "0,0001428571429")
        XCTAssertEqual(result("123456789*1000"), "1,23456789×10^(11)")
    }

    // MARK: Exact output (Mathe -> Mathe)

    func testExactFractionsRootsAndPi() {
        XCTAssertEqual(result("1÷3", .mathMath), "1⌟3")
        XCTAssertEqual(result("/2d3>+/1d2", .mathMath), "7⌟6")
        XCTAssertEqual(result("r2>*3", .mathMath), "3√(2)")
        XCTAssertEqual(result("r8", .mathMath), "2√(2)")
        XCTAssertEqual(result("s60", .mathMath), "√(3)⌟2")
        XCTAssertEqual(result("S7÷6", .mathMath), "π⌟6")
        XCTAssertEqual(result("0,5+0,25", .mathMath), "3⌟4")
        XCTAssertEqual(result("10r2>+15*3r3", .mathMath), "45√(3)+10√(2)")
    }

    func testLinearLinearShowsFractionsButNotRoots() {
        XCTAssertEqual(result("2/3+1/2", .linearLinear), "7⌟6")
        XCTAssertEqual(result("r2)*3", .linearLinear), "4,242640687")
        XCTAssertEqual(result("3,25", .linearLinear), "3,25")
    }

    func testDecimalKeyGivesDecimal() {
        let core = makeCore().type("1÷3S=")
        XCTAssertEqual(core.resultText, "0,3333333333")
    }

    // MARK: Errors

    func testErrors() {
        XCTAssertEqual(result("14÷0*2"), "Mathemat. Fehler")
        XCTAssertEqual(result("r-1"), "Mathemat. Fehler")
        XCTAssertEqual(result("t90"), "Mathemat. Fehler")
        XCTAssertEqual(result("1+*2"), "Syntaxfehler")
        XCTAssertEqual(result("(1+2))"), "Syntaxfehler")
    }

    func testErrorReturnsWithCursorAtError() {
        let core = makeCore(.linearDecimal).type("14÷0*2=")
        XCTAssertTrue(core.topScreen is ErrorScreen)
        core.type("O")
        XCTAssertEqual(core.calculate.editor.cursor.index, 4)
        core.type("<1=")
        XCTAssertEqual(core.resultText, "2,8")
    }

    // MARK: Editing, history, memories

    func testAnswerContinuationAndHistory() {
        let core = makeCore(.linearDecimal).type("3*4=")
        core.type("÷30=")
        XCTAssertEqual(core.calculate.editor.root.linearText, "Ans÷30")
        XCTAssertEqual(core.resultText, "0,4")
        core.type("u")
        XCTAssertEqual(core.resultText, "12")
        core.type("d")
        XCTAssertEqual(core.resultText, "0,4")
    }

    func testMathTemplatesNavigation() {
        let core = makeCore()
        core.type("/1d2>+3")           // 1/2 + 3
        XCTAssertEqual(core.calculate.editor.root.linearText, "1⌟2+3")
        core.type("=")
        XCTAssertEqual(core.resultText, "7⌟2")
    }

    func testVariablesStoreAndRecall() {
        let core = makeCore(.linearDecimal).type("3+5=")
        core.type("V")              // variable list, A highlighted
        core.type("O")              // A= submenu
        core.type("O")              // Speichern
        XCTAssertEqual(core.variables["A"]?.double, 8)
        core.type("CS4*10=")
        XCTAssertEqual(core.resultText, "80")
    }

    func testFunctionDefinitionAndUse() {
        let core = makeCore(.linearDecimal)
        core.type("F")
        core.type("ddO")            // f(x) definieren
        core.type("xq+1=")          // f(x) = x² + 1
        core.type("FO3)=")          // f(3)
        XCTAssertEqual(core.resultText, "10")
    }

    func testFormatConversions() {
        let core = makeCore().type("3÷2=")
        XCTAssertEqual(core.resultText, "3⌟2")
        core.type("M")               // FORMAT menu: Voreinstellung, Dezimal, …
        core.type("dO")
        XCTAssertEqual(core.resultText, "1,5")
        let factors = makeCore().type("1014=M")
        factors.type("ddO")
        XCTAssertEqual(factors.resultText, "2×3×13^(2)")
    }

    func testVerify() {
        let core = makeCore()
        core.type("TdO")             // TOOLS > Verifizieren EIN
        XCTAssertTrue(core.calculate.verifyEnabled)
        core.type("4r9>S(12=")
        XCTAssertEqual(core.resultText, "Wahr")
        XCTAssertEqual(core.answer.double, 1)
    }

    func testSettingsAngleUnit() {
        let core = makeCore(.linearDecimal)
        core.type("G")               // SETTINGS
        core.type("O")               // Recheneinstell.
        core.type("dO")              // Winkeleinheit
        core.type("dO")              // Bogenmaß
        core.type("C")
        XCTAssertEqual(core.settings.angleUnit, .radian)
        core.type("s(S7÷2=")
        XCTAssertEqual(core.resultText, "1")
    }

    func testPowerOffAndOn() {
        let core = makeCore().type("12SC")
        XCTAssertFalse(core.isOn)
        XCTAssertTrue(core.displayFrame.isBlank)
        core.press(.on)
        XCTAssertTrue(core.isOn)
    }

    func testHomeOpensApps() {
        let core = makeCore().type("H")
        XCTAssertTrue(core.topScreen is HomeScreen)
        core.type(">O")
        XCTAssertEqual(core.currentApp, .statistics)
    }
}
