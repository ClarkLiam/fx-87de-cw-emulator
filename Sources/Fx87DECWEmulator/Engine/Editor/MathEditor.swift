/// Editable expression with a cursor that can move into template slots.
struct MathEditor: Equatable {
    static let maximumItems = 199

    private(set) var root: [MathItem] = []
    private(set) var path: [SlotRef] = []
    private(set) var index = 0
    /// Linear mode: only atoms, no templates.
    var isLinear: Bool
    /// INS pressed: the next template takes the operand after the cursor as its argument (Math),
    /// or overwrite mode is toggled (Linear).
    private(set) var captureNextOperand = false
    private(set) var overwrite = false

    private var undoStack: [Snapshot] = []
    private var redoSnapshot: Snapshot?

    private struct Snapshot: Equatable {
        var root: [MathItem]
        var path: [SlotRef]
        var index: Int
    }

    init(isLinear: Bool, items: [MathItem] = []) {
        self.isLinear = isLinear
        self.root = items
        self.index = items.count
    }

    var isEmpty: Bool { root.isEmpty }
    var cursor: CursorLocation { CursorLocation(path: path, index: index) }
    var itemCount: Int { Self.count(root) }

    private static func count(_ list: [MathItem]) -> Int {
        list.reduce(0) { total, item in
            if case .template(let t) = item { return total + 1 + t.slots.reduce(0) { $0 + count($1) } }
            return total + 1
        }
    }

    // MARK: Access helpers

    private static func list(in root: [MathItem], at path: ArraySlice<SlotRef>) -> [MathItem]? {
        guard let first = path.first else { return root }
        guard first.item < root.count, case .template(let template) = root[first.item],
              first.slot < template.slots.count else { return nil }
        return list(in: template.slots[first.slot], at: path.dropFirst())
    }

    private static func modify(_ list: inout [MathItem], at path: ArraySlice<SlotRef>, _ body: (inout [MathItem]) -> Void) {
        guard let first = path.first else {
            body(&list)
            return
        }
        guard first.item < list.count, case .template(var template) = list[first.item] else { return }
        modify(&template.slots[first.slot], at: path.dropFirst(), body)
        list[first.item] = .template(template)
    }

    var currentList: [MathItem] {
        Self.list(in: root, at: path[...]) ?? []
    }

    private mutating func modifyCurrent(_ body: (inout [MathItem]) -> Void) {
        Self.modify(&root, at: path[...], body)
    }

    private func template(at ref: SlotRef, parentPath: ArraySlice<SlotRef>) -> Template? {
        guard let parent = Self.list(in: root, at: parentPath), ref.item < parent.count,
              case .template(let template) = parent[ref.item] else { return nil }
        return template
    }

    // MARK: Undo

    private mutating func recordUndo() {
        undoStack.append(Snapshot(root: root, path: path, index: index))
        if undoStack.count > 30 { undoStack.removeFirst() }
        redoSnapshot = nil
    }

    /// TOOLS > Rückgängig machen. Pressing it again right after an undo restores the change.
    mutating func undo() {
        if let redo = redoSnapshot {
            undoStack.append(Snapshot(root: root, path: path, index: index))
            (root, path, index) = (redo.root, redo.path, redo.index)
            redoSnapshot = nil
            return
        }
        guard let last = undoStack.popLast() else { return }
        redoSnapshot = Snapshot(root: root, path: path, index: index)
        (root, path, index) = (last.root, last.path, last.index)
    }

    var canUndo: Bool { !undoStack.isEmpty || redoSnapshot != nil }

    // MARK: Editing

    mutating func setContents(_ items: [MathItem], cursorAtEnd: Bool = true) {
        root = items
        path = []
        index = cursorAtEnd ? items.count : 0
        captureNextOperand = false
    }

    mutating func clear() {
        if !root.isEmpty { recordUndo() }
        root = []
        path = []
        index = 0
        captureNextOperand = false
    }

    mutating func place(_ location: CursorLocation) {
        guard let list = Self.list(in: root, at: location.path[...]) else {
            path = []
            index = root.count
            return
        }
        path = location.path
        index = min(location.index, list.count)
    }

    /// Shift+DEL (INS).
    mutating func toggleInsertCapture() {
        if isLinear {
            overwrite.toggle()
        } else {
            captureNextOperand.toggle()
        }
    }

    mutating func insert(_ atom: Atom) {
        insert(atoms: [atom])
    }

    mutating func insert(atoms: [Atom]) {
        guard itemCount + atoms.count <= Self.maximumItems else { return }
        recordUndo()
        captureNextOperand = false
        let start = index
        let replace = overwrite && isLinear
        modifyCurrent { list in
            for (offset, atom) in atoms.enumerated() {
                let position = start + offset
                if replace, position < list.count {
                    list[position] = .atom(atom)
                } else {
                    list.insert(.atom(atom), at: position)
                }
            }
        }
        index += atoms.count
    }

