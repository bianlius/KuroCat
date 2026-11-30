#!/usr/bin/env swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Seated proportions referenced from Kitan Club's front photograph:
// https://kitan.jp/products/suwaru_doraemon/
// Each layer uses the same 128-point canvas so the animation can share its anchors.
let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let output = project.appendingPathComponent("Resources/Doraemon", isDirectory: true)
let frame = CGRect(x: 0, y: 0, width: 128, height: 128)
let shoulderMaskBounds = frame.insetBy(dx: -64, dy: -64)
let ink = CGColor(srgbRed: 0.044, green: 0.067, blue: 0.085, alpha: 1)
let blue = CGColor(srgbRed: 0, green: 159.0 / 255, blue: 222.0 / 255, alpha: 1)
let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
let red = CGColor(srgbRed: 0.88, green: 0.11, blue: 0.15, alpha: 1)
let bell = CGColor(srgbRed: 1, green: 0.80, blue: 0.15, alpha: 1)
let bellyBounds = CGRect(x: 46.1, y: 80.8, width: 35.8, height: 34.8)
let bellBounds = CGRect(x: 58.5, y: 81.4, width: 11, height: 10.6)
let bellOutlineWidth: CGFloat = 1.15
let soleBounds = CGRect(x: -12.2, y: -14.1, width: 24.4, height: 28.2)

func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

func paint(_ ctx: CGContext, color: CGColor? = nil, line: CGFloat = 1.4,
           path makePath: (CGMutablePath) -> Void) {
    let path = CGMutablePath()
    makePath(path)
    ctx.addPath(path)
    ctx.setStrokeColor(ink)
    ctx.setLineWidth(line)
    if let color {
        ctx.setFillColor(color)
        ctx.drawPath(using: .fillStroke)
    } else {
        ctx.strokePath()
    }
}

func oval(_ ctx: CGContext, _ rect: CGRect, color: CGColor, line: CGFloat = 1.4) {
    paint(ctx, color: color, line: line) { $0.addEllipse(in: rect) }
}

func drawHand(_ ctx: CGContext) {
    oval(ctx, CGRect(x: 91.2, y: 99.8, width: 15.6, height: 14.8), color: white)
}

func soleTransform(isLeft: Bool) -> CGAffineTransform {
    CGAffineTransform(translationX: isLeft ? 43 : 85, y: 112.4)
        .scaledBy(x: isLeft ? -1 : 1, y: 1)
        .rotated(by: 0.13)
}

func drawSole(_ ctx: CGContext, isLeft: Bool) {
    ctx.saveGState()
    ctx.concatenate(soleTransform(isLeft: isLeft))
    oval(ctx, soleBounds, color: white)
    ctx.restoreGState()
}

func torsoOutline(_ path: CGMutablePath) {
    path.move(to: p(43, 76))
    path.addQuadCurve(to: p(85, 76), control: p(64, 72.5))
    path.addCurve(to: p(94, 115), control1: p(91, 82), control2: p(94, 100))
    path.addCurve(to: p(34, 115), control1: p(87, 124), control2: p(41, 124))
    path.addCurve(to: p(43, 76), control1: p(34, 100), control2: p(37, 82))
    path.closeSubpath()
}

func collarOutline(_ path: CGMutablePath) {
    path.move(to: p(40.4, 76.1))
    path.addQuadCurve(to: p(87.6, 76.1), control: p(64, 80.8))
    path.addCurve(to: p(87.1, 82.8), control1: p(91.3, 75.6), control2: p(91.1, 82.2))
    path.addQuadCurve(to: p(40.9, 82.8), control: p(64, 87.0))
    path.addCurve(to: p(40.4, 76.1), control1: p(36.9, 82.2), control2: p(36.7, 75.6))
    path.closeSubpath()
}

func drawBody(_ ctx: CGContext) {
    paint(ctx, color: blue, path: torsoOutline)
    oval(ctx, bellyBounds, color: white, line: 1.1)

    paint(ctx, line: 1.15) { pocket in
        pocket.move(to: p(48.8, 98.1))
        pocket.addLine(to: p(79.2, 98.1))
        pocket.addCurve(to: p(64, 111.5), control1: p(78.5, 106.5), control2: p(72.6, 111.5))
        pocket.addCurve(to: p(48.8, 98.1), control1: p(55.4, 111.5), control2: p(49.5, 106.5))
    }

    drawSole(ctx, isLeft: true)
}

