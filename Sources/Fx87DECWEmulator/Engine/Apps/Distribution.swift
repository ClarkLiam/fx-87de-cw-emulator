import Foundation

/// Probability distributions (Verteilung app, manual p. 100–105).
enum DistributionMath {
    static func binomialPD(k: Double, n: Double, p: Double) -> Double? {
        guard n >= 0, n == n.rounded(), n <= 100_000, p >= 0, p <= 1, k == k.rounded() else { return nil }
        guard k >= 0, k <= n else { return 0 }
        if p == 0 { return k == 0 ? 1 : 0 }
        if p == 1 { return k == n ? 1 : 0 }
        let logC = lgamma(n + 1) - lgamma(k + 1) - lgamma(n - k + 1)
        return exp(logC + k * log(p) + (n - k) * log(1 - p))
    }

    static func binomialCD(k: Double, n: Double, p: Double) -> Double? {
        guard n >= 0, n == n.rounded(), n <= 100_000, p >= 0, p <= 1, k == k.rounded() else { return nil }
        guard k >= 0 else { return 0 }
        var total = 0.0
        for i in 0...Int(min(k, n)) { total += binomialPD(k: Double(i), n: n, p: p) ?? 0 }
        return min(total, 1)
    }

    static func poissonPD(k: Double, mu: Double) -> Double? {
        guard mu > 0, mu <= 1e8, k == k.rounded() else { return nil }
        guard k >= 0 else { return 0 }
        return exp(k * log(mu) - mu - lgamma(k + 1))
    }

    static func poissonCD(k: Double, mu: Double) -> Double? {
        guard mu > 0, mu <= 1e8, k == k.rounded() else { return nil }
        guard k >= 0 else { return 0 }
        var total = 0.0
        for i in 0...Int(min(k, 1e6)) { total += poissonPD(k: Double(i), mu: mu) ?? 0 }
        return min(total, 1)
    }

    static func normalPD(x: Double, mu: Double, sigma: Double) -> Double? {
        guard sigma > 0 else { return nil }
        let z = (x - mu) / sigma
        return exp(-z * z / 2) / (sigma * (2 * Double.pi).squareRoot())
    }

    static func standardCD(_ z: Double) -> Double { 0.5 * erfc(-z / 2.0.squareRoot()) }

    static func normalCD(lower: Double, upper: Double, mu: Double, sigma: Double) -> Double? {
        guard sigma > 0 else { return nil }
        return standardCD((upper - mu) / sigma) - standardCD((lower - mu) / sigma)
    }

