import Foundation

/// Cells A1–E45 of the Tabellenk. app (manual p. 106–114).
struct SpreadsheetData {
    static let columns = 5
    static let rows = 45
    /// Total cell memory in bytes (constants 14 bytes, formulas input bytes + 15).
    static let capacity = 1700
    static let maximumInputBytes = 49

    enum Content {
        case constant(Value)
        case formula([MathItem])
    }

    var cells: [Int: Content] = [:]
    var autoCalculate = true
    var showFormula = true
    /// Computed values of formula cells (nil entry = error).
    private(set) var results: [Int: Value?] = [:]

    static func key(_ column: Int, _ row: Int) -> Int { column * rows + row }

    func content(_ column: Int, _ row: Int) -> Content? { cells[Self.key(column, row)] }

    /// Value shown for a cell: .none = empty, .some(nil) = ERROR.
    func value(_ column: Int, _ row: Int) -> Value?? {
        switch content(column, row) {
        case nil: return .none
        case .constant(let value): return .some(value)
        case .formula: return .some(results[Self.key(column, row)] ?? nil)
        }
    }

    var usedBytes: Int {
        cells.values.reduce(0) { total, content in
            switch content {
            case .constant: return total + 14
            case .formula(let items): return total + Self.byteCount(items) + 15
            }
        }
    }

    var freeBytes: Int { Self.capacity - usedBytes }

    static func byteCount(_ items: [MathItem]) -> Int {
        items.reduce(0) { total, item in
            switch item {
            case .atom(.cell(let c, let r, let ac, let ar)):
                return total + Atom.cell(column: c, row: r, absoluteColumn: ac, absoluteRow: ar).text.count
            case .atom: return total + 1
            case .template(let template): return total + 1 + template.slots.reduce(0) { $0 + byteCount($1) }
            }
        }
    }

    // MARK: Evaluation

    /// Evaluation context with cell lookup against the current results.
    func context(base: EvaluationContext) -> EvaluationContext {
        var context = base
        let snapshot = self
        context.cell = { column, row in
            switch snapshot.value(column, row) {
            case .none: return nil
            case .some(let value?): return value
            case .some(nil): throw CalculationError(.math)
            }
        }
        return context
    }

    /// Recalculates every formula, detecting circular references.
    mutating func recalculate(base: EvaluationContext) {
        var computed: [Int: Value?] = [:]
        var visiting: Set<Int> = []
        let cells = self.cells
        var lookup: ((Int, Int) throws -> Value?)!

        func compute(_ key: Int) -> Value? {
            if let done = computed[key] { return done }
            guard case .formula(let items) = cells[key] else { return nil }
            guard !visiting.contains(key) else { return nil }
            visiting.insert(key)
            var context = base
            context.cell = lookup
            let value = try? Evaluator.value(of: items, context: context).get()
            visiting.remove(key)
            computed[key] = value
            return value
        }

        lookup = { column, row in
            let key = Self.key(column, row)
            switch cells[key] {
            case nil: return nil
            case .constant(let value): return value
            case .formula:
                guard let value = compute(key) else { throw CalculationError(.math) }
                return value
            }
        }

        for (key, content) in cells {
            if case .formula = content { _ = compute(key) }
        }
        results = computed
    }

    /// Calculates one formula cell against the current results (used when Autom. Berechn. is off).
    mutating func calculate(_ column: Int, _ row: Int, base: EvaluationContext) {
        guard case .formula(let items) = content(column, row) else { return }
        results[Self.key(column, row)] = try? Evaluator.value(of: items, context: context(base: base)).get()
    }

    mutating func set(_ content: Content?, _ column: Int, _ row: Int, base: EvaluationContext) {
        let key = Self.key(column, row)
        cells[key] = content
        if content == nil { results[key] = nil }
        if autoCalculate { recalculate(base: base) } else { calculate(column, row, base: base) }
    }

    // MARK: References

