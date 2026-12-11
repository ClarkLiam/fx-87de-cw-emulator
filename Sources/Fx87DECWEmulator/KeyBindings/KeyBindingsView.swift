import AppKit
import SwiftUI

extension CalculatorModel {
    /// The model's physical keys, in keypad order.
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

/// Opens (or brings forward) the Key Bindings window.
struct OpenKeyBindingsButton: View {
    var title = "Key Bindings…"
    var systemImage: String?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button {
            openWindow(id: KeyBindingsView.windowID)
            NSApp.activate(ignoringOtherApps: true)
        } label: {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
    }
}

/// Window listing every calculator key with the Mac keys bound to it, plus multi-key sequences.
struct KeyBindingsView: View {
    static let windowID = "keyBindings"

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var store: KeyBindingStore
    @AppStorage(ShiftTapDetector.settingKey) private var shiftTapPressesShift = true
    @State private var model: CalculatorModel?
    @State private var search = ""
    @State private var draft: KeyBinding?
    @State private var notice: String?

    private var selectedModel: CalculatorModel { model ?? appState.model }
    private var bindings: [KeyBinding] { store.bindings(for: selectedModel) }

    private var filteredKeys: [KeyOption] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return selectedModel.keyOptions }
        return selectedModel.keyOptions.filter { option in
            option.name.localizedCaseInsensitiveContains(query)
                || (option.shiftLegend?.localizedCaseInsensitiveContains(query) ?? false)
                || singleKeyBindings(for: option.id).contains { $0.trigger.displayName.localizedCaseInsensitiveContains(query) }
        }
    }

    /// Bindings that press exactly this one key.
    private func singleKeyBindings(for key: String) -> [KeyBinding] {
        bindings.filter { $0.keys == [key] }
    }

    private var sequences: [KeyBinding] {
        bindings.filter { $0.keys.count != 1 }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(16)

            Divider()

            List {
                Section {
                    ForEach(filteredKeys) { option in
                        KeyRow(option: option, bindings: singleKeyBindings(for: option.id)) { trigger in
                            save(KeyBinding(trigger: trigger, keys: [option.id]))
                        } onRemove: { binding in
                            store.remove(binding, for: selectedModel)
                            notice = nil
                        }
                    }
                } header: {
                    HStack {
                        Text("Calculator key").frame(width: 190, alignment: .leading)
                        Text("Mac keyboard")
                    }
                }

                Section {
                    if sequences.isEmpty {
                        Text("None").foregroundStyle(.secondary)
                    }
                    ForEach(sequences) { binding in
                        SequenceRow(binding: binding, model: selectedModel) { updated in
                            save(updated)
                        } onDelete: {
                            store.remove(binding, for: selectedModel)
                        }
                    }
                    Button {
                        draft = KeyBinding(trigger: .character(""), keys: [])
                    } label: {
                        Label("Add Sequence…", systemImage: "plus")
                    }
                    .buttonStyle(.borderless)
                } header: {
                    Text("Key sequences: one Mac key presses several calculator keys, e.g. SHIFT then 7")
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
        .frame(minWidth: 560, minHeight: 480)
        .navigationTitle("Key Bindings: \(selectedModel.displayName)")
        .searchable(text: $search, placement: .toolbar, prompt: "Search keys")
        .sheet(item: $draft) { binding in
            NewSequenceSheet(binding: binding, model: selectedModel) { save($0) }
                .environmentObject(store)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker("Calculator", selection: Binding(get: { selectedModel }, set: { model = $0 })) {
                    ForEach(CalculatorModel.allCases) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()

                Spacer()

                Button("Restore Defaults") {
                    store.restoreDefaults(for: selectedModel)
                    notice = "Restored the default bindings for the \(selectedModel.displayName)."
                }
            }

            Toggle("Tap ⇧ Shift on its own to press SHIFT on the calculator", isOn: $shiftTapPressesShift)

            Text(notice ?? "Click + next to a key, then press the Mac key to use. A key can have several Mac keys; ⌘ shortcuts can't be bound.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }

    private func save(_ binding: KeyBinding) {
        if let replaced = store.save(binding, for: selectedModel) {
            let names = replaced.keys.map(selectedModel.keyName).joined(separator: " → ")
            notice = "\(replaced.trigger.displayName) was bound to \(names). It now presses \(binding.keys.map(selectedModel.keyName).joined(separator: " → "))."
        } else {
            notice = nil
        }
    }
}

// MARK: - Rows

private struct KeyRow: View {
    let option: KeyOption
    let bindings: [KeyBinding]
    let onAdd: (KeyTrigger) -> Void
    let onRemove: (KeyBinding) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(option.name)
                if let shift = option.shiftLegend {
                    Text("SHIFT: \(shift)")
                        .font(.caption)
                        .foregroundStyle(.blue)
                }
            }
            .frame(width: 190, alignment: .leading)

            if bindings.isEmpty {
                Text("—").foregroundStyle(.tertiary)
            }
            ForEach(bindings) { binding in
                TriggerChip(trigger: binding.trigger) { onRemove(binding) }
            }

            RecordButton(onRecord: onAdd)

            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}

private struct SequenceRow: View {
    let binding: KeyBinding
    let model: CalculatorModel
    let onChange: (KeyBinding) -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            RecordButton(title: binding.trigger.displayName) { trigger in
                var updated = binding
                updated.trigger = trigger
                onChange(updated)
            }
            .frame(minWidth: 90, alignment: .leading)

            Image(systemName: "arrow.right").foregroundStyle(.secondary)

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
            .help("Remove this sequence")
        }
        .padding(.vertical, 2)
    }
}

private struct TriggerChip: View {
    let trigger: KeyTrigger
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 3) {
            Text(trigger.displayName)
                .font(.system(.body, design: .monospaced))
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("Remove \(trigger.displayName)")
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 5).fill(Color.secondary.opacity(0.15)))
        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.secondary.opacity(0.35)))
    }
}

private struct NewSequenceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var binding: KeyBinding
    @State private var trigger: KeyTrigger?
    let model: CalculatorModel
    let onAdd: (KeyBinding) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Key Sequence").font(.headline)

            LabeledContent("Mac key") {
                RecordButton(title: trigger?.displayName ?? "Record Key") { trigger = $0 }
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
        .frame(width: 480)
    }
}

/// Calculator keys as removable tokens plus a menu to append another.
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

/// Button that records the next key press. With no title it shows as a small "+".
struct RecordButton: View {
    var title: String?
    let onRecord: (KeyTrigger) -> Void
    @EnvironmentObject private var store: KeyBindingStore
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            isRecording ? stop() : start()
        } label: {
            if isRecording {
                Text("Press a key…").foregroundStyle(Color.accentColor)
            } else if let title {
                Text(title).font(.system(.body, design: .monospaced))
            } else {
                Image(systemName: "plus")
            }
        }
        .buttonStyle(.bordered)
        .controlSize(title == nil && !isRecording ? .small : .regular)
        .help(isRecording ? "Press a key to bind, or click to cancel" : "Click, then press a Mac key")
        .onDisappear { stop() }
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
            stop()
            onRecord(recorded)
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
