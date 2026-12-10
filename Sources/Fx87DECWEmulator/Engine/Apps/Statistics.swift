import Foundation

enum RegressionType: CaseIterable, Equatable {
    case linear, quadratic, logarithmic, eExponential, abExponential, power, inverse

    var title: String {
        switch self {
        case .linear: return "y=ax+b"
        case .quadratic: return "y=ax²+bx+c"
        case .logarithmic: return "y=a+b·ln(x)"
        case .eExponential: return "y=a·e^(bx)"
        case .abExponential: return "y=a·b^x"
        case .power: return "y=a·x^b"
        case .inverse: return "y=a+b/x"
        }
    }
}

/// Data and formulas of the Statistik app (manual p. 82–100).
struct StatisticsData {
    enum Kind: Equatable { case oneVariable, twoVariable }

    struct Row: Equatable {
        var x: Double?
        var y: Double?
        var frequency: Double? = 1
    }

    var kind: Kind = .oneVariable
    var frequencyEnabled = false
    var rows: [Row] = []
    var regression: RegressionType = .linear

    var maximumRows: Int {
        switch (kind, frequencyEnabled) {
        case (.oneVariable, false): return 160
        case (.oneVariable, true): return 80
        case (.twoVariable, false): return 80
        case (.twoVariable, true): return 60
        }
    }

    var columns: [String] {
        var result = ["x"]
        if kind == .twoVariable { result.append("y") }
        if frequencyEnabled { result.append("Freq") }
        return result
    }

    /// Complete rows with their weights.
    private var samples: [(x: Double, y: Double, f: Double)]? {
        var result: [(Double, Double, Double)] = []
        for row in rows {
            guard let x = row.x else { continue }
            if kind == .twoVariable, row.y == nil { return nil }
            let f = frequencyEnabled ? (row.frequency ?? 1) : 1
            guard f >= 0 else { return nil }
            if f > 0 { result.append((x, row.y ?? 0, f)) }
        }
        return result.isEmpty ? nil : result
    }

    struct Sums {
        var n = 0.0, x = 0.0, x2 = 0.0, y = 0.0, y2 = 0.0, xy = 0.0, x3 = 0.0, x2y = 0.0, x4 = 0.0
    }

    var sums: Sums? {
        guard let samples else { return nil }
        var s = Sums()
        for (x, y, f) in samples {
            s.n += f
            s.x += f * x
            s.x2 += f * x * x
            s.y += f * y
            s.y2 += f * y * y
            s.xy += f * x * y
            s.x3 += f * x * x * x
            s.x2y += f * x * x * y
            s.x4 += f * x * x * x * x
        }
        return s
    }

    private func variance(sample: Bool, ofY: Bool) -> Double? {
        guard let samples, let s = sums else { return nil }
        let mean = (ofY ? s.y : s.x) / s.n
        let squares = samples.reduce(0) { $0 + $1.f * pow((ofY ? $1.y : $1.x) - mean, 2) }
        let divisor = sample ? s.n - 1 : s.n
        guard divisor > 0 else { return nil }
        return squares / divisor
    }

    /// Q1, median, Q3 (Casio method: halves exclude the median for odd n).
    private var quartiles: (q1: Double, median: Double, q3: Double)? {
        guard let samples else { return nil }
        var values: [Double] = []
        for sample in samples {
            guard sample.f == sample.f.rounded(), sample.f <= 10_000 else { return weightedQuartiles(samples) }
            values += Array(repeating: sample.x, count: Int(sample.f))
        }
        values.sort()
        func median(_ part: ArraySlice<Double>) -> Double {
            let c = part.count
            let start = part.startIndex
            return c % 2 == 1 ? part[start + c / 2] : (part[start + c / 2 - 1] + part[start + c / 2]) / 2
        }
        let n = values.count
        guard n > 0 else { return nil }
        if n == 1 { return (values[0], values[0], values[0]) }
        let lower = values[0..<(n / 2)]
        let upper = values[((n + 1) / 2)...]
        return (median(lower), median(values[...]), median(upper))
    }

