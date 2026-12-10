/// Minimal QR Code encoder (byte mode, error correction level L), for versions 1–11.
struct QRCode {
    let version: Int
    let size: Int
    private(set) var modules: [[Bool]]
    private var isFunction: [[Bool]]

    private static let eccPerBlock = [-1, 7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20]
    private static let blockCount = [-1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4]

    /// Encodes text; returns nil if it does not fit the version.
    init?(text: String, version: Int) {
        guard (1...11).contains(version) else { return nil }
        self.version = version
        size = version * 4 + 17
        modules = Array(repeating: Array(repeating: false, count: size), count: size)
        isFunction = modules

        let bytes = Array(text.utf8)
        let capacity = Self.dataCodewords(version: version)
        var bits: [Bool] = []
        func append(_ value: Int, _ count: Int) {
            for i in stride(from: count - 1, through: 0, by: -1) { bits.append((value >> i) & 1 == 1) }
        }
        append(0b0100, 4)
        append(bytes.count, version < 10 ? 8 : 16)
        for byte in bytes { append(Int(byte), 8) }
        guard bits.count <= capacity * 8 else { return nil }
        append(0, min(4, capacity * 8 - bits.count))
        append(0, (8 - bits.count % 8) % 8)
        var data: [UInt8] = stride(from: 0, to: bits.count, by: 8).map { start in
            (0..<8).reduce(UInt8(0)) { $0 << 1 | (bits[start + $1] ? 1 : 0) }
        }
        var pad: UInt8 = 0xEC
        while data.count < capacity {
            data.append(pad)
            pad = pad == 0xEC ? 0x11 : 0xEC
        }

        drawFunctionPatterns()
        let codewords = addErrorCorrection(data)
        placeData(codewords)
        applyMask()
        drawFormatBits()
    }

    func isDark(_ x: Int, _ y: Int) -> Bool { modules[y][x] }

    // MARK: Capacity

    private static func rawDataModules(_ version: Int) -> Int {
        var result = (16 * version + 128) * version + 64
        if version >= 2 {
            let alignments = version / 7 + 2
            result -= (25 * alignments - 10) * alignments - 55
            if version >= 7 { result -= 36 }
        }
        return result
    }

    private static func dataCodewords(version: Int) -> Int {
        rawDataModules(version) / 8 - eccPerBlock[version] * blockCount[version]
    }

    // MARK: Function patterns

    private mutating func setFunction(_ x: Int, _ y: Int, _ dark: Bool) {
        modules[y][x] = dark
        isFunction[y][x] = true
    }

    private var alignmentPositions: [Int] {
        guard version > 1 else { return [] }
        let count = version / 7 + 2
        let step = (version * 4 + count * 2 + 1) / (count * 2 - 2) * 2
        var result = [6]
        var position = size - 7
        while result.count < count {
            result.insert(position, at: 1)
            position -= step
        }
        return result
    }

    private mutating func drawFunctionPatterns() {
        for i in 0..<size {
            setFunction(6, i, i % 2 == 0)
            setFunction(i, 6, i % 2 == 0)
        }
        drawFinder(3, 3)
        drawFinder(size - 4, 3)
        drawFinder(3, size - 4)

        let positions = alignmentPositions
        for (i, ax) in positions.enumerated() {
            for (j, ay) in positions.enumerated() {
                let corner = (i == 0 && j == 0) || (i == 0 && j == positions.count - 1) || (i == positions.count - 1 && j == 0)
                if !corner { drawAlignment(ax, ay) }
            }
        }
        drawFormatBits()
        drawVersionBits()
    }

    private mutating func drawFinder(_ cx: Int, _ cy: Int) {
        for dy in -4...4 {
            for dx in -4...4 {
                let x = cx + dx, y = cy + dy
                guard x >= 0, x < size, y >= 0, y < size else { continue }
                let distance = max(abs(dx), abs(dy))
                setFunction(x, y, distance != 2 && distance != 4)
            }
        }
    }

    private mutating func drawAlignment(_ cx: Int, _ cy: Int) {
        for dy in -2...2 {
            for dx in -2...2 {
                setFunction(cx + dx, cy + dy, max(abs(dx), abs(dy)) != 1)
            }
        }
    }

    private static let mask = 0

    private mutating func drawFormatBits() {
        let data = (0b01 << 3) | Self.mask // ECC level L = 01
        var remainder = data
        for _ in 0..<10 { remainder = (remainder << 1) ^ ((remainder >> 9) * 0x537) }
        let bits = ((data << 10) | remainder) ^ 0x5412
        func bit(_ i: Int) -> Bool { (bits >> i) & 1 == 1 }

        for i in 0...5 { setFunction(8, i, bit(i)) }
        setFunction(8, 7, bit(6))
        setFunction(8, 8, bit(7))
        setFunction(7, 8, bit(8))
        for i in 9..<15 { setFunction(14 - i, 8, bit(i)) }
        for i in 0..<8 { setFunction(size - 1 - i, 8, bit(i)) }
        for i in 8..<15 { setFunction(8, size - 15 + i, bit(i)) }
        setFunction(8, size - 8, true)
    }

