import Foundation

struct KeyEvent: Equatable {
    let key: CalculatorKeyID
    let shifted: Bool

    init(_ key: CalculatorKeyID, shifted: Bool = false) {
        self.key = key
        self.shifted = shifted
    }
}

/// A full-screen state: an app, a menu, a dialog, …
protocol Screen: AnyObject {
    /// Returns true if the key was consumed.
    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool
    func render(_ canvas: inout PixelCanvas, core: CalculatorCore)
    var showsStatusBar: Bool { get }
    /// ▲/▼ indicators at the right of the status bar.
    var scrollIndicators: (up: Bool, down: Bool) { get }
}

extension Screen {
    var showsStatusBar: Bool { true }
    var scrollIndicators: (up: Bool, down: Bool) { (false, false) }
}

/// Screens with an expression editor that CATALOG / VARIABLE / FUNCTION menus can insert into.
protocol InputTarget: AnyObject {
    func insert(_ insertion: Insertion, core: CalculatorCore)
}

enum Insertion: Equatable {
    case atoms([Atom])
    case template(TemplateKind)
}

enum AppKind: CaseIterable, Equatable {
    case calculate, statistics, distribution, spreadsheet, table, baseN, mathBox

    var title: String {
        switch self {
        case .calculate: return "Berechnung"
        case .statistics: return "Statistik"
        case .distribution: return "Verteilung"
        case .spreadsheet: return "Tabellenk."
        case .table: return "Wertetab."
        case .baseN: return "Basis-N"
        case .mathBox: return "Mathebox"
        }
    }
}

/// The calculation engine: power, SHIFT, settings, memories and the screen stack.
/// Pure Swift and deterministic apart from the random source.
final class CalculatorCore {
    private(set) var isOn = true
    private(set) var isShifted = false
    /// Shows the ALPHA indicator. Set by keypads that have an ALPHA key (fx-87DE X); the engine itself has no ALPHA layer.
    var showsAlphaIndicator = false
    var settings = CalculatorSettings()
    var answer: Value = .zero
    var variables: [Character: Value] = CalculatorCore.emptyVariables
    var functionF: [MathItem]?
    var functionG: [MathItem]?
    let random: RandomSource
    /// Shared x data for the Statistik app (kept across app switches).
    var statisticsData = StatisticsData()
    var spreadsheet = SpreadsheetData()
    var tableSettings = TableSettings()

    private(set) var screens: [Screen] = []
    private var apps: [AppKind: Screen] = [:]
    private(set) var currentApp: AppKind = .calculate

    static let variableNames: [Character] = Array("ABCDEFxyz")
    static let emptyVariables = Dictionary(uniqueKeysWithValues: variableNames.map { ($0, Value.zero) })

    init(randomSeed: UInt64? = nil) {
        random = randomSeed.map { RandomSource(seed: $0) } ?? RandomSource()
        openApp(.calculate)
    }

    var topScreen: Screen? { screens.last }

    var displayFrame: CalculatorDisplayFrame {
        var canvas = PixelCanvas()
        guard isOn, let top = topScreen else { return canvas.frame(contrast: settings.contrast) }
        if top.showsStatusBar { drawStatusBar(&canvas, screen: top) }
        top.render(&canvas, core: self)
        return canvas.frame(contrast: settings.contrast)
    }

    /// Context for evaluating expressions with the current memories and settings.
    func evaluationContext(verify: Bool = false, radix: Int? = nil) -> EvaluationContext {
        var context = EvaluationContext()
        context.angleUnit = settings.angleUnit
        context.numberFormat = settings.numberFormat
        context.answer = answer
        context.variables = variables
        context.functionF = functionF
        context.functionG = functionG
        context.random = random
        context.radix = radix
        context.verifyEnabled = verify
        let stats = statisticsData
        context.statistic = { stats.value(of: $0) }
        context.estimate = { stats.estimate($0, $1) }
        return context
    }

    // MARK: Keys

    func press(_ key: CalculatorKeyID) {
        guard isOn else {
            if key == .on { powerOn() }
            return
        }
        if key == .shift {
            isShifted.toggle()
            return
        }
        let event = KeyEvent(key, shifted: isShifted)
        isShifted = false

        switch (key, event.shifted) {
        case (.on, _):
            return
        case (.allClear, true):
            powerOff()
            return
        case (.home, _):
            goHome()
            return
        case (.settings, _):
            if topScreen is SettingsMenuScreen {
                pop()
            } else if topScreen is HomeScreen {
                push(StartScreen())
            } else {
                push(SettingsMenuScreen(core: self))
            }
            return
        case (.variableX, true):
            push(QRCodeScreen(core: self))
            return
        default:
            break
        }

        _ = topScreen?.handle(event, core: self)
    }

    /// Automatic power-off after the configured idle time (called by the adapter).
    func autoPowerOff() {
        powerOff()
    }

    private func powerOff() {
        isOn = false
        isShifted = false
    }

    private func powerOn() {
        isOn = true
        isShifted = false
        // Close open menus and dialogs; the current app resumes.
        while screens.count > 1, !(topScreen is HomeScreen) { screens.removeLast() }
    }

    // MARK: Screen stack

