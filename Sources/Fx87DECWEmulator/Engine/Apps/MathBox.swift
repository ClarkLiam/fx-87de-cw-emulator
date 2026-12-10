import Foundation

/// Mathebox: Würfelwurf, Münzwurf, Zahlengerade, Kreis (manual p. 158–174).
final class MathBoxApp: Screen, AppStarting, SettingsObserving {
    fileprivate var diceSettings = SimulationSettings()
    fileprivate var coinSettings = SimulationSettings()
    fileprivate var numberLine = NumberLineState()
    fileprivate var circle = CircleState()
    private var lastAngleUnit: AngleUnit?

    init(core: CalculatorCore) {
        lastAngleUnit = core.settings.angleUnit
    }

    func didStart(core: CalculatorCore) { showMenu(core: core) }

    func showMenu(core: CalculatorCore) {
        let menu = MenuScreen(items: [
            .stay("Würfelwurf") { [weak self] core in self?.showSimulation(dice: true, core: core) },
            .stay("Münzwurf") { [weak self] core in self?.showSimulation(dice: false, core: core) },
            .stay("Zahlengerade") { [weak self] core in self?.showNumberLineRegistration(core: core) },
            .stay("Kreis") { [weak self] core in self?.showCircleParameters(core: core) }
        ])
        menu.closesWithAC = false
        core.push(menu)
    }