    private mutating func drawVersionBits() {
        guard version >= 7 else { return }
        var remainder = version
        for _ in 0..<12 { remainder = (remainder << 1) ^ ((remainder >> 11) * 0x1F25) }
        let bits = (version << 12) | remainder
        for i in 0..<18 {
            let dark = (bits >> i) & 1 == 1
            let a = size - 11 + i % 3
            let b = i / 3
            setFunction(a, b, dark)
            setFunction(b, a, dark)
        }
    }

    // MARK: Error correction

    private func addErrorCorrection(_ data: [UInt8]) -> [UInt8] {
        let blocks = Self.blockCount[version]
        let ecc = Self.eccPerBlock[version]
        let rawCodewords = Self.rawDataModules(version) / 8
        let shortBlocks = blocks - rawCodewords % blocks
        let shortLength = rawCodewords / blocks
        let divisor = Self.reedSolomonDivisor(degree: ecc)

        var dataBlocks: [[UInt8]] = []
        var eccBlocks: [[UInt8]] = []
        var k = 0
        for i in 0..<blocks {
            let length = shortLength - ecc + (i < shortBlocks ? 0 : 1)
            let block = Array(data[k..<(k + length)])
            k += length
            dataBlocks.append(block)
            eccBlocks.append(Self.reedSolomonRemainder(block, divisor: divisor))
        }

        var result: [UInt8] = []
        let maxData = dataBlocks.map(\.count).max() ?? 0
        for i in 0..<maxData {
            for block in dataBlocks where i < block.count { result.append(block[i]) }
        }
        for i in 0..<ecc {
            for block in eccBlocks { result.append(block[i]) }
        }
        return result
    }

    private static func multiply(_ x: UInt8, _ y: UInt8) -> UInt8 {
        var z = 0
        for i in stride(from: 7, through: 0, by: -1) {
            z = (z << 1) ^ ((z >> 7) * 0x11D)
            z ^= ((Int(y) >> i) & 1) * Int(x)
        }
        return UInt8(z & 0xFF)
    }

    private static func reedSolomonDivisor(degree: Int) -> [UInt8] {
        var result = Array(repeating: UInt8(0), count: degree)
        result[degree - 1] = 1
        var root: UInt8 = 1
        for _ in 0..<degree {
            for j in 0..<degree {
                result[j] = multiply(result[j], root)
                if j + 1 < degree { result[j] ^= result[j + 1] }
            }
            root = multiply(root, 0x02)
        }
        return result
    }

    private static func reedSolomonRemainder(_ data: [UInt8], divisor: [UInt8]) -> [UInt8] {
        var result = Array(repeating: UInt8(0), count: divisor.count)
        for byte in data {
            let factor = byte ^ result.removeFirst()
            result.append(0)
            for i in 0..<result.count { result[i] ^= multiply(divisor[i], factor) }
        }
        return result
    }

    // MARK: Data placement

    private mutating func placeData(_ codewords: [UInt8]) {
        var bitIndex = 0
        let totalBits = codewords.count * 8
        var right = size - 1
        while right >= 1 {
            if right == 6 { right = 5 }
            for vertical in 0..<size {
                for j in 0..<2 {
                    let x = right - j
                    let upward = ((right + 1) & 2) == 0
                    let y = upward ? size - 1 - vertical : vertical
                    if !isFunction[y][x], bitIndex < totalBits {
                        modules[y][x] = (codewords[bitIndex >> 3] >> (7 - (bitIndex & 7))) & 1 == 1
                        bitIndex += 1
                    }
                }
            }
            right -= 2
        }
    }

    private mutating func applyMask() {
        for y in 0..<size {
            for x in 0..<size where !isFunction[y][x] && (x + y) % 2 == 0 {
                modules[y][x].toggle()
            }
        }
    }
}

/// QR Code screen (SHIFT + x). The code links to the CASIO getting-started page.
final class QRCodeScreen: Screen {
    private let version: Int

    init(core: CalculatorCore) {
        version = core.settings.qrVersion
    }

    var showsStatusBar: Bool { false }

    func handle(_ event: KeyEvent, core: CalculatorCore) -> Bool {
        switch event.key {
        case .ok, .execute, .allClear, .back:
            core.pop(self)
        default:
            break
        }
        return true
    }

    func render(_ canvas: inout PixelCanvas, core: CalculatorCore) {
        let scale = version == 3 ? 2 : 1
        let size = version * 4 + 17
        Self.drawQRCode(StartScreen.url, version: version, canvas: &canvas,
                        x: (PixelCanvas.width - size * scale) / 2, y: (PixelCanvas.height - size * scale) / 2, scale: scale)
    }

    static func drawQRCode(_ text: String, version: Int, canvas: inout PixelCanvas, x: Int, y: Int, scale: Int = 1) {
        guard let code = QRCode(text: text, version: version) else { return }
        for row in 0..<code.size {
            for column in 0..<code.size where code.isDark(column, row) {
                canvas.fillRect(x: x + column * scale, y: y + row * scale, width: scale, height: scale)
            }
        }
    }
}