    /// Inverse of the standard normal CDF (Acklam's approximation refined by Newton steps).
    static func inverseStandardCD(_ p: Double) -> Double? {
        guard p > 0, p < 1 else { return nil }
        let a = [-3.969683028665376e+01, 2.209460984245205e+02, -2.759285104469687e+02, 1.383577518672690e+02, -3.066479806614716e+01, 2.506628277459239e+00]
        let b = [-5.447609879822406e+01, 1.615858368580409e+02, -1.556989798598866e+02, 6.680131188771972e+01, -1.328068155288572e+01]
        let c = [-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e+00, -2.549732539343734e+00, 4.374664141464968e+00, 2.938163982698783e+00]
        let d = [7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e+00, 3.754408661907416e+00]
        var x: Double
        if p < 0.02425 {
            let q = (-2 * log(p)).squareRoot()
            x = (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1)
        } else if p > 1 - 0.02425 {
            let q = (-2 * log(1 - p)).squareRoot()
            x = -(((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1)
        } else {
            let q = p - 0.5, r = q * q
            x = (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * q / (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r + 1)
        }
        for _ in 0..<3 {
            let error = standardCD(x) - p
            let density = exp(-x * x / 2) / (2 * Double.pi).squareRoot()
            guard density > 0 else { break }
            x -= error / density
        }
        return x
    }
}

final class DistributionApp: Screen, AppStarting {
    enum Kind: CaseIterable {
        case binomialPD, binomialCD, normalPD, normalCD, inverseNormal, poissonPD, poissonCD

        var title: String {
            switch self {
            case .binomialPD: return "Binom.Verteilung"
            case .binomialCD: return "Kumul. Binom.-V."
            case .normalPD: return "Normal-V. Dichte"
            case .normalCD: return "Kumul. Normal-V."
            case .inverseNormal: return "Inverse Normal-V."
            case .poissonPD: return "Poisson-Vert."
            case .poissonCD: return "Kumul. Poisson-V"
            }
        }

        var supportsList: Bool { [.binomialPD, .binomialCD, .poissonPD, .poissonCD].contains(self) }

        var parameterNames: [String] {
            switch self {
            case .binomialPD, .binomialCD: return ["k", "n", "p"]
            case .normalPD: return ["x", "μ", "σ"]
            case .normalCD: return ["Untere", "Obere", "μ", "σ"]
            case .inverseNormal: return ["Fläche", "μ", "σ"]
            case .poissonPD, .poissonCD: return ["k", "μ"]
            }
        }

        var resultName: String {
            switch self {
            case .normalPD: return "f"
            case .inverseNormal: return "xInv"
            default: return "p"
            }
        }

        func compute(_ p: [String: Double], k: Double? = nil) -> Double? {
            func v(_ name: String) -> Double { p[name] ?? 0 }
            switch self {
            case .binomialPD: return DistributionMath.binomialPD(k: k ?? v("k"), n: v("n"), p: v("p"))
            case .binomialCD: return DistributionMath.binomialCD(k: k ?? v("k"), n: v("n"), p: v("p"))
            case .normalPD: return DistributionMath.normalPD(x: v("x"), mu: v("μ"), sigma: v("σ"))
            case .normalCD: return DistributionMath.normalCD(lower: v("Untere"), upper: v("Obere"), mu: v("μ"), sigma: v("σ"))
            case .inverseNormal:
                guard v("σ") > 0, let z = DistributionMath.inverseStandardCD(v("Fläche")) else { return nil }
                return v("μ") + v("σ") * z
            case .poissonPD: return DistributionMath.poissonPD(k: k ?? v("k"), mu: v("μ"))
            case .poissonCD: return DistributionMath.poissonCD(k: k ?? v("k"), mu: v("μ"))
            }
        }
    }

    /// Last value of each parameter name (kept across types, as on the calculator).
    private var parameters: [String: Double] = ["x": 0, "k": 0, "n": 0, "p": 0, "μ": 0, "σ": 1, "Untere": 0, "Obere": 0, "Fläche": 0]
    private var kind: Kind = .binomialPD
    private var listData: [Double] = []
    private var listResults: [Double?]?
    private var listRow = 0
    private var listTop = 0
    private var listEditor: MathEditor?
    private var showingList = false

    init(core: CalculatorCore) {}

    func didStart(core: CalculatorCore) { showTypeMenu(core: core) }

    private func showTypeMenu(core: CalculatorCore) {
        let menu = MenuScreen(items: Kind.allCases.map { kind in
            .action(kind.title) { [weak self] core in self?.choose(kind, core: core) }
        })
        menu.closesWithAC = false
        core.push(menu)
    }

    private func choose(_ kind: Kind, core: CalculatorCore) {
        self.kind = kind
        if kind.supportsList {
            core.push(MenuScreen(items: [
                .action("Liste") { [weak self] _ in self?.showingList = true; self?.listResults = nil },
                .action("Einzelwert") { [weak self] core in
                    self?.showingList = false
                    self?.showParameters(core: core)
                }
            ]))
        } else {
            showingList = false
            showParameters(core: core)
        }
    }

    private func showParameters(core: CalculatorCore) {
        var names = kind.parameterNames
        if showingList { names.removeAll { $0 == "k" } }
        var rows: [ParameterScreen.Row] = names.map { name in
            .value(label: name, get: { [weak self] in self?.parameters[name].map { Value($0) } }, set: { [weak self] value in
                self?.parameters[name] = value.double
            })
        }
        rows.append(.action(title: "Ausführen") { [weak self] core in self?.execute(core: core) })
        let screen = ParameterScreen(title: kind.title, rows: rows) { [weak self] core in
            core.pop()
            if self?.showingList == false { self?.showTypeMenu(core: core) }
        }
        core.push(screen)
    }

    private func execute(core: CalculatorCore) {
        if showingList {
            listResults = listData.map { kind.compute(parameters, k: $0) }
            core.pop() // back to the list, now with results
            return
        }
        guard let result = kind.compute(parameters) else {
            core.push(ErrorScreen(error: CalculationError(.math)) { _, _ in })
            return
        }
        core.answer = Value(result)
        let screen = ResultListScreen(title: kind.title, lines: [(kind.resultName, Value(result))])
        core.push(screen)
    }

    // The app screen itself is the list screen (used for Liste input).
    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        guard showingList else {
            if event.key == .back || event.key == .allClear { showTypeMenu(core: core) }
            return true
        }
        if var editor = listEditor {
            switch event.key {
            case .execute, .ok:
                if editor.isEmpty { listEditor = nil; return true }
                switch Evaluator.value(of: editor.root, context: core.evaluationContext()) {
                case .success(let value):
                    if listRow < listData.count { listData[listRow] = value.double } else if listData.count < 45 { listData.append(value.double) }
                    listResults = nil
                    listEditor = nil
                    listRow = min(listRow + 1, min(listData.count, 44))
                case .failure(let error):
                    core.push(ErrorScreen(error: error) { _, _ in })
                }
            case .allClear:
                listEditor = nil
            default:
                _ = ExpressionInput.handleEditing(event, editor: &editor)
                listEditor = editor
            }
            return true
        }
        switch event.key {
        case .cursorUp: listRow = max(0, listRow - 1)
        case .cursorDown: listRow = min(min(listData.count, 44), listRow + 1)
        case .ok, .execute: showParameters(core: core)
        case .delete:
            if listRow < listData.count { listData.remove(at: listRow); listResults = nil }
        case .back: showTypeMenu(core: core)
        case .tools:
            core.push(MenuScreen(items: [
                .submenu("Editieren") {
                    [
                        .action("Zeile einfügen") { [weak self] _ in
                            guard let self, self.listData.count < 45 else { return }
                            self.listData.insert(0, at: min(self.listRow, self.listData.count))
                            self.listResults = nil
                        },
                        .action("Alles löschen") { [weak self] _ in self?.listData = []; self?.listResults = nil; self?.listRow = 0 }
                    ]
                }
            ], closeKeys: [.tools]))
        case .variable:
            let value = listRow < (listResults?.count ?? 0) ? listResults?[listRow].map { Value($0) } : (listRow < listData.count ? Value(listData[listRow]) : nil)
            core.push(VariableScreen(core: core) { value })
        default:
            if let insertion = ExpressionInput.insertion(for: event, math: core.settings.inputOutput.isMathInput) {
                listEditor = MathEditor(isLinear: !core.settings.inputOutput.isMathInput)
                ExpressionInput.apply(insertion, to: &listEditor!)
            }
        }
        if listRow < listTop { listTop = listRow }
        if listRow >= listTop + 4 { listTop = listRow - 3 }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        guard showingList else { return }
        let grid = GridLayout(headers: ["k", "P"], columnWidths: [70, 109], topRow: listTop)
        grid.draw(&canvas, rowCount: min(listData.count + 1, 45), selectedRow: listRow, selectedColumn: 0) { row, column in
            if column == 0 { return row < self.listData.count ? compactText(Value(self.listData[row]), core: core, maxCharacters: 10) : "" }
            guard let results = self.listResults, row < results.count else { return "" }
            return results[row].map { compactText(Value($0), core: core, maxCharacters: 17) } ?? "ERROR"
        }
        canvas.horizontalLine(x: 0, y: PixelCanvas.height - 10, length: PixelCanvas.width)
        if let listEditor {
            ExpressionInput.draw(listEditor, canvas: &canvas, top: PixelCanvas.height - 8)
        } else {
            canvas.draw(kind.title, x: 1, y: PixelCanvas.height - 8)
        }
    }
}