    func settingsChanged(core: CalculatorCore) {
        if core.settings.angleUnit != lastAngleUnit { numberLine.lines = [nil, nil, nil] }
        lastAngleUnit = core.settings.angleUnit
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        showMenu(core: core)
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {}

    // MARK: Würfelwurf / Münzwurf

    private func showSimulation(dice: Bool, core: CalculatorCore) {
        let noun = dice ? "Würfel" : "Münzen"
        let get: () -> SimulationSettings = { [unowned self] in dice ? self.diceSettings : self.coinSettings }
        let set: (SimulationSettings) -> Void = { [unowned self] in if dice { self.diceSettings = $0 } else { self.coinSettings = $0 } }
        let screen = ParameterScreen(rows: [
            .choice(label: noun.padding(toLength: 8, withPad: " ", startingAt: 0),
                    options: (1...3).map { dice ? "\($0) Würfel" : "\($0) Münze\($0 == 1 ? "" : "n")" },
                    get: { get().count - 1 }, set: { var s = get(); s.count = $0 + 1; set(s) }),
            .value(label: "Versuche", get: { Value(integer: get().trials) }, set: { value in
                var s = get()
                let trials = Int(value.double)
                guard Double(trials) == value.double, (1...250).contains(trials) else {
                    core.push(ErrorScreen(error: CalculationError(.argument)) { _, _ in })
                    return
                }
                s.trials = trials
                set(s)
            }),
            .choice(label: "Gleiches Erg", options: ["Aus", "#1", "#2", "#3"], get: { get().sameResult }, set: { var s = get(); s.sameResult = $0; set(s) }),
            .action(title: "Ausführen") { core in
                let simulation = Simulation(dice: dice, settings: get())
                Self.showResultTypeMenu(simulation, core: core)
            }
        ])
        core.push(screen)
    }

    private static func showResultTypeMenu(_ simulation: Simulation, core: CalculatorCore) {
        var frequencyItem: MenuItem = .stay("Rel. Häufigkeit") { core in
            core.push(FrequencyScreen(simulation.frequencies(difference: false)))
        }
        if simulation.dice, simulation.settings.count == 2 {
            frequencyItem = .submenu("Rel. Häufigkeit") {
                [
                    .stay("Summe") { core in core.push(FrequencyScreen(simulation.frequencies(difference: false))) },
                    .stay("Differenz") { core in core.push(FrequencyScreen(simulation.frequencies(difference: true))) }
                ]
            }
        }
        let menu = MenuScreen(items: [
            .stay("Liste") { core in core.push(TableResultScreen(headers: simulation.listHeaders, rows: simulation.listRows)) },
            frequencyItem
        ], header: ["Ergebnistyp"])
        menu.closesWithAC = false
        core.push(menu)
    }

    // MARK: Zahlengerade

    private func showNumberLineRegistration(core: CalculatorCore) {
        let names = ["A", "B", "C"]
        var rows: [ParameterScreen.Row] = names.indices.map { index in
            .text(label: "\(names[index]):", get: { [unowned self] in self.numberLine.lines[index]?.text(core: core) ?? "" }, select: { [unowned self] core in
                if self.numberLine.lines[index] == nil {
                    self.chooseRelation(line: index, core: core)
                } else {
                    core.push(MenuScreen(items: [
                        .action("Editieren") { core in self.editValues(line: index, relation: self.numberLine.lines[index]!.relation, core: core) },
                        .action("Neu definieren") { core in self.chooseRelation(line: index, core: core) }
                    ]))
                }
            })
        }
        rows.append(.action(title: "Ausführen") { [unowned self] core in
            guard self.numberLine.lines.contains(where: { $0 != nil }) else { return }
            self.numberLine.autoWindow()
            core.push(NumberLineScreen(app: self))
        })
        let screen = ParameterScreen(rows: rows) { [unowned self] core in
            self.numberLine = NumberLineState()
            core.pop()
        }
        screen.onDelete = { [unowned self] index, _ in
            if index < 3 { self.numberLine.lines[index] = nil }
        }
        core.push(screen)
    }

    private func chooseRelation(line: Int, core: CalculatorCore) {
        core.push(MenuScreen(items: NumberLineRelation.allCases.map { relation in
            .action(relation.title) { [unowned self] core in self.editValues(line: line, relation: relation, core: core) }
        }))
    }

    private func editValues(line: Int, relation: NumberLineRelation, core: CalculatorCore) {
        let existing = numberLine.lines[line]
        var a = existing?.relation == relation ? existing!.a : 0
        var b = existing?.relation == relation ? existing!.b : 0
        var rows: [ParameterScreen.Row] = [.value(label: "a", get: { Value(a) }, set: { a = $0.double })]
        if relation.twoSided { rows.append(.value(label: "b", get: { Value(b) }, set: { b = $0.double })) }
        rows.append(.action(title: "Bestätigen") { [unowned self] core in
            guard abs(a) <= 1e10, abs(b) <= 1e10, !relation.twoSided || a < b else {
                core.push(ErrorScreen(error: CalculationError(.argument)) { _, _ in })
                return
            }
            self.numberLine.lines[line] = NumberLineEntry(relation: relation, a: a, b: b)
            core.pop()
        })
        core.push(ParameterScreen(title: relation.title, rows: rows))
    }

    // MARK: Kreis

    private func showCircleParameters(core: CalculatorCore) {
        let screen = ParameterScreen(rows: [])
        func rebuild() {
            var rows: [ParameterScreen.Row] = [
                .choice(label: "Typ", options: CircleState.Kind.allCases.map(\.title), get: { [unowned self] in
                    CircleState.Kind.allCases.firstIndex(of: self.circle.kind)!
                }, set: { [unowned self] index in
                    self.circle.kind = CircleState.Kind.allCases[index]
                    rebuild()
                })
            ]
            if circle.kind != .clock {
                for index in 0..<2 {
                    rows.append(.value(label: "θ\(index + 1)", get: { [unowned self] in self.circle.angles[index] }, set: { [unowned self] value in
                        guard self.circle.isValid(value, unit: core.settings.angleUnit) else {
                            core.push(ErrorScreen(error: CalculationError(.argument)) { _, _ in })
                            return
                        }
                        self.circle.angles[index] = value
                    }))
                }
            }
            rows.append(.action(title: "Ausführen") { [unowned self] core in
                guard self.circle.kind == .clock || self.circle.angles.contains(where: { $0 != nil }) else { return }
                self.circle.hour = 0
                self.circle.selected = self.circle.angles[0] == nil ? 1 : 0
                core.push(CircleScreen(app: self))
            })
            screen.rows = rows
            screen.selection = min(screen.selection, rows.count - 1)
        }
        rebuild()
        core.push(screen)
    }
}

// MARK: - Simulation

fileprivate struct SimulationSettings {
    var count = 1
    var trials = 5
    var sameResult = 0
}

fileprivate struct Simulation {
    let dice: Bool
    let settings: SimulationSettings
    /// Each throw: the faces (dice 1–6) or heads flags (1 = Kopf, 0 = Zahl).
    let throwsResults: [[Int]]

    init(dice: Bool, settings: SimulationSettings) {
        self.dice = dice
        self.settings = settings
        let seed: UInt64 = settings.sameResult == 0
            ? UInt64(Date().timeIntervalSince1970 * 1_000_000)
            : UInt64(settings.sameResult * 7919 + settings.count * 31 + settings.trials * 104_729 + (dice ? 1 : 2))
        let random = RandomSource(seed: seed)
        throwsResults = (0..<settings.trials).map { _ in
            (0..<settings.count).map { _ in dice ? Int(random.next() * 6) + 1 : (random.next() < 0.5 ? 1 : 0) }
        }
    }

    var listHeaders: [String] {
        let letters = ["A", "B", "C"].prefix(settings.count).map { $0 }
        if dice {
            switch settings.count {
            case 1: return letters
            case 2: return letters + ["Sum.", "Diff"]
            default: return letters + ["Sum."]
            }
        }
        return settings.count == 1 ? letters : letters + ["●"]
    }

    var listRows: [[String]] {
        throwsResults.map { faces in
            if dice {
                var row = faces.map(String.init)
                if settings.count >= 2 { row.append(String(faces.reduce(0, +))) }
                if settings.count == 2 { row.append(String(abs(faces[0] - faces[1]))) }
                return row
            }
            var row = faces.map { $0 == 1 ? "●" : "○" }
            if settings.count >= 2 { row.append(String(faces.reduce(0, +))) }
            return row
        }
    }

    /// (label, frequency) rows of the Rel. Häufigkeit screen.
    func frequencies(difference: Bool) -> FrequencyTable {
        let outcomes: [Int]
        let labels: [String]
        let firstHeader: String
        if dice {
            switch (settings.count, difference) {
            case (1, _): outcomes = Array(1...6); firstHeader = "Würf."
            case (2, true): outcomes = Array(0...5); firstHeader = "Diff"
            default: outcomes = Array(settings.count...(settings.count * 6)); firstHeader = "Sum."
            }
            labels = outcomes.map(String.init)
        } else if settings.count == 1 {
            outcomes = [1, 0]; labels = ["●", "○"]; firstHeader = "Sei."
        } else {
            outcomes = Array(0...settings.count); labels = outcomes.map(String.init); firstHeader = "Sei.●"
        }
        let results = throwsResults.map { faces -> Int in
            if dice { return settings.count == 2 && difference ? abs(faces[0] - faces[1]) : faces.reduce(0, +) }
            return faces.reduce(0, +)
        }
        let counts = outcomes.map { outcome in results.filter { $0 == outcome }.count }
        return FrequencyTable(firstHeader: firstHeader, labels: labels, counts: counts, trials: settings.trials)
    }
}

fileprivate struct FrequencyTable {
    let firstHeader: String
    let labels: [String]
    let counts: [Int]
    let trials: Int
}

/// Read-only table with scrolling (Würfelwurf/Münzwurf Liste).
final class TableResultScreen: Screen {
    let headers: [String]
    let rows: [[String]]
    private var row = 0
    private var top = 0

