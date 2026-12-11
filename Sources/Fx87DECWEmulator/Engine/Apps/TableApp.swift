/// Table range and type for the Wertetab. app (kept in the core).
struct TableSettings {
    enum Kind: CaseIterable { case both, fOnly, gOnly
        var title: String {
            switch self {
            case .both: return "f(x)/g(x)"
            case .fOnly: return "f(x)"
            case .gOnly: return "g(x)"
            }
        }
        var maximumRows: Int { self == .both ? 30 : 45 }
    }

    var start = Value(integer: 1)
    var end = Value(integer: 5)
    var step = Value(integer: 1)
    var kind: Kind = .both
}

/// Wertetab.: value tables of f(x) and g(x) (manual p. 114–120).
final class TableApp: Screen, InputTarget, VerifyIndicating {
    private(set) var xs: [Value] = []
    /// Values typed into f/g cells while Verifizieren is on: (row, column) → value.
    private var verifyEntries: [Int: [Int: Value]] = [:]
    private var row = 0
    private var column = 0
    private var topRow = 0
    private var editor: MathEditor?
    private(set) var verifyEnabled = false

    init(core: CalculatorCore) {
        generate(core: core)
    }

    private func columns(_ core: CalculatorCore) -> [String] {
        switch core.tableSettings.kind {
        case .both: return ["x", "f(x)", "g(x)"]
        case .fOnly: return ["x", "f(x)"]
        case .gOnly: return ["x", "g(x)"]
        }
    }

    private func generate(core: CalculatorCore) {
        let settings = core.tableSettings
        xs = []
        guard settings.step.double > 0, settings.end.double >= settings.start.double else { return }
        let context = core.evaluationContext()
        var x = settings.start
        let evaluator = EvaluatorHelper(context: context)
        while x.double <= settings.end.double + 1e-12 * max(1, abs(settings.end.double)), xs.count < settings.kind.maximumRows {
            xs.append(x)
            x = evaluator.add(x, settings.step) ?? Value(x.double + settings.step.double)
        }
        row = 0
        topRow = 0
        if let last = xs.last { core.variables["x"] = last }
    }

    private func functionValue(_ isF: Bool, at x: Value, core: CalculatorCore) -> Value? {
        guard let definition = isF ? core.functionF : core.functionG, !definition.isEmpty else { return nil }
        var context = core.evaluationContext()
        context.boundX = x
        return try? Evaluator.value(of: definition, context: context).get()
    }

    func cellText(_ r: Int, _ c: Int, core: CalculatorCore) -> String {
        guard r < xs.count else { return "" }
        let name = columns(core)[c]
        if name == "x" { return compactText(xs[r], core: core, maxCharacters: 9) }
        let isF = name == "f(x)"
        if verifyEnabled {
            guard let entered = verifyEntries[r]?[c] else { return "" }
            let actual = functionValue(isF, at: xs[r], core: core)
            let correct = actual.map { abs($0.double - entered.double) <= 1e-10 * max(1, abs($0.double)) } ?? false
            return (correct ? "✓" : "✗") + compactText(entered, core: core, maxCharacters: 7)
        }
        guard let value = functionValue(isF, at: xs[r], core: core) else {
            return (isF ? core.functionF : core.functionG) == nil ? "" : "ERROR"
        }
        return compactText(value, core: core, maxCharacters: 9)
    }

    func insert(_ insertion: Insertion, core: CalculatorCore) {
        let name = columns(core)[column]
        guard name == "x" || verifyEnabled else { return }
        if editor == nil { editor = MathEditor(isLinear: !core.settings.inputOutput.isMathInput) }
        ExpressionInput.apply(insertion, to: &editor!)
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        if var current = editor {
            switch event.key {
            case .execute, .ok:
                commit(current, core: core)
            case .allClear:
                editor = nil
            default:
                _ = ExpressionInput.handleEditing(event, editor: &current)
                editor = current
            }
            return true
        }
        let columnCount = columns(core).count
        let rowCount = min(xs.count + 1, core.tableSettings.kind.maximumRows)
        switch event.key {
        case .cursorUp: row = max(0, row - 1)
        case .cursorDown: row = min(rowCount - 1, row + 1)
        case .cursorLeft: column = max(0, column - 1)
        case .cursorRight: column = min(columnCount - 1, column + 1)
        case .delete:
            if row < xs.count { xs.remove(at: row); verifyEntries[row] = nil }
        case .add, .subtract:
            // In column x: value above ± step.
            if column == 0, row > 0, row - 1 < xs.count, !event.shifted {
                let helper = EvaluatorHelper(context: core.evaluationContext())
                let above = xs[row - 1]
                let next = event.key == .add ? helper.add(above, core.tableSettings.step) : helper.subtract(above, core.tableSettings.step)
                if let next { setX(next, at: row) }
                if row + 1 < core.tableSettings.kind.maximumRows { row += 1 }
            }
        case .tools:
            core.push(MenuScreen(items: toolsItems(core: core), closeKeys: [.tools]))
        case .function:
            core.push(MenuScreen(items: FunctionMenus.items(core: core), closeKeys: [.function]))
        case .variable:
            let value: Value? = row < xs.count ? (column == 0 ? xs[row] : functionValue(columns(core)[column] == "f(x)", at: xs[row], core: core)) : nil
            core.push(VariableScreen(core: core) { value })
        default:
            if let insertion = ExpressionInput.insertion(for: event, math: core.settings.inputOutput.isMathInput) {
                insert(insertion, core: core)
            }
        }
        if row < topRow { topRow = row }
        if row >= topRow + 4 { topRow = row - 3 }
        return true
    }

