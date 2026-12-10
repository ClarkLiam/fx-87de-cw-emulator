/// One entry of a menu.
struct MenuItem {
    enum Kind {
        /// Opens a lower menu level (shown with ▶).
        case submenu(() -> [MenuItem])
        /// Closes the menu and runs the action.
        case action((CalculatorCore) -> Void)
        /// Runs the action and keeps the menu open (e.g. pushes another screen above it).
        case stay((CalculatorCore) -> Void)
        /// Radio-button option: selecting it applies and returns to the previous level.
        case option(isSelected: (CalculatorCore) -> Bool, apply: (CalculatorCore) -> Void)
    }

    let title: String
    let kind: Kind

    static func submenu(_ title: String, _ items: @escaping () -> [MenuItem]) -> MenuItem {
        MenuItem(title: title, kind: .submenu(items))
    }

    static func action(_ title: String, _ action: @escaping (CalculatorCore) -> Void) -> MenuItem {
        MenuItem(title: title, kind: .action(action))
    }

    static func stay(_ title: String, _ action: @escaping (CalculatorCore) -> Void) -> MenuItem {
        MenuItem(title: title, kind: .stay(action))
    }

    static func option(_ title: String, selected: @escaping (CalculatorCore) -> Bool, apply: @escaping (CalculatorCore) -> Void) -> MenuItem {
        MenuItem(title: title, kind: .option(isSelected: selected, apply: apply))
    }

    /// Inserts atoms into the screen below the menu.
    static func insert(_ title: String, _ atoms: [Atom]) -> MenuItem {
        .action(title) { core in core.inputTarget?.insert(.atoms(atoms), core: core) }
    }

    static func insertTemplate(_ title: String, _ kind: TemplateKind) -> MenuItem {
        .action(title) { core in core.inputTarget?.insert(.template(kind), core: core) }
    }
}

/// Generic hierarchical menu: ▲▼ to move, OK/EXE/▶ to select, ◀/BACK to go up, AC to close.
class MenuScreen: Screen {
    struct Level {
        var items: [MenuItem]
        var selection = 0
        var top = 0
        var header: [String] = []
    }

    static let rowHeight = 9
    static let firstRowY = 8

    var levels: [Level]
    /// Keys (besides AC) that close the menu, e.g. the key that opened it.
    var closeKeys: Set<CalculatorKeyID>
    var closesWithAC = true
    var onClose: ((CalculatorCore) -> Void)?

    init(items: [MenuItem], header: [String] = [], closeKeys: Set<CalculatorKeyID> = []) {
        levels = [Level(items: items, header: header)]
        self.closeKeys = closeKeys
    }

    var visibleRows: Int { (PixelCanvas.height - Self.firstRowY) / Self.rowHeight - levels[levels.count - 1].header.count }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        var level = levels[levels.count - 1]
        let count = level.items.count

        if closeKeys.contains(event.key) || (event.key == .allClear && closesWithAC) {
            close(core)
            return true
        }

