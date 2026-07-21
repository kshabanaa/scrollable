import AppKit
import Foundation

let outputDirectory = URL(
    fileURLWithPath: CommandLine.arguments.dropFirst().first ??
        "Scrollable/Resources/AppIcon.iconset",
    isDirectory: true
)
try FileManager.default.createDirectory(
    at: outputDirectory,
    withIntermediateDirectories: true
)

let outputs: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
]

func image(size: Int) -> Data {
    let width = CGFloat(size)
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bitmapFormat: [],
        bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    guard let context = NSGraphicsContext.current?.cgContext else {
        fatalError("Could not create icon graphics context")
    }
    context.setShouldAntialias(true)

    let inset = width * 0.055
    let rect = CGRect(
        x: inset, y: inset, width: width - inset * 2,
        height: width - inset * 2
    )
    let radius = width * 0.225
    let background = CGPath(
        roundedRect: rect, cornerWidth: radius, cornerHeight: radius,
        transform: nil
    )
    context.saveGState()
    context.addPath(background)
    context.clip()
    let colors = [
        NSColor(calibratedRed: 0.10, green: 0.16, blue: 0.31, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.08, green: 0.55, blue: 0.56, alpha: 1).cgColor
    ] as CFArray
    let gradient = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: colors, locations: [0, 1]
    )!
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: rect.minX, y: rect.maxY),
        end: CGPoint(x: rect.maxX, y: rect.minY),
        options: []
    )
    context.restoreGState()

    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.setStrokeColor(NSColor.white.withAlphaComponent(0.93).cgColor)
    context.setLineWidth(max(width * 0.064, 1.3))
    let tracks: [[CGPoint]] = [
        [CGPoint(x: width * 0.27, y: width * 0.68),
         CGPoint(x: width * 0.48, y: width * 0.74),
         CGPoint(x: width * 0.72, y: width * 0.66)],
        [CGPoint(x: width * 0.28, y: width * 0.50),
         CGPoint(x: width * 0.51, y: width * 0.45),
         CGPoint(x: width * 0.73, y: width * 0.53)],
        [CGPoint(x: width * 0.27, y: width * 0.31),
         CGPoint(x: width * 0.50, y: width * 0.37),
         CGPoint(x: width * 0.72, y: width * 0.29)]
    ]
    for points in tracks {
        context.beginPath()
        context.move(to: points[0])
        context.addCurve(
            to: points[2], control1: points[1], control2: points[1]
        )
        context.strokePath()
    }
    context.setFillColor(
        NSColor(calibratedRed: 0.78, green: 1, blue: 0.92, alpha: 1).cgColor
    )
    for y in [0.68, 0.50, 0.31] {
        context.fillEllipse(in: CGRect(
            x: width * 0.465, y: width * y - width * 0.035,
            width: width * 0.07, height: width * 0.07
        ))
    }
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

for (name, size) in outputs {
    let url = outputDirectory.appendingPathComponent(name)
    try image(size: size).write(to: url, options: .atomic)
    print(url.path)
}