    func push(_ screen: Screen) {
        screens.append(screen)
    }

    func pop() {
        guard screens.count > 1 else { return }
        screens.removeLast()
    }

    func pop(_ screen: Screen) {
        if let index = screens.lastIndex(where: { $0 === screen }), index > 0 {
            screens.remove(at: index)
        }
    }

    func replaceTop(with screen: Screen) {
        if !screens.isEmpty { screens.removeLast() }
        screens.append(screen)
    }

    func goHome() {
        screens = [HomeScreen(selected: currentApp)]
    }

    func openApp(_ kind: AppKind, fresh: Bool = true) {
        currentApp = kind
        let app: Screen
        if !fresh, let existing = apps[kind] {
            app = existing
        } else {
            app = Self.makeApp(kind, core: self)
            apps[kind] = app
        }
        screens = [app]
        if let starting = app as? AppStarting { starting.didStart(core: self) }
    }

    private static func makeApp(_ kind: AppKind, core: CalculatorCore) -> Screen {
        switch kind {
        case .calculate: return CalculateApp(core: core)
        case .baseN: return BaseNApp(core: core)
        case .statistics: return StatisticsApp(core: core)
        case .distribution: return DistributionApp(core: core)
        case .spreadsheet: return SpreadsheetApp(core: core)
        case .table: return TableApp(core: core)
        case .mathBox: return MathBoxApp(core: core)
        }
    }

    var appScreen: Screen? { screens.first }

    /// Nearest screen below the menus that accepts insertions.
    var inputTarget: InputTarget? {
        for screen in screens.reversed() {
            if let target = screen as? InputTarget { return target }
        }
        return nil
    }

    /// Closes every menu above the topmost non-menu screen.
    func closeMenus() {
        while screens.count > 1, topScreen is MenuScreen { screens.removeLast() }
    }

    // MARK: Memories and settings

    func resetSettingsAndData() {
        let contrast = settings.contrast
        let autoOff = settings.autoPowerOffMinutes
        settings = CalculatorSettings()
        settings.contrast = contrast
        settings.autoPowerOffMinutes = autoOff
        functionF = nil
        functionG = nil
        statisticsData = StatisticsData()
        spreadsheet = SpreadsheetData()
        tableSettings = TableSettings()
        apps = [:]
        goHome()
    }

    func resetVariables() {
        variables = Self.emptyVariables
        answer = .zero
    }

    func initializeAll() {
        resetVariables()
        resetSettingsAndData()
        settings = CalculatorSettings()
    }

    func setInputOutput(_ mode: CalculatorSettings.InputOutput) {
        let crossesKind = mode.isMathInput != settings.inputOutput.isMathInput
        settings.inputOutput = mode
        if crossesKind {
            functionF = nil
            functionG = nil
        }
        for app in apps.values {
            (app as? SettingsObserving)?.settingsChanged(core: self)
        }
    }

    func settingsDidChange() {
        for app in apps.values {
            (app as? SettingsObserving)?.settingsChanged(core: self)
        }
    }

    // MARK: Status bar

    private func drawStatusBar(_ canvas: inout PixelCanvas, screen: Screen) {
        var x = 1
        if isShifted {
            canvas.fillRect(x: x, y: 0, width: 5, height: 7)
            canvas.draw("S", x: x + 1, y: 1, font: .mini, inverted: true)
            x += 7
        }
        if showsAlphaIndicator {
            canvas.fillRect(x: x, y: 0, width: 5, height: 7)
            canvas.draw("A", x: x + 1, y: 1, font: .mini, inverted: true)
            x += 7
        }
        if settings.inputOutput.isMathInput {
            canvas.strokeRect(x: x, y: 0, width: 13, height: 7)
            canvas.draw("√", x: x + 1, y: 0, font: .regular)
            canvas.fillRect(x: x + 7, y: 2, width: 3, height: 3)
            x += 15
        }
        canvas.draw(settings.angleUnit.indicator, x: x, y: 1, font: .mini)
        x += 6
        if let indicator = settings.numberFormat.indicator {
            canvas.draw(indicator, x: x, y: 1, font: .mini)
            x += PixelCanvas.textWidth(indicator, font: .mini) + 3
        }
        if settings.decimalPrefixes {
            canvas.draw("E", x: x, y: 1, font: .mini)
            x += 6
        }
        if (screen as? VerifyIndicating)?.verifyEnabled == true || (appScreen as? VerifyIndicating)?.verifyEnabled == true {
            canvas.strokeRect(x: x, y: 0, width: 7, height: 7)
            canvas.draw("✓", x: x + 2, y: 1, font: .mini)
            x += 9
        }
        let indicators = screen.scrollIndicators
        if indicators.up { canvas.draw("▲", x: PixelCanvas.width - 9, y: 1, font: .mini) }
        if indicators.down { canvas.draw("▼", x: PixelCanvas.width - 4, y: 1, font: .mini) }
    }
}

protocol AppStarting: AnyObject {
    func didStart(core: CalculatorCore)
}

protocol SettingsObserving: AnyObject {
    func settingsChanged(core: CalculatorCore)
}

protocol VerifyIndicating: AnyObject {
    var verifyEnabled: Bool { get }
}
