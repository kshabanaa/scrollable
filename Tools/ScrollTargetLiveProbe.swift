import ApplicationServices
import CoreGraphics
import Foundation

@main
struct ScrollTargetLiveProbe {
    static func main() {
        guard CommandLine.arguments.count == 5,
              let x = Double(CommandLine.arguments[1]),
              let y = Double(CommandLine.arguments[2]),
              let wheelDelta = Int32(CommandLine.arguments[3]),
              let samples = Int(CommandLine.arguments[4]),
              samples > 0 else {
            print("usage: live-probe x y wheelDelta samples")
            exit(2)
        }

        let point = CGPoint(x: x, y: y)
        let detector = ScrollTargetDetector()
        print("baseline=\(detector.canScroll(at: point, verticalDelta: Double(wheelDelta)))")

        CGWarpMouseCursorPosition(point)
        Thread.sleep(forTimeInterval: 0.1)
        for index in 1...samples {
            CGEvent(
                scrollWheelEvent2Source: nil,
                units: .pixel,
                wheelCount: 1,
                wheel1: wheelDelta,
                wheel2: 0,
                wheel3: 0
            )?.post(tap: .cghidEventTap)
            Thread.sleep(forTimeInterval: 0.04)
            let allowed = detector.canScroll(
                at: point,
                verticalDelta: Double(wheelDelta)
            )
            print("sample\(index)=\(allowed)")
        }
    }
}