    /// Turns "A1", "$A$1" … (variable A–E, digits, $ marks) into `.cell` atoms.
    static func resolveCells(_ items: [MathItem]) -> [MathItem] {
        var result: [MathItem] = []
        var index = 0
        func atom(_ i: Int) -> Atom? {
            guard i < items.count, case .atom(let a) = items[i] else { return nil }
            return a
        }
        while index < items.count {
            if case .template(var template) = items[index] {
                template.slots = template.slots.map(resolveCells)
                result.append(.template(template))
                index += 1
                continue
            }
            var i = index
            var absoluteColumn = false, absoluteRow = false
            if atom(i) == .dollar { absoluteColumn = true; i += 1 }
            if case .variable(let letter)? = atom(i), let ascii = letter.asciiValue, (65...69).contains(ascii) {
                i += 1
                if atom(i) == .dollar { absoluteRow = true; i += 1 }
                var number = 0, digits = 0
                while case .digit(let d)? = atom(i), d < 10, digits < 2 { number = number * 10 + d; digits += 1; i += 1 }
                if digits > 0, (1...rows).contains(number), !({ if case .digit? = atom(i) { return true }; return false }()) {
                    result.append(.atom(.cell(column: Int(ascii) - 65, row: number - 1, absoluteColumn: absoluteColumn, absoluteRow: absoluteRow)))
                    index = i
                    continue
                }
            }
            result.append(items[index])
            index += 1
        }
        return result
    }

    /// Shifts relative references; nil if a reference leaves the sheet.
    static func shift(_ items: [MathItem], columns dc: Int, rows dr: Int) -> [MathItem]? {
        var result: [MathItem] = []
        for item in items {
            switch item {
            case .atom(.cell(let c, let r, let ac, let ar)):
                let column = ac ? c : c + dc
                let row = ar ? r : r + dr
                guard (0..<Self.columns).contains(column), (0..<Self.rows).contains(row) else { return nil }
                result.append(.atom(.cell(column: column, row: row, absoluteColumn: ac, absoluteRow: ar)))
            case .template(var template):
                var slots: [[MathItem]] = []
                for slot in template.slots {
                    guard let shifted = shift(slot, columns: dc, rows: dr) else { return nil }
                    slots.append(shifted)
                }
                template.slots = slots
                result.append(.template(template))
            default:
                result.append(item)
            }
        }
        return result
    }

    /// Atoms that re-enter a number shown as text ("-1,5ᴇ12").
    static func atoms(forNumber text: String) -> [MathItem] {
        var atoms: [Atom] = []
        var inExponent = false
        for character in text {
            switch character {
            case "0"..."9": atoms.append(.digit(Int(String(character))!))
            case ",": atoms.append(.decimalPoint)
            case "-": atoms.append(.negative)
            case "ᴇ": atoms += [.multiply, .digit(1), .digit(0), .power]; inExponent = true
            default: break
            }
        }
        if inExponent { atoms.append(.closeParenthesis) }
        return atoms.map { .atom($0) }
    }
}

final class SpreadsheetApp: Screen, InputTarget {
    private var row = 0
    private var column = 0
    private var topRow = 0
    private var leftColumn = 0
    private var editor: MathEditor?
    /// Paste standby: copied content and its source; `cut` moves instead of copying.
    private var clipboard: (content: SpreadsheetData.Content, column: Int, row: Int, cut: Bool)?
    /// Zellen-Auswahl: a second cursor that picks a reference for the editor.
    private var picking: (column: Int, row: Int)?

    private static let visibleColumns = 3
    private static let visibleRows = 4

    init(core: CalculatorCore) {}

    // MARK: Input

    func insert(_ insertion: Insertion, core: CalculatorCore) {
        if editor == nil { editor = MathEditor(isLinear: true) }
        var candidate = editor!
        ExpressionInput.apply(insertion, to: &candidate)
        if SpreadsheetData.byteCount(candidate.root) <= SpreadsheetData.maximumInputBytes { editor = candidate }
    }

