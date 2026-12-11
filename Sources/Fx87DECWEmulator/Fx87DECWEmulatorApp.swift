import AppKit
import SwiftUI

@main
struct Fx87DECWEmulatorApp: App {
    var body: some Scene {
        WindowGroup {
            CalculatorWindow()
                .frame(minWidth: 300, minHeight: 600)
        }
        .defaultSize(width: 440, height: 900)
    }
}

// MARK: - Window

/// Application adapter: owns the engine, forwards key events and publishes the latest LCD frame.
@MainActor
final class CalculatorController: ObservableObject {
    @Published private(set) var displayFrame: CalculatorDisplayFrame
    @Published private(set) var lastCalculation = "Last: —"
    private let core = CalculatorCore()
    private var powerOffTimer: Timer?

    init() {
        displayFrame = core.displayFrame
        updateLastCalculation()
        restartPowerOffTimer()
    }

    func press(_ key: CalculatorKeyID) {
        core.press(key)
        displayFrame = core.displayFrame
        updateLastCalculation()
        restartPowerOffTimer()
    }

    private func updateLastCalculation() {
        guard let calculator = core.appScreen as? CalculateApp,
              let entry = calculator.history.last else { return }
        lastCalculation = "\(entry.input.linearText) = \(calculator.resultItems(entry, core: core).linearText)"
    }

    /// Auto power-off after the configured minutes without a key press (SETTINGS > Ausschaltautom.).
    private func restartPowerOffTimer() {
        powerOffTimer?.invalidate()
        let interval = TimeInterval(core.settings.autoPowerOffMinutes * 60)
        powerOffTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            // Copy the weak reference into a `let`: older Swift compilers (Xcode 15/16)
            // reject touching the captured `weak var self` from inside the Task.
            let controller = self
            Task { @MainActor in
                controller?.autoPowerOff()
            }
        }
    }

    private func autoPowerOff() {
        core.autoPowerOff()
        displayFrame = core.displayFrame
    }
}

private struct CalculatorWindow: View {
    @StateObject private var controller = CalculatorController()
    @State private var keyMonitor: Any?

    var body: some View {
        GeometryReader { geometry in
            let scale = min(
                (geometry.size.width - 40) / Layout.bodySize.width,
                (geometry.size.height - 40) / Layout.bodySize.height
            )

            CalculatorBody(scale: max(scale, 1), displayFrame: controller.displayFrame) { key in
                controller.press(key)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Palette.window)
        .background {
            TouchBarInstaller(summary: controller.lastCalculation, onKeyPress: controller.press)
                .frame(width: 0, height: 0)
        }
        .onAppear {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                guard let keys = MacKeyboard.keys(for: event) else { return event }
                keys.forEach { controller.press($0) }
                return nil
            }
        }
        .onDisappear {
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        }
    }
}

@MainActor
private struct TouchBarInstaller: NSViewRepresentable {
    let summary: String
    let onKeyPress: (CalculatorKeyID) -> Void

    func makeNSView(context: Context) -> CalculatorTouchBarView {
        CalculatorTouchBarView(summary: summary, onKeyPress: onKeyPress)
    }

    func updateNSView(_ view: CalculatorTouchBarView, context: Context) {
        view.summary = summary
        view.onKeyPress = onKeyPress
        view.refreshSummary()
    }
}

@MainActor
private final class CalculatorTouchBarView: NSView, NSTouchBarDelegate {
    private enum Item {
        static let summary = NSTouchBarItem.Identifier("com.fx87de.touchbar.summary")
        static let add = NSTouchBarItem.Identifier("com.fx87de.touchbar.add")
        static let subtract = NSTouchBarItem.Identifier("com.fx87de.touchbar.subtract")
        static let multiply = NSTouchBarItem.Identifier("com.fx87de.touchbar.multiply")
        static let divide = NSTouchBarItem.Identifier("com.fx87de.touchbar.divide")
        static let squareRoot = NSTouchBarItem.Identifier("com.fx87de.touchbar.squareRoot")
        static let square = NSTouchBarItem.Identifier("com.fx87de.touchbar.square")
        static let execute = NSTouchBarItem.Identifier("com.fx87de.touchbar.execute")
    }

