/// The Berechnung (Calculate) app. BaseNApp subclasses it.
class CalculateApp: Screen, InputTarget, SettingsObserving, VerifyIndicating {
    struct Entry {
        var input: [MathItem]
        var output: CalculationOutput
        var form: ResultForm = .standard
        var engineeringShift = 0
    }

    static let historyLimit = 30

    var editor: MathEditor
    var history: [Entry] = []
    /// History entry shown as a result; nil while editing.
    var shownIndex: Int?
    var engineeringMode = false
    var verifyEnabled = false

    /// Number base for Basis-N; nil for decimal calculations.
    var radix: Int? { nil }
    var supportsHistory: Bool { true }

    init(core: CalculatorCore) {
        editor = MathEditor(isLinear: !core.settings.inputOutput.isMathInput)
    }

    var isLinear: Bool { editor.isLinear }

    func settingsChanged(core: CalculatorCore) {
        let linear = radix != nil || !core.settings.inputOutput.isMathInput
        if linear != editor.isLinear {
            editor = MathEditor(isLinear: linear)
            history.removeAll()
            shownIndex = nil
        }
    }

    var shownEntry: Entry? {
        shownIndex.map { history[$0] }
    }

    var scrollIndicators: (up: Bool, down: Bool) {
        guard let index = shownIndex else { return (false, false) }
        return (index > 0, index < history.count - 1)
    }

    // MARK: Insertions

    func insert(_ insertion: Insertion, core: CalculatorCore) {
        if engineeringMode { engineeringMode = false }
        if let entry = shownEntry {
            var start: [MathItem] = []
            switch insertion {
            case .atoms(let atoms):
                if case .comparison? = atoms.first, case .truth = entry.output {
                    start = Self.rightSideOfLastComparison(entry.input)
                } else if atoms.first?.continuesFromAnswer == true {
                    start = [.atom(.ans)]
                }
            case .template(let kind):
                if kind == .power { start = [.atom(.ans)] }
            }
            editor.setContents(start)
            shownIndex = nil
        }
        ExpressionInput.apply(insertion, to: &editor)
    }

    private static func rightSideOfLastComparison(_ items: [MathItem]) -> [MathItem] {
        guard let index = items.lastIndex(where: { if case .atom(.comparison) = $0 { return true } else { return false } }) else { return [] }
        return Array(items[(index + 1)...])
    }

    // MARK: Keys

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        if engineeringMode {
            switch event.key {
            case .cursorLeft: adjustEngineering(by: 1)
            case .cursorRight: adjustEngineering(by: -1)
            case .ok, .allClear, .back, .execute:
                engineeringMode = false
                if let index = shownIndex { history[index].form = .standard; history[index].engineeringShift = 0 }
            default: break
            }
            return true
        }