    init(headers: [String], rows: [[String]]) {
        self.headers = headers
        self.rows = rows
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .cursorUp: row = max(0, row - 1)
        case .cursorDown: row = min(rows.count - 1, row + 1)
        case .back, .allClear: core.pop(self)
        default: break
        }
        if row < top { top = row }
        if row >= top + 5 { top = row - 4 }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let width = min(44, (PixelCanvas.width - 19) / max(headers.count, 1))
        let grid = GridLayout(headers: headers, columnWidths: Array(repeating: width, count: headers.count), rowNumberWidth: 19,
                              topRow: top, visibleRows: 5)
        grid.draw(&canvas, rowCount: rows.count, selectedRow: row, selectedColumn: 0) { r, c in self.rows[r][c] }
    }
}

final class FrequencyScreen: Screen {
    var totalCount: Int { table.counts.reduce(0, +) }
    fileprivate let table: FrequencyTable
    private var row = 0
    private var top = 0

    fileprivate init(_ table: FrequencyTable) { self.table = table }

    private func relative(_ index: Int) -> Value {
        Value(rational: Rational(table.counts[index], table.trials)!)
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .cursorUp: row = max(0, row - 1)
        case .cursorDown: row = min(table.labels.count - 1, row + 1)
        case .back, .allClear: core.pop(self)
        case .variable:
            let value = relative(row)
            core.push(VariableScreen(core: core) { value })
        default: break
        }
        if row < top { top = row }
        if row >= top + 4 { top = row - 3 }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let grid = GridLayout(headers: [table.firstHeader, "Freq", "Rel. H"], columnWidths: [32, 32, 62], rowNumberWidth: 1,
                              topRow: top, visibleRows: 4)
        grid.draw(&canvas, rowCount: table.labels.count, selectedRow: row, selectedColumn: 2) { r, c in
            switch c {
            case 0: return self.table.labels[r]
            case 1: return String(self.table.counts[r])
            default: return compactText(self.relative(r), core: core, maxCharacters: 9)
            }
        }
        canvas.verticalLine(x: 127, y: 8, length: 46)
        canvas.draw("Versuche", x: 133, y: 10)
        canvas.drawRightAligned(String(table.trials), right: PixelCanvas.width - 3, y: 20)
        canvas.horizontalLine(x: 0, y: PixelCanvas.height - 10, length: PixelCanvas.width)
        canvas.drawRightAligned(compactText(relative(row), core: core, maxCharacters: 20), right: PixelCanvas.width - 2, y: PixelCanvas.height - 8)
    }
}