    var summary: String
    var onKeyPress: (CalculatorKeyID) -> Void
    private var summaryField: NSTextField?
    private let keysByTag: [Int: CalculatorKeyID] = [
        0: .add, 1: .subtract, 2: .multiply, 3: .divide,
        4: .squareRoot, 5: .square, 6: .execute
    ]

    init(summary: String, onKeyPress: @escaping (CalculatorKeyID) -> Void) {
        self.summary = summary
        self.onKeyPress = onKeyPress
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.touchBar = makeCalculatorTouchBar()
    }

    func refreshSummary() {
        summaryField?.stringValue = summary
    }

    private func makeCalculatorTouchBar() -> NSTouchBar {
        let touchBar = NSTouchBar()
        touchBar.delegate = self
        touchBar.customizationIdentifier = NSTouchBar.CustomizationIdentifier("com.fx87de.touchbar")
        touchBar.defaultItemIdentifiers = [
            Item.summary, .flexibleSpace, Item.add, Item.subtract, Item.multiply,
            Item.divide, Item.squareRoot, Item.square, Item.execute
        ]
        return touchBar
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        if identifier == Item.summary {
            let item = NSCustomTouchBarItem(identifier: identifier)
            let field = NSTextField(labelWithString: summary)
            field.frame = NSRect(x: 0, y: 0, width: 220, height: 30)
            field.cell?.lineBreakMode = .byTruncatingTail
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            item.view = field
            summaryField = field
            return item
        }

        let buttons: [(NSTouchBarItem.Identifier, String)] = [
            (Item.add, "+"), (Item.subtract, "−"), (Item.multiply, "×"), (Item.divide, "÷"),
            (Item.squareRoot, "√"), (Item.square, "x²"), (Item.execute, "=")
        ]
        guard let index = buttons.firstIndex(where: { $0.0 == identifier }) else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        let button = NSButton(title: buttons[index].1, target: self, action: #selector(pressTouchBarKey(_:)))
        button.tag = index
        item.view = button
        return item
    }

    @objc private func pressTouchBarKey(_ sender: NSButton) {
        guard let key = keysByTag[sender.tag] else { return }
        onKeyPress(key)
    }
}

/// Maps the Mac keyboard to calculator keys, for convenience.
private enum MacKeyboard {
    static func keys(for event: NSEvent) -> [CalculatorKeyID]? {
        guard event.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return nil }

        switch event.keyCode {
        case 36, 76: return [.execute]      // Return, keypad Enter
        case 51: return [.delete]           // Backspace
        case 53: return [.allClear]         // Escape
        case 123: return [.cursorLeft]
        case 124: return [.cursorRight]
        case 125: return [.cursorDown]
        case 126: return [.cursorUp]
        default: break
        }

        guard let character = event.characters?.first else { return nil }
        if let digit = character.wholeNumberValue, character.isASCII { return [.digit(digit)] }

        switch character {
        case ",", ".": return [.decimalSeparator]
        case "+": return [.add]
        case "-": return [.subtract]
        case "*": return [.multiply]
        case "/": return [.divide]
        case "(": return [.openParenthesis]
        case ")": return [.closeParenthesis]
        case "^": return [.power]
        case ";": return [.shift, .closeParenthesis]
        case "x": return [.variableX]
        case "p": return [.shift, .digit(7)]
        case "e": return [.exponent]
        case "s": return [.sin]
        case "c": return [.cos]
        case "t": return [.tan]
        case "r": return [.squareRoot]
        case "l": return [.logBase]
        case "a": return [.ans]
        case "=": return [.execute]
        default: return nil
        }
    }
}

// MARK: - Layout (units are measured from the front-view reference; body = 199 × 413)

private enum Layout {
    static let bodySize = CGSize(width: 199, height: 413)

    // Column centres
    static let topColumns: [CGFloat] = [25, 54, 84, 114, 143, 172]
    static let numberColumns: [CGFloat] = [25, 62, 99, 136, 172]

    // Row centres
    static let navRow1: CGFloat = 162
    static let navRow2: CGFloat = 188
    static let modeRow: CGFloat = 221
    static let functionRow1: CGFloat = 246
    static let functionRow2: CGFloat = 272
    static let numberRows: [CGFloat] = [302, 333, 363, 393]

