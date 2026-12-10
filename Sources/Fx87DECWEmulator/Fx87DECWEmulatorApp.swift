import SwiftUI

@main
struct Fx87DECWEmulatorApp: App {
    var body: some Scene {
        WindowGroup {
            CalculatorWindow()
                .frame(minWidth: 360, minHeight: 720)
        }
        .defaultSize(width: 440, height: 900)
    }
}

private struct CalculatorWindow: View {
    var body: some View {
        GeometryReader { geometry in
            let calculatorWidth = min(geometry.size.width - 40, 420)

            CalculatorBody()
                .frame(width: max(calculatorWidth, 320))
                .aspectRatio(0.47, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Palette.window)
    }
}

private struct CalculatorBody: View {
    var body: some View {
        VStack(spacing: 0) {
            CalculatorHeader()
                .padding(.bottom, 12)

            LCDPanel()
                .frame(height: 148)

            Text("SCIENTIFIC CALCULATOR")
                .font(.system(size: 8, weight: .semibold, design: .rounded))
                .tracking(2.2)
                .foregroundStyle(Palette.silkscreen)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.vertical, 9)

            CalculatorKeypad()
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Palette.shellHighlight, Palette.shell, Palette.shellShadow],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Palette.shellEdge, lineWidth: 1.5)
        }
        .shadow(color: .black.opacity(0.34), radius: 24, x: 0, y: 18)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("fx-87DE CW calculator visual prototype")
    }
}

private struct CalculatorHeader: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("fx-87DE CW")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.marking)

                Text("VISUAL PROTOTYPE")
                    .font(.system(size: 7, weight: .medium, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(Palette.silkscreen)
            }

            Spacer(minLength: 0)

            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Palette.solarTop, Palette.solarBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(Color.black.opacity(0.7), lineWidth: 2)
                }
                .frame(width: 100, height: 34)
                .accessibilityHidden(true)
        }
        .frame(height: 42)
    }
}

private struct LCDPanel: View {
    private let sampleRows = [
        "A       B       C       D",
        "176.2   175.8   176.1   176.2",
        "177.0   175.6   176.0   177.1",
        "175.4   176.9   177.2   176.7",
        "176.4   176.2   176.1   177.0"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text("D")
                Text("M")
                Text("FIX")
                Spacer()
                Text("▶")
            }
            .font(.system(size: 8, weight: .medium, design: .monospaced))

            Rectangle()
                .fill(Palette.lcdInk.opacity(0.28))
                .frame(height: 1)

            ForEach(Array(sampleRows.enumerated()), id: \.offset) { item in
                Text(item.element)
                    .font(.system(size: item.offset == 0 ? 8 : 7, weight: item.offset == 0 ? .bold : .regular, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 2)
                    .background(item.offset == 4 ? Palette.lcdSelection : .clear)
            }

            Spacer(minLength: 0)

            Text("Mean(D1:D40)")
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(Palette.lcdInk)
        .padding(12)
        .background(Palette.lcd)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Palette.lcdFrame, lineWidth: 3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Static illustrative calculator display")
    }
}

private struct CalculatorKeypad: View {
    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 7, alignment: .center),
        count: 5
    )

    private let keys: [CalculatorKey] = [
        .init("ON", legend: "POWER", tone: .navigation),
        .init("HOME", tone: .navigation),
        .init("▲", tone: .navigation),
        .init("▼", tone: .navigation),
        .init("TOOLS", tone: .navigation),

        .init("SETUP", legend: "SHIFT", tone: .navigation),
        .init("VARIABLE", legend: "ALPHA", tone: .navigation),
        .init("FUNCTION", tone: .navigation),
        .init("CATALOG", tone: .navigation),
        .init("MENU", tone: .navigation),

        .init("x", legend: "variable", tone: .light),
        .init("a/b", legend: "fraction", tone: .light),
        .init("√", legend: "root", tone: .light),
        .init("x²", legend: "power", tone: .light),
        .init("log", tone: .light),

        .init("Ans", tone: .light),
        .init("sin", tone: .light),
        .init("cos", tone: .light),
        .init("tan", tone: .light),
        .init("ln", tone: .light),

        .init("7", tone: .number),
        .init("8", tone: .number),
        .init("9", tone: .number),
        .init("×", tone: .operation),
        .init("AC", tone: .light),

        .init("4", tone: .number),
        .init("5", tone: .number),
        .init("6", tone: .number),
        .init("+", tone: .operation),
        .init("−", tone: .operation),

        .init("1", tone: .number),
        .init("2", tone: .number),
        .init("3", tone: .number),
        .init("÷", tone: .operation),
        .init("EXE", tone: .blue),

        .init("0", tone: .number),
        .init(".", tone: .number),
        .init("(-)", tone: .number),
        .init("×10ˣ", tone: .light),
        .init("FORMAT", tone: .blue)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 7) {
            ForEach(Array(keys.enumerated()), id: \.offset) { item in
                CalculatorKeyButton(key: item.element)
                    .aspectRatio(1.2, contentMode: .fit)
            }
        }
    }
}