    private func weightedQuartiles(_ samples: [(x: Double, y: Double, f: Double)]) -> (Double, Double, Double)? {
        let sorted = samples.sorted { $0.x < $1.x }
        let total = sorted.reduce(0) { $0 + $1.f }
        func quantile(_ p: Double) -> Double {
            var cumulative = 0.0
            for (index, sample) in sorted.enumerated() {
                cumulative += sample.f
                let proportion = cumulative / total
                if abs(proportion - p) < 1e-12, index + 1 < sorted.count { return (sample.x + sorted[index + 1].x) / 2 }
                if proportion > p { return sample.x }
            }
            return sorted.last!.x
        }
        return (quantile(0.25), quantile(0.5), quantile(0.75))
    }

    /// Coefficients (a, b, c, r) of the current regression.
    func coefficients(_ type: RegressionType) -> (a: Double, b: Double, c: Double?, r: Double?)? {
        guard kind == .twoVariable, let samples else { return nil }
        if type == .quadratic {
            guard let s = sums else { return nil }
            let matrix = [[s.x4, s.x3, s.x2], [s.x3, s.x2, s.x], [s.x2, s.x, s.n]]
            guard let solution = Self.solve(matrix, [s.x2y, s.xy, s.y]) else { return nil }
            return (solution[0], solution[1], solution[2], nil)
        }
        // Linearise: v = slope · u + intercept.
        var points: [(u: Double, v: Double, f: Double)] = []
        for (x, y, f) in samples {
            switch type {
            case .linear: points.append((x, y, f))
            case .logarithmic: guard x > 0 else { return nil }; points.append((Foundation.log(x), y, f))
            case .eExponential, .abExponential: guard y > 0 else { return nil }; points.append((x, Foundation.log(y), f))
            case .power: guard x > 0, y > 0 else { return nil }; points.append((Foundation.log(x), Foundation.log(y), f))
            case .inverse: guard x != 0 else { return nil }; points.append((1 / x, y, f))
            case .quadratic: break
            }
        }
        var n = 0.0, su = 0.0, sv = 0.0, suu = 0.0, svv = 0.0, suv = 0.0
        for (u, v, f) in points {
            n += f; su += f * u; sv += f * v; suu += f * u * u; svv += f * v * v; suv += f * u * v
        }
        let denominator = n * suu - su * su
        guard denominator != 0 else { return nil }
        let slope = (n * suv - su * sv) / denominator
        let intercept = (sv - slope * su) / n
        let rDenominator = (n * suu - su * su) * (n * svv - sv * sv)
        let r = rDenominator > 0 ? (n * suv - su * sv) / rDenominator.squareRoot() : nil
        switch type {
        case .linear: return (slope, intercept, nil, r)
        case .logarithmic, .inverse: return (intercept, slope, nil, r)
        case .eExponential: return (exp(intercept), slope, nil, r)
        case .abExponential: return (exp(intercept), exp(slope), nil, r)
        case .power: return (exp(intercept), slope, nil, r)
        case .quadratic: return nil
        }
    }

    private static func solve(_ matrix: [[Double]], _ vector: [Double]) -> [Double]? {
        var a = matrix
        var b = vector
        let n = b.count
        for column in 0..<n {
            guard let pivot = (column..<n).max(by: { abs(a[$0][column]) < abs(a[$1][column]) }), abs(a[pivot][column]) > 1e-300 else { return nil }
            a.swapAt(column, pivot)
            b.swapAt(column, pivot)
            for row in (column + 1)..<n {
                let factor = a[row][column] / a[column][column]
                for k in column..<n { a[row][k] -= factor * a[column][k] }
                b[row] -= factor * b[column]
            }
        }
        var x = Array(repeating: 0.0, count: n)
        for row in stride(from: n - 1, through: 0, by: -1) {
            var sum = b[row]
            for k in (row + 1)..<n { sum -= a[row][k] * x[k] }
            x[row] = sum / a[row][row]
        }
        return x
    }

    // MARK: Variables (CATALOG)