    static let navKey: CGFloat = 17
    static let onKey: CGFloat = 15
    static let cursorKey: CGFloat = 19
    static let functionKey: CGFloat = 20.5
    static let numberKey: CGFloat = 25.5
    static let rocker = CGRect(x: 163.5, y: 155, width: 17, height: 44)
}

private enum KeyStyle {
    case dark, light, shift
}

private enum KeyShape {
    case circle(CGFloat)
    case upperHalfCapsule(CGSize)
    case lowerHalfCapsule(CGSize)

    var size: CGSize {
        switch self {
        case .circle(let diameter): return CGSize(width: diameter, height: diameter)
        case .upperHalfCapsule(let size), .lowerHalfCapsule(let size): return size
        }
    }
}

private enum KeyGlyph {
    case none
    case text(String, size: CGFloat, italic: Bool = false)
    case symbol(String, size: CGFloat)
    case doubleChevron(up: Bool)
    case fraction
    case power(base: String, exponent: String, size: CGFloat)
    case logBase
    case format
}

private struct KeySpec: Identifiable {
    let id: CalculatorKeyID
    let center: CGPoint
    let shape: KeyShape
    let style: KeyStyle
    let glyph: KeyGlyph
    let name: String
    let shiftLegend: String?

    init(_ id: CalculatorKeyID, _ x: CGFloat, _ y: CGFloat, _ shape: KeyShape, _ style: KeyStyle, _ glyph: KeyGlyph, name: String, shift: String? = nil) {
        self.id = id
        self.center = CGPoint(x: x, y: y)
        self.shape = shape
        self.style = style
        self.glyph = glyph
        self.name = name
        self.shiftLegend = shift
    }
}

private struct SilkscreenLabel {
    let text: String
    let center: CGPoint
    let isShift: Bool
}