    func beginPicking() {
        if editor == nil { editor = MathEditor(isLinear: true) }
        picking = (column, row)
    }

    private func catalog(core: CalculatorCore) -> [MenuItem] {
        [Self.sheetCatalog(app: self)] + CatalogMenus.common(math: false)
    }

    static func sheetCatalog(app: SpreadsheetApp?) -> MenuItem {
        .submenu("Tabellenk.") {
            var items: [MenuItem] = [
                .insert("Min(", [.function(.sheetMin)]),
                .insert("Max(", [.function(.sheetMax)]),
                .insert("Mean(", [.function(.sheetMean)]),
                .insert("Sum(", [.function(.sheetSum)]),
                .insert(":", [.colon]),
                .insert("$", [.dollar])
            ]
            if let app { items.append(.action("Zellen-Auswahl") { [weak app] _ in app?.beginPicking() }) }
            return items
        }
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        if let pick = picking {
            var (c, r) = pick
            switch event.key {
            case .cursorUp: r = max(0, r - 1)
            case .cursorDown: r = min(SpreadsheetData.rows - 1, r + 1)
            case .cursorLeft: c = max(0, c - 1)
            case .cursorRight: c = min(SpreadsheetData.columns - 1, c + 1)
            case .ok, .execute:
                picking = nil
                insert(.atoms([.cell(column: c, row: r, absoluteColumn: false, absoluteRow: false)]), core: core)
                return true
            case .allClear, .back:
                picking = nil
                return true
            default: break
            }
            picking = (c, r)
            scroll(toColumn: c, row: r)
            return true
        }

        if var current = editor {
            switch event.key {
            case .execute:
                commit(current, core: core)
            case .allClear:
                editor = nil
            case .catalog:
                core.push(MenuScreen(items: catalog(core: core), closeKeys: [.catalog]))
            default:
                if let insertion = ExpressionInput.insertion(for: event, math: false), !isEditingKey(event) {
                    insert(insertion, core: core)
                } else {
                    _ = ExpressionInput.handleEditing(event, editor: &current)
                    editor = current
                }
            }
            return true
        }

        switch event.key {
        case .cursorUp: row = max(0, row - 1)
        case .cursorDown: row = min(SpreadsheetData.rows - 1, row + 1)
        case .cursorLeft: column = max(0, column - 1)
        case .cursorRight: column = min(SpreadsheetData.columns - 1, column + 1)
        case .ok:
            if clipboard != nil { paste(core: core) } else { editExisting(core: core) }
        case .execute:
            if clipboard != nil { paste(core: core) }
        case .allClear, .back:
            clipboard = nil
        case .delete:
            core.spreadsheet.set(nil, column, row, base: core.evaluationContext())
        case .tools:
            core.push(MenuScreen(items: toolsItems(core: core), closeKeys: [.tools]))
        case .catalog:
            core.push(MenuScreen(items: catalog(core: core), closeKeys: [.catalog]))
        case .function:
            core.push(MenuScreen(items: FunctionMenus.items(core: core), closeKeys: [.function]))
        case .variable:
            let shown = core.spreadsheet.value(column, row)
            let value: Value? = shown.flatMap { $0 }
            core.push(VariableScreen(core: core) { value })
        default:
            if let insertion = ExpressionInput.insertion(for: event, math: false) {
                clipboard = nil
                insert(insertion, core: core)
            }
        }
        scroll(toColumn: column, row: row)
        return true
    }

    private func isEditingKey(_ event: KeyEvent) -> Bool {
        switch event.key {
        case .cursorLeft, .cursorRight, .cursorUp, .cursorDown, .delete: return true
        default: return false
        }
    }

    private func scroll(toColumn c: Int, row r: Int) {
        if r < topRow { topRow = r }
        if r >= topRow + Self.visibleRows { topRow = r - Self.visibleRows + 1 }
        if c < leftColumn { leftColumn = c }
        if c >= leftColumn + Self.visibleColumns { leftColumn = c - Self.visibleColumns + 1 }
    }