        switch event.key {
        case .cursorUp:
            guard count > 0 else { return true }
            level.selection = (level.selection - 1 + count) % count
        case .cursorDown:
            guard count > 0 else { return true }
            level.selection = (level.selection + 1) % count
        case .pageUp:
            level.selection = max(0, level.selection - visibleRows)
        case .pageDown:
            level.selection = min(max(count - 1, 0), level.selection + visibleRows)
        case .cursorLeft, .back:
            if levels.count > 1 {
                levels.removeLast()
            } else {
                close(core)
            }
            return true
        case .ok, .execute, .cursorRight:
            guard count > 0 else { return true }
            let item = level.items[level.selection]
            if event.key == .cursorRight, case .submenu = item.kind {} else if event.key == .cursorRight { return true }
            select(item, core: core)
            return true
        default:
            if case .digit(let digit) = event.key, !event.shifted, digit >= 1, digit <= count {
                level.selection = digit - 1
                levels[levels.count - 1] = level
                select(level.items[digit - 1], core: core)
                return true
            }
            return true
        }
        scrollIntoView(&level)
        levels[levels.count - 1] = level
        return true
    }

    private func scrollIntoView(_ level: inout Level) {
        let rows = max(visibleRows, 1)
        if level.selection < level.top { level.top = level.selection }
        if level.selection >= level.top + rows { level.top = level.selection - rows + 1 }
    }

    func select(_ item: MenuItem, core: CalculatorCore) {
        switch item.kind {
        case .submenu(let make):
            levels.append(Level(items: make()))
        case .action(let action):
            close(core)
            action(core)
        case .stay(let action):
            action(core)
        case .option(_, let apply):
            apply(core)
            if levels.count > 1 { levels.removeLast() }
        }
    }

    func close(_ core: CalculatorCore) {
        core.pop(self)
        onClose?(core)
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let level = levels[levels.count - 1]
        var y = Self.firstRowY
        for line in level.header {
            canvas.draw(line, x: 2, y: y + 1)
            y += Self.rowHeight
        }
        let rows = visibleRows
        let hasRadio = level.items.contains { if case .option = $0.kind { return true } else { return false } }
        let end = min(level.items.count, level.top + rows)
        if level.top < end {
            for index in level.top..<end {
                let item = level.items[index]
                let rowY = y + (index - level.top) * Self.rowHeight
                var x = 2
                if hasRadio {
                    var selected = false
                    if case .option(let isSelected, _) = item.kind { selected = isSelected(core) }
                    canvas.draw(selected ? "●" : "○", x: x, y: rowY + 1)
                    x += 8
                }
                canvas.draw(item.title, x: x, y: rowY + 1)
                if case .submenu = item.kind {
                    canvas.draw("‣", x: PixelCanvas.width - 10, y: rowY + 1)
                }
                if index == level.selection {
                    canvas.invertRect(x: 0, y: rowY, width: PixelCanvas.width - 4, height: Self.rowHeight)
                }
            }
        }
        drawScrollBar(&canvas, total: level.items.count, visible: rows, top: level.top, y: y)
    }

    func drawScrollBar(_ canvas: inout PixelCanvas, total: Int, visible: Int, top: Int, y: Int) {
        guard total > visible, visible > 0 else { return }
        let trackHeight = PixelCanvas.height - y
        let thumb = max(3, trackHeight * visible / total)
        let offset = (trackHeight - thumb) * top / max(total - visible, 1)
        canvas.verticalLine(x: PixelCanvas.width - 2, y: y, length: trackHeight)
        canvas.fillRect(x: PixelCanvas.width - 3, y: y + offset, width: 3, height: thumb)
    }
}

/// A message with an optional highlighted button; any of the dismiss keys runs `onDismiss`.
final class MessageScreen: Screen {
    let lines: [String]
    let button: String?
    let dismissKeys: Set<CalculatorKeyID>
    let onDismiss: (CalculatorCore) -> Void

    init(lines: [String], button: String? = "OK", dismissKeys: Set<CalculatorKeyID> = [.ok, .execute, .allClear, .back],
         onDismiss: @escaping (CalculatorCore) -> Void = { $0.pop() }) {
        self.lines = lines
        self.button = button
        self.dismissKeys = dismissKeys
        self.onDismiss = onDismiss
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        if dismissKeys.contains(event.key) { onDismiss(core) }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let top = 12
        let height = PixelCanvas.height - top - 2
        canvas.fillRect(x: 6, y: top, width: PixelCanvas.width - 12, height: height, on: false)
        canvas.strokeRect(x: 6, y: top, width: PixelCanvas.width - 12, height: height)
        var y = top + 5
        for line in lines {
            canvas.drawCentered(line, y: y)
            y += 10
        }
        if let button {
            let width = PixelCanvas.textWidth(button)
            let x = (PixelCanvas.width - width) / 2
            canvas.fillRect(x: x - 3, y: top + height - 14, width: width + 6, height: 11)
            canvas.draw(button, x: x, y: top + height - 12, inverted: true)
        }
    }
}

/// Error dialog: OK, AC, ◀ or ▶ return to the calculation with the cursor at the error.
final class ErrorScreen: Screen {
    let error: CalculationError
    let onReturn: (CalculatorCore, CalculationError) -> Void

    init(error: CalculationError, onReturn: @escaping (CalculatorCore, CalculationError) -> Void) {
        self.error = error
        self.onReturn = onReturn
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .ok, .execute, .allClear, .cursorLeft, .cursorRight, .back:
            core.pop(self)
            onReturn(core, error)
        default:
            break
        }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        canvas.fillRect(x: 0, y: 8, width: PixelCanvas.width, height: PixelCanvas.height - 8, on: false)
        canvas.strokeRect(x: 10, y: 11, width: PixelCanvas.width - 20, height: 50)
        canvas.drawCentered(error.kind.title, y: 19)
        let option = "Zurück"
        let width = PixelCanvas.textWidth(option)
        let x = (PixelCanvas.width - width) / 2
        canvas.fillRect(x: x - 3, y: 37, width: width + 6, height: 11)
        canvas.draw(option, x: x, y: 39, inverted: true)
    }
}
