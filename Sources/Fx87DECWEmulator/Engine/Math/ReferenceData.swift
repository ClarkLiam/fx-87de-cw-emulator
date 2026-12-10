import Foundation

struct ScientificConstant {
    let symbol: String
    let name: String
    let category: String
    let value: Double
}

/// The 47 built-in constants (CODATA 2018), grouped as in the CATALOG menu.
enum ScientificConstants {
    static let categories = ["Univers. Konst.", "Elek.mag. Konst.", "Atom./Nuk. Konst", "Phys/Chem. Konst", "Übernomm. Werte", "Anderes"]

    static let all: [ScientificConstant] = [
        .init(symbol: "h", name: "Planck-Konstante", category: categories[0], value: 6.62607015e-34),
        .init(symbol: "ℏ", name: "Red. Planck-Konst.", category: categories[0], value: 1.054571817e-34),
        .init(symbol: "c", name: "Lichtgeschwindigk.", category: categories[0], value: 299_792_458),
        .init(symbol: "ε0", name: "Elektr. Feldkonst.", category: categories[0], value: 8.8541878128e-12),
        .init(symbol: "μ0", name: "Magnet. Feldkonst.", category: categories[0], value: 1.25663706212e-6),
        .init(symbol: "Z0", name: "Wellenwiderstand", category: categories[0], value: 376.730313668),
        .init(symbol: "G", name: "Gravitationskonst.", category: categories[0], value: 6.67430e-11),
        .init(symbol: "lP", name: "Planck-Länge", category: categories[0], value: 1.616255e-35),
        .init(symbol: "tP", name: "Planck-Zeit", category: categories[0], value: 5.391247e-44),

        .init(symbol: "μN", name: "Kernmagneton", category: categories[1], value: 5.0507837461e-27),
        .init(symbol: "μB", name: "Bohr-Magneton", category: categories[1], value: 9.2740100783e-24),
        .init(symbol: "e", name: "Elementarladung", category: categories[1], value: 1.602176634e-19),
        .init(symbol: "Φ0", name: "Magn. Flussquant", category: categories[1], value: 2.067833848e-15),
        .init(symbol: "G0", name: "Leitwertquantum", category: categories[1], value: 7.748091729e-5),
        .init(symbol: "KJ", name: "Josephson-Konst.", category: categories[1], value: 483_597.8484e9),
        .init(symbol: "RK", name: "Von-Klitzing-Konst.", category: categories[1], value: 25_812.80745),

        .init(symbol: "mp", name: "Protonenmasse", category: categories[2], value: 1.67262192369e-27),
        .init(symbol: "mn", name: "Neutronenmasse", category: categories[2], value: 1.67492749804e-27),
        .init(symbol: "me", name: "Elektronenmasse", category: categories[2], value: 9.1093837015e-31),
        .init(symbol: "mμ", name: "Myonenmasse", category: categories[2], value: 1.883531627e-28),
        .init(symbol: "a0", name: "Bohr-Radius", category: categories[2], value: 5.29177210903e-11),
        .init(symbol: "α", name: "Feinstrukturkonst.", category: categories[2], value: 7.2973525693e-3),
        .init(symbol: "re", name: "Klass. Elektr.rad.", category: categories[2], value: 2.8179403262e-15),
        .init(symbol: "λC", name: "Compton-Wellenl.", category: categories[2], value: 2.42631023867e-12),
        .init(symbol: "γp", name: "Gyromagn. Proton", category: categories[2], value: 2.6752218744e8),
        .init(symbol: "λCp", name: "Compton-Wl. Proton", category: categories[2], value: 1.32140985539e-15),
        .init(symbol: "λCn", name: "Compton-Wl. Neutr.", category: categories[2], value: 1.31959090581e-15),
        .init(symbol: "R∞", name: "Rydberg-Konstante", category: categories[2], value: 10_973_731.568160),
        .init(symbol: "μp", name: "Magn. Mom. Proton", category: categories[2], value: 1.41060679736e-26),
        .init(symbol: "μe", name: "Magn. Mom. Elektr.", category: categories[2], value: -9.2847647043e-24),
        .init(symbol: "μn", name: "Magn. Mom. Neutron", category: categories[2], value: -9.6623651e-27),
        .init(symbol: "μμ", name: "Magn. Mom. Myon", category: categories[2], value: -4.49044830e-26),
        .init(symbol: "mτ", name: "Taumasse", category: categories[2], value: 3.16754e-27),

        .init(symbol: "mu", name: "Atom. Masseneinh.", category: categories[3], value: 1.66053906660e-27),
        .init(symbol: "F", name: "Faraday-Konstante", category: categories[3], value: 96_485.33212),
        .init(symbol: "NA", name: "Avogadro-Konstante", category: categories[3], value: 6.02214076e23),
        .init(symbol: "k", name: "Boltzmann-Konstante", category: categories[3], value: 1.380649e-23),
        .init(symbol: "Vm", name: "Molares Volumen", category: categories[3], value: 22.71095464e-3),
        .init(symbol: "R", name: "Gaskonstante", category: categories[3], value: 8.314462618),
        .init(symbol: "c1", name: "1. Strahlungskonst.", category: categories[3], value: 3.741771852e-16),
        .init(symbol: "c2", name: "2. Strahlungskonst.", category: categories[3], value: 1.438776877e-2),
        .init(symbol: "σ", name: "Stefan-Boltzmann", category: categories[3], value: 5.670374419e-8),

        .init(symbol: "gn", name: "Normfallbeschleun.", category: categories[4], value: 9.80665),
        .init(symbol: "atm", name: "Normatmosphäre", category: categories[4], value: 101_325),
        .init(symbol: "RK-90", name: "Von-Klitzing 90", category: categories[4], value: 25_812.807),
        .init(symbol: "KJ-90", name: "Josephson 90", category: categories[4], value: 483_597.9e9),

        .init(symbol: "t", name: "Celsius-Temperatur", category: categories[5], value: 273.15)
    ]
}

