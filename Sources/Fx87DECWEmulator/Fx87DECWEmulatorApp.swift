import AppKit
import SwiftUI

@main
struct Fx87DECWEmulatorApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            CalculatorWindow()
                .environmentObject(appState)
                .environmentObject(appState.keyBindings)
                .frame(minWidth: 300, minHeight: 600)
        }
        .defaultSize(width: 440, height: 900)
        .commands {
            CommandMenu("Calculator") {
                ForEach(Array(CalculatorModel.allCases.enumerated()), id: \.element) { index, model in
                    Toggle(model.displayName, isOn: Binding(
                        get: { appState.model == model },
                        set: { if $0 { appState.model = model } }
                    ))
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }

                Divider()

                Button("Key Bindings…") { AppState.openSettings() }
                    .keyboardShortcut(",", modifiers: [.command, .shift])
            }
        }

        Settings {
            KeyBindingsView()
                .environmentObject(appState)
                .environmentObject(appState.keyBindings)
        }
    }
}

// MARK: - App state

/// Selected model, one engine per model (each keeps its own state when you switch), and the key bindings.
@MainActor
final class AppState: ObservableObject {
    @Published var model: CalculatorModel {
        didSet { UserDefaults.standard.set(model.rawValue, forKey: Self.modelKey) }
    }
    let controllers: [CalculatorModel: CalculatorController]
    let keyBindings = KeyBindingStore()

    private static let modelKey = "selectedModel"

    init() {
        model = UserDefaults.standard.string(forKey: Self.modelKey).flatMap(CalculatorModel.init(rawValue:)) ?? .fx87DECW
        controllers = Dictionary(uniqueKeysWithValues: CalculatorModel.allCases.map { ($0, CalculatorController(model: $0)) })
    }

    var controller: CalculatorController { controllers[model]! }

    static func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

// MARK: - Controller

/// Application adapter: owns the engine, forwards key events and publishes the latest LCD frame.
@MainActor
final class CalculatorController: ObservableObject {
    let model: CalculatorModel
    @Published private(set) var displayFrame: CalculatorDisplayFrame
    /// SHIFT is active: the keypad shows every key's SHIFT function.
    @Published private(set) var isShifted = false
    private let core = CalculatorCore()
    private let xAdapter = FX87DEXAdapter()
    private var powerOffTimer: Timer?

    init(model: CalculatorModel) {
        self.model = model
        displayFrame = core.displayFrame
        restartPowerOffTimer()
    }

    /// Presses a key of this model by its identifier. Unknown identifiers are ignored.
    func press(_ identifier: String) {
        switch model {
        case .fx87DECW:
            guard let key = CalculatorKeyID(identifier: identifier) else { return }
            core.press(key)
        case .fx87DEX:
            guard let key = FX87DEXKeyID(rawValue: identifier) else { return }
            xAdapter.press(key, core: core)
        }
        displayFrame = core.displayFrame
        isShifted = core.isShifted
        restartPowerOffTimer()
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
        isShifted = core.isShifted
    }
}

// MARK: - Window

private struct CalculatorWindow: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var keyBindings: KeyBindingStore
    @AppStorage(ShiftTapDetector.settingKey) private var shiftTapPressesShift = true
    @State private var keyMonitor: Any?
    @State private var flagsMonitor: Any?
    @State private var window = WindowReference()
    @State private var shiftTap = ShiftTapReference()

    var body: some View {
        CalculatorScreen(controller: appState.controller)
            .id(appState.model)
            .background(Palette.window)
            .background(WindowAccessor(reference: window))
            .navigationTitle(appState.model.displayName)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Picker(selection: $appState.model) {
                        ForEach(CalculatorModel.allCases) { Text($0.displayName).tag($0) }
                    } label: {
                        Label("Calculator Model", systemImage: "rectangle.2.swap")
                    }
                    .pickerStyle(.menu)
                    .fixedSize()
                    .help("Switch calculator (⌘1, ⌘2)")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        AppState.openSettings()
                    } label: {
                        Label("Key Bindings", systemImage: "keyboard")
                    }
                    .help("Change and add keyboard bindings (⇧⌘,)")
                }
            }
            .onAppear {
                keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    shiftTap.detector.keyDown()
                    // Only the calculator window, and never while the editor records a shortcut.
                    guard !keyBindings.isRecording,
                          let calculatorWindow = window.window, event.window === calculatorWindow,
                          calculatorWindow.attachedSheet == nil,
                          let keys = keyBindings.keys(for: event, model: appState.model)
                    else { return event }
                    let controller = appState.controller
                    keys.forEach { controller.press($0) }
                    return nil
                }
                // Tapping the Mac Shift key on its own presses SHIFT on the calculator.
                flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
                    let tapped = shiftTap.detector.flagsChanged(event.modifierFlags)
                    if tapped, shiftTapPressesShift, !keyBindings.isRecording,
                       let calculatorWindow = window.window, event.window === calculatorWindow,
                       calculatorWindow.attachedSheet == nil {
                        appState.controller.press("shift")
                    }
                    return event
                }
            }
            .onDisappear {
                if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
                if let flagsMonitor { NSEvent.removeMonitor(flagsMonitor) }
                keyMonitor = nil
                flagsMonitor = nil
            }
    }
}

/// Draws the selected model's face, scaled to the window.
private struct CalculatorScreen: View {
    @ObservedObject var controller: CalculatorController

    var body: some View {
        GeometryReader { geometry in
            let bodySize = controller.model == .fx87DEX ? XLayout.bodySize : CWLayout.bodySize
            let scale = min(
                (geometry.size.width - 40) / bodySize.width,
                (geometry.size.height - 40) / bodySize.height
            )

            Group {
                switch controller.model {
                case .fx87DECW:
                    FX87DECWFace(scale: max(scale, 1), displayFrame: controller.displayFrame, isShifted: controller.isShifted) { controller.press($0) }
                case .fx87DEX:
                    FX87DEXFace(scale: max(scale, 1), displayFrame: controller.displayFrame, isShifted: controller.isShifted) { controller.press($0) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private final class ShiftTapReference {
    var detector = ShiftTapDetector()
}

/// Holds the calculator's NSWindow so the key monitor ignores other windows (e.g. Settings).
private final class WindowReference {
    weak var window: NSWindow?
}

private struct WindowAccessor: NSViewRepresentable {
    let reference: WindowReference

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { reference.window = view.window }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if reference.window == nil {
            DispatchQueue.main.async { reference.window = nsView.window }
        }
    }
}
