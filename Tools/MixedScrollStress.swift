import Darwin
import Foundation

struct Options {
    var duration: TimeInterval = 30 * 60
    var sampleInterval: TimeInterval = 5 * 60

    init(arguments: [String]) {
        var index = 1
        while index < arguments.count {
            switch arguments[index] {
            case "--duration" where index + 1 < arguments.count:
                duration = Double(arguments[index + 1]) ?? duration
                index += 2
            case "--sample-interval" where index + 1 < arguments.count:
                sampleInterval = Double(arguments[index + 1]) ?? sampleInterval
                index += 2
            default:
                index += 1
            }
        }
        duration = max(duration, 1)
        sampleInterval = min(max(sampleInterval, 1), duration)
    }
}

func residentBytes() -> UInt64 {
    var information = mach_task_basic_info()
    var count = mach_msg_type_number_t(
        MemoryLayout<mach_task_basic_info>.size /
            MemoryLayout<natural_t>.size
    )
    let result = withUnsafeMutablePointer(to: &information) { pointer in
        pointer.withMemoryRebound(
            to: integer_t.self,
            capacity: Int(count)
        ) { rebound in
            task_info(
                mach_task_self_,
                task_flavor_t(MACH_TASK_BASIC_INFO),
                rebound,
                &count
            )
        }
    }
    return result == KERN_SUCCESS ? information.resident_size : 0
}

func rawEvent(index: Int, timestamp: TimeInterval) -> RawScrollEvent {
    let cycle = index % 2_400
    let direction = cycle < 1_150 ? 1.0 : -1.0
    let isMouse = cycle >= 1_900 && cycle < 2_150
    let isMomentum = cycle >= 1_150 && cycle < 1_900
    let horizontalDominant = cycle >= 2_150 && cycle < 2_250
    let endsGesture = cycle == 1_149 || cycle == 1_899 || cycle == 2_149
    let magnitude = 0.8 + Double((index * 37) % 65) / 10
    let vertical = endsGesture ? 0 : magnitude * direction
    return RawScrollEvent(
        horizontalDelta: horizontalDominant ? vertical * 2 : vertical * 0.08,
        verticalDelta: vertical,
        pointVerticalDelta: isMouse ? 0 : vertical,
        lineVerticalDelta: isMouse ? direction : 0,
        location: .zero,
        isContinuous: !isMouse,
        gesturePhase: endsGesture ? .ended : .changed,
        momentumPhase: isMomentum
            ? endsGesture ? .ended : .changed
            : .none,
        timestamp: timestamp
    )
}

@main
struct MixedScrollStress {
    static func main() {
        let options = Options(arguments: CommandLine.arguments)
        var normalizer = InputNormalizer()
        var scheduler = DetentScheduler()
        let configuration = DetentScheduler.Configuration(density: 0.58)
        let start = ProcessInfo.processInfo.systemUptime
        var nextSample = start
        var eventIndex = 0
        var emissionCount = 0
        var memorySamples: [(elapsed: TimeInterval, bytes: UInt64)] = []

        print("elapsed_seconds,resident_bytes,events,emissions")
        while true {
            let now = ProcessInfo.processInfo.systemUptime
            let elapsed = now - start
            if elapsed >= options.duration { break }

            // Four events per 60 Hz frame approximates a demanding 240 Hz
            // stream.
            for _ in 0..<4 {
                if let normalized = normalizer.normalize(
                    rawEvent(index: eventIndex, timestamp: now)
                ) {
                    emissionCount += scheduler.schedule(
                        normalized,
                        configuration: configuration,
                        audioEnabled: true,
                        hapticsEnabled: true
                    ).count
                }
                eventIndex += 1
            }

            if now >= nextSample {
                let bytes = residentBytes()
                memorySamples.append((elapsed, bytes))
                print(
                    String(
                        format: "%.1f,%llu,%d,%d",
                        elapsed,
                        bytes,
                        eventIndex,
                        emissionCount
                    )
                )
                fflush(stdout)
                nextSample += options.sampleInterval
            }
            Thread.sleep(forTimeInterval: 1.0 / 60.0)
        }

        let finalElapsed = ProcessInfo.processInfo.systemUptime - start
        let finalBytes = residentBytes()
        memorySamples.append((finalElapsed, finalBytes))
        print(
            String(
                format: "%.1f,%llu,%d,%d",
                finalElapsed,
                finalBytes,
                eventIndex,
                emissionCount
            )
        )

        let stableSamples = memorySamples.dropFirst()
        let minimum = stableSamples.map(\.bytes).min() ?? finalBytes
        let maximum = stableSamples.map(\.bytes).max() ?? finalBytes
        let growth = maximum >= minimum ? maximum - minimum : 0
        let allowedGrowth = UInt64(4 * 1_024 * 1_024)
        print("memory_range_bytes=\(growth) allowed_bytes=\(allowedGrowth)")
        guard growth <= allowedGrowth else {
            fputs("MixedScrollStress: memory growth exceeded limit\n", stderr)
            exit(1)
        }
        print("MixedScrollStress: passed")
    }
}