struct UnitConversion {
    let from: String
    let to: String
    let category: String
    let convert: (Double) -> Double

    var text: String { "\(from)▶\(to)" }
}

/// Unit conversion commands (NIST SP 811), both directions of each pair.
enum UnitConversions {
    static let categories = ["Länge", "Fläche", "Volumen", "Winkel", "Masse", "Zeit", "Geschwindigkeit",
                             "Beschleunigung", "Drehmoment", "Kraft", "Druck", "Energie", "Leistung",
                             "Wärmedurchfluss", "Temperatur", "Spezif. Wärme", "Viskosität", "Kin. Viskosität",
                             "Magnetismus", "Lichtstärke", "Radioaktivität"]

    private static let linearPairs: [(String, String, String, Double)] = [
        ("Länge", "in", "cm", 2.54), ("Länge", "ft", "m", 0.3048), ("Länge", "yd", "m", 0.9144),
        ("Länge", "mile", "km", 1.609344), ("Länge", "n mile", "m", 1852), ("Länge", "pc", "km", 3.0856775814913673e13),
        ("Länge", "Å", "m", 1e-10), ("Länge", "fm", "m", 1e-15), ("Länge", "ch", "m", 20.1168),
        ("Länge", "ua", "m", 1.495978707e11), ("Länge", "l.y.", "m", 9.4607304725808e15),
        ("Fläche", "acre", "m²", 4046.8564224), ("Fläche", "b", "m²", 1e-28), ("Fläche", "a", "m²", 100),
        ("Fläche", "ha", "m²", 10_000), ("Fläche", "ft²", "m²", 0.09290304), ("Fläche", "in²", "cm²", 6.4516),
        ("Fläche", "mile²", "km²", 2.589988110336),
        ("Volumen", "gal(US)", "L", 3.785411784), ("Volumen", "gal(UK)", "L", 4.54609), ("Volumen", "L", "m³", 1e-3),
        ("Volumen", "bu", "L", 35.23907016688), ("Volumen", "bbl", "L", 158.987294928), ("Volumen", "ton", "m³", 2.8316846592),
        ("Volumen", "fl oz(US)", "mL", 29.5735295625), ("Volumen", "fl oz(UK)", "mL", 28.4130625), ("Volumen", "pt", "mL", 473.176473),
        ("Winkel", "r", "rad", 2 * Double.pi),
        ("Masse", "oz", "g", 28.349523125), ("Masse", "lb", "kg", 0.45359237), ("Masse", "mton", "kg", 1000),
        ("Masse", "ton(long)", "kg", 1016.0469088), ("Masse", "ton(short)", "kg", 907.18474), ("Masse", "mcarat", "g", 0.2),
        ("Zeit", "t-yr", "s", 31_556_925.9747), ("Zeit", "min", "s", 60), ("Zeit", "h", "s", 3600), ("Zeit", "day", "s", 86_400),
        ("Geschwindigkeit", "km/h", "m/s", 1 / 3.6), ("Geschwindigkeit", "mile/h", "m/s", 0.44704),
        ("Geschwindigkeit", "knot", "m/s", 1852.0 / 3600),
        ("Beschleunigung", "Gal", "m/s²", 0.01),
        ("Drehmoment", "N·m", "dyn·cm", 1e7),
        ("Kraft", "dyn", "N", 1e-5), ("Kraft", "lbf", "N", 4.4482216152605), ("Kraft", "kgf", "N", 9.80665),
        ("Druck", "atm", "Pa", 101_325), ("Druck", "mmHg", "Pa", 133.322387415), ("Druck", "kgf/cm²", "Pa", 98_066.5),
        ("Druck", "lbf/in²", "kPa", 6.894757293168), ("Druck", "bar", "Pa", 100_000), ("Druck", "dyn/cm²", "Pa", 0.1),
        ("Energie", "kgf·m", "J", 9.80665), ("Energie", "cal15", "J", 4.1855), ("Energie", "erg", "J", 1e-7),
        ("Energie", "eV", "J", 1.602176634e-19), ("Energie", "Btu", "J", 1055.05585262), ("Energie", "calIT", "J", 4.1868),
        ("Energie", "calth", "J", 4.184), ("Energie", "kW·h", "J", 3.6e6),
        ("Leistung", "hp", "kW", 0.745699872),
        ("Wärmedurchfluss", "Btu/min", "W", 17.584264),
        ("Spezif. Wärme", "calth/(g·K)", "J/(kg·K)", 4184),
        ("Viskosität", "P", "Pa·s", 0.1),
        ("Kin. Viskosität", "St", "m²/s", 1e-4),
        ("Magnetismus", "G", "T", 1e-4), ("Magnetismus", "Oe", "A/m", 1000 / (4 * Double.pi)), ("Magnetismus", "Mx", "Wb", 1e-8),
        ("Magnetismus", "γ", "T", 1e-9),
        ("Lichtstärke", "sb", "cd/m²", 10_000), ("Lichtstärke", "ph", "lx", 10_000),
        ("Radioaktivität", "Ci", "Bq", 3.7e10), ("Radioaktivität", "rad", "Gy", 0.01), ("Radioaktivität", "rem", "Sv", 0.01),
        ("Radioaktivität", "R", "C/kg", 2.58e-4)
    ]

