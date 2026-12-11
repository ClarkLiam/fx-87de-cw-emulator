import AppKit
import SwiftUI

extension CalculatorModel {
    /// The model's physical keys, for picking binding targets.
    var keyOptions: [KeyOption] {
        switch self {
        case .fx87DECW: return CWKeyMap.keyOptions
        case .fx87DEX: return XKeyMap.keyOptions
        }
    }

    func keyName(_ identifier: String) -> String {
        keyOptions.first { $0.id == identifier }?.name ?? identifier
    }
}

/// Settings tab: view, change, add and remove Mac keyboard bindings per calculator model.
struct KeyBindingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var store: KeyBindingStore
    @State private var model: CalculatorModel?
    @State private var draft: KeyBinding?
    @State private var notice: String?
    @AppStorage(ShiftTapDetector.settingKey) private var shiftTapPressesShift = true

    private var selectedModel: CalculatorModel { model ?? appState.model }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("Calculator", selection: Binding(get: { selectedModel }, set: { model = $0 })) {
                    ForEach(CalculatorModel.allCases) { Text($0.displayName).tag($0) }
                }
                .fixedSize()
                Spacer()
                Button("Restore Defaults") {
                    store.restoreDefaults(for: selectedModel)
                    notice = "Restored the default bindings for the \(selectedModel.displayName)."
                }
            }

            Text("Each Mac key presses one or more calculator keys in order, e.g. Shift then 7. ⌘ shortcuts can't be bound.")
                .font(.callout)
                .foregroundStyle(.secondary)

            Toggle("Tap ⇧ Shift on its own to press SHIFT on the calculator", isOn: $shiftTapPressesShift)

            List {
                ForEach(store.bindings(for: selectedModel)) { binding in
                    KeyBindingRow(binding: binding, model: selectedModel) { updated in
                        if let replaced = store.save(updated, for: selectedModel) {
                            notice = "\(replaced.trigger.displayName) was bound to \(names(replaced.keys)); that binding was replaced."
                        }
                    } onDelete: {
                        store.remove(binding, for: selectedModel)
                    }
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
            .frame(minHeight: 320)

            HStack {
                Button {
                    draft = KeyBinding(trigger: .character(""), keys: [])
                } label: {
                    Label("Add Binding", systemImage: "plus")
                }
                if let notice {
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(20)
        .frame(minWidth: 560, minHeight: 480)
        .sheet(item: $draft) { binding in
            NewKeyBindingSheet(binding: binding, model: selectedModel) { created in
                if let replaced = store.save(created, for: selectedModel) {
                    notice = "\(replaced.trigger.displayName) was bound to \(names(replaced.keys)); that binding was replaced."
                } else {
                    notice = nil
                }
            }
            .environmentObject(store)
        }
    }

    private func names(_ keys: [String]) -> String {
        keys.map(selectedModel.keyName).joined(separator: " → ")
    }
}

private struct KeyBindingRow: View {
    let binding: KeyBinding
    let model: CalculatorModel
    let onChange: (KeyBinding) -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ShortcutRecorder(trigger: Binding(
                get: { binding.trigger },
                set: { trigger in
                    guard let trigger else { return }
                    var updated = binding
                    updated.trigger = trigger
                    onChange(updated)
                }
            ))
            .frame(width: 150, alignment: .leading)

            Image(systemName: "arrow.right")
                .foregroundStyle(.secondary)

            KeySequenceEditor(keys: Binding(
                get: { binding.keys },
                set: { keys in
                    var updated = binding
                    updated.keys = keys
                    onChange(updated)
                }
            ), model: model)

            Spacer()

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Remove this binding")
        }
        .padding(.vertical, 2)
    }
}

private struct NewKeyBindingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var binding: KeyBinding
    @State private var trigger: KeyTrigger?
    let model: CalculatorModel
    let onAdd: (KeyBinding) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Key Binding").font(.headline)

            LabeledContent("Mac key") {
                ShortcutRecorder(trigger: $trigger)
            }
            LabeledContent("Calculator keys") {
                KeySequenceEditor(keys: $binding.keys, model: model)
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add") {
                    guard let trigger else { return }
                    binding.trigger = trigger
                    onAdd(binding)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(trigger == nil || binding.keys.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}

/// Shows a list of calculator keys as removable tokens plus a menu to append another.
private struct KeySequenceEditor: View {
    @Binding var keys: [String]
    let model: CalculatorModel

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(keys.enumerated()), id: \.offset) { index, key in
                HStack(spacing: 3) {
                    Text(model.keyName(key))
                    Button {
                        keys.remove(at: index)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Remove this key")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.accentColor.opacity(0.15)))
            }

            Menu {
                ForEach(model.keyOptions) { option in
                    Button(option.name) { keys.append(option.id) }
                }
            } label: {
                Image(systemName: "plus")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Add a calculator key")
        }
    }
}

/// Button that records the next key press as a trigger.
struct ShortcutRecorder: View {
    @Binding var trigger: KeyTrigger?
    @EnvironmentObject private var store: KeyBindingStore
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            isRecording ? stop() : start()
        } label: {
            Text(label)
                .frame(minWidth: 110)
                .foregroundStyle(isRecording ? Color.accentColor : .primary)
        }
        .help(isRecording ? "Press a key to bind, or click to cancel" : "Click, then press a key")
        .onDisappear { stop() }
    }

    private var label: String {
        if isRecording { return "Press a key…" }
        guard let trigger, trigger.keyCode != nil || !(trigger.character ?? "").isEmpty else { return "Record Key" }
        return trigger.displayName
    }

    private func start() {
        isRecording = true
        store.isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Let ⌘ shortcuts (⌘W, ⌘Q, …) through; they can't be bound.
            if event.modifierFlags.contains(.command) { return event }
            guard let recorded = KeyTrigger(event: event) else {
                NSSound.beep()
                return nil
            }
            trigger = recorded
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if isRecording { store.isRecording = false }
        isRecording = false
    }
}
