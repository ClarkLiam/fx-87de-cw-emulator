import Foundation

// MARK: - SETTINGS

final class SettingsMenuScreen: MenuScreen {
    init(core: CalculatorCore) {
        super.init(items: SettingsMenuScreen.items(), closeKeys: [])
    }

    private static func radio<T: Equatable>(_ title: String, _ value: T, get: @escaping (CalculatorSettings) -> T,
                                             set: @escaping (CalculatorCore, T) -> Void) -> MenuItem {
        .option(title, selected: { get($0.settings) == value }, apply: { set($0, value) })
    }

    static func items() -> [MenuItem] {
        [
            .submenu("Recheneinstell.") {
                [
                    .submenu("Eingabe/Ausgabe") {
                        CalculatorSettings.InputOutput.allCases.map { mode in
                            radio(mode.title, mode, get: \.inputOutput) { $0.setInputOutput($1) }
                        }
                    },
                    .submenu("Winkeleinheit") {
                        AngleUnit.allCases.map { unit in
                            radio(unit.title, unit, get: \.angleUnit) { core, value in
                                core.settings.angleUnit = value
                                core.settingsDidChange()
                            }
                        }
                    },
                    .submenu("Zahlenformat") {
                        [
                            .submenu("Fix") {
                                (0...9).map { n in
                                    radio("Fix \(n)", CalculatorSettings.NumberFormat.fix(n), get: \.numberFormat) { $0.settings.numberFormat = $1; $0.settingsDidChange() }
                                }
                            },
                            .submenu("Sci") {
                                (1...10).map { n in
                                    radio("Sci \(n)", CalculatorSettings.NumberFormat.sci(n), get: \.numberFormat) { $0.settings.numberFormat = $1; $0.settingsDidChange() }
                                }
                            },
                            .submenu("Norm") {
                                [
                                    radio("Norm 1", CalculatorSettings.NumberFormat.norm1, get: \.numberFormat) { $0.settings.numberFormat = $1; $0.settingsDidChange() },
                                    radio("Norm 2", CalculatorSettings.NumberFormat.norm2, get: \.numberFormat) { $0.settings.numberFormat = $1; $0.settingsDidChange() }
                                ]
                            }
                        ]
                    },
                    .submenu("Dezimalpräfixe") {
                        [radio("Ein", true, get: \.decimalPrefixes) { $0.settings.decimalPrefixes = $1; $0.settingsDidChange() },
                         radio("Aus", false, get: \.decimalPrefixes) { $0.settings.decimalPrefixes = $1; $0.settingsDidChange() }]
                    },
                    .submenu("Bruchergebnis") {
                        [radio("Gemischter Bruch", .mixed, get: \.fractionResult) { $0.settings.fractionResult = $1; $0.settingsDidChange() },
                         radio("Unechter Bruch", .improper, get: \.fractionResult) { $0.settings.fractionResult = $1; $0.settingsDidChange() }]
                    },
                    .submenu("1000er-Trennung") {
                        [radio("Ein", true, get: \.digitSeparator) { $0.settings.digitSeparator = $1; $0.settingsDidChange() },
                         radio("Aus", false, get: \.digitSeparator) { $0.settings.digitSeparator = $1; $0.settingsDidChange() }]
                    }
                ]
            },
            .submenu("Systemeinstell.") {
                [
                    .stay("Kontrast") { core in core.push(ContrastScreen()) },
                    .submenu("Automat. Aus") {
                        [radio("10 Minuten", 10, get: \.autoPowerOffMinutes) { $0.settings.autoPowerOffMinutes = $1 },
                         radio("60 Minuten", 60, get: \.autoPowerOffMinutes) { $0.settings.autoPowerOffMinutes = $1 }]
                    },
                    .submenu("Mehrzeilengröße") {
                        [radio("Normale Schrift", .normal, get: \.multilineFont) { $0.settings.multilineFont = $1 },
                         radio("Kleine Schrift", .small, get: \.multilineFont) { $0.settings.multilineFont = $1 }]
                    },
                    .submenu("QR Code") {
                        [radio("Version 3", 3, get: \.qrVersion) { $0.settings.qrVersion = $1 },
                         radio("Version 11", 11, get: \.qrVersion) { $0.settings.qrVersion = $1 }]
                    }
                ]
            },
            .submenu("Zurücksetzen") {
                [
                    confirmation("Einstell.&Daten", question: ["Einstellungen und", "Daten initialisieren?"]) { $0.resetSettingsAndData() },
                    confirmation("Variablenspeich.", question: ["Variablenspeicher", "löschen?"]) { core in
                        core.resetVariables()
                        core.closeMenus()
                    },
                    confirmation("Alle initialis.", question: ["Rechner", "initialisieren?"]) { $0.initializeAll() }
                ]
            },
            .stay("Beginnen") { core in core.push(StartScreen()) }
        ]
    }