    static let all: [UnitConversion] = {
        var result: [UnitConversion] = []
        for (category, a, b, factor) in linearPairs {
            result.append(UnitConversion(from: a, to: b, category: category) { $0 * factor })
            result.append(UnitConversion(from: b, to: a, category: category) { $0 / factor })
        }
        result.append(UnitConversion(from: "°F", to: "°C", category: "Temperatur") { ($0 - 32) * 5 / 9 })
        result.append(UnitConversion(from: "°C", to: "°F", category: "Temperatur") { $0 * 9 / 5 + 32 })
        return result
    }()
}

/// Decimal prefixes (Dezimalpräfixe).
enum DecimalPrefixes {
    static let all: [(symbol: Character, name: String, exponent: Int)] = [
        ("m", "Milli", -3), ("μ", "Mikro", -6), ("n", "Nano", -9), ("p", "Piko", -12), ("f", "Femto", -15),
        ("k", "Kilo", 3), ("M", "Mega", 6), ("G", "Giga", 9), ("T", "Tera", 12), ("P", "Peta", 15), ("E", "Exa", 18)
    ]

    static func exponent(of symbol: Character) -> Int? {
        all.first { $0.symbol == symbol }?.exponent
    }

    static func symbol(forExponent exponent: Int) -> Character? {
        all.first { $0.exponent == exponent }?.symbol
    }
}