        switch event.key {
        case .execute, .ok:
            if let entry = shownEntry, editor.root == entry.input || editor.isEmpty {
                execute(entry.input, core: core, decimal: event.shifted)
            } else {
                execute(editor.root, core: core, decimal: event.shifted)
            }
        case .allClear:
            editor.clear()
            shownIndex = nil
        case .catalog:
            core.push(MenuScreen(items: catalogItems(core: core), closeKeys: [.catalog]))
        case .tools:
            core.push(MenuScreen(items: toolsItems(core: core), closeKeys: [.tools]))
        case .variable:
            guard radix == nil else { return true }
            core.push(VariableScreen(core: core) { [weak self] in self?.valueToStore(core: core) })
        case .function:
            guard radix == nil else { return true }
            core.push(MenuScreen(items: FunctionMenus.items(core: core), closeKeys: [.function]))
        case .format:
            formatKeyPressed(core: core)
        case .cursorUp, .cursorDown:
            if shownIndex != nil || editor.isEmpty {
                browseHistory(up: event.key == .cursorUp)
            } else {
                _ = ExpressionInput.handleEditing(event, editor: &editor, radix: radix)
            }
        case .cursorLeft, .cursorRight, .delete:
            if let entry = shownEntry {
                editor.setContents(entry.input, cursorAtEnd: event.key != .cursorRight)
                shownIndex = nil
                return true
            }
            _ = ExpressionInput.handleEditing(event, editor: &editor, radix: radix)
        default:
            if let insertion = ExpressionInput.insertion(for: event, math: !editor.isLinear, radix: radix) {
                insert(insertion, core: core)
            } else {
                return handleOtherKey(event, core: core)
            }
        }
        return true
    }

    /// Hook for subclasses (Basis-N mode keys).
    func handleOtherKey(_ event: KeyEvent, core: CalculatorCore) -> Bool { true }

    func formatKeyPressed(core: CalculatorCore) {
        if let entry = shownEntry { showFormatMenu(entry, core: core) }
    }

    private func valueToStore(core: CalculatorCore) -> Value? {
        if let entry = shownEntry { return entry.output.primaryValue }
        if !editor.isEmpty, case .success(let value) = Evaluator.value(of: editor.root, context: core.evaluationContext()) {
            return value
        }
        return core.answer
    }

    private func browseHistory(up: Bool) {
        guard supportsHistory, !history.isEmpty else { return }
        if let index = shownIndex {
            shownIndex = up ? max(0, index - 1) : min(history.count - 1, index + 1)
        } else if up {
            shownIndex = history.count - 1
        }
    }

    private func adjustEngineering(by step: Int) {
        guard let index = shownIndex else { return }
        history[index].engineeringShift = max(-34, min(34, history[index].engineeringShift + step))
    }

    // MARK: Execution

    func execute(_ items: [MathItem], core: CalculatorCore, decimal: Bool) {
        guard !items.isEmpty else { return }
        let context = core.evaluationContext(verify: verifyEnabled, radix: radix)
        switch Evaluator.evaluate(items, context: context) {
        case .success(let output):
            if verifyEnabled, case .truth = output {} else if verifyEnabled {
                showError(CalculationError(kind: .syntax, location: CursorLocation(path: [], index: items.count)), items: items, core: core)
                return
            }
            applySideEffects(output, core: core)
            var entry = Entry(input: items, output: output)
            if decimal { entry.form = .decimal }
            history.append(entry)
            if history.count > Self.historyLimit { history.removeFirst() }
            shownIndex = history.count - 1
            editor.setContents(items)
        case .failure(let error):
            showError(error, items: items, core: core)
        }
    }

    private func showError(_ error: CalculationError, items: [MathItem], core: CalculatorCore) {
        editor.setContents(items)
        shownIndex = nil
        core.push(ErrorScreen(error: error) { [weak self] _, error in
            self?.editor.place(error.location)
        })
    }

    private func applySideEffects(_ output: CalculationOutput, core: CalculatorCore) {
        core.answer = output.primaryValue
        switch output {
        case .coordinates(_, let first, _, let second):
            core.variables["x"] = first
            core.variables["y"] = second
        case .remainder(let quotient, let remainder):
            core.variables["E"] = quotient
            core.variables["F"] = remainder
        default:
            break
        }
    }

    // MARK: Menus

    func catalogItems(core: CalculatorCore) -> [MenuItem] {
        var items = CatalogMenus.common(math: !editor.isLinear, includeCoordinates: !verifyEnabled)
        if verifyEnabled { items.insert(CatalogMenus.verify(), at: 0) }
        return items
    }

    func toolsItems(core: CalculatorCore) -> [MenuItem] {
        [
            .action("Rückgängig machen") { [weak self] _ in
                guard let self else { return }
                if self.shownIndex != nil { self.shownIndex = nil }
                self.editor.undo()
            },
            .action(verifyEnabled ? "Verifizieren AUS" : "Verifizieren EIN") { [weak self] _ in
                guard let self else { return }
                self.verifyEnabled.toggle()
                self.history.removeAll()
                self.shownIndex = nil
            }
        ]
    }

    private func showFormatMenu(_ entry: Entry, core: CalculatorCore) {
        guard case .value(let value) = entry.output, let index = shownIndex else { return }
        let forms = ResultFormatter.availableForms(for: value, settings: core.settings)
        let items: [MenuItem] = forms.map { form in
            .action(form.title) { [weak self] _ in
                guard let self, index < self.history.count else { return }
                self.history[index].form = form
                self.history[index].engineeringShift = 0
                self.engineeringMode = form == .engineering
            }
        }
        core.push(MenuScreen(items: items, closeKeys: [.format]))
    }

    // MARK: Rendering

    func resultItems(_ entry: Entry, core: CalculatorCore) -> [MathItem] {
        ResultFormatter.outputItems(entry.output, form: entry.form, settings: core.settings, engineeringShift: entry.engineeringShift)
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        if editor.isLinear, radix == nil {
            renderLinear(&canvas, core: core)
            return
        }
        if let entry = shownEntry {
            var inputEditor = MathEditor(isLinear: editor.isLinear, items: entry.input)
            inputEditor.moveToEnd()
            ExpressionInput.draw(inputEditor, canvas: &canvas, top: 10, showCursor: false)
            ExpressionInput.drawResult(resultItems(entry, core: core), canvas: &canvas)
            if engineeringMode { canvas.draw("◀▶", x: 1, y: PixelCanvas.height - 9) }
        } else {
            ExpressionInput.draw(editor, canvas: &canvas, top: 10)
        }
    }

    private func renderLinear(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let small = core.settings.multilineFont == .small
        let pitch = small ? 9 : 13
        let lineCount = small ? 6 : 4
        var lines: [(items: [MathItem], rightAligned: Bool, editing: Bool)] = []
        let lastShown = shownIndex ?? history.count - 1
        if lastShown >= 0 {
            for entry in history[...lastShown] {
                lines.append((entry.input, false, false))
                lines.append((resultItems(entry, core: core), true, false))
            }
        }
        if shownIndex == nil { lines.append((editor.root, false, true)) }

        let visible = lines.suffix(lineCount)
        var y = PixelCanvas.height - 1 - visible.count * pitch + (pitch - 9)
        for line in visible {
            if line.editing {
                ExpressionInput.draw(editor, canvas: &canvas, top: y)
            } else if line.rightAligned {
                ExpressionInput.drawResult(line.items, canvas: &canvas, bottom: y + 7)
            } else {
                MathLayout.draw(line.items, x: 1, baseline: y + 7, canvas: &canvas)
            }
            y += pitch
        }
        if engineeringMode { canvas.draw("◀▶", x: 1, y: PixelCanvas.height - 9) }
    }
}