    func value(of index: Int) -> Value? {
        guard let s = sums else { return nil }
        let symbol = StatisticsVariables.all[index].symbol
        let result: Double?
        switch symbol {
        case "Σx": result = s.x
        case "Σx²": result = s.x2
        case "Σy": result = s.y
        case "Σy²": result = s.y2
        case "Σxy": result = s.xy
        case "Σx³": result = s.x3
        case "Σx²y": result = s.x2y
        case "Σx⁴": result = s.x4
        case "n": result = s.n
        case "x̄": result = s.x / s.n
        case "ȳ": result = s.y / s.n
        case "σ²x": result = variance(sample: false, ofY: false)
        case "σx": result = variance(sample: false, ofY: false)?.squareRoot()
        case "s²x": result = variance(sample: true, ofY: false)
        case "sx": result = variance(sample: true, ofY: false)?.squareRoot()
        case "σ²y": result = variance(sample: false, ofY: true)
        case "σy": result = variance(sample: false, ofY: true)?.squareRoot()
        case "s²y": result = variance(sample: true, ofY: true)
        case "sy": result = variance(sample: true, ofY: true)?.squareRoot()
        case "min(x)": result = samples?.map(\.x).min()
        case "max(x)": result = samples?.map(\.x).max()
        case "min(y)": result = samples?.map(\.y).min()
        case "max(y)": result = samples?.map(\.y).max()
        case "Q1": result = quartiles?.q1
        case "Med": result = quartiles?.median
        case "Q3": result = quartiles?.q3
        case "a": result = coefficients(regression)?.a
        case "b": result = coefficients(regression)?.b
        case "c": result = coefficients(regression)?.c
        case "r": result = coefficients(regression)?.r
        default: result = nil
        }
        guard let result, result.isFinite else { return nil }
        return Value(result)
    }

    func estimate(_ index: Int, _ input: Value) -> Value? {
        guard let k = coefficients(regression) else { return nil }
        let v = input.double
        let symbol = StatisticsVariables.all[index].symbol
        var result: Double?
        switch (symbol, regression) {
        case ("ŷ", .linear): result = k.a * v + k.b
        case ("ŷ", .quadratic): result = k.a * v * v + k.b * v + (k.c ?? 0)
        case ("ŷ", .logarithmic): result = v > 0 ? k.a + k.b * log(v) : nil
        case ("ŷ", .eExponential): result = k.a * exp(k.b * v)
        case ("ŷ", .abExponential): result = k.a * pow(k.b, v)
        case ("ŷ", .power): result = k.a * pow(v, k.b)
        case ("ŷ", .inverse): result = v != 0 ? k.a + k.b / v : nil
        case ("x̂", .linear): result = k.a != 0 ? (v - k.b) / k.a : nil
        case ("x̂", .logarithmic): result = k.b != 0 ? exp((v - k.a) / k.b) : nil
        case ("x̂", .eExponential): result = v > 0 && k.b != 0 ? (log(v) - log(k.a)) / k.b : nil
        case ("x̂", .abExponential): result = v > 0 && k.b > 0 && k.b != 1 ? (log(v) - log(k.a)) / log(k.b) : nil
        case ("x̂", .power): result = v > 0 && k.b != 0 ? exp((log(v) - log(k.a)) / k.b) : nil
        case ("x̂", .inverse): result = v != k.a ? k.b / (v - k.a) : nil
        case ("x̂1", .quadratic), ("x̂2", .quadratic):
            let c = (k.c ?? 0) - v
            let discriminant = k.b * k.b - 4 * k.a * c
            guard k.a != 0, discriminant >= 0 else { return nil }
            let sign = symbol == "x̂1" ? 1.0 : -1.0
            result = (-k.b + sign * discriminant.squareRoot()) / (2 * k.a)
        default: result = nil
        }
        guard let result, result.isFinite else { return nil }
        return Value(result)
    }

    // MARK: Result lists