    private static func confirmation(_ title: String, question: [String], perform: @escaping (CalculatorCore) -> Void) -> MenuItem {
        .stay(title) { core in
            let confirm = MenuScreen(items: [
                .action("Ja") { core in
                    core.closeMenus()
                    perform(core)
                },
                .action("Abbrechen") { _ in }
            ], header: question)
            core.push(confirm)
        }
    }
}

final class ContrastScreen: Screen {
    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .cursorLeft:
            core.settings.contrast = max(CalculatorSettings.contrastRange.lowerBound, core.settings.contrast - 1)
        case .cursorRight:
            core.settings.contrast = min(CalculatorSettings.contrastRange.upperBound, core.settings.contrast + 1)
        case .ok, .execute, .allClear, .back:
            core.pop(self)
        default:
            break
        }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        canvas.drawCentered("Kontrast", y: 12)
        canvas.drawCentered("HELL ◀  ▶ DUNKEL", y: 26)
        let barX = 26, barWidth = 140
        canvas.strokeRect(x: barX, y: 40, width: barWidth, height: 7)
        let filled = (barWidth - 4) * (core.settings.contrast + 1) / (CalculatorSettings.contrastRange.upperBound + 1)
        canvas.fillRect(x: barX + 2, y: 42, width: filled, height: 3)
        canvas.drawCentered("[OK]", y: 52)
    }
}

/// "Beginnen": a QR Code to the CASIO getting-started page plus a short note.
final class StartScreen: Screen {
    static let url = "https://wes.casio.com/calc/cw/"

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .ok, .execute, .allClear, .back, .home:
            core.pop(self)
        default:
            break
        }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        QRCodeScreen.drawQRCode(Self.url, version: 3, canvas: &canvas, x: 4, y: 11)
        canvas.draw("Beginnen", x: 44, y: 14)
        canvas.draw("Code scannen für", x: 44, y: 28)
        canvas.draw("Anleitungen.", x: 44, y: 37)
        canvas.draw("[OK]: Zurück", x: 44, y: 52)
    }
}

// MARK: - CATALOG

