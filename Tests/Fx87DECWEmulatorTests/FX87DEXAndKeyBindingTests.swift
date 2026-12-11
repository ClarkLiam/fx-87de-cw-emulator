import XCTest
@testable import Fx87DECWEmulator

final class FX87DEXTests: XCTestCase {
    private func run(_ keys: [FX87DEXKeyID], _ mode: CalculatorSettings.InputOutput = .linearDecimal) -> (CalculatorCore, String?) {
        let core = makeCore(mode)
        let adapter = FX87DEXAdapter()
        for key in keys { adapter.press(key, core: core) }
        return (core, core.resultText)
    }

    func testBasicArithmetic() {
        XCTAssertEqual(run([.digit1, .add, .digit2, .multiply, .digit3, .equals]).1, "7")
        XCTAssertEqual(run([.digit1, .digit0, .divide, .digit4, .equals]).1, "2,5")
    }

    func testPrimaryKeysThatAreShiftedOnTheCW() {
        XCTAssertEqual(run([.negative, .digit5, .add, .digit2, .equals]).1, "−3")
        XCTAssertEqual(run([.digit4, .reciprocal, .equals]).1, "0,25")
        XCTAssertEqual(run([.ln, .alpha, .exponent, .closeParenthesis, .equals]).1, "1")
    }

    func testShiftLayer() {
        XCTAssertEqual(run([.digit2, .shift, .square, .equals], .mathMath).1, "8")          // x³
        XCTAssertEqual(run([.shift, .logBase, .digit2, .equals], .mathMath).1, "100")       // 10^■
        XCTAssertEqual(run([.shift, .negative, .digit1, .digit0, .digit0, .closeParenthesis, .equals]).1, "2") // log
    }

    func testAlphaLayerEntersVariables() {
        let core = makeCore(.linearDecimal)
        core.variables["A"] = Value(5)
        let adapter = FX87DEXAdapter()
        for key: FX87DEXKeyID in [.alpha] { adapter.press(key, core: core) }
        XCTAssertTrue(core.showsAlphaIndicator)
        for key: FX87DEXKeyID in [.negative, .multiply, .digit2, .equals] { adapter.press(key, core: core) }
        XCTAssertFalse(core.showsAlphaIndicator)
        XCTAssertFalse(adapter.isAlpha)
        XCTAssertEqual(core.resultText, "10")
    }

    func testShiftAndAlphaCancelEachOther() {
        let core = makeCore()
        let adapter = FX87DEXAdapter()
        adapter.press(.shift, core: core)
        adapter.press(.alpha, core: core)
        XCTAssertFalse(core.isShifted)
        XCTAssertTrue(adapter.isAlpha)
        adapter.press(.shift, core: core)
        XCTAssertTrue(core.isShifted)
        XCTAssertFalse(adapter.isAlpha)
    }

    func testShiftACPowersOffAndOnPowersOn() {
        let core = makeCore()
        let adapter = FX87DEXAdapter()
        adapter.press(.shift, core: core)
        adapter.press(.allClear, core: core)
        XCTAssertFalse(core.isOn)
        adapter.press(.digit1, core: core)
        XCTAssertFalse(core.isOn)
        adapter.press(.on, core: core)
        XCTAssertTrue(core.isOn)
    }

    func testUnsupportedKeysAreIgnored() {
        XCTAssertEqual(run([.digit3, .calc, .eng, .memoryPlus, .shift, .digit7, .equals]).1, "3")
    }

    func testFaceHasEveryKeyOnce() {
        let ids = XKeyMap.keys.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        XCTAssertEqual(Set(ids), Set(FX87DEXKeyID.allCases.map(\.rawValue)))
    }

    func testCWFaceIdentifiersResolve() {
        for key in CWKeyMap.keys {
            XCTAssertNotNil(CalculatorKeyID(identifier: key.id), key.id)
        }
        XCTAssertEqual(Set(CWKeyMap.keys.map(\.id)), Set(CalculatorKeyID.allKeys.map(\.identifier)))
    }
}