    func resultLines(twoVariable: Bool) -> [(label: String, value: Value?)] {
        let symbols = twoVariable
            ? ["x̄", "Σx", "Σx²", "σ²x", "σx", "s²x", "sx", "n", "ȳ", "Σy", "Σy²", "σ²y", "σy", "s²y", "sy",
               "Σxy", "Σx³", "Σx²y", "Σx⁴", "min(x)", "max(x)", "min(y)", "max(y)"]
            : ["x̄", "Σx", "Σx²", "σ²x", "σx", "s²x", "sx", "n", "min(x)", "Q1", "Med", "Q3", "max(x)"]
        return symbols.map { ($0, value(of: StatisticsVariables.index(of: $0))) }
    }

    func regressionLines(_ type: RegressionType) -> [(label: String, value: Value?)] {
        let k = coefficients(type)
        var lines: [(String, Value?)] = [("a", k.map { Value($0.a) }), ("b", k.map { Value($0.b) })]
        if type == .quadratic {
            lines.append(("c", k?.c.map { Value($0) }))
        } else {
            lines.append(("r", k?.r.map { Value($0) }))
        }
        return lines
    }
}

/// Statistik app: type menu → editor → results / regression / statistics calculation.
final class StatisticsApp: Screen, AppStarting, InputTarget {
    private var row = 0
    private var column = 0
    private var topRow = 0
    private var editor: MathEditor?

    init(core: CalculatorCore) {}

    func didStart(core: CalculatorCore) {
        let menu = MenuScreen(items: [
            .action("1-Variable") { [weak self] core in self?.setKind(.oneVariable, core: core) },
            .action("2-Variablen") { [weak self] core in self?.setKind(.twoVariable, core: core) }
        ])
        menu.closesWithAC = false
        core.push(menu)
    }

    private func setKind(_ kind: StatisticsData.Kind, core: CalculatorCore) {
        if core.statisticsData.kind != kind {
            core.statisticsData.kind = kind
            core.statisticsData.rows = []
        }
        row = 0
        column = 0
    }

    private var data: StatisticsData { coreRef?.statisticsData ?? StatisticsData() }
    private weak var coreRef: CalculatorCore?

    func insert(_ insertion: Insertion, core: CalculatorCore) {
        if editor == nil { editor = MathEditor(isLinear: !core.settings.inputOutput.isMathInput) }
        ExpressionInput.apply(insertion, to: &editor!)
    }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        coreRef = core
        let columns = core.statisticsData.columns.count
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