struct StatisticsVariable {
    enum Kind { case value, estimator }
    let symbol: String
    let category: String
    let kind: Kind
}

/// Statistics variables and estimators available in the Statistik app's CATALOG.
enum StatisticsVariables {
    static let categories = ["Summe", "Variable", "Min/Max", "Regression"]

    static let all: [StatisticsVariable] = [
        .init(symbol: "Σx", category: "Summe", kind: .value),
        .init(symbol: "Σx²", category: "Summe", kind: .value),
        .init(symbol: "Σy", category: "Summe", kind: .value),
        .init(symbol: "Σy²", category: "Summe", kind: .value),
        .init(symbol: "Σxy", category: "Summe", kind: .value),
        .init(symbol: "Σx³", category: "Summe", kind: .value),
        .init(symbol: "Σx²y", category: "Summe", kind: .value),
        .init(symbol: "Σx⁴", category: "Summe", kind: .value),
        .init(symbol: "x̄", category: "Variable", kind: .value),
        .init(symbol: "σ²x", category: "Variable", kind: .value),
        .init(symbol: "σx", category: "Variable", kind: .value),
        .init(symbol: "s²x", category: "Variable", kind: .value),
        .init(symbol: "sx", category: "Variable", kind: .value),
        .init(symbol: "n", category: "Variable", kind: .value),
        .init(symbol: "ȳ", category: "Variable", kind: .value),
        .init(symbol: "σ²y", category: "Variable", kind: .value),
        .init(symbol: "σy", category: "Variable", kind: .value),
        .init(symbol: "s²y", category: "Variable", kind: .value),
        .init(symbol: "sy", category: "Variable", kind: .value),
        .init(symbol: "min(x)", category: "Min/Max", kind: .value),
        .init(symbol: "Q1", category: "Min/Max", kind: .value),
        .init(symbol: "Med", category: "Min/Max", kind: .value),
        .init(symbol: "Q3", category: "Min/Max", kind: .value),
        .init(symbol: "max(x)", category: "Min/Max", kind: .value),
        .init(symbol: "min(y)", category: "Min/Max", kind: .value),
        .init(symbol: "max(y)", category: "Min/Max", kind: .value),
        .init(symbol: "a", category: "Regression", kind: .value),
        .init(symbol: "b", category: "Regression", kind: .value),
        .init(symbol: "c", category: "Regression", kind: .value),
        .init(symbol: "r", category: "Regression", kind: .value),
        .init(symbol: "x̂", category: "Regression", kind: .estimator),
        .init(symbol: "ŷ", category: "Regression", kind: .estimator),
        .init(symbol: "x̂1", category: "Regression", kind: .estimator),
        .init(symbol: "x̂2", category: "Regression", kind: .estimator)
    ]

    static func index(of symbol: String) -> Int {
        all.firstIndex { $0.symbol == symbol }!
    }
}