// MARK: - Zahlengerade

enum NumberLineRelation: CaseIterable {
    case less, lessOrEqual, equal, greater, greaterOrEqual, openOpen, closedOpen, openClosed, closedClosed

    var title: String {
        switch self {
        case .less: return "x<a"
        case .lessOrEqual: return "x≤a"
        case .equal: return "x=a"
        case .greater: return "x>a"
        case .greaterOrEqual: return "x≥a"
        case .openOpen: return "a<x<b"
        case .closedOpen: return "a≤x<b"
        case .openClosed: return "a<x≤b"
        case .closedClosed: return "a≤x≤b"
        }
    }

    var twoSided: Bool { [.openOpen, .closedOpen, .openClosed, .closedClosed].contains(self) }
}

struct NumberLineEntry {
    var relation: NumberLineRelation
    var a: Double
    var b: Double

    func text(core: CalculatorCore) -> String {
        func n(_ v: Double) -> String {
            var text = compactText(Value(v), core: core, maxCharacters: 9)
            if v == v.rounded(), !text.contains("ᴇ") { text += ",0" }
            return text
        }
        if relation.twoSided {
            return relation.title.replacingOccurrences(of: "a", with: n(a)).replacingOccurrences(of: "b", with: n(b))
        }
        return relation.title.replacingOccurrences(of: "a", with: n(a))
    }
}

fileprivate struct NumberLineState {
    var lines: [NumberLineEntry?] = [nil, nil, nil]
    var center = 0.0
    var scale = 1.0
    var selected = 0

    mutating func autoWindow() {
        let values = lines.compactMap { $0 }.flatMap { $0.relation.twoSided ? [$0.a, $0.b] : [$0.a] }
        guard let low = values.min(), let high = values.max() else { return }
        let span = high - low
        if span == 0 {
            scale = low == 0 ? 1 : Self.nice(abs(low) / 4)
        } else {
            scale = Self.nice(span / 10)
        }
        center = ((low + high) / 2 / scale).rounded() * scale
        selected = lines.firstIndex { $0 != nil } ?? 0
    }

    /// 1, 2 or 5 × 10ⁿ at or above `value`.
    static func nice(_ value: Double) -> Double {
        guard value > 0 else { return 1 }
        let magnitude = pow(10, floor(log10(value)))
        for factor in [1.0, 2, 5, 10] where factor * magnitude >= value * 0.999_999 {
            return factor * magnitude
        }
        return 10 * magnitude
    }
}

final class NumberLineScreen: Screen {
    private unowned let app: MathBoxApp