        let rowCount = min(core.statisticsData.rows.count + 1, core.statisticsData.maximumRows)
        switch event.key {
        case .cursorUp: row = max(0, row - 1)
        case .cursorDown: row = min(rowCount - 1, row + 1)
        case .cursorLeft: column = max(0, column - 1)
        case .cursorRight: column = min(columns - 1, column + 1)
        case .delete:
            if row < core.statisticsData.rows.count { core.statisticsData.rows.remove(at: row) }
        case .ok:
            showOKMenu(core: core)
        case .tools:
            core.push(MenuScreen(items: toolsItems(core: core), closeKeys: [.tools]))
        case .variable:
            let value = cellValue(row, column, core: core).map { Value($0) }
            core.push(VariableScreen(core: core) { value })
        case .back:
            didStart(core: core)
        default:
            if let insertion = ExpressionInput.insertion(for: event, math: core.settings.inputOutput.isMathInput) {
                insert(insertion, core: core)
            }
        }
        if row < topRow { topRow = row }
        if row >= topRow + 4 { topRow = row - 3 }
        return true
    }

    private func cellValue(_ row: Int, _ column: Int, core: CalculatorCore) -> Double? {
        guard row < core.statisticsData.rows.count else { return nil }
        let entry = core.statisticsData.rows[row]
        switch core.statisticsData.columns[column] {
        case "x": return entry.x
        case "y": return entry.y
        default: return entry.frequency
        }
    }

    private func commit(_ current: MathEditor, core: CalculatorCore) {
        if current.isEmpty { editor = nil; return }
        switch Evaluator.value(of: current.root, context: core.evaluationContext()) {
        case .success(let value):
            var data = core.statisticsData
            while data.rows.count <= row { data.rows.append(StatisticsData.Row()) }
            switch data.columns[column] {
            case "x": data.rows[row].x = value.double
            case "y": data.rows[row].y = value.double
            default: data.rows[row].frequency = value.double
            }
            core.statisticsData = data
            editor = nil
            if row + 1 < data.maximumRows { row += 1 }
            if row >= topRow + 4 { topRow = row - 3 }
        case .failure(let error):
            core.push(ErrorScreen(error: error) { [weak self] _, error in self?.editor?.place(error.location) })
        }
    }

    private func toolsItems(core: CalculatorCore) -> [MenuItem] {
        let columns = core.statisticsData.columns
        return [
            .submenu("Häufigkeit") {
                [true, false].map { on in
                    .option(on ? "Ein" : "Aus", selected: { $0.statisticsData.frequencyEnabled == on }, apply: { core in
                        if core.statisticsData.frequencyEnabled != on {
                            core.statisticsData.frequencyEnabled = on
                            core.statisticsData.rows = []
                        }
                    })
                }
            },
            .submenu("Editieren") {
                [
                    .action("Zeile einfügen") { [weak self] core in
                        guard let self, self.row <= core.statisticsData.rows.count,
                              core.statisticsData.rows.count < core.statisticsData.maximumRows else { return }
                        core.statisticsData.rows.insert(StatisticsData.Row(x: 0, y: core.statisticsData.kind == .twoVariable ? 0 : nil), at: self.row)
                    },
                    .action("Alles löschen") { [weak self] core in
                        core.statisticsData.rows = []
                        self?.row = 0
                    }
                ]
            },
            .submenu("Sortieren") {
                columns.flatMap { name in
                    [true, false].map { ascending in
                        .action("\(name) \(ascending ? "aufsteigend" : "absteigend")") { core in
                            core.statisticsData.rows.sort { lhs, rhs in
                                func key(_ r: StatisticsData.Row) -> Double { name == "x" ? r.x ?? 0 : name == "y" ? r.y ?? 0 : r.frequency ?? 0 }
                                return ascending ? key(lhs) < key(rhs) : key(lhs) > key(rhs)
                            }
                        }
                    }
                }
            }
        ]
    }

    private func regressionMenu(_ action: @escaping (CalculatorCore, RegressionType) -> Void) -> () -> [MenuItem] {
        { RegressionType.allCases.map { type in .action(type.title) { core in action(core, type) } } }
    }

    private func showOKMenu(core: CalculatorCore) {
        let items: [MenuItem]
        if core.statisticsData.kind == .oneVariable {
            items = [
                .action("1-Var Ergebnisse") { core in Self.showResults(core: core, twoVariable: false) },
                .action("Statistik-Rechn.") { core in core.push(StatisticsCalculationScreen(core: core)) }
            ]
        } else {
            items = [
                .action("2-Var Ergebnisse") { core in Self.showResults(core: core, twoVariable: true) },
                .submenu("Regression Erg.", regressionMenu { core, type in Self.showRegression(core: core, type: type) }),
                .submenu("Statistik-Rechn.", regressionMenu { core, type in
                    core.statisticsData.regression = type
                    core.push(StatisticsCalculationScreen(core: core))
                })
            ]
        }
        core.push(MenuScreen(items: items))
    }

    static func showResults(core: CalculatorCore, twoVariable: Bool) {
        guard core.statisticsData.sums != nil else {
            core.push(MessageScreen(lines: ["Keine Daten"]) { $0.pop() })
            return
        }
        core.push(ResultListScreen(lines: core.statisticsData.resultLines(twoVariable: twoVariable)))
    }

    static func showRegression(core: CalculatorCore, type: RegressionType) {
        core.statisticsData.regression = type
        core.push(ResultListScreen(title: type.title, lines: core.statisticsData.regressionLines(type)))
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        coreRef = core
        let data = core.statisticsData
        let columns = data.columns
        let width = (PixelCanvas.width - 13) / max(columns.count, 1)
        let grid = GridLayout(headers: columns, columnWidths: Array(repeating: width, count: columns.count), topRow: topRow)
        let rowCount = min(data.rows.count + 1, data.maximumRows)
        grid.draw(&canvas, rowCount: rowCount, selectedRow: row, selectedColumn: column) { r, c in
            guard let value = self.cellValue(r, c, core: core) else { return "" }
            return compactText(Value(value), core: core, maxCharacters: 6)
        }
        canvas.horizontalLine(x: 0, y: PixelCanvas.height - 10, length: PixelCanvas.width)
        if let editor {
            ExpressionInput.draw(editor, canvas: &canvas, top: PixelCanvas.height - 8)
        } else if let value = cellValue(row, column, core: core) {
            canvas.drawRightAligned(compactText(Value(value), core: core, maxCharacters: 20), right: PixelCanvas.width - 2, y: PixelCanvas.height - 8)
        }
    }
}