@MainActor
final class KeyBindingStoreTests: XCTestCase {
    private func makeStore() -> (KeyBindingStore, UserDefaults) {
        let suite = "KeyBindingStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (KeyBindingStore(defaults: defaults), defaults)
    }

    func testDefaultBindingsReferToRealKeys() {
        for model in CalculatorModel.allCases {
            let ids = Set(model.keyOptions.map(\.id))
            for binding in KeyBindingStore.defaultBindings(for: model) {
                for key in binding.keys { XCTAssertTrue(ids.contains(key), "\(model) \(key)") }
            }
            let triggers = KeyBindingStore.defaultBindings(for: model).map(\.trigger)
            XCTAssertEqual(Set(triggers).count, triggers.count, "duplicate default trigger for \(model)")
        }
    }

    func testLookup() {
        let (store, _) = makeStore()
        XCTAssertEqual(store.keys(for: .character("7"), model: .fx87DECW), ["digit7"])
        XCTAssertEqual(store.keys(for: .character("7"), model: .fx87DEX), ["digit7"])
        XCTAssertEqual(store.keys(for: .keyCode(36), model: .fx87DEX), ["equals"])
        XCTAssertEqual(store.keys(for: .character("p"), model: .fx87DECW), ["shift", "digit7"])
        XCTAssertNil(store.keys(for: .character("7", control: true), model: .fx87DECW))
    }

    func testAddReplaceRemoveAndPersist() {
        let (store, defaults) = makeStore()
        let added = KeyBinding(trigger: .character("k"), keys: ["shift", "digit8"])
        XCTAssertNil(store.save(added, for: .fx87DECW))
        XCTAssertEqual(store.keys(for: .character("k"), model: .fx87DECW), ["shift", "digit8"])

        // Same trigger on another binding replaces the old one.
        let replacing = KeyBinding(trigger: .character("k"), keys: ["sin"])
        XCTAssertEqual(store.save(replacing, for: .fx87DECW)?.id, added.id)
        XCTAssertEqual(store.bindings(for: .fx87DECW).filter { $0.trigger == .character("k") }.count, 1)

        // Persisted per model.
        let reloaded = KeyBindingStore(defaults: defaults)
        XCTAssertEqual(reloaded.keys(for: .character("k"), model: .fx87DECW), ["sin"])
        XCTAssertNil(reloaded.keys(for: .character("k"), model: .fx87DEX))

        reloaded.remove(replacing, for: .fx87DECW)
        XCTAssertNil(reloaded.keys(for: .character("k"), model: .fx87DECW))
        reloaded.restoreDefaults(for: .fx87DECW)
        XCTAssertEqual(reloaded.bindings(for: .fx87DECW), KeyBindingStore.defaultBindings(for: .fx87DECW))
    }
}

final class ShiftTapDetectorTests: XCTestCase {
    func testTapAndNonTaps() {
        var detector = ShiftTapDetector()
        XCTAssertFalse(detector.flagsChanged(.shift))
        XCTAssertTrue(detector.flagsChanged([]))               // plain tap

        XCTAssertFalse(detector.flagsChanged(.shift))
        detector.keyDown()                                      // typed "*" with Shift held
        XCTAssertFalse(detector.flagsChanged([]))

        XCTAssertFalse(detector.flagsChanged(.shift))
        XCTAssertFalse(detector.flagsChanged([.shift, .command]))  // ⇧⌘…
        XCTAssertFalse(detector.flagsChanged([]))

        XCTAssertFalse(detector.flagsChanged([.shift, .capsLock]))
        XCTAssertTrue(detector.flagsChanged(.capsLock))         // Caps Lock on doesn't matter
    }

    func testCoreShiftStateIsVisibleForBothKeypads() {
        let core = makeCore()
        core.press(.shift)
        XCTAssertTrue(core.isShifted)
        core.press(.digit(7))
        XCTAssertFalse(core.isShifted)

        let adapter = FX87DEXAdapter()
        adapter.press(.shift, core: core)
        XCTAssertTrue(core.isShifted)
        adapter.press(.sin, core: core)
        XCTAssertFalse(core.isShifted)
    }
}