private enum KeyMap {
    static let keys: [KeySpec] = {
        let c = Layout.topColumns
        let n = Layout.numberColumns
        let r = Layout.numberRows
        let rocker = Layout.rocker
        let halfRocker = CGSize(width: rocker.width, height: rocker.height / 2)
        let fn = KeyShape.circle(Layout.functionKey)
        let num = KeyShape.circle(Layout.numberKey)
        let digitSize: CGFloat = 12

        return [
            // Navigation band
            KeySpec(.on, c[0], Layout.navRow1, .circle(Layout.onKey), .dark, .none, name: "On"),
            KeySpec(.home, c[1], Layout.navRow1, .circle(Layout.navKey), .dark, .symbol("house", size: 7), name: "Home"),
            KeySpec(.settings, c[0], Layout.navRow2, .circle(Layout.navKey), .dark, .symbol("slider.horizontal.3", size: 7), name: "Settings"),
            KeySpec(.back, c[1], Layout.navRow2, .circle(Layout.navKey), .dark, .symbol("arrow.uturn.backward", size: 6.5), name: "Back"),
            KeySpec(.cursorUp, c[3], Layout.navRow1, .circle(Layout.cursorKey), .dark, .symbol("chevron.up", size: 6), name: "Cursor up"),
            KeySpec(.cursorLeft, c[2] - 2, Layout.navRow2, .circle(Layout.cursorKey), .dark, .symbol("chevron.left", size: 6), name: "Cursor left"),
            KeySpec(.ok, c[3], Layout.navRow2, .circle(Layout.cursorKey), .dark, .text("OK", size: 6.5), name: "OK"),
            KeySpec(.cursorRight, c[4] + 2, Layout.navRow2, .circle(Layout.cursorKey), .dark, .symbol("chevron.right", size: 6), name: "Cursor right"),
            KeySpec(.cursorDown, c[3], Layout.navRow2 + 27, .circle(Layout.cursorKey), .dark, .symbol("chevron.down", size: 6), name: "Cursor down"),
            KeySpec(.pageUp, rocker.midX, rocker.minY + halfRocker.height / 2, .upperHalfCapsule(halfRocker), .dark, .doubleChevron(up: true), name: "Page up"),
            KeySpec(.pageDown, rocker.midX, rocker.maxY - halfRocker.height / 2, .lowerHalfCapsule(halfRocker), .dark, .doubleChevron(up: false), name: "Page down"),

            // Mode band
            KeySpec(.shift, c[0], Layout.modeRow, fn, .shift, .symbol("shift", size: 8), name: "Shift"),
            KeySpec(.variable, c[1], Layout.modeRow, fn, .light, .text("⇆𝑥", size: 8), name: "Variable"),
            KeySpec(.function, c[2], Layout.modeRow, fn, .light, .text("f(𝑥)", size: 7.5), name: "Function"),
            KeySpec(.catalog, c[4], Layout.modeRow, fn, .light, .symbol("book", size: 8), name: "Catalog"),
            KeySpec(.tools, c[5], Layout.modeRow, fn, .light, .symbol("ellipsis", size: 8), name: "Tools"),

            // Function bands
            KeySpec(.variableX, c[0], Layout.functionRow1, fn, .light, .text("𝑥", size: 10, italic: true), name: "x", shift: "QR"),
            KeySpec(.fraction, c[1], Layout.functionRow1, fn, .light, .fraction, name: "Fraction", shift: "■▫⁄▫"),
            KeySpec(.squareRoot, c[2], Layout.functionRow1, fn, .light, .text("√■", size: 8.5), name: "Square root", shift: "ⁿ√"),
            KeySpec(.power, c[3], Layout.functionRow1, fn, .light, .power(base: "■", exponent: "□", size: 8.5), name: "Power", shift: "■⁻¹"),
            KeySpec(.square, c[4], Layout.functionRow1, fn, .light, .power(base: "■", exponent: "2", size: 8.5), name: "Square", shift: "log"),
            KeySpec(.logBase, c[5], Layout.functionRow1, fn, .light, .logBase, name: "Logarithm with base", shift: "ln"),

            KeySpec(.ans, c[0], Layout.functionRow2, fn, .light, .text("Ans", size: 7), name: "Answer"),
            KeySpec(.sin, c[1], Layout.functionRow2, fn, .light, .text("sin", size: 7.5), name: "Sine", shift: "sin⁻¹"),
            KeySpec(.cos, c[2], Layout.functionRow2, fn, .light, .text("cos", size: 7.5), name: "Cosine", shift: "cos⁻¹"),
            KeySpec(.tan, c[3], Layout.functionRow2, fn, .light, .text("tan", size: 7.5), name: "Tangent", shift: "tan⁻¹"),
            KeySpec(.openParenthesis, c[4], Layout.functionRow2, fn, .light, .text("(", size: 9), name: "Open parenthesis", shift: "="),
            KeySpec(.closeParenthesis, c[5], Layout.functionRow2, fn, .light, .text(")", size: 9), name: "Close parenthesis", shift: ";"),

            // Number bands
            KeySpec(.digit(7), n[0], r[0], num, .light, .text("7", size: digitSize), name: "7", shift: "π"),
            KeySpec(.digit(8), n[1], r[0], num, .light, .text("8", size: digitSize), name: "8", shift: "e"),
            KeySpec(.digit(9), n[2], r[0], num, .light, .text("9", size: digitSize), name: "9"),
            KeySpec(.delete, n[3], r[0], num, .light, .symbol("delete.left.fill", size: 10), name: "Delete", shift: "INS"),
            KeySpec(.allClear, n[4], r[0], num, .light, .text("AC", size: 10), name: "All clear", shift: "OFF"),

            KeySpec(.digit(4), n[0], r[1], num, .light, .text("4", size: digitSize), name: "4", shift: "A"),
            KeySpec(.digit(5), n[1], r[1], num, .light, .text("5", size: digitSize), name: "5", shift: "B"),
            KeySpec(.digit(6), n[2], r[1], num, .light, .text("6", size: digitSize), name: "6", shift: "C"),
            KeySpec(.multiply, n[3], r[1], num, .light, .text("×", size: 13), name: "Multiply"),
            KeySpec(.divide, n[4], r[1], num, .light, .text("÷", size: 13), name: "Divide"),

            KeySpec(.digit(1), n[0], r[2], num, .light, .text("1", size: digitSize), name: "1", shift: "D"),
            KeySpec(.digit(2), n[1], r[2], num, .light, .text("2", size: digitSize), name: "2", shift: "E"),
            KeySpec(.digit(3), n[2], r[2], num, .light, .text("3", size: digitSize), name: "3", shift: "F"),
            KeySpec(.add, n[3], r[2], num, .light, .text("+", size: 13), name: "Add"),
            KeySpec(.subtract, n[4], r[2], num, .light, .text("−", size: 13), name: "Subtract", shift: "(−)"),

            KeySpec(.digit(0), n[0], r[3], num, .light, .text("0", size: digitSize), name: "0", shift: "𝑥"),
            KeySpec(.decimalSeparator, n[1], r[3], num, .light, .text(",", size: digitSize), name: "Decimal comma", shift: "𝑦"),
            KeySpec(.exponent, n[2], r[3], num, .light, .power(base: "×10", exponent: "■", size: 9), name: "Times ten to the power", shift: "𝑧"),
            KeySpec(.format, n[3], r[3], num, .light, .format, name: "Format"),
            KeySpec(.execute, n[4], r[3], num, .light, .text("EXE", size: 8.5), name: "Execute", shift: "≈")
        ]
    }()