/// Statistik-Rechn.: a calculation screen with statistics variables in the CATALOG.
final class StatisticsCalculationScreen: CalculateApp {
    override var supportsHistory: Bool { false }

    override func catalogItems(core: CalculatorCore) -> [MenuItem] {
        [Self.statisticsCatalog(core: core)] + CatalogMenus.common(math: !editor.isLinear, includeSumProduct: true)
    }

    static func statisticsCatalog(core: CalculatorCore) -> MenuItem {
        func items(_ symbols: [String]) -> [MenuItem] {
            symbols.map { .insert($0, [.statistic(StatisticsVariables.index(of: $0))]) }
        }
        let twoVariable = core.statisticsData.kind == .twoVariable
        let quadratic = core.statisticsData.regression == .quadratic
        return .submenu("Statistik") {
            if twoVariable {
                return [
                    .submenu("Summation") { items(["Σx", "Σx²", "Σy", "Σy²", "Σxy", "Σx³", "Σx²y", "Σx⁴"]) },
                    .submenu("Mittelw/Var/Std") { items(["x̄", "σ²x", "σx", "s²x", "sx", "n", "ȳ", "σ²y", "σy", "s²y", "sy"]) },
                    .submenu("Minimum/Maximum") { items(["min(x)", "max(x)", "min(y)", "max(y)"]) },
                    .submenu("Parameter") { items(quadratic ? ["a", "b", "c", "x̂1", "x̂2", "ŷ"] : ["a", "b", "r", "x̂", "ŷ"]) }
                ]
            }
            return [
                .submenu("Summation") { items(["Σx", "Σx²"]) },
                .submenu("Mittelw/Var/Std") { items(["x̄", "σ²x", "σx", "s²x", "sx", "n"]) },
                .submenu("Min/Max/Quartile") { items(["min(x)", "Q1", "Med", "Q3", "max(x)"]) }
            ]
        }
    }

    override func toolsItems(core: CalculatorCore) -> [MenuItem] {
        if core.statisticsData.kind == .oneVariable {
            return [.action("1-Var Ergebnisse") { core in StatisticsApp.showResults(core: core, twoVariable: false) }]
        }
        return [
            .action("2-Var Ergebnisse") { core in StatisticsApp.showResults(core: core, twoVariable: true) },
            .action("Regression Erg.") { core in StatisticsApp.showRegression(core: core, type: core.statisticsData.regression) },
            .submenu("Auswahl Reg. Typ") {
                RegressionType.allCases.map { type in .action(type.title) { core in core.statisticsData.regression = type } }
            }
        ]
    }

    override func handleOtherKey(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        if event.key == .back { core.pop(self) }
        return true
    }

    override func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        if editor.isEmpty, shownIndex == nil {
            let subtitle = core.statisticsData.kind == .oneVariable ? "1-Variable" : core.statisticsData.regression.title
            canvas.draw("Statistik", x: 1, y: 30)
            canvas.draw(subtitle, x: 1, y: 40)
        }
        super.render(&canvas, core: core)
    }
}
