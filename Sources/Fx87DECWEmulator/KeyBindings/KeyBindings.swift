import AppKit
import Foundation

/// The calculator models the app can show.
enum CalculatorModel: String, CaseIterable, Identifiable, Codable {
    case fx87DECW = "fx-87DE CW"
    case fx87DEX = "fx-87DE X"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// A Mac key press that triggers a binding.
///
/// Printable keys match by the character they type (so bindings follow the keyboard layout, e.g. "*" on a
/// German keyboard is ⇧+), special keys (Return, arrows, F-keys, …) by key code. ⌘ is never captured so the
/// app's menu shortcuts keep working.
struct KeyTrigger: Codable, Hashable {
    var keyCode: UInt16?
    var character: String?
    /// Only used with key codes; for characters, Shift is part of the character.
    var shift = false
    var control = false
    var option = false

    static func character(_ character: String, control: Bool = false, option: Bool = false) -> KeyTrigger {
        KeyTrigger(keyCode: nil, character: character, shift: false, control: control, option: option)
    }

    static func keyCode(_ code: UInt16, shift: Bool = false, control: Bool = false, option: Bool = false) -> KeyTrigger {
        KeyTrigger(keyCode: code, character: nil, shift: shift, control: control, option: option)
    }

    static let namedKeyCodes: [UInt16: String] = [
        36: "↩ Return", 76: "⌤ Enter", 51: "⌫ Delete", 117: "⌦ Fwd Delete", 53: "⎋ Esc", 48: "⇥ Tab", 49: "Space",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        115: "Home", 119: "End", 116: "Page Up", 121: "Page Down",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"
    ]

    init(keyCode: UInt16?, character: String?, shift: Bool, control: Bool, option: Bool) {
        self.keyCode = keyCode
        self.character = character
        self.shift = shift
        self.control = control
        self.option = option
    }

    /// The trigger for a key-down event, or nil if it can't be bound (⌘ shortcuts, modifier-only, control characters).
    init?(event: NSEvent) {
        let flags = event.modifierFlags
        guard !flags.contains(.command) else { return nil }
        control = flags.contains(.control)
        option = flags.contains(.option)

        if Self.namedKeyCodes[event.keyCode] != nil {
            keyCode = event.keyCode
            shift = flags.contains(.shift)
        } else {
            guard let characters = event.charactersIgnoringModifiers, !characters.isEmpty,
                  !characters.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
            else { return nil }
            character = characters
        }
    }

    var displayName: String {
        var text = ""
        if control { text += "⌃" }
        if option { text += "⌥" }
        if shift { text += "⇧" }
        if let keyCode {
            text += Self.namedKeyCodes[keyCode] ?? "Key \(keyCode)"
        } else if let character {
            text += character
        }
        return text
    }
}

/// One Mac key → a sequence of calculator keys (identifiers of the model's `KeySpec`s).
struct KeyBinding: Codable, Identifiable, Hashable {
    var id = UUID()
    var trigger: KeyTrigger
    var keys: [String]
}

/// Holds and persists the key bindings of every model.
@MainActor
final class KeyBindingStore: ObservableObject {
    @Published private(set) var bindings: [CalculatorModel: [KeyBinding]] = [:]
    /// While the editor records a shortcut, the calculator window ignores key presses.
    @Published var isRecording = false

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        for model in CalculatorModel.allCases {
            bindings[model] = load(model) ?? Self.defaultBindings(for: model)
        }
    }

    func bindings(for model: CalculatorModel) -> [KeyBinding] {
        bindings[model] ?? []
    }

    /// Calculator keys for a Mac key event, or nil if nothing is bound to it.
    func keys(for event: NSEvent, model: CalculatorModel) -> [String]? {
        guard let trigger = KeyTrigger(event: event) else { return nil }
        return keys(for: trigger, model: model)
    }

    func keys(for trigger: KeyTrigger, model: CalculatorModel) -> [String]? {
        bindings(for: model).first { $0.trigger == trigger }?.keys
    }

    /// Adds or updates a binding. Another binding with the same trigger is replaced; returns it so the UI can say so.
    @discardableResult
    func save(_ binding: KeyBinding, for model: CalculatorModel) -> KeyBinding? {
        var list = bindings(for: model)
        let replaced = list.first { $0.trigger == binding.trigger && $0.id != binding.id }
        list.removeAll { $0.trigger == binding.trigger && $0.id != binding.id }
        if let index = list.firstIndex(where: { $0.id == binding.id }) {
            list[index] = binding
        } else {
            list.append(binding)
        }
        set(list, for: model)
        return replaced
    }

    func remove(_ binding: KeyBinding, for model: CalculatorModel) {
        set(bindings(for: model).filter { $0.id != binding.id }, for: model)
    }

    func restoreDefaults(for model: CalculatorModel) {
        set(Self.defaultBindings(for: model), for: model)
    }

