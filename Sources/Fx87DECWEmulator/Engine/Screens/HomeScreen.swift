import Foundation

/// HOME: grid of installed calculator apps.
final class HomeScreen: Screen {
    static let apps = AppKind.allCases
    static let columns = 3
    static let cellWidth = 64
    static let cellHeight = 27
    static let visibleRows = 2

    private(set) var selection: Int
    private var topRow = 0

    init(selected: AppKind = .calculate) {
        selection = Self.apps.firstIndex(of: selected) ?? 0
        scrollIntoView()
    }

    var scrollIndicators: (up: Bool, down: Bool) {
        let rows = (Self.apps.count + Self.columns - 1) / Self.columns
        return (topRow > 0, topRow + Self.visibleRows < rows)
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        let count = Self.apps.count
        switch event.key {
        case .cursorLeft: selection = (selection - 1 + count) % count
        case .cursorRight: selection = (selection + 1) % count
        case .cursorUp: selection = selection - Self.columns >= 0 ? selection - Self.columns : selection
        case .cursorDown: selection = min(count - 1, selection + Self.columns)
        case .ok, .execute: core.openApp(Self.apps[selection])
        case .back: core.openApp(core.currentApp, fresh: false)
        default: break
        }
        scrollIntoView()
        return true
    }

    private func scrollIntoView() {
        let row = selection / Self.columns
        if row < topRow { topRow = row }
        if row >= topRow + Self.visibleRows { topRow = row - Self.visibleRows + 1 }
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        for (index, app) in Self.apps.enumerated() {
            let row = index / Self.columns - topRow
            guard row >= 0, row < Self.visibleRows else { continue }
            let x = (index % Self.columns) * Self.cellWidth
            let y = 8 + row * Self.cellHeight
            drawIcon(app, canvas: &canvas, x: x + 20, y: y + 1)
            let label = app.title
            canvas.draw(label, x: x + (Self.cellWidth - PixelCanvas.textWidth(label)) / 2, y: y + 19)
            if index == selection {
                canvas.invertRect(x: x + 1, y: y, width: Self.cellWidth - 2, height: Self.cellHeight)
            }
        }
    }

    /// Simple 24 × 16 pictograms.
    private func drawIcon(_ app: AppKind, canvas: inout PixelCanvas, x: Int, y: Int) {
        canvas.strokeRect(x: x, y: y, width: 24, height: 16)
        switch app {
        case .calculate:
            canvas.draw("+", x: x + 3, y: y + 1)
            canvas.draw("−", x: x + 15, y: y + 1)
            canvas.draw("×", x: x + 3, y: y + 8)
            canvas.draw("÷", x: x + 15, y: y + 8)
        case .statistics:
            for (i, h) in [5, 9, 12, 7].enumerated() {
                canvas.fillRect(x: x + 3 + i * 5, y: y + 14 - h, width: 3, height: h)
            }
        case .distribution:
            var previous: (Int, Int)?
            for i in 0...19 {
                let t = Double(i - 10) / 4
                let point = (x + 2 + i, y + 13 - Int(11 * exp(-t * t / 2)))
                if let p = previous { canvas.line(from: p, to: point) }
                previous = point
            }
        case .spreadsheet:
            for i in 1...2 { canvas.verticalLine(x: x + i * 8, y: y, length: 16) }
            for i in 1...3 { canvas.horizontalLine(x: x, y: y + i * 4, length: 24) }
            canvas.fillRect(x: x + 9, y: y + 5, width: 7, height: 3)
        case .table:
            canvas.verticalLine(x: x + 9, y: y, length: 16)
            canvas.horizontalLine(x: x, y: y + 5, length: 24)
            canvas.draw("x", x: x + 2, y: y - 1, font: .regular)
            canvas.draw("f", x: x + 14, y: y - 1, font: .regular)
        case .baseN:
            canvas.draw("01", x: x + 1, y: y + 1, font: .mini)
            canvas.draw("8", x: x + 14, y: y + 1, font: .mini)
            canvas.draw("10", x: x + 1, y: y + 9, font: .mini)
            canvas.draw("16", x: x + 13, y: y + 9, font: .mini)
        case .mathBox:
            canvas.strokeRect(x: x + 4, y: y + 3, width: 10, height: 10)
            canvas.fillRect(x: x + 6, y: y + 5, width: 2, height: 2)
            canvas.fillRect(x: x + 10, y: y + 9, width: 2, height: 2)
            canvas.strokeRect(x: x + 15, y: y + 6, width: 7, height: 7)
            canvas.fillRect(x: x + 18, y: y + 9, width: 1, height: 1)
        }
    }
}