    static let labels: [SilkscreenLabel] = {
        let c = Layout.topColumns
        return [
            SilkscreenLabel(text: "ON", center: CGPoint(x: c[0], y: 149), isShift: false),
            SilkscreenLabel(text: "HOME", center: CGPoint(x: c[1], y: 149), isShift: false),
            SilkscreenLabel(text: "SETTINGS", center: CGPoint(x: c[0], y: 175.5), isShift: false),
            SilkscreenLabel(text: "SHIFT", center: CGPoint(x: c[0], y: 206.5), isShift: true),
            SilkscreenLabel(text: "VARIABLE", center: CGPoint(x: c[1], y: 206.5), isShift: false),
            SilkscreenLabel(text: "FUNCTION", center: CGPoint(x: c[2], y: 206.5), isShift: false),
            SilkscreenLabel(text: "CATALOG", center: CGPoint(x: c[4], y: 206.5), isShift: false),
            SilkscreenLabel(text: "TOOLS", center: CGPoint(x: c[5], y: 206.5), isShift: false)
        ]
    }()
}

// MARK: - Body

private struct CalculatorBody: View {
    let scale: CGFloat
    let displayFrame: CalculatorDisplayFrame
    let onKeyPress: (CalculatorKeyID) -> Void

    var body: some View {
        let s = scale

        ZStack(alignment: .topLeading) {
            Housing()

            Text("fx-87DE CW")
                .font(.system(size: 5.2 * s, weight: .heavy))
                .foregroundStyle(Palette.marking)
                .fixedSize()
                .position(x: 40 * s, y: 41 * s)

            SolarPanel()
                .frame(width: 87 * s, height: 38 * s)
                .position(x: 132.5 * s, y: 29 * s)

            LCDPanel(frame: displayFrame, scale: s)
                .frame(width: 168 * s, height: 78 * s)
                .position(x: 98.5 * s, y: 97 * s)

            CursorPadPlate()
                .fill(Palette.cursorPlate)
                .frame(width: 70 * s, height: 64 * s)
                .position(x: 114 * s, y: 188.5 * s)

            Capsule(style: .continuous)
                .fill(Palette.cursorPlate)
                .frame(width: (Layout.rocker.width + 3) * s, height: (Layout.rocker.height + 3) * s)
                .position(x: Layout.rocker.midX * s, y: Layout.rocker.midY * s)

            ForEach(Array(KeyMap.labels.enumerated()), id: \.offset) { item in
                Text(item.element.text)
                    .font(.system(size: 3.6 * s, weight: .heavy))
                    .tracking(0.1 * s)
                    .foregroundStyle(item.element.isShift ? Palette.shiftLegend : Palette.marking)
                    .fixedSize()
                    .position(x: item.element.center.x * s, y: item.element.center.y * s)
                    .accessibilityHidden(true)
            }

            ForEach(KeyMap.keys) { key in
                if let legend = key.shiftLegend {
                    ShiftLegend(text: legend, scale: s)
                        .position(
                            x: (key.center.x - key.shape.size.width / 2 + 1) * s,
                            y: (key.center.y - key.shape.size.height / 2 - 3.5) * s
                        )
                }

                KeyCap(key: key, scale: s, onPress: onKeyPress)
                    .frame(width: key.shape.size.width * s, height: key.shape.size.height * s)
                    .position(x: key.center.x * s, y: key.center.y * s)
            }
        }
        .frame(width: Layout.bodySize.width * s, height: Layout.bodySize.height * s)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("fx-87DE CW calculator")
    }
}

