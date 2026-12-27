import CoreGraphics
import Foundation

// All geometry is original, in a 300 × 540 artboard with +y down.
let canvas = CGSize(width: 300, height: 540)
let ink = "212D41", gold = "F6C979", skin = "FFE1CE", rose = "D38979"
private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

final class Brush {
    let c: CGContext
    private static var colors: [String: CGColor] = [:]
    private static var shapes: [String: CGPath] = [:]

    init(_ context: CGContext) {
        c = context; c.setLineJoin(.round); c.setLineCap(.round)
    }
    func color(_ hex: String) -> CGColor {
        if let value = Self.colors[hex] { return value }
        let n = Int(hex, radix: 16) ?? 0
        let col = CGColor(srgbRed: Double(n >> 16)/255, green: Double((n >> 8) & 255)/255,
                          blue: Double(n & 255)/255, alpha: 1)
        Self.colors[hex] = col
        return col
    }
    /// Only static, trusted path literals use the cache. Dynamic joints use CGPath.
    func shape(_ commands: String) -> CGPath {
        if let path = Self.shapes[commands] { return path }
        let tokens = commands.split(separator: " ")
        var i = 0
        let path = CGMutablePath()
        func point() -> CGPoint {
            defer { i += 2 }
            return CGPoint(x: Double(tokens[i])!, y: Double(tokens[i+1])!)
        }
        while i < tokens.count {
            let op = tokens[i]; i += 1
            switch op {
            case "M": path.move(to: point())
            case "L": path.addLine(to: point())
            case "C":
                let a = point(), b = point()
                path.addCurve(to: point(), control1: a, control2: b)
            case "Q":
                let a = point()
                path.addQuadCurve(to: point(), control: a)
            case "Z": path.closeSubpath()
            default: preconditionFailure("Invalid path token \(op)")
            }
        }
        let frozen = path.copy()!
        Self.shapes[commands] = frozen
        return frozen
    }
    func paint(_ path: CGPath, _ fill: String?, _ stroke: String? = nil, _ width: Double = 1.2) {
        if let f = fill { c.setFillColor(color(f)); c.addPath(path); c.fillPath() }
        if let s = stroke { c.setLineWidth(width); c.setStrokeColor(color(s)); c.addPath(path); c.strokePath() }
    }
    func path(_ d: String, _ fill: String?, _ stroke: String? = nil, _ width: Double = 1.2) {
        paint(shape(d), fill, stroke, width)
    }
    func grad(_ d: String, _ start: String, _ end: String, _ line: String? = ink, _ width: Double = 1.4) {
        let path = shape(d), rect = path.boundingBoxOfPath
        c.saveGState(); c.addPath(path); c.clip()
        let cg = CGGradient(colorsSpace: colorSpace, colors: [color(start), color(end)] as CFArray, locations: nil)!
        c.drawLinearGradient(cg, start: CGPoint(x: rect.midX,y:rect.minY), end: CGPoint(x: rect.midX + rect.width*0.25,y:rect.maxY), options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.restoreGState()
        paint(path, nil, line, width)
    }
    func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ fill: String, _ line: String? = nil, _ w: Double = 1) {
        paint(CGPath(ellipseIn: CGRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2), transform:nil), fill, line, w)
    }
    func group(_ x: Double = 0, _ y: Double = 0, angle: Double = 0, sx: Double = 1, sy: Double = 1,
               alpha: Double = 1, _ body: () -> Void) {
        c.saveGState(); c.translateBy(x:x,y:y); c.rotate(by:angle); c.scaleBy(x:sx,y:sy)
        if alpha != 1 { c.setAlpha(clamp(alpha)) }
        body(); c.restoreGState()
    }
    func star(_ x: Double, _ y: Double, _ size: Double, _ fill: String) {
        group(x, y, sx:size, sy:size) {
            path("M 0 -1.4 Q 0.12 -0.14 1 0 Q 0.12 0.1 0 1.4 Q -0.1 0.1 -1 0 Q -0.12 -0.14 0 -1.4 Z",fill)
        }
    }
}

final class Surface {
    let ctx: CGContext
    let scale: CGFloat
    init(size: CGSize = canvas, scale: Double) {
        self.scale = scale
        ctx = CGContext(data: nil, width: Int(size.width*scale), height: Int(size.height*scale),
                        bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
        ctx.translateBy(x: 0, y: CGFloat(ctx.height))
        ctx.scaleBy(x: scale, y: -scale)
    }

    func painted(_ pt: CGPoint) -> Bool {
        let col = Int(floor(pt.x * scale)), row = Int(floor(pt.y * scale))
        guard (0..<ctx.width).contains(col), (0..<ctx.height).contains(row), let data = ctx.data else { return false }
        return data.load(fromByteOffset: row * ctx.bytesPerRow + 4 * col + 3, as: UInt8.self) > 48
    }
    func render(_ p: Pose, actor: Actor) {
        ctx.clear(CGRect(origin: .zero, size: canvas))
        Brush(ctx).character(p, actor)
    }
}