    init(app: MathBoxApp) { self.app = app }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        let registered = app.numberLine.lines.indices.filter { app.numberLine.lines[$0] != nil }
        switch event.key {
        case .cursorLeft: app.numberLine.center -= app.numberLine.scale
        case .cursorRight: app.numberLine.center += app.numberLine.scale
        case .cursorUp, .cursorDown:
            guard let position = registered.firstIndex(of: app.numberLine.selected) else { break }
            let step = event.key == .cursorUp ? -1 : 1
            app.numberLine.selected = registered[(position + step + registered.count) % registered.count]
        case .back, .allClear: core.pop(self)
        case .tools:
            core.push(MenuScreen(items: [
                .stay("Einstellfenster") { [unowned self] core in
                    core.closeMenus()
                    var scale = self.app.numberLine.scale, center = self.app.numberLine.center
                    core.push(ParameterScreen(title: "Einstellfenster", rows: [
                        .value(label: "Skala", get: { Value(scale) }, set: { scale = $0.double }),
                        .value(label: "Mitte", get: { Value(center) }, set: { center = $0.double }),
                        .action(title: "Ausführen") { core in
                            guard scale >= 1e-10, scale <= 1e10, abs(center) <= 1e10 else {
                                core.push(ErrorScreen(error: CalculationError(.argument)) { _, _ in })
                                return
                            }
                            self.app.numberLine.scale = scale
                            self.app.numberLine.center = center
                            core.pop()
                        }
                    ]))
                },
                .action("Autom. Fenster") { [unowned self] _ in
                    let selected = self.app.numberLine.selected
                    self.app.numberLine.autoWindow()
                    self.app.numberLine.selected = selected
                }
            ], closeKeys: [.tools]))
        default: break
        }
        return true
    }

    private static let left = 8, right = 184, axisY = 40

    private func pixel(_ value: Double) -> Int {
        let state = app.numberLine
        return 96 + Int(((value - state.center) / state.scale * 11).rounded())
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let state = app.numberLine
        // Axis with 17 ticks.
        canvas.horizontalLine(x: Self.left, y: Self.axisY, length: Self.right - Self.left + 1)
        for tick in -8...8 { canvas.verticalLine(x: 96 + tick * 11, y: Self.axisY - 1, length: 3) }
        let minimum = compactText(Value(state.center - 8 * state.scale), core: core, maxCharacters: 8)
        let maximum = compactText(Value(state.center + 8 * state.scale), core: core, maxCharacters: 8)
        let middle = compactText(Value(state.center), core: core, maxCharacters: 8)
        canvas.draw(minimum, x: 1, y: Self.axisY + 3, font: .mini)
        canvas.draw(middle, x: 96 - PixelCanvas.textWidth(middle, font: .mini) / 2, y: Self.axisY + 3, font: .mini)
        canvas.draw(maximum, x: PixelCanvas.width - 1 - PixelCanvas.textWidth(maximum, font: .mini), y: Self.axisY + 3, font: .mini)

        for (index, line) in state.lines.enumerated() {
            guard let line else { continue }
            let y = 11 + index * 9
            let bold = index == state.selected
            draw(line, y: y, bold: bold, canvas: &canvas)
        }

        canvas.horizontalLine(x: 0, y: PixelCanvas.height - 10, length: PixelCanvas.width)
        if let line = state.lines[state.selected] {
            canvas.draw(["A", "B", "C"][state.selected] + ":" + line.text(core: core), x: 1, y: PixelCanvas.height - 8)
        }
    }

    private func draw(_ line: NumberLineEntry, y: Int, bold: Bool, canvas: inout PixelCanvas) {
        func segment(_ from: Int, _ to: Int) {
            let a = max(Self.left, min(from, to)), b = min(Self.right, max(from, to))
            guard a <= b else { return }
            canvas.horizontalLine(x: a, y: y, length: b - a + 1)
            if bold { canvas.horizontalLine(x: a, y: y + 1, length: b - a + 1) }
        }
        func arrow(left: Bool) {
            let x = left ? Self.left : Self.right
            for d in 1...3 {
                canvas.verticalLine(x: left ? x + d : x - d, y: y - d, length: 2 * d + (bold ? 2 : 1))
            }
        }
        func endpoint(_ value: Double, filled: Bool) {
            let x = pixel(value)
            guard x >= Self.left - 3, x <= Self.right + 3 else { return }
            // Round dot: ● includes the value, ○ excludes it.
            let ring = [".###.", "#...#", "#...#", "#...#", ".###."]
            for (dy, line) in ring.enumerated() {
                for (dx, mark) in line.enumerated() {
                    let inside = dx > 0 && dx < 4 && dy > 0 && dy < 4
                    canvas.set(x - 2 + dx, y - 2 + dy, mark == "#" || (filled && inside))
                }
            }
            // Guide down to the axis.
            for dy in stride(from: y + 3, to: Self.axisY, by: 2) { canvas.set(x, dy) }
        }
        let a = pixel(line.a), b = pixel(line.b)
        switch line.relation {
        case .less, .lessOrEqual:
            segment(Self.left, a); arrow(left: true); endpoint(line.a, filled: line.relation == .lessOrEqual)
        case .greater, .greaterOrEqual:
            segment(a, Self.right); arrow(left: false); endpoint(line.a, filled: line.relation == .greaterOrEqual)
        case .equal:
            endpoint(line.a, filled: true)
        case .openOpen, .closedOpen, .openClosed, .closedClosed:
            segment(a, b)
            endpoint(line.a, filled: line.relation == .closedOpen || line.relation == .closedClosed)
            endpoint(line.b, filled: line.relation == .openClosed || line.relation == .closedClosed)
        }
    }
}

