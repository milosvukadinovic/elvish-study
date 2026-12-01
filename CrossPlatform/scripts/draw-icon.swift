import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

private enum Style {
    case launcher, maskable, androidForeground, dock, splash
}

private let green = CGColor(srgbRed: 21 / 255.0, green: 41 / 255.0, blue: 34 / 255.0, alpha: 1)
private let gold = CGColor(srgbRed: 240 / 255.0, green: 205 / 255.0, blue: 135 / 255.0, alpha: 1)
private let cream = CGColor(srgbRed: 255 / 255.0, green: 232 / 255.0, blue: 175 / 255.0, alpha: 1)

private func drawSigil(_ context: CGContext, scale: CGFloat) {
    context.saveGState()
    context.translateBy(x: 256, y: 256)
    context.scaleBy(x: scale, y: scale)
    context.translateBy(x: -256, y: -256)

    // An original, curved book-and-leaf mark with a four-point reading star.
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.setStrokeColor(gold)
    context.setLineWidth(15)
    for side: CGFloat in [-1, 1] {
        let leaf = CGMutablePath()
        leaf.move(to: CGPoint(x: 256, y: 126))
        leaf.addCurve(to: CGPoint(x: 256 + 110 * side, y: 161),
                      control1: CGPoint(x: 256 + 46 * side, y: 153),
                      control2: CGPoint(x: 256 + 84 * side, y: 168))
        leaf.addCurve(to: CGPoint(x: 256 + 121 * side, y: 300),
                      control1: CGPoint(x: 256 + 88 * side, y: 208),
                      control2: CGPoint(x: 256 + 98 * side, y: 259))
        leaf.addCurve(to: CGPoint(x: 256, y: 198),
                      control1: CGPoint(x: 256 + 69 * side, y: 292),
                      control2: CGPoint(x: 256 + 35 * side, y: 244))
        leaf.addQuadCurve(to: CGPoint(x: 256, y: 126),
                          control: CGPoint(x: 256 + 15 * side, y: 160))
        context.addPath(leaf)
        context.strokePath()
    }
    context.setFillColor(cream)
    let star = CGMutablePath()
    star.move(to: CGPoint(x: 256, y: 390))
    star.addQuadCurve(to: CGPoint(x: 289, y: 352), control: CGPoint(x: 263, y: 360))
    star.addQuadCurve(to: CGPoint(x: 256, y: 314), control: CGPoint(x: 263, y: 344))
    star.addQuadCurve(to: CGPoint(x: 223, y: 352), control: CGPoint(x: 249, y: 344))
    star.addQuadCurve(to: CGPoint(x: 256, y: 390), control: CGPoint(x: 249, y: 360))
    star.closeSubpath()
    context.addPath(star)
    context.fillPath()
    context.restoreGState()
}

private func render(size: Int, style: Style, to location: URL) {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let transparent = style == .dock || style == .androidForeground
    let alpha: CGImageAlphaInfo = transparent ? .premultipliedLast : .noneSkipLast
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: 0, space: space, bitmapInfo: alpha.rawValue)!
    context.scaleBy(x: CGFloat(size) / 512, y: CGFloat(size) / 512)
    let bounds = CGRect(x: 0, y: 0, width: 512, height: 512)

    if style == .splash {
        context.setFillColor(green)
        context.fill(bounds)
    } else if style != .androidForeground {
        if style == .dock {
            let tile = CGPath(roundedRect: bounds.insetBy(dx: 39, dy: 39),
                              cornerWidth: 95, cornerHeight: 95, transform: nil)
            context.addPath(tile)
            context.clip()
        }
        let deep = CGColor(srgbRed: 0.045, green: 0.123, blue: 0.102, alpha: 1)
        let emerald = CGColor(srgbRed: 0.161, green: 0.322, blue: 0.237, alpha: 1)
        let gradient = CGGradient(colorsSpace: space, colors: [deep, emerald] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 470, y: 512),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        if size >= 96 && style != .maskable {
            let inset: CGFloat = style == .dock ? 51 : 25
            let line = CGPath(roundedRect: bounds.insetBy(dx: inset, dy: inset),
                              cornerWidth: 82, cornerHeight: 82, transform: nil)
            context.addPath(line)
            context.setStrokeColor(gold.copy(alpha: 0.21)!)
            context.setLineWidth(2)
            context.strokePath()
        }
    }

    let scale: CGFloat = switch style {
    case .launcher: 1.19
    case .dock: 1.04
    case .maskable: 1.03
    case .androidForeground: 0.91
    case .splash: 0.57
    }
    drawSigil(context, scale: scale)

    let destination = CGImageDestinationCreateWithURL(location as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(destination))
}

private extension Data {
    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        var bytes = value.littleEndian
        Swift.withUnsafeBytes(of: &bytes) { append(contentsOf: $0) }
    }
}

private func windowsBitmap(from url: URL, size: Int) -> Data {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let image = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(url as CFURL, nil)!, 0, nil)!
    let options = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                            space: space, bitmapInfo: options)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    let pixels = context.data!.assumingMemoryBound(to: UInt8.self)
    var dib = Data()
    dib.appendLittleEndian(UInt32(40))
    dib.appendLittleEndian(UInt32(size))
    dib.appendLittleEndian(UInt32(size * 2))
    dib.appendLittleEndian(UInt16(1))
    dib.appendLittleEndian(UInt16(32))
    dib.append(Data(repeating: 0, count: 24))
    for row in (0..<size).reversed() {
        dib.append(pixels + row * size * 4, count: size * 4)
    }
    dib.append(Data(repeating: 0, count: ((size + 31) / 32 * 4) * size))
    return dib
}

private func writeWindowsIcon(to assets: URL) throws {
    let sizes = [16, 32, 48, 256]
    let images = try sizes.map { size in
        let url = assets.appendingPathComponent("icon-\(size).png")
        return size == 256 ? try Data(contentsOf: url) : windowsBitmap(from: url, size: size)
    }
    var directory = Data([0, 0, 1, 0])
    directory.appendLittleEndian(UInt16(sizes.count))
    var offset = 6 + 16 * sizes.count
    for (size, image) in zip(sizes, images) {
        let dimension = UInt8(truncatingIfNeeded: size)
        directory.append(contentsOf: [dimension, dimension, 0, 0])
        directory.appendLittleEndian(UInt16(1))
        directory.appendLittleEndian(UInt16(32))
        directory.appendLittleEndian(UInt32(image.count))
        directory.appendLittleEndian(UInt32(offset))
        offset += image.count
    }
    for image in images { directory.append(image) }
    try directory.write(to: assets.appendingPathComponent("ElvishStudy.ico"))
}

let assets = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let brand = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: brand, withIntermediateDirectories: true)

for size in [16, 32, 48, 72, 96, 144, 180, 192, 256, 512, 1024] {
    render(size: size, style: .launcher, to: assets.appendingPathComponent("icon-\(size).png"))
}
for size in [108, 162, 216, 324, 432] {
    render(size: size, style: .androidForeground, to: assets.appendingPathComponent("foreground-\(size).png"))
}
render(size: 512, style: .maskable, to: assets.appendingPathComponent("icon-maskable-512.png"))
render(size: 1024, style: .splash, to: assets.appendingPathComponent("splash-ios.png"))
render(size: 1024, style: .dock, to: brand.appendingPathComponent("mac-icon.png"))

try writeWindowsIcon(to: assets)