    private func setX(_ value: Value, at index: Int) {
        if index < xs.count { xs[index] = value } else { xs.append(value) }
    }

    private func commit(_ current: MathEditor, core: CalculatorCore) {
        if current.isEmpty { editor = nil; return }
        switch Evaluator.value(of: current.root, context: core.evaluationContext()) {
        case .success(let value):
            if column == 0 {
                guard row <= xs.count, row < core.tableSettings.kind.maximumRows else { editor = nil; return }
                setX(value, at: row)
            } else if row < xs.count {
                verifyEntries[row, default: [:]][column] = value
            }
            editor = nil
            row = min(row + 1, min(xs.count, core.tableSettings.kind.maximumRows - 1))
        case .failure(let error):
            core.push(ErrorScreen(error: error) { [weak self] _, error in self?.editor?.place(error.location) })
        }
    }

    private func toolsItems(core: CalculatorCore) -> [MenuItem] {
        [
            .stay("Tabellenbereich") { [weak self] core in
                core.closeMenus()
                core.push(ParameterScreen(title: "Tabellenbereich", rows: [
                    .value(label: "Start", get: { core.tableSettings.start }, set: { core.tableSettings.start = $0 }),
                    .value(label: "Ende ", get: { core.tableSettings.end }, set: { core.tableSettings.end = $0 }),
                    .value(label: "Inkre", get: { core.tableSettings.step }, set: { core.tableSettings.step = $0 }),
                    .action(title: "Ausführen") { core in
                        core.pop()
                        self?.generate(core: core)
                    }
                ]) { core in core.pop() })
            },
            .submenu("f(x)/g(x) defin.") {
                [
                    .stay("f(x) definieren") { core in core.closeMenus(); core.push(FunctionDefinitionScreen(isF: true, core: core)) },
                    .stay("g(x) definieren") { core in core.closeMenus(); core.push(FunctionDefinitionScreen(isF: false, core: core)) }
                ]
            },
            .submenu("Tabellentyp") {
                TableSettings.Kind.allCases.map { kind in
                    .option(kind.title, selected: { $0.tableSettings.kind == kind }, apply: { [weak self] core in
                        core.tableSettings.kind = kind
                        self?.column = 0
                        if let self, self.xs.count > kind.maximumRows { self.xs = Array(self.xs.prefix(kind.maximumRows)) }
                    })
                }
            },
            .submenu("Editieren") {
                [
                    .action("Zeile einfügen") { [weak self] core in
                        guard let self, self.xs.count < core.tableSettings.kind.maximumRows else { return }
                        self.xs.insert(.zero, at: min(self.row, self.xs.count))
                    },
                    .action("Alles löschen") { [weak self] _ in
                        self?.xs = []
                        self?.verifyEntries = [:]
                        self?.row = 0
                    }
                ]
            },
            .action("Neu berechnen") { _ in },
            .action(verifyEnabled ? "Verifizieren AUS" : "Verifizieren EIN") { [weak self] _ in
                self?.verifyEnabled.toggle()
                self?.verifyEntries = [:]
            }
        ]
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let names = columns(core)
        let width = (PixelCanvas.width - 13) / names.count
        let grid = GridLayout(headers: names, columnWidths: Array(repeating: width, count: names.count), topRow: topRow)
        grid.draw(&canvas, rowCount: min(xs.count + 1, core.tableSettings.kind.maximumRows), selectedRow: row, selectedColumn: column) { r, c in
            self.cellText(r, c, core: core)
        }
        canvas.horizontalLine(x: 0, y: PixelCanvas.height - 10, length: PixelCanvas.width)
        if let editor {
            ExpressionInput.draw(editor, canvas: &canvas, top: PixelCanvas.height - 8)
        } else if core.functionF == nil && core.functionG == nil {
            canvas.draw("f(x)/g(x):Keine", x: 1, y: PixelCanvas.height - 8)
        } else if row < xs.count {
            canvas.drawRightAligned(cellText(row, column, core: core), right: PixelCanvas.width - 2, y: PixelCanvas.height - 8)
        }
    }
}

/// Exact-aware addition and subtraction outside an expression (table steps).
struct EvaluatorHelper {
    let context: EvaluationContext

    func add(_ a: Value, _ b: Value) -> Value? {
        combine(a, b, double: a.double + b.double, exact: a.exact.flatMap { ea in b.exact.flatMap { ea + $0 } })
    }

    func subtract(_ a: Value, _ b: Value) -> Value? {
        combine(a, b, double: a.double - b.double, exact: a.exact.flatMap { ea in b.exact.flatMap { ea - $0 } })
    }

    private func combine(_ a: Value, _ b: Value, double: Double, exact: Exact?) -> Value? {
        var result = Value(double, exact: exact, involvesDecimal: a.involvesDecimal || b.involvesDecimal)
        if let exact { result.double = exact.doubleValue }
        return result.double.isFinite ? result : nil
    }
}