private struct Housing: View {
    var body: some View {
        GeometryReader { geometry in
            let radius = geometry.size.width * 0.11

            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Palette.shellHighlight, Palette.shell, Palette.shellShadow],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(Palette.shellEdge, lineWidth: geometry.size.width * 0.006)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: radius * 0.9, style: .continuous)
                        .stroke(Color.black.opacity(0.55), lineWidth: geometry.size.width * 0.008)
                        .padding(geometry.size.width * 0.015)
                }
                .shadow(color: .black.opacity(0.45), radius: 24, x: 0, y: 18)
        }
    }
}

private struct SolarPanel: View {
    var body: some View {
        GeometryReader { geometry in
            let radius = geometry.size.height * 0.09
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Palette.solarTop, Palette.solarBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .stroke(Color.black.opacity(0.8), lineWidth: geometry.size.height * 0.04)
                }
        }
        .accessibilityHidden(true)
    }
}

/// Cross-shaped dark plate behind the cursor keys.
private struct CursorPadPlate: Shape {
    func path(in rect: CGRect) -> Path {
        let barThickness = rect.height * 0.42
        var path = Path()
        path.addRoundedRect(
            in: CGRect(x: rect.minX, y: rect.midY - barThickness / 2 - rect.height * 0.08, width: rect.width, height: barThickness),
            cornerSize: CGSize(width: barThickness / 2, height: barThickness / 2),
            style: .continuous
        )
        path.addRoundedRect(
            in: CGRect(x: rect.midX - barThickness / 2, y: rect.minY, width: barThickness, height: rect.height),
            cornerSize: CGSize(width: barThickness / 2, height: barThickness / 2),
            style: .continuous
        )
        return path
    }
}

// MARK: - LCD

private struct LCDPanel: View {
    let frame: CalculatorDisplayFrame
    let scale: CGFloat

    var body: some View {
        let s = scale

        ZStack {
            RoundedRectangle(cornerRadius: 4 * s, style: .continuous)
                .fill(Palette.lcdBezel)

            ZStack {
                Rectangle().fill(Palette.lcd)
                DotMatrix(frame: frame)
                    .frame(width: 152 * s, height: 152 * s * CGFloat(CalculatorDisplayFrame.height) / CGFloat(CalculatorDisplayFrame.width))
            }
            .frame(width: 160 * s, height: 62 * s)
            .clipShape(RoundedRectangle(cornerRadius: 1.5 * s, style: .continuous))
            .offset(y: -5 * s)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Calculator display")
        .accessibilityValue(frame == .blank ? "Blank" : "Showing content")
    }
}

private struct DotMatrix: View {
    let frame: CalculatorDisplayFrame

    var body: some View {
        Canvas { context, size in
            let columns = CalculatorDisplayFrame.width
            let rows = CalculatorDisplayFrame.height
            let pitchX = size.width / CGFloat(columns)
            let pitchY = size.height / CGFloat(rows)
            let inset = min(pitchX, pitchY) * 0.09

            var inactive = Path()
            var active = Path()

            for row in 0..<rows {
                for column in 0..<columns {
                    let rect = CGRect(
                        x: CGFloat(column) * pitchX + inset,
                        y: CGFloat(row) * pitchY + inset,
                        width: pitchX - inset * 2,
                        height: pitchY - inset * 2
                    )
                    if frame.isActive(row: row, column: column) {
                        active.addRect(rect)
                    } else {
                        inactive.addRect(rect)
                    }
                }
            }

            // Contrast 0–9 (default 5) changes how dark the dots are.
            let level = Double(frame.contrast - CalculatorDisplayFrame.defaultContrast)
            context.fill(inactive, with: .color(Palette.lcdInk.opacity(max(0, 0.045 + level * 0.012))))
            context.fill(active, with: .color(Palette.lcdInk.opacity(min(1, 0.9 + level * 0.025))))
        }
    }
}

// MARK: - Keys

private struct ShiftLegend: View {
    let text: String
    let scale: CGFloat