    private func set(_ list: [KeyBinding], for model: CalculatorModel) {
        bindings[model] = list
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: Self.storageKey(model))
        }
    }

    private func load(_ model: CalculatorModel) -> [KeyBinding]? {
        guard let data = defaults.data(forKey: Self.storageKey(model)) else { return nil }
        return try? JSONDecoder().decode([KeyBinding].self, from: data)
    }

    private static func storageKey(_ model: CalculatorModel) -> String {
        "keyBindings.v1.\(model.rawValue)"
    }

    // MARK: Defaults

    static func defaultBindings(for model: CalculatorModel) -> [KeyBinding] {
        switch model {
        case .fx87DECW: return cwDefaults
        case .fx87DEX: return xDefaults
        }
    }

    private static func bind(_ trigger: KeyTrigger, _ keys: CalculatorKeyID...) -> KeyBinding {
        KeyBinding(trigger: trigger, keys: keys.map(\.identifier))
    }

    private static func bind(_ trigger: KeyTrigger, _ keys: FX87DEXKeyID...) -> KeyBinding {
        KeyBinding(trigger: trigger, keys: keys.map(\.rawValue))
    }

    private static let cwDefaults: [KeyBinding] = [
        bind(.keyCode(36), CalculatorKeyID.execute),
        bind(.keyCode(76), CalculatorKeyID.execute),
        bind(.keyCode(51), CalculatorKeyID.delete),
        bind(.keyCode(53), CalculatorKeyID.allClear),
        bind(.keyCode(123), CalculatorKeyID.cursorLeft),
        bind(.keyCode(124), CalculatorKeyID.cursorRight),
        bind(.keyCode(125), CalculatorKeyID.cursorDown),
        bind(.keyCode(126), CalculatorKeyID.cursorUp)
    ] + (0...9).map { bind(.character("\($0)"), CalculatorKeyID.digit($0)) } + [
        bind(.character(","), CalculatorKeyID.decimalSeparator),
        bind(.character("."), CalculatorKeyID.decimalSeparator),
        bind(.character("+"), CalculatorKeyID.add),
        bind(.character("-"), CalculatorKeyID.subtract),
        bind(.character("*"), CalculatorKeyID.multiply),
        bind(.character("/"), CalculatorKeyID.divide),
        bind(.character("("), CalculatorKeyID.openParenthesis),
        bind(.character(")"), CalculatorKeyID.closeParenthesis),
        bind(.character("^"), CalculatorKeyID.power),
        bind(.character(";"), CalculatorKeyID.shift, .closeParenthesis),
        bind(.character("x"), CalculatorKeyID.variableX),
        bind(.character("p"), CalculatorKeyID.shift, .digit(7)),
        bind(.character("e"), CalculatorKeyID.exponent),
        bind(.character("s"), CalculatorKeyID.sin),
        bind(.character("c"), CalculatorKeyID.cos),
        bind(.character("t"), CalculatorKeyID.tan),
        bind(.character("r"), CalculatorKeyID.squareRoot),
        bind(.character("l"), CalculatorKeyID.logBase),
        bind(.character("a"), CalculatorKeyID.ans),
        bind(.character("="), CalculatorKeyID.execute)
    ]

    private static let xDigits: [FX87DEXKeyID] = [.digit0, .digit1, .digit2, .digit3, .digit4, .digit5, .digit6, .digit7, .digit8, .digit9]

    private static let xDefaults: [KeyBinding] = [
        bind(.keyCode(36), FX87DEXKeyID.equals),
        bind(.keyCode(76), FX87DEXKeyID.equals),
        bind(.keyCode(51), FX87DEXKeyID.delete),
        bind(.keyCode(53), FX87DEXKeyID.allClear),
        bind(.keyCode(123), FX87DEXKeyID.cursorLeft),
        bind(.keyCode(124), FX87DEXKeyID.cursorRight),
        bind(.keyCode(125), FX87DEXKeyID.cursorDown),
        bind(.keyCode(126), FX87DEXKeyID.cursorUp)
    ] + (0...9).map { bind(.character("\($0)"), xDigits[$0]) } + [
        bind(.character(","), FX87DEXKeyID.decimalSeparator),
        bind(.character("."), FX87DEXKeyID.decimalSeparator),
        bind(.character("+"), FX87DEXKeyID.add),
        bind(.character("-"), FX87DEXKeyID.subtract),
        bind(.character("*"), FX87DEXKeyID.multiply),
        bind(.character("/"), FX87DEXKeyID.divide),
        bind(.character("("), FX87DEXKeyID.openParenthesis),
        bind(.character(")"), FX87DEXKeyID.closeParenthesis),
        bind(.character("^"), FX87DEXKeyID.power),
        bind(.character(";"), FX87DEXKeyID.shift, .closeParenthesis),
        bind(.character("x"), FX87DEXKeyID.variableX),
        bind(.character("p"), FX87DEXKeyID.shift, .exponent),
        bind(.character("e"), FX87DEXKeyID.exponent),
        bind(.character("s"), FX87DEXKeyID.sin),
        bind(.character("c"), FX87DEXKeyID.cos),
        bind(.character("t"), FX87DEXKeyID.tan),
        bind(.character("r"), FX87DEXKeyID.squareRoot),
        bind(.character("l"), FX87DEXKeyID.logBase),
        bind(.character("n"), FX87DEXKeyID.ln),
        bind(.character("a"), FX87DEXKeyID.ans),
        bind(.character("="), FX87DEXKeyID.equals)
    ]
}

/// Detects a tap of the Mac Shift key on its own: pressed and released with no other key or modifier in between.
/// Typing a shifted character (e.g. "*" on a German keyboard) is therefore not a tap.
struct ShiftTapDetector {
    static let settingKey = "shiftTapPressesShift"

    private var armed = false

    /// Feed every flagsChanged event; returns true when a Shift tap completes.
    mutating func flagsChanged(_ flags: NSEvent.ModifierFlags) -> Bool {
        let modifiers = flags.intersection([.shift, .control, .option, .command])
        if modifiers == .shift {
            armed = true
            return false
        }
        defer { armed = false }
        return modifiers.isEmpty && armed
    }

    /// Feed every keyDown event: a key pressed while Shift is held cancels the tap.
    mutating func keyDown() {
        armed = false
    }
}