    func editExisting(core: CalculatorCore) {
        var editor = MathEditor(isLinear: true)
        switch core.spreadsheet.content(column, row) {
        case .formula(let items): editor.setContents([.atom(.comparison(.equal))] + items)
        case .constant(let value): editor.setContents(SpreadsheetData.atoms(forNumber: compactText(value, core: core, maxCharacters: 16)))
        case nil: break
        }
        self.editor = editor
    }

    private func commit(_ current: MathEditor, core: CalculatorCore) {
        guard !current.isEmpty else { editor = nil; return }
        var items = SpreadsheetData.resolveCells(current.root)
        let base = core.evaluationContext()
        let content: SpreadsheetData.Content
        if case .atom(.comparison(.equal)) = items.first {
            items.removeFirst()
            guard !items.isEmpty else { core.push(ErrorScreen(error: CalculationError(.syntax)) { _, _ in }); return }
            content = .formula(items)
        } else {
            switch Evaluator.value(of: items, context: core.spreadsheet.context(base: base)) {
            case .success(let value): content = .constant(Self.limitedDigits(value))
            case .failure(let error):
                core.push(ErrorScreen(error: error) { [weak self] _, error in self?.editor?.place(error.location) })
                return
            }
        }
        guard fits(content, at: column, row, core: core) else { return }
        core.spreadsheet.set(content, column, row, base: base)
        editor = nil
        if row + 1 < SpreadsheetData.rows { row += 1 }
        scroll(toColumn: column, row: row)
    }

    /// Constants keep at most 10 significant digits.
    static func limitedDigits(_ value: Value) -> Value {
        if value.exact != nil { return value }
        let rounded = Double(String(format: "%.9e", value.double)) ?? value.double
        return rounded == value.double ? value : Value(rounded)
    }

    private func fits(_ content: SpreadsheetData.Content, at column: Int, _ row: Int, core: CalculatorCore) -> Bool {
        var trial = core.spreadsheet
        trial.cells[SpreadsheetData.key(column, row)] = content
        guard trial.usedBytes <= SpreadsheetData.capacity else {
            core.push(MessageScreen(lines: ["Speicher voll"]) { $0.pop() })
            return false
        }
        return true
    }

    private func paste(core: CalculatorCore) {
        guard let clip = clipboard else { return }
        var content = clip.content
        if !clip.cut, case .formula(let items) = content {
            guard let shifted = SpreadsheetData.shift(items, columns: column - clip.column, rows: row - clip.row) else {
                core.push(ErrorScreen(error: CalculationError(.argument)) { _, _ in })
                return
            }
            content = .formula(shifted)
        }
        guard fits(content, at: column, row, core: core) else { return }
        let base = core.evaluationContext()
        if clip.cut, (clip.column, clip.row) != (column, row) {
            core.spreadsheet.cells[SpreadsheetData.key(clip.column, clip.row)] = nil
        }
        core.spreadsheet.set(content, column, row, base: base)
        if clip.cut { clipboard = nil }
    }

