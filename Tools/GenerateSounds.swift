import Foundation

struct SeededGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> Double {
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 27
        let value = state &* 0x2545F4914F6CDD1D
        return (Double(value >> 11) / Double(1 << 53)) * 2 - 1
    }
}

enum Preset: String, CaseIterable {
    case linen, timber, glass, relay, pebble, paper, orbit
}

let sampleRate = 48_000
let outputRoot = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ??
    "Scrollable/Resources/Sounds", isDirectory: true)
try FileManager.default.createDirectory(
    at: outputRoot,
    withIntermediateDirectories: true
)

func envelope(_ time: Double, duration: Double, decay: Double) -> Double {
    let attack = min(time / 0.0015, 1)
    let release = max((duration - time) / 0.006, 0)
    return attack * min(release, 1) * exp(-time * decay)
}

func samples(
    preset: Preset,
    variation: Int
) -> [Double] {
    let duration: Double
    switch preset {
    case .linen, .paper: duration = 0.042
    case .timber, .pebble: duration = 0.052
    case .glass, .orbit: duration = 0.058
    case .relay: duration = 0.036
    }
    let count = Int(Double(sampleRate) * duration)
    let pitch = 1 + (Double(variation) - 1) * 0.035
    var random = SeededGenerator(
        seed: UInt64(preset.rawValue.utf8.reduce(17) {
            ($0 &* 31) &+ UInt64($1)
        }) &+ UInt64(variation * 997)
    )
    var previousNoise = 0.0

    var output = (0..<count).map { index -> Double in
        let t = Double(index) / Double(sampleRate)
        let noise = random.next()
        let softenedNoise = previousNoise * 0.72 + noise * 0.28
        previousNoise = softenedNoise
        let value: Double

        switch preset {
        case .linen:
            value = (
                softenedNoise * 0.48 +
                sin(2 * .pi * 1_180 * pitch * t) * 0.24
            ) * envelope(t, duration: duration, decay: 72)
        case .timber:
            value = (
                sin(2 * .pi * 410 * pitch * t) * 0.72 +
                sin(2 * .pi * 825 * pitch * t) * 0.22 +
                softenedNoise * 0.12
            ) * envelope(t, duration: duration, decay: 64)
        case .glass:
            value = (
                sin(2 * .pi * 2_450 * pitch * t) * 0.55 +
                sin(2 * .pi * 3_820 * pitch * t) * 0.31 +
                sin(2 * .pi * 5_150 * pitch * t) * 0.12
            ) * envelope(t, duration: duration, decay: 52)
        case .relay:
            let impulse = t < 0.0045 ? (noise > 0 ? 0.75 : -0.75) : 0
            value = (
                impulse +
                sin(2 * .pi * 1_050 * pitch * t) * 0.34
            ) * envelope(t, duration: duration, decay: 105)
        case .pebble:
            value = (
                sin(2 * .pi * 285 * pitch * t) * 0.58 +
                softenedNoise * 0.38
            ) * envelope(t, duration: duration, decay: 78)
        case .paper:
            let highNoise = noise - softenedNoise
            value = (
                highNoise * 0.66 +
                sin(2 * .pi * 1_650 * pitch * t) * 0.11
            ) * envelope(t, duration: duration, decay: 92)
        case .orbit:
            let start = 1_250 * pitch
            let end = 2_900 * pitch
            let frequency = start + (end - start) * (t / duration)
            value = (
                sin(2 * .pi * frequency * t) * 0.62 +
                sin(2 * .pi * frequency * 1.51 * t) * 0.16
            ) * envelope(t, duration: duration, decay: 58)
        }
        return value
    }

    let rms = sqrt(output.reduce(0) { $0 + $1 * $1 } / Double(output.count))
    let peak = output.map(abs).max() ?? 1
    let gain = min(0.68 / max(peak, 0.0001), 0.105 / max(rms, 0.0001))
    output = output.map { min(max($0 * gain, -0.75), 0.75) }
    return output
}

func append<T: FixedWidthInteger>(
    _ value: T,
    to data: inout Data
) {
    var littleEndian = value.littleEndian
    withUnsafeBytes(of: &littleEndian) { bytes in
        data.append(contentsOf: bytes)
    }
}

func writeWAV(_ values: [Double], to url: URL) throws {
    let byteCount = UInt32(values.count * MemoryLayout<Int16>.size)
    var data = Data()
    data.append(contentsOf: Array("RIFF".utf8))
    append(UInt32(36) + byteCount, to: &data)
    data.append(contentsOf: Array("WAVEfmt ".utf8))
    append(UInt32(16), to: &data)
    append(UInt16(1), to: &data)
    append(UInt16(1), to: &data)
    append(UInt32(sampleRate), to: &data)
    append(UInt32(sampleRate * 2), to: &data)
    append(UInt16(2), to: &data)
    append(UInt16(16), to: &data)
    data.append(contentsOf: Array("data".utf8))
    append(byteCount, to: &data)
    for value in values {
        append(Int16(value * Double(Int16.max)), to: &data)
    }
    try data.write(to: url, options: .atomic)
}

for preset in Preset.allCases {
    for variation in 0..<3 {
        let url = outputRoot.appendingPathComponent(
            "\(preset.rawValue)-\(variation + 1).wav"
        )
        try writeWAV(
            samples(preset: preset, variation: variation),
            to: url
        )
        print(url.path)
    }
}