// MARK: - Kreis

fileprivate struct CircleState {
    enum Kind: CaseIterable {
        case unit, semicircle, clock
        var title: String {
            switch self {
            case .unit: return "Einheitskr."
            case .semicircle: return "Halbkreis"
            case .clock: return "Uhr"
            }
        }
    }

    var kind: Kind = .unit
    var angles: [Value?] = [nil, nil]
    var selected = 0
    /// Clock hour 0–11 (0 = 12 Uhr).
    var hour = 0

    func isValid(_ value: Value, unit: AngleUnit) -> Bool {
        let v = value.double
        let halfTurn = unit.quarterTurn * 2
        switch kind {
        case .semicircle: return v >= 0 && v <= halfTurn * (1 + 1e-15)
        default:
            let limit: Double = unit == .radian ? 10_000 : unit == .degree ? 360_000 : 400_000
            return abs(v) < limit
        }
    }
}

final class CircleScreen: Screen {
    private unowned let app: MathBoxApp

    init(app: MathBoxApp) { self.app = app }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .cursorUp, .cursorDown:
            if app.circle.kind == .clock {
                app.circle.hour = (app.circle.hour + (event.key == .cursorUp ? 1 : 11)) % 12
            } else if app.circle.angles.allSatisfy({ $0 != nil }) {
                app.circle.selected = 1 - app.circle.selected
            }
        case .back, .allClear: core.pop(self)
        case .variable:
            let value = shownAngles(core: core)[app.circle.selected]
            core.push(VariableScreen(core: core) { value })
        default: break
        }
        return true
    }

    /// Angles for display, in the current unit.
    private func shownAngles(core: CalculatorCore) -> [Value?] {
        guard app.circle.kind == .clock else { return app.circle.angles }
        let degrees = (app.circle.hour * 30) % 360
        let small = min(degrees, 360 - degrees), large = 360 - small
        return [small, large].map { Self.evaluate([.atom(.digit(0))], degrees: $0, core: core) }
    }

    /// Evaluates `degrees°` converted to the current unit (keeps exact π forms).
    private static func evaluate(_ unused: [MathItem], degrees: Int, core: CalculatorCore) -> Value? {
        let digits = String(degrees).map { MathItem.atom(.digit(Int(String($0))!)) }
        return try? Evaluator.value(of: digits + [.atom(.postfix(.degreeUnit))], context: core.evaluationContext()).get()
    }

    private static func trig(_ function: FunctionName, of angle: Value, core: CalculatorCore) -> [MathItem]? {
        var context = core.evaluationContext()
        context.answer = angle
        let items: [MathItem] = [.atom(.function(function)), .atom(.ans), .atom(.closeParenthesis)]
        guard let value = try? Evaluator.value(of: items, context: context).get() else { return nil }
        return ResultFormatter.items(for: value, form: .standard, settings: core.settings)
    }

    private func degrees(_ value: Value, core: CalculatorCore) -> Double {
        value.double * 90 / core.settings.angleUnit.quarterTurn
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let kind = app.circle.kind
        let cx = kind == .semicircle ? 34 : 30
        let cy = kind == .semicircle ? 50 : 35
        let radius = kind == .semicircle ? 30 : 24
        // Circle outline and axes.
        let steps = 240
        for step in 0..<steps {
            let t = Double(step) / Double(steps) * 2 * Double.pi
            if kind == .semicircle, sin(t) < -0.001 { continue }
            canvas.set(cx + Int((cos(t) * Double(radius)).rounded()), cy - Int((sin(t) * Double(radius)).rounded()))
        }
        if kind == .clock {
            for hour in 0..<12 {
                let t = Double(hour) * Double.pi / 6
                let x = cx + Int((sin(t) * Double(radius - 3)).rounded()), y = cy - Int((cos(t) * Double(radius - 3)).rounded())
                canvas.set(x, y)
            }
            hand(cx: cx, cy: cy, length: radius - 3, degreesFromTwelve: 0, bold: false, canvas: &canvas)
            hand(cx: cx, cy: cy, length: radius - 9, degreesFromTwelve: Double(app.circle.hour * 30), bold: true, canvas: &canvas)
        } else {
            canvas.horizontalLine(x: cx - radius - 3, y: cy, length: 2 * radius + 7)
            if kind == .unit { canvas.verticalLine(x: cx, y: cy - radius - 3, length: 2 * radius + 7) }
            for (index, angle) in app.circle.angles.enumerated() {
                guard let angle else { continue }
                let t = degrees(angle, core: core) * Double.pi / 180
                hand(cx: cx, cy: cy, length: radius, degreesFromTwelve: 90 - t * 180 / Double.pi,
                     bold: index == app.circle.selected, canvas: &canvas)
            }
        }

        // Values on the right.
        let x = 68
        let angles = shownAngles(core: core)
        if kind == .clock {
            let hourText = String(app.circle.hour == 0 ? 12 : app.circle.hour) + ":00"
            canvas.draw(hourText, x: x, y: 10)
            for index in 0..<2 {
                let items = [MathItem.atom(.label("θ\(index + 1)="))] + (angles[index].flatMap { ResultFormatter.items(for: $0, form: .standard, settings: core.settings) } ?? [])
                MathLayout.draw(items, x: x, baseline: 30 + index * 16, canvas: &canvas)
            }
            return
        }
        let index = app.circle.selected
        guard let angle = angles[index] else { return }
        let name = "θ\(index + 1)"
        let rows: [[MathItem]] = [
            [.atom(.label("sin\(name)="))] + (Self.trig(.sin, of: angle, core: core) ?? [.atom(.label("ERROR"))]),
            [.atom(.label("cos\(name)="))] + (Self.trig(.cos, of: angle, core: core) ?? [.atom(.label("ERROR"))]),
            [.atom(.label("tan\(name)="))] + (Self.trig(.tan, of: angle, core: core) ?? [.atom(.label("ERROR"))]),
            [.atom(.label("\(name):"))] + (ResultFormatter.items(for: angle, form: .standard, settings: core.settings) ?? [])
        ]
        // Angle first, then the trigonometric values, packed to fit in 55 rows.
        let ordered = [rows[3]] + rows[0..<3]
        let heights = ordered.map { MathLayout.measure($0) }
        let total = heights.reduce(0) { $0 + $1.ascent + $1.descent }
        let gap = max(0, min(2, (PixelCanvas.height - 9 - total) / 3))
        var y = 9
        for (row, box) in zip(ordered, heights) {
            MathLayout.draw(row, x: x, baseline: y + box.ascent, canvas: &canvas)
            y += box.ascent + box.descent + gap
        }
    }

    private func hand(cx: Int, cy: Int, length: Int, degreesFromTwelve: Double, bold: Bool, canvas: inout PixelCanvas) {
        let t = degreesFromTwelve * Double.pi / 180
        let x = cx + Int((sin(t) * Double(length)).rounded()), y = cy - Int((cos(t) * Double(length)).rounded())
        canvas.line(from: (cx, cy), to: (x, y))
        if bold { canvas.line(from: (cx + 1, cy), to: (x + 1, y)) }
    }
}