    private func toolsItems(core: CalculatorCore) -> [MenuItem] {
        [
            .action("Ausschn.& Einf.") { [weak self] core in
                guard let self, let content = core.spreadsheet.content(self.column, self.row) else { return }
                self.clipboard = (content, self.column, self.row, true)
            },
            .action("Kopieren&Einfügen") { [weak self] core in
                guard let self, let content = core.spreadsheet.content(self.column, self.row) else { return }
                self.clipboard = (content, self.column, self.row, false)
            },
            .action("Zelle bearbeiten") { [weak self] core in self?.editExisting(core: core) },
            .stay("Mit Formel füllen") { [weak self] core in
                core.closeMenus()
                if let self { core.push(SpreadsheetFillScreen(formula: true, column: self.column, row: self.row)) }
            },
            .stay("Mit Wert füllen") { [weak self] core in
                core.closeMenus()
                if let self { core.push(SpreadsheetFillScreen(formula: false, column: self.column, row: self.row)) }
            },
            .action("Alles löschen") { core in
                let settings = (core.spreadsheet.autoCalculate, core.spreadsheet.showFormula)
                core.spreadsheet = SpreadsheetData()
                (core.spreadsheet.autoCalculate, core.spreadsheet.showFormula) = settings
            },
            .action("Neu berechnen") { core in core.spreadsheet.recalculate(base: core.evaluationContext()) },
            .stay("verfüg. Speicher") { core in
                core.closeMenus()
                core.push(MessageScreen(lines: ["Verfügbarer Speicher:", "\(core.spreadsheet.freeBytes) Bytes"]) { $0.pop() })
            },
            .submenu("Autom. Berechn.") {
                [true, false].map { on in
                    .option(on ? "Ein" : "Aus", selected: { $0.spreadsheet.autoCalculate == on }, apply: { core in
                        core.spreadsheet.autoCalculate = on
                        if on { core.spreadsheet.recalculate(base: core.evaluationContext()) }
                    })
                }
            },
            .submenu("Zelle anzeigen") {
                [true, false].map { formula in
                    .option(formula ? "Formel" : "Wert", selected: { $0.spreadsheet.showFormula == formula }, apply: { core in
                        core.spreadsheet.showFormula = formula
                    })
                }
            }
        ]
    }

    // MARK: Drawing

    private func cellText(_ c: Int, _ r: Int, core: CalculatorCore, maxCharacters: Int) -> String {
        switch core.spreadsheet.value(c, r) {
        case .none: return ""
        case .some(nil): return "ERROR"
        case .some(let value?): return compactText(value, core: core, maxCharacters: maxCharacters)
        }
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let headers = (0..<SpreadsheetData.columns).map { String(Character(UnicodeScalar(65 + $0)!)) }
        let grid = GridLayout(headers: headers, columnWidths: Array(repeating: 59, count: SpreadsheetData.columns),
                              firstColumn: leftColumn, topRow: topRow, visibleRows: Self.visibleRows)
        let selected = picking ?? (column, row)
        grid.draw(&canvas, rowCount: SpreadsheetData.rows, selectedRow: selected.row, selectedColumn: selected.column) { r, c in
            self.cellText(c, r, core: core, maxCharacters: 9)
        }
        if let clip = clipboard, (clip.column - leftColumn) < Self.visibleColumns, clip.column >= leftColumn,
           clip.row >= topRow, clip.row < topRow + Self.visibleRows {
            canvas.strokeRect(x: 13 + (clip.column - leftColumn) * 59, y: 17 + (clip.row - topRow) * 9, width: 58, height: 9, dotted: true)
        }

        canvas.horizontalLine(x: 0, y: PixelCanvas.height - 10, length: PixelCanvas.width)
        if let editor {
            ExpressionInput.draw(editor, canvas: &canvas, top: PixelCanvas.height - 8)
            return
        }
        switch core.spreadsheet.content(column, row) {
        case .formula(let items) where core.spreadsheet.showFormula:
            let text = "=" + items.map { item -> String in
                if case .atom(let atom) = item { return atom.text }
                return ""
            }.joined()
            canvas.drawRightAligned(String(text.suffix(31)), right: PixelCanvas.width - 2, y: PixelCanvas.height - 8)
        default:
            canvas.drawRightAligned(cellText(column, row, core: core, maxCharacters: 20), right: PixelCanvas.width - 2, y: PixelCanvas.height - 8)
        }
    }
}

/// Mit Formel füllen / Mit Wert füllen: one expression filled into a range.
final class SpreadsheetFillScreen: Screen, InputTarget {
    let formula: Bool
    private var content = MathEditor(isLinear: true)
    private var range = MathEditor(isLinear: true)
    private var selection = 0