    var body: some View {
        Text(text)
            .font(.system(size: 4.4 * scale, weight: .semibold))
            .foregroundStyle(Palette.shiftLegend)
            .fixedSize()
            .accessibilityHidden(true)
    }
}

private struct KeyCap: View {
    let key: KeySpec
    let scale: CGFloat
    let onPress: (CalculatorKeyID) -> Void

    var body: some View {
        Button {
            onPress(key.id)
        } label: {
            KeyGlyphView(glyph: key.glyph, scale: scale)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(KeyOutline(shape: key.shape))
        }
        .buttonStyle(KeyCapStyle(style: key.style, shape: key.shape, scale: scale))
        .accessibilityLabel(key.shiftLegend.map { "\(key.name), shift \($0)" } ?? key.name)
        .accessibilityIdentifier("calculator-key-\(key.id.identifier)")
    }
}

private struct KeyGlyphView: View {
    let glyph: KeyGlyph
    let scale: CGFloat

    var body: some View {
        let s = scale

        switch glyph {
        case .none:
            Color.clear

        case .text(let text, let size, let italic):
            Text(text)
                .font(.system(size: size * s, weight: .medium, design: italic ? .serif : .default))
                .italic(italic)
                .lineLimit(1)
                .fixedSize()

        case .symbol(let name, let size):
            Image(systemName: name)
                .font(.system(size: size * s, weight: .semibold))

        case .doubleChevron(let up):
            VStack(spacing: -2.2 * s) {
                Image(systemName: up ? "chevron.up" : "chevron.down")
                Image(systemName: up ? "chevron.up" : "chevron.down")
            }
            .font(.system(size: 5.5 * s, weight: .bold))

        case .fraction:
            VStack(spacing: 0.9 * s) {
                Rectangle().frame(width: 3.6 * s, height: 3.2 * s)
                Rectangle().frame(width: 6 * s, height: 0.8 * s)
                Rectangle().stroke(lineWidth: 0.7 * s).frame(width: 3.6 * s, height: 3.2 * s)
            }

        case .power(let base, let exponent, let size):
            HStack(alignment: .top, spacing: 0.3 * s) {
                Text(base)
                    .font(.system(size: size * s, weight: .medium))
                Text(exponent)
                    .font(.system(size: size * 0.55 * s, weight: .semibold))
                    .offset(y: -1.2 * s)
            }
            .fixedSize()

        case .logBase:
            HStack(alignment: .bottom, spacing: 0.3 * s) {
                Text("log").font(.system(size: 6.5 * s, weight: .medium))
                Text("■").font(.system(size: 3.4 * s)).offset(y: 0.8 * s)
                Text("□").font(.system(size: 6 * s))
            }
            .fixedSize()

        case .format:
            ZStack {
                Circle()
                    .trim(from: 0.58, to: 0.92)
                    .stroke(style: StrokeStyle(lineWidth: 0.5 * s, lineCap: .round))
                    .frame(width: 18 * s, height: 18 * s)
                Circle()
                    .trim(from: 0.08, to: 0.42)
                    .stroke(style: StrokeStyle(lineWidth: 0.5 * s, lineCap: .round))
                    .frame(width: 18 * s, height: 18 * s)
                Text("FORMAT")
                    .font(.system(size: 4.6 * s, weight: .heavy))
                    .fixedSize()
            }
        }
    }
}

private struct KeyOutline: Shape {
    let shape: KeyShape