enum CatalogMenus {
    /// Shared categories (Funktionsanalyse … Anderes) for the given input mode.
    static func common(math: Bool, includeSumProduct: Bool = true, includeRemainder: Bool = true,
                       includeCoordinates: Bool = true) -> [MenuItem] {
        var analysis: [MenuItem] = []
        if includeSumProduct {
            analysis.append(math ? .insertTemplate("Summation(Σ)", .summation) : .insert("Summation(Σ)", [.function(.sum)]))
            analysis.append(math ? .insertTemplate("Produkt(Π)", .product) : .insert("Produkt(Π)", [.function(.product)]))
        }
        if includeRemainder { analysis.append(.insert("Rechnen mit Rest", [.remainderDivide])) }
        if math { analysis.append(.insertTemplate("Logarith.(logab)", .logBase)) }
        analysis.append(.insert("Logarithmus(log)", [.function(.log)]))
        analysis.append(.insert("Natürl. Log(ln)", [.function(.ln)]))

        var numeric: [MenuItem] = [
            .insert("ggT", [.function(.gcd)]),
            .insert("kgV", [.function(.lcm)]),
            math ? .insertTemplate("Absolutwert", .absolute) : .insert("Absolutwert", [.function(.abs)])
        ]
        if math { numeric.append(.insertTemplate("Periodendarstell.", .recurring)) }
        numeric += [
            .insert("Ganzzahl", [.function(.int)]),
            .insert("Rundung", [.function(.rnd)]),
            .insert("Größte Ganzzahl", [.function(.intg)]),
            .insert("Internes Runden", [.function(.rndFix)])
        ]

        var angle: [MenuItem] = [
            .insert("Grad", [.postfix(.degreeUnit)]),
            .insert("Bogenmaß", [.postfix(.radianUnit)]),
            .insert("Gon", [.postfix(.gradianUnit)])
        ]
        if includeCoordinates {
            angle += [.insert("Kartes. zu Polar", [.function(.pol)]), .insert("Polar zu Kartes.", [.function(.rec)])]
        }
        angle.append(.insert("Grad Min. Sek.", [.sexagesimal]))

        return [
            .submenu("Funktionsanalyse") { analysis },
            .submenu("Wahrscheinlichk.") {
                [
                    .insert("%", [.postfix(.percent)]),
                    .insert("Fakultät(!)", [.postfix(.factorial)]),
                    .insert("Permutation(P)", [.permutation]),
                    .insert("Kombination(C)", [.combination]),
                    .insert("Zufallszahl", [.random]),
                    .insert("Ganz. Zufallszahl", [.function(.ranInt)])
                ]
            },
            .submenu("Num. Berechnung") { numeric },
            .submenu("Winkel/Koord/60S") { angle },
            .submenu("Hyperbol./Trig") {
                [FunctionName.sinh, .cosh, .tanh, .asinh, .acosh, .atanh, .sin, .cos, .tan, .asin, .acos, .atan].map { function in
                    .insert(String(function.text.dropLast()), [.function(function)])
                }
            },
            .submenu("Dezimalpräfixe") {
                DecimalPrefixes.all.map { prefix in .insert("\(prefix.name) \(prefix.symbol)", [.postfix(.prefix(prefix.symbol))]) }
            },
            .submenu("Wissensch. Konst") {
                ScientificConstants.categories.map { category in
                    .submenu(category) {
                        ScientificConstants.all.enumerated().filter { $0.element.category == category }.map { index, constant in
                            .insert("\(constant.symbol)  \(constant.name)", [.constant(index)])
                        }
                    }
                }
            },
            .submenu("Einheitenumrech.") {
                UnitConversions.categories.map { category in
                    .submenu(category) {
                        UnitConversions.all.enumerated().filter { $0.element.category == category }.map { index, conversion in
                            .insert(conversion.text, [.postfix(.conversion(index))])
                        }
                    }
                }
            },
            .submenu("Anderes") { others(math: math) }
        ]
    }

    static func others(math: Bool) -> [MenuItem] {
        [
            .insert("Ans", [.ans]),
            .insert("π", [.pi]),
            .insert("e", [.euler]),
            math ? .insertTemplate("√(", .squareRoot) : .insert("√(", [.function(.sqrt)]),
            math ? .insertTemplate("ˣ√(", .nthRoot) : .insert("ˣ√(", [.xRoot]),
            .insert("⁻¹", [.postfix(.reciprocal)]),
            .insert("²", [.postfix(.square)]),
            math ? .insertTemplate("^(", .power) : .insert("^(", [.power]),
            .insert("-", [.negative]),
            .insert(";", [.separator]),
            .insert("(", [.openParenthesis]),
            .insert(")", [.closeParenthesis])
        ]
    }

    static func verify() -> MenuItem {
        .submenu("Verifizieren") {
            Comparison.allCases.map { comparison in .insert(comparison.rawValue, [.comparison(comparison)]) }
        }
    }
}

// MARK: - VARIABLE

/// Variable list: A–F, x, y, z with Speichern / Abrufen / Editieren.
final class VariableScreen: MenuScreen {
    /// Value stored by [Speichern] (the current result or Ans).
    private let valueToStore: () -> Value?

    init(core: CalculatorCore, valueToStore: @escaping () -> Value?) {
        self.valueToStore = valueToStore
        super.init(items: [], closeKeys: [.variable])
        levels[0].items = Self.variableItems(core: core, valueToStore: valueToStore)
    }

    private static func variableItems(core: CalculatorCore, valueToStore: @escaping () -> Value?) -> [MenuItem] {
        CalculatorCore.variableNames.map { name in
            let value = core.variables[name] ?? .zero
            let decimal = ResultFormatter.decimal(value.double, settings: core.settings, forceNorm1: true)
            let text = decimal.mantissa + (decimal.exponent.map { "×10^\($0)" } ?? "")
            return .submenu("\(name)=\(text)") {
                [
                    .action("Speichern") { core in
                        if let value = valueToStore() { core.variables[name] = value }
                    },
                    .action("Abrufen") { core in core.inputTarget?.insert(.atoms([.variable(name)]), core: core) },
                    .stay("Editieren") { core in core.push(VariableEditScreen(name: name, core: core)) }
                ]
            }
        }
    }