    init(formula: Bool, column: Int, row: Int) {
        self.formula = formula
        let cell = MathItem.atom(.cell(column: column, row: row, absoluteColumn: false, absoluteRow: false))
        range.setContents([cell, .atom(.colon), cell])
    }

    func insert(_ insertion: Insertion, core: CalculatorCore) {
        if selection == 0 { ExpressionInput.apply(insertion, to: &content) }
        if selection == 1 { ExpressionInput.apply(insertion, to: &range) }
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .cursorUp: selection = (selection + 2) % 3
        case .cursorDown, .execute: selection = (selection + 1) % 3
        case .ok:
            if selection == 2 { confirm(core: core) } else { selection += 1 }
        case .back, .allClear:
            core.pop(self)
        case .catalog:
            core.push(MenuScreen(items: [SpreadsheetApp.sheetCatalog(app: nil)] + CatalogMenus.common(math: false), closeKeys: [.catalog]))
        default:
            guard selection < 2 else { break }
            if let insertion = ExpressionInput.insertion(for: event, math: false),
               ![.cursorLeft, .cursorRight, .delete].contains(event.key) {
                insert(insertion, core: core)
            } else if selection == 0 {
                _ = ExpressionInput.handleEditing(event, editor: &content)
            } else {
                _ = ExpressionInput.handleEditing(event, editor: &range)
            }
        }
        return true
    }

    private func confirm(core: CalculatorCore) {
        var items = SpreadsheetData.resolveCells(content.root)
        if case .atom(.comparison(.equal)) = items.first { items.removeFirst() }
        let rangeItems = SpreadsheetData.resolveCells(range.root)
        guard !items.isEmpty, rangeItems.count == 3,
              case .atom(.cell(let c1, let r1, _, _)) = rangeItems[0], case .atom(.colon) = rangeItems[1],
              case .atom(.cell(let c2, let r2, _, _)) = rangeItems[2] else {
            core.push(ErrorScreen(error: CalculationError(.syntax)) { _, _ in })
            return
        }
        let base = core.evaluationContext()
        var sheet = core.spreadsheet
        let top = min(r1, r2), left = min(c1, c2)
        for c in left...max(c1, c2) {
            for r in top...max(r1, r2) {
                guard let shifted = SpreadsheetData.shift(items, columns: c - left, rows: r - top) else {
                    core.push(ErrorScreen(error: CalculationError(.argument)) { _, _ in })
                    return
                }
                if formula {
                    sheet.set(.formula(shifted), c, r, base: base)
                } else {
                    switch Evaluator.value(of: shifted, context: sheet.context(base: base)) {
                    case .success(let value): sheet.set(.constant(SpreadsheetApp.limitedDigits(value)), c, r, base: base)
                    case .failure(let error):
                        core.push(ErrorScreen(error: error) { _, _ in })
                        return
                    }
                }
            }
        }
        guard sheet.usedBytes <= SpreadsheetData.capacity else {
            core.push(MessageScreen(lines: ["Speicher voll"]) { $0.pop() })
            return
        }
        core.spreadsheet = sheet
        core.pop(self)
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        canvas.draw(formula ? "Mit Formel füllen" : "Mit Wert füllen", x: 1, y: 9)
        let labels = [formula ? "Formel=" : "Wert:", "Zellen:"]
        for (index, editor) in [content, range].enumerated() {
            let y = 19 + index * 11
            canvas.draw(labels[index], x: 2, y: y)
            let labelWidth = PixelCanvas.textWidth(labels[index]) + 3
            ExpressionInput.draw(editor, canvas: &canvas, x: labelWidth, top: y, width: PixelCanvas.width - labelWidth - 2)
            if index == selection { canvas.strokeRect(x: 0, y: y - 2, width: PixelCanvas.width, height: 11) }
        }
        canvas.draw("○Bestätigen", x: 2, y: 43)
        if selection == 2 { canvas.invertRect(x: 0, y: 42, width: PixelCanvas.width - 4, height: 9) }
    }
}