    func path(in rect: CGRect) -> Path {
        switch shape {
        case .circle:
            return Circle().path(in: rect)
        case .upperHalfCapsule:
            return HalfCapsule(isUpper: true).path(in: rect)
        case .lowerHalfCapsule:
            return HalfCapsule(isUpper: false).path(in: rect)
        }
    }
}

/// One end of a vertical capsule, used for the two halves of the page-scroll rocker.
private struct HalfCapsule: Shape {
    let isUpper: Bool

    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2
        let gap: CGFloat = rect.height * 0.03
        var path = Path()

        if isUpper {
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY - gap))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
            path.addArc(center: CGPoint(x: rect.midX, y: rect.minY + radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - gap))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + gap))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - radius))
            path.addArc(center: CGPoint(x: rect.midX, y: rect.maxY - radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + gap))
        }
        path.closeSubpath()
        return path
    }
}

private struct KeyCapStyle: ButtonStyle {
    let style: KeyStyle
    let shape: KeyShape
    let scale: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let outline = KeyOutline(shape: shape)

        configuration.label
            .foregroundStyle(foreground)
            .background {
                outline
                    .fill(
                        LinearGradient(
                            colors: [top, bottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        outline.stroke(Color.black.opacity(0.65), lineWidth: 0.5 * scale)
                    }
                    .shadow(
                        color: .black.opacity(pressed ? 0.2 : 0.5),
                        radius: (pressed ? 0.3 : 0.9) * scale,
                        x: 0,
                        y: (pressed ? 0.3 : 1.1) * scale
                    )
            }
            .brightness(pressed ? -0.08 : 0)
            .scaleEffect(pressed ? 0.95 : 1)
            .offset(y: pressed ? 0.6 * scale : 0)
            .animation(.easeOut(duration: 0.08), value: pressed)
    }

    private var top: Color {
        switch style {
        case .dark: return Palette.darkKeyTop
        case .light: return Palette.lightKeyTop
        case .shift: return Palette.shiftKeyTop
        }
    }

    private var bottom: Color {
        switch style {
        case .dark: return Palette.darkKey
        case .light: return Palette.lightKey
        case .shift: return Palette.shiftKey
        }
    }

    private var foreground: Color {
        switch style {
        case .dark: return Palette.darkKeyInk
        case .light: return Palette.lightKeyInk
        case .shift: return Palette.shiftKeyInk
        }
    }
}

// MARK: - Palette

private enum Palette {
    static let window = Color(red: 0.08, green: 0.09, blue: 0.11)
    static let shell = Color(red: 0.16, green: 0.165, blue: 0.175)
    static let shellHighlight = Color(red: 0.21, green: 0.215, blue: 0.225)
    static let shellShadow = Color(red: 0.12, green: 0.125, blue: 0.13)
    static let shellEdge = Color(red: 0.32, green: 0.33, blue: 0.34)
    static let marking = Color(red: 0.90, green: 0.90, blue: 0.88)
    static let solarTop = Color(red: 0.17, green: 0.07, blue: 0.06)
    static let solarBottom = Color(red: 0.10, green: 0.04, blue: 0.04)
    static let lcd = Color(red: 0.83, green: 0.86, blue: 0.84)
    static let lcdInk = Color(red: 0.08, green: 0.09, blue: 0.09)
    static let lcdBezel = Color(red: 0.07, green: 0.075, blue: 0.08)
    static let cursorPlate = Color(red: 0.07, green: 0.07, blue: 0.075)
    static let darkKeyTop = Color(red: 0.19, green: 0.195, blue: 0.20)
    static let darkKey = Color(red: 0.11, green: 0.115, blue: 0.12)
    static let darkKeyInk = Color(red: 0.62, green: 0.63, blue: 0.64)
    static let lightKeyTop = Color(red: 0.90, green: 0.90, blue: 0.89)
    static let lightKey = Color(red: 0.80, green: 0.80, blue: 0.79)
    static let lightKeyInk = Color(red: 0.10, green: 0.10, blue: 0.11)
    static let shiftKeyTop = Color(red: 0.20, green: 0.38, blue: 0.92)
    static let shiftKey = Color(red: 0.10, green: 0.25, blue: 0.75)
    static let shiftKeyInk = Color(red: 0.72, green: 0.80, blue: 1.0)
    static let shiftLegend = Color(red: 0.36, green: 0.50, blue: 0.85)
}
