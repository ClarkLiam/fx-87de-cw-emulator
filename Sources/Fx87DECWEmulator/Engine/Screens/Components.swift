import Foundation

/// Formats a value for compact display in lists and tables (decimal, Norm 1 style, up to `maxCharacters`).
func compactText(_ value: Value?, core: CalculatorCore, maxCharacters: Int = 10) -> String {
    guard let value else { return "" }
    var settings = core.settings
    settings.decimalPrefixes = false
    settings.digitSeparator = false
    var digits = 10
    while digits >= 1 {
        let decimal = ResultFormatter.decimal(Double(String(format: "%.\(digits - 1)e", value.double)) ?? value.double, settings: settings)
        let text = decimal.mantissa + (decimal.exponent.map { "ᴇ\($0)" } ?? "")
        if text.count <= maxCharacters { return text }
        digits -= 1
    }
    return "…"
}

/// Rows of "label:value" plus action rows (Ausführen / Bestätigen). Used by many apps.
class ParameterScreen: Screen, InputTarget {
    enum Row {
        case value(label: String, get: () -> Value?, set: (Value) -> Void)
        case choice(label: String, options: [String], get: () -> Int, set: (Int) -> Void)
        case action(title: String, perform: (CalculatorCore) -> Void)
        case text(label: String, get: () -> String, select: (CalculatorCore) -> Void)
    }

    var title: String?
    var rows: [Row]
    var selection = 0
    private var top = 0
    var editor: MathEditor?
    var onBack: ((CalculatorCore) -> Void)?
    var onDelete: ((Int, CalculatorCore) -> Void)?
    var catalogItems: ((CalculatorCore) -> [MenuItem])?

    init(title: String? = nil, rows: [Row], onBack: ((CalculatorCore) -> Void)? = nil) {
        self.title = title
        self.rows = rows
        self.onBack = onBack
    }

    private var firstRowY: Int { title == nil ? 9 : 18 }
    private var visibleRows: Int { (PixelCanvas.height - firstRowY - (editor == nil ? 0 : 10)) / 9 }

    func insert(_ insertion: Insertion, core: CalculatorCore) {
        if editor == nil { startEditing(core: core) }
        if editor != nil { ExpressionInput.apply(insertion, to: &editor!) }
    }

    private func startEditing(core: CalculatorCore) {
        guard case .value = rows[selection] else { return }
        editor = MathEditor(isLinear: !core.settings.inputOutput.isMathInput)
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        if var current = editor {
            switch event.key {
            case .execute, .ok:
                guard case .value(_, _, let set) = rows[selection] else { editor = nil; return true }
                if current.isEmpty { editor = nil; move(1); return true }
                switch Evaluator.value(of: current.root, context: core.evaluationContext()) {
                case .success(let value):
                    set(value)
                    editor = nil
                    move(1)
                case .failure(let error):
                    core.push(ErrorScreen(error: error) { [weak self] _, error in self?.editor?.place(error.location) })
                }
            case .allClear:
                editor = nil
            case .catalog:
                if let items = catalogItems?(core) ?? Optional(CatalogMenus.common(math: !current.isLinear)) {
                    core.push(MenuScreen(items: items, closeKeys: [.catalog]))
                }
            default:
                _ = ExpressionInput.handleEditing(event, editor: &current)
                editor = current
            }
            return true
        }

        switch event.key {
        case .cursorUp: move(-1)
        case .cursorDown: move(1)
        case .back:
            if let onBack { onBack(core) } else { core.pop(self) }
        case .allClear:
            break
        case .delete:
            onDelete?(selection, core)
        case .ok, .execute:
            activate(core: core)
        default:
            if case .value = rows[selection], let insertion = ExpressionInput.insertion(for: event, math: core.settings.inputOutput.isMathInput) {
                insert(insertion, core: core)
            }
        }
        return true
    }

    private func move(_ step: Int) {
        selection = (selection + step + rows.count) % rows.count
        if selection < top { top = selection }
        if selection >= top + visibleRows { top = selection - visibleRows + 1 }
    }