    func refresh(core: CalculatorCore) {
        levels = [Level(items: Self.variableItems(core: core, valueToStore: valueToStore), selection: levels[0].selection, top: levels[0].top)]
    }

    override func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        // Typing a value on the list starts editing the highlighted variable.
        if levels.count == 1, !event.shifted, ExpressionInput.insertion(for: event, math: core.settings.inputOutput.isMathInput) != nil,
           event.key != .cursorLeft, event.key != .cursorRight {
            let name = CalculatorCore.variableNames[levels[0].selection]
            let edit = VariableEditScreen(name: name, core: core)
            core.push(edit)
            _ = edit.handle(event, core: core)
            return true
        }
        return super.handle(event, core: core)
    }

    override func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        if levels.count == 1 { refresh(core: core) }
        super.render(&canvas, core: core)
    }
}

final class VariableEditScreen: Screen, InputTarget {
    let name: Character
    var editor: MathEditor

    init(name: Character, core: CalculatorCore) {
        self.name = name
        editor = MathEditor(isLinear: !core.settings.inputOutput.isMathInput)
    }

    func insert(_ insertion: Insertion, core: CalculatorCore) {
        ExpressionInput.apply(insertion, to: &editor)
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .execute, .ok:
            switch Evaluator.value(of: editor.root, context: core.evaluationContext()) {
            case .success(let value):
                core.variables[name] = value
                core.pop(self)
            case .failure(let error):
                core.push(ErrorScreen(error: error) { [weak self] _, error in self?.editor.place(error.location) })
            }
        case .allClear:
            if editor.isEmpty { core.pop(self) } else { editor.clear() }
        case .back:
            core.pop(self)
        case .catalog:
            core.push(MenuScreen(items: CatalogMenus.common(math: !editor.isLinear), closeKeys: [.catalog]))
        default:
            _ = ExpressionInput.handleEditing(event, editor: &editor)
        }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        canvas.draw("\(name)=", x: 1, y: 10)
        ExpressionInput.draw(editor, canvas: &canvas, x: 14, top: 10, width: PixelCanvas.width - 15)
    }
}

// MARK: - FUNCTION (f(x), g(x))

enum FunctionMenus {
    static func items(core: CalculatorCore, definingF: Bool? = nil) -> [MenuItem] {
        switch definingF {
        case true?: return [.insert("g(x)", [.function(.g)])]
        case false?: return [.insert("f(x)", [.function(.f)])]
        case nil:
            return [
                .insert("f(x)", [.function(.f)]),
                .insert("g(x)", [.function(.g)]),
                .stay("f(x) definieren") { core in
                    core.closeMenus()
                    core.push(FunctionDefinitionScreen(isF: true, core: core))
                },
                .stay("g(x) definieren") { core in
                    core.closeMenus()
                    core.push(FunctionDefinitionScreen(isF: false, core: core))
                }
            ]
        }
    }
}

final class FunctionDefinitionScreen: Screen, InputTarget {
    let isF: Bool
    var editor: MathEditor

    init(isF: Bool, core: CalculatorCore) {
        self.isF = isF
        editor = MathEditor(isLinear: !core.settings.inputOutput.isMathInput, items: (isF ? core.functionF : core.functionG) ?? [])
    }

    func insert(_ insertion: Insertion, core: CalculatorCore) {
        ExpressionInput.apply(insertion, to: &editor)
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .execute, .ok:
            if isF { core.functionF = editor.root.isEmpty ? nil : editor.root } else { core.functionG = editor.root.isEmpty ? nil : editor.root }
            core.pop(self)
        case .allClear:
            editor.clear()
        case .back:
            core.pop(self)
        case .function:
            core.push(MenuScreen(items: FunctionMenus.items(core: core, definingF: isF), closeKeys: [.function]))
        case .catalog:
            core.push(MenuScreen(items: CatalogMenus.common(math: !editor.isLinear), closeKeys: [.catalog]))
        default:
            _ = ExpressionInput.handleEditing(event, editor: &editor)
        }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let label = isF ? "f(x)=" : "g(x)="
        canvas.draw(label, x: 1, y: 10)
        ExpressionInput.draw(editor, canvas: &canvas, x: 31, top: 10, width: PixelCanvas.width - 32)
    }
}