private struct CalculatorKey {
    let label: String
    let legend: String?
    let tone: KeyTone

    init(_ label: String, legend: String? = nil, tone: KeyTone) {
        self.label = label
        self.legend = legend
        self.tone = tone
    }
}

private enum KeyTone: Equatable {
    case navigation
    case light
    case number
    case operation
    case blue
}

private struct CalculatorKeyButton: View {
    let key: CalculatorKey

    var body: some View {
        Button(action: {}) {
            VStack(spacing: 1) {
                if let legend = key.legend {
                    Text(legend)
                        .font(.system(size: 6, weight: .medium, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                Text(key.label)
                    .font(.system(size: key.tone == .navigation ? 8 : 15, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Circle())
        }
        .buttonStyle(CalculatorButtonStyle(tone: key.tone))
        .accessibilityLabel(key.legend.map { "\(key.label), \($0)" } ?? key.label)
        .accessibilityIdentifier("calculator-key-\(key.label.lowercased())")
        .help("Visual prototype key; calculator behavior is not implemented")
    }
}

private struct CalculatorButtonStyle: ButtonStyle {
    let tone: KeyTone

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .background {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [background.opacity(1), background.opacity(0.84)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        Circle()
                            .stroke(Color.black.opacity(0.6), lineWidth: 1)
                    }
                    .shadow(
                        color: .black.opacity(configuration.isPressed ? 0.15 : 0.34),
                        radius: configuration.isPressed ? 1 : 3,
                        x: 0,
                        y: configuration.isPressed ? 1 : 3
                    )
            }
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .offset(y: configuration.isPressed ? 2 : 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }

    private var background: Color {
        switch tone {
        case .navigation: return Palette.navKey
        case .light: return Palette.lightKey
        case .number: return Palette.numberKey
        case .operation: return Palette.operatorKey
        case .blue: return Palette.blueKey
        }
    }

    private var foreground: Color {
        switch tone {
        case .navigation, .blue: return .white
        case .light, .number, .operation: return Palette.keyInk
        }
    }
}

private enum Palette {
    static let window = Color(red: 0.08, green: 0.09, blue: 0.11)
    static let shell = Color(red: 0.22, green: 0.23, blue: 0.24)
    static let shellHighlight = Color(red: 0.31, green: 0.32, blue: 0.33)
    static let shellShadow = Color(red: 0.15, green: 0.16, blue: 0.17)
    static let shellEdge = Color(red: 0.43, green: 0.44, blue: 0.45)
    static let marking = Color(red: 0.92, green: 0.92, blue: 0.89)
    static let silkscreen = Color(red: 0.72, green: 0.73, blue: 0.70)
    static let solarTop = Color(red: 0.12, green: 0.10, blue: 0.10)
    static let solarBottom = Color(red: 0.20, green: 0.13, blue: 0.13)
    static let lcd = Color(red: 0.79, green: 0.85, blue: 0.81)
    static let lcdInk = Color(red: 0.12, green: 0.16, blue: 0.15)
    static let lcdFrame = Color(red: 0.10, green: 0.12, blue: 0.12)
    static let lcdSelection = Color(red: 0.60, green: 0.69, blue: 0.65)
    static let navKey = Color(red: 0.23, green: 0.24, blue: 0.25)
    static let lightKey = Color(red: 0.80, green: 0.81, blue: 0.79)
    static let numberKey = Color(red: 0.89, green: 0.89, blue: 0.87)
    static let operatorKey = Color(red: 0.77, green: 0.78, blue: 0.76)
    static let blueKey = Color(red: 0.16, green: 0.35, blue: 0.68)
    static let keyInk = Color(red: 0.10, green: 0.11, blue: 0.12)
}