    func activate(core: CalculatorCore) {
        switch rows[selection] {
        case .value:
            startEditing(core: core)
        case .choice(_, let options, let get, let set):
            let menu = MenuScreen(items: options.enumerated().map { index, option in
                .option(option, selected: { _ in get() == index }, apply: { core in
                    set(index)
                })
            })
            menu.levels[0].selection = get()
            // Selecting an option closes the one-level menu.
            menu.levels[0].items = options.enumerated().map { index, option in
                .action(option) { _ in set(index) }
            }
            core.push(menu)
        case .action(_, let perform):
            perform(core)
        case .text(_, _, let select):
            select(core)
        }
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        if let title { canvas.draw(title, x: 1, y: 9) }
        let end = min(rows.count, top + visibleRows)
        for index in top..<end {
            let y = firstRowY + (index - top) * 9
            let text: String
            switch rows[index] {
            case .value(let label, let get, _):
                text = "\(label):" + (editor != nil && index == selection ? "" : compactText(get(), core: core, maxCharacters: 24))
            case .choice(let label, let options, let get, _):
                text = "\(label):\(options[get()])"
            case .action(let title, _):
                text = "○" + title
            case .text(let label, let get, _):
                text = "\(label)\(get())"
            }
            canvas.draw(text, x: 2, y: y + 1)
            if index == selection { canvas.invertRect(x: 0, y: y, width: PixelCanvas.width - 4, height: 9) }
        }
        if let editor {
            canvas.horizontalLine(x: 0, y: PixelCanvas.height - 11, length: PixelCanvas.width)
            ExpressionInput.draw(editor, canvas: &canvas, top: PixelCanvas.height - 9)
        }
    }
}

/// Scrollable list of result lines ("x̄=3,5" …). AC/BACK/OK close it.
final class ResultListScreen: Screen {
    let title: String?
    let lines: [(label: String, value: Value?)]
    private var selection = 0
    private var top = 0
    var onClose: ((CalculatorCore) -> Void)?

    init(title: String? = nil, lines: [(label: String, value: Value?)]) {
        self.title = title
        self.lines = lines
    }

    private var firstRowY: Int { title == nil ? 9 : 18 }
    private var visibleRows: Int { (PixelCanvas.height - firstRowY) / 9 }

    var scrollIndicators: (up: Bool, down: Bool) { (top > 0, top + visibleRows < lines.count) }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .cursorUp: selection = max(0, selection - 1)
        case .cursorDown: selection = min(lines.count - 1, selection + 1)
        case .ok, .execute, .allClear, .back:
            core.pop(self)
            onClose?(core)
            return true
        case .variable:
            let value = lines[selection].value
            core.push(VariableScreen(core: core) { value })
            return true
        default: break
        }
        if selection < top { top = selection }
        if selection >= top + visibleRows { top = selection - visibleRows + 1 }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        if let title { canvas.draw(title, x: 1, y: 9) }
        let end = min(lines.count, top + visibleRows)
        for index in top..<end {
            let y = firstRowY + (index - top) * 9
            let line = lines[index]
            canvas.draw(line.label + "=", x: 2, y: y + 1)
            let text = line.value == nil ? "ERROR" : compactText(line.value, core: core, maxCharacters: 16)
            canvas.drawRightAligned(text, right: PixelCanvas.width - 5, y: y + 1)
            if index == selection { canvas.invertRect(x: 0, y: y, width: PixelCanvas.width - 4, height: 9) }
        }
    }
}

/// Draws a data grid with a header row, optional row numbers and a highlighted cell.
struct GridLayout {
    var headers: [String]
    var columnWidths: [Int]
    var rowNumberWidth = 13
    var firstColumn = 0
    var topRow = 0
    var visibleRows = 4
    var headerY = 8
    var rowHeight = 9

    func draw(_ canvas: inout PixelCanvas, rowCount: Int, selectedRow: Int?, selectedColumn: Int?,
              cell: (Int, Int) -> String, rowLabel: ((Int) -> String)? = nil) {
        var x = rowNumberWidth
        let lastY = headerY + rowHeight * (visibleRows + 1)
        canvas.horizontalLine(x: 0, y: headerY + rowHeight - 1, length: PixelCanvas.width)
        for column in firstColumn..<headers.count {
            let width = columnWidths[column]
            guard x + width <= PixelCanvas.width + 2 else { break }
            let header = headers[column]
            canvas.draw(header, x: x + (width - PixelCanvas.textWidth(header)) / 2, y: headerY)
            canvas.verticalLine(x: x - 1, y: headerY, length: lastY - headerY)
            for visible in 0..<visibleRows {
                let row = topRow + visible
                guard row < rowCount else { break }
                let y = headerY + rowHeight * (visible + 1)
                let text = cell(row, column)
                let clipped = String(text.prefix(max(1, (width - 1) / 6)))
                canvas.drawRightAligned(clipped, right: x + width - 2, y: y + 1)
                if row == selectedRow, column == selectedColumn {
                    canvas.invertRect(x: x, y: y, width: width - 1, height: rowHeight)
                }
            }
            x += width
        }
        for visible in 0..<visibleRows {
            let row = topRow + visible
            guard row < rowCount else { break }
            let y = headerY + rowHeight * (visible + 1)
            let label = rowLabel?(row) ?? String(row + 1)
            canvas.draw(label, x: 1, y: y + 2, font: .mini)
        }
    }
}
