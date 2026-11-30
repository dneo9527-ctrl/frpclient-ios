import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Reproducible vector geometry; no private images or remote services.
let root = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("ios/FrpClient/Assets.xcassets")
func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, 1])!
}
func render(_ size: Int, _ path: URL) throws {
    let space = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                        bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.scaleBy(x: CGFloat(size), y: CGFloat(size))
    ctx.translateBy(x: 0, y: 1); ctx.scaleBy(x: 1, y: -1)
    let gradient = CGGradient(colorsSpace: space,
                             colors: [color(0.025, 0.105, 0.15), color(0.035, 0.255, 0.29)] as CFArray,
                             locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0.05, y: 0.10),
                           end: CGPoint(x: 0.95, y: 0.95), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    func arch(left: CGFloat, right: CGFloat, top: CGFloat, bottom: CGFloat, width: CGFloat, ink: CGColor) {
        let radius = (right - left) / 2, mid = (left + right) / 2, k: CGFloat = 0.5522847498
        ctx.beginPath(); ctx.move(to: CGPoint(x: left, y: bottom))
        ctx.addLine(to: CGPoint(x: left, y: top + radius))
        ctx.addCurve(to: CGPoint(x: mid, y: top), control1: CGPoint(x: left, y: top + radius * (1-k)), control2: CGPoint(x: mid - radius*k, y: top))
        ctx.addCurve(to: CGPoint(x: right, y: top + radius), control1: CGPoint(x: mid + radius*k, y: top), control2: CGPoint(x: right, y: top + radius*(1-k)))
        ctx.addLine(to: CGPoint(x: right, y: bottom))
        ctx.setLineWidth(width); ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.setStrokeColor(ink); ctx.strokePath()
    }
    arch(left: 0.23, right: 0.77, top: 0.22, bottom: 0.72, width: 0.10, ink: color(0.98, 0.995, 1))
    arch(left: 0.39, right: 0.61, top: 0.43, bottom: 0.72, width: 0.08, ink: color(0.05, 0.82, 0.72))
    ctx.setFillColor(color(0.05, 0.82, 0.72))
    ctx.fillEllipse(in: CGRect(x: 0.465, y: 0.785, width: 0.07, height: 0.07))
    let image = ctx.makeImage()!
    let output = CGImageDestinationCreateWithURL(path as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(output, image, nil)
    guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
}
for size in [40, 58, 60, 80, 87, 120, 180, 1024] {
    try render(size, assets.appendingPathComponent("AppIcon.appiconset/AppIcon-\(size).png"))
}
try render(512, assets.appendingPathComponent("BrandIcon.imageset/BrandIcon.png"))
print("Rendered 8 opaque app icons and the in-app mark.")
