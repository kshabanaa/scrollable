import AppKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    fatalError("Usage: swift GenerateMenuBarIcon.swift <source.png> <output.png>")
}

let sourceURL = URL(fileURLWithPath: arguments[1])
let outputURL = URL(fileURLWithPath: arguments[2])
guard let sourceImage = NSImage(contentsOf: sourceURL),
      let sourceData = sourceImage.tiffRepresentation,
      let source = NSBitmapImageRep(data: sourceData) else {
    fatalError("Could not read \(sourceURL.path)")
}

let width = source.pixelsWide
let height = source.pixelsHigh
let searchX = Int(Double(width) * 0.24)..<Int(Double(width) * 0.76)
let searchY = Int(Double(height) * 0.10)..<Int(Double(height) * 0.90)
var alpha = [UInt8](repeating: 0, count: width * height)
var minimumX = width
var minimumY = height
var maximumX = 0
var maximumY = 0

func clamp(_ value: CGFloat) -> CGFloat {
    min(max(value, 0), 1)
}

for y in searchY {
    for x in searchX {
        guard let color = source.colorAt(x: x, y: y)?
            .usingColorSpace(NSColorSpace.deviceRGB) else { continue }
        let red = color.redComponent
        let green = color.greenComponent
        let blue = color.blueComponent
        let minimum = min(red, green, blue)
        let saturation = max(red, green, blue) - minimum

        // The approved ribbon is the only bright, near-neutral object in the
        // central region. Preserve its antialiased edge while rejecting the
        // saturated blue/cyan background and the three cyan grooves.
        let brightnessMask = clamp((minimum - 0.52) / 0.30)
        let neutralityMask = clamp((0.30 - saturation) / 0.20)
        let coverage = brightnessMask * neutralityMask * color.alphaComponent
        let value = UInt8((coverage * 255).rounded())
        alpha[(y * width) + x] = value
        if value > 8 {
            minimumX = min(minimumX, x)
            minimumY = min(minimumY, y)
            maximumX = max(maximumX, x)
            maximumY = max(maximumY, y)
        }
    }
}

guard minimumX <= maximumX, minimumY <= maximumY else {
    fatalError("Could not isolate the logo ribbon")
}

let maskWidth = maximumX - minimumX + 1
let maskHeight = maximumY - minimumY + 1
guard let mask = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: maskWidth,
    pixelsHigh: maskHeight,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bitmapFormat: [],
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fatalError("Could not allocate ribbon mask")
}

for y in 0..<maskHeight {
    for x in 0..<maskWidth {
        let value = alpha[((minimumY + y) * width) + minimumX + x]
        mask.setColor(
            NSColor(
                deviceRed: 1,
                green: 1,
                blue: 1,
                alpha: CGFloat(value) / 255
            ),
            atX: x,
            y: y
        )
    }
}

let outputPixels = 36
guard let output = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: outputPixels,
    pixelsHigh: outputPixels,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bitmapFormat: [],
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fatalError("Could not allocate menu-bar bitmap")
}

let maskImage = NSImage(
    size: NSSize(width: maskWidth, height: maskHeight)
)
maskImage.addRepresentation(mask)

let glyphHeight = CGFloat(outputPixels - 2)
let proportionalWidth = glyphHeight * CGFloat(maskWidth) / CGFloat(maskHeight)
let glyphWidth = min(max(proportionalWidth * 1.14, 14), 18)
let destination = NSRect(
    x: (CGFloat(outputPixels) - glyphWidth) / 2,
    y: 1,
    width: glyphWidth,
    height: glyphHeight
)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: output)
NSGraphicsContext.current?.imageInterpolation = .high
NSGraphicsContext.current?.cgContext.clear(
    CGRect(x: 0, y: 0, width: outputPixels, height: outputPixels)
)
maskImage.draw(
    in: destination,
    from: NSRect(x: 0, y: 0, width: maskWidth, height: maskHeight),
    operation: NSCompositingOperation.copy,
    fraction: 1,
    respectFlipped: false,
    hints: nil
)
NSGraphicsContext.restoreGraphicsState()

guard let data = output.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode menu-bar PNG")
}
try data.write(to: outputURL, options: .atomic)
print(outputURL.path)