func drawBell(_ ctx: CGContext) {
    oval(ctx, bellBounds, color: bell, line: bellOutlineWidth)
    ctx.setStrokeColor(CGColor(srgbRed: 0.63, green: 0.43, blue: 0.08, alpha: 1))
    ctx.setLineWidth(0.85)
    ctx.move(to: p(60.4, 86.3))
    ctx.addQuadCurve(to: p(67.6, 86.3), control: p(64, 85.4))
    ctx.strokePath()

    paint(ctx, line: 0.95) { detail in
        detail.move(to: p(64, 88.8))
        detail.addLine(to: p(64, 91.5))
    }
    ctx.setFillColor(ink)
    ctx.fillEllipse(in: CGRect(x: 62.9, y: 87.8, width: 2.2, height: 1.9))
}

func drawCollarBand(_ ctx: CGContext) {
    paint(ctx, color: red, path: collarOutline)
}

func drawShoulderMask(_ ctx: CGContext) {
    ctx.setFillColor(gray: 1, alpha: 1)
    ctx.fill(shoulderMaskBounds)

    // Only mask the shoulder on this side. The renderer mirrors it for the other arm.
    ctx.clip(to: CGRect(x: 0, y: 0, width: 64, height: 104))
    let torso = CGMutablePath()
    torsoOutline(torso)
    ctx.addPath(torso)
    ctx.setFillColor(gray: 0, alpha: 1)
    ctx.fillPath()

    let collar = CGMutablePath()
    collarOutline(collar)
    ctx.setFillColor(gray: 1, alpha: 1)
    ctx.addPath(collar)
    ctx.fillPath()
    ctx.fillEllipse(in: bellyBounds)
    ctx.fillEllipse(in: bellBounds)
    ctx.concatenate(soleTransform(isLeft: true))
    ctx.fillEllipse(in: soleBounds)
}

func drawHeadShell(_ ctx: CGContext) {
    let source = project.appendingPathComponent("shared/rig.json")
    let rig = try! JSONSerialization.jsonObject(with: Data(contentsOf: source)) as! [String: Any]
    let artwork = rig["doraemonFace"] as! [String: Any]
    let shell = artwork["shell"] as! [[Any]]
    let drag = rig["characterDrag"] as! [String: Any]
    let head = drag["doraemon"] as! [String: Any]
    let inkWidth = CGFloat((head["headInkWidth"] as! NSNumber).doubleValue)
    paint(ctx, color: blue, line: inkWidth) { path in
        for node in shell {
            let points = node.dropFirst().map { CGFloat(($0 as! NSNumber).doubleValue) }
            switch node[0] as! String {
            case "M": path.move(to: p(points[0], points[1]))
            case "L": path.addLine(to: p(points[0], points[1]))
            case "Q": path.addQuadCurve(to: p(points[2], points[3]), control: p(points[0], points[1]))
            case "C":
                path.addCurve(to: p(points[4], points[5]), control1: p(points[0], points[1]), control2: p(points[2], points[3]))
            default: path.closeSubpath()
            }
        }
    }
}

func export(_ name: String, bounds: CGRect = frame, monochrome: Bool = false, _ render: (CGContext) -> Void) {
    let width = Int(bounds.width) * 4
    let height = Int(bounds.height) * 4
    let colorSpace = monochrome ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!
    let alpha: CGImageAlphaInfo = monochrome ? .none : .premultipliedLast
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: colorSpace, bitmapInfo: alpha.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(height))
    ctx.scaleBy(x: 4, y: -4)
    ctx.translateBy(x: -bounds.minX, y: -bounds.minY)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    render(ctx)

    let file = output.appendingPathComponent(name + ".png")
    let png = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(png, ctx.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(png))
}

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
export("head", drawHeadShell)
export("body", drawBody)
export("collar", drawCollarBand)
export("bell", drawBell)
export("hand", drawHand)
export("foot-right") { drawSole($0, isLeft: false) }
export("shoulder-mask", bounds: shoulderMaskBounds, monochrome: true, drawShoulderMask)