    /// Inserts a natural-display template and moves the cursor into its first empty slot.
    mutating func insert(_ kind: TemplateKind, prefilled: [[MathItem]]? = nil) {
        guard !isLinear, itemCount + 1 <= Self.maximumItems else { return }
        recordUndo()
        var template = Template(kind, slots: prefilled)
        let insertAt = index
        var capturedCount = 0

        if captureNextOperand {
            let operand = Self.operandLength(in: currentList, from: index)
            if operand > 0 {
                template.slots[kind.captureSlot] = Array(currentList[index..<(index + operand)])
                capturedCount = operand
            }
            captureNextOperand = false
        }

        modifyCurrent { list in
            list.removeSubrange(insertAt..<(insertAt + capturedCount))
            list.insert(.template(template), at: insertAt)
        }

        // Cursor: first empty slot, or after the template if all slots are filled.
        if let emptySlot = template.slots.firstIndex(where: \.isEmpty) {
            path.append(SlotRef(item: insertAt, slot: emptySlot))
            index = 0
        } else {
            index = insertAt + 1
        }
    }

    /// Length of the operand starting at `start`: a number, a group in parentheses, a function call or a template.
    private static func operandLength(in list: [MathItem], from start: Int) -> Int {
        guard start < list.count else { return 0 }
        switch list[start] {
        case .template:
            return 1
        case .atom(let atom):
            switch atom {
            case .digit, .decimalPoint:
                var end = start
                while end < list.count, case .atom(let a) = list[end], a.isNumberStart { end += 1 }
                return end - start
            case .openParenthesis, .function:
                var level = 0
                var end = start
                while end < list.count {
                    if case .atom(let a) = list[end] {
                        switch a {
                        case .openParenthesis, .function, .power, .xRoot: level += 1
                        case .closeParenthesis:
                            level -= 1
                            if level == 0 { return end - start + 1 }
                        default: break
                        }
                    }
                    end += 1
                }
                return end - start
            case .variable, .pi, .euler, .ans, .constant:
                return 1
            default:
                return 0
            }
        }
    }

    /// DEL: deletes the item before the cursor.
    mutating func deleteBackward() {
        if index > 0 {
            let item = currentList[index - 1]
            if case .template(let template) = item, template.slots.contains(where: { !$0.isEmpty }) {
                // Step into the template instead of deleting its contents.
                moveLeft()
                return
            }
            recordUndo()
            let removeAt = index - 1
            modifyCurrent { $0.remove(at: removeAt) }
            index -= 1
            return
        }
        // At the start of a slot: remove the enclosing template, keeping its contents.
        guard let ref = path.last else { return }
        recordUndo()
        let parentPath = path.dropLast()
        guard let template = template(at: ref, parentPath: parentPath) else { return }
        let contents = template.slots.flatMap { $0 }
        path.removeLast()
        modifyCurrent { list in
            list.remove(at: ref.item)
            list.insert(contentsOf: contents, at: ref.item)
        }
        index = ref.item
    }

    // MARK: Cursor movement

    mutating func moveRight() {
        let list = currentList
        if index < list.count {
            if case .template = list[index] {
                path.append(SlotRef(item: index, slot: 0))
                index = 0
            } else {
                index += 1
            }
            return
        }
        guard let ref = path.popLast() else {
            index = 0 // wrap to the start
            return
        }
        if let template = template(at: ref, parentPath: path[...]), ref.slot + 1 < template.slots.count {
            path.append(SlotRef(item: ref.item, slot: ref.slot + 1))
            index = 0
        } else {
            index = ref.item + 1
        }
    }

    mutating func moveLeft() {
        let list = currentList
        if index > 0 {
            if case .template(let template) = list[index - 1] {
                let slot = template.slots.count - 1
                path.append(SlotRef(item: index - 1, slot: slot))
                index = template.slots[slot].count
            } else {
                index -= 1
            }
            return
        }
        guard let ref = path.popLast() else {
            index = list.count // wrap to the end
            return
        }
        if ref.slot > 0, let template = template(at: ref, parentPath: path[...]) {
            path.append(SlotRef(item: ref.item, slot: ref.slot - 1))
            index = template.slots[ref.slot - 1].count
        } else {
            index = ref.item
        }
    }

    /// ▲/▼ inside fractions: switch between numerator and denominator. Returns false if not applicable.
    @discardableResult
    mutating func moveVertically(up: Bool) -> Bool {
        for level in stride(from: path.count - 1, through: 0, by: -1) {
            let ref = path[level]
            guard let template = template(at: ref, parentPath: path[..<level]) else { continue }
            let (numerator, denominator): (Int, Int)
            switch template.kind {
            case .fraction: (numerator, denominator) = (0, 1)
            case .mixedFraction: (numerator, denominator) = (1, 2)
            case .summation, .product: (numerator, denominator) = (2, 1)
            default: continue
            }
            let target = up ? numerator : denominator
            guard ref.slot != target, ref.slot == (up ? denominator : numerator) else { continue }
            path = Array(path[..<level]) + [SlotRef(item: ref.item, slot: target)]
            index = min(index, template.slots[target].count)
            return true
        }
        return false
    }

    mutating func moveToStart() {
        path = []
        index = 0
    }

    mutating func moveToEnd() {
        path = []
        index = root.count
    }
}
