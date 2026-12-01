import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ r: Int, _ g: Int, _ b: Int) -> CGColor {
    CGColor(srgbRed: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, alpha: 1)
}
for size in [48, 72, 96, 144, 192, 512, 1024] {
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                            space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.scaleBy(x: Double(size) / 512, y: Double(size) / 512)
    let gradient = CGGradient(colorsSpace: colorSpace,
                              colors: [color(13, 36, 30), color(36, 83, 64)] as CFArray,
                              locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 512, y: 512), options: [])
    context.setStrokeColor(color(219, 184, 107))
    context.setLineWidth(11)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    for direction in [1.0, -1.0] {
        let book = CGMutablePath()
        book.move(to: CGPoint(x: 256, y: 141))
        book.addQuadCurve(to: CGPoint(x: 256 + 106 * direction, y: 162),
                          control: CGPoint(x: 256 + 41 * direction, y: 172))
        book.addLine(to: CGPoint(x: 256 + 106 * direction, y: 282))
        book.addQuadCurve(to: CGPoint(x: 256, y: 255),
                          control: CGPoint(x: 256 + 46 * direction, y: 291))
        context.addPath(book)
        context.strokePath()
    }
    context.strokeLineSegments(between: [CGPoint(x: 256, y: 141), CGPoint(x: 256, y: 255)])
    context.setFillColor(color(245, 221, 154))
    context.beginPath()
    context.move(to: CGPoint(x: 256, y: 385))
    context.addQuadCurve(to: CGPoint(x: 290, y: 348), control: CGPoint(x: 262, y: 354))
    context.addQuadCurve(to: CGPoint(x: 256, y: 311), control: CGPoint(x: 262, y: 341))
    context.addQuadCurve(to: CGPoint(x: 222, y: 348), control: CGPoint(x: 250, y: 341))
    context.addQuadCurve(to: CGPoint(x: 256, y: 385), control: CGPoint(x: 250, y: 354))
    context.fillPath()
    let location = directory.appendingPathComponent("icon-\(size).png")
    let image = CGImageDestinationCreateWithURL(location as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(image, context.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(image))
}
