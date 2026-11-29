import AppKit
import CoreGraphics

/// Front-view skin with directional cel shading that follows the animated parts.
enum GengarRenderer {
    static let scruffGrip = CGPoint(x: KuroRig.seatX, y: KuroRig.gengarCanvasGripY)
    private static let ink = color(GengarArt.inkColor)

    struct Pose {
        let body, torso, face: CGAffineTransform
        let drag: CharacterDragPose
        var seated: CGFloat { 1 - drag.lift }

        init(_ p: CatPhysics) {
            drag = CharacterDragPose(p)
            let seated = CGAffineTransform(translationX: CatPhysics.seatAnchor.x + p.bodyShiftX.value,
                                            y: CatPhysics.seatAnchor.y + KuroRig.gengarSeatOffsetY)
                .rotated(by: (p.bodyTilt.value * 0.4 - p.dizzyIntensity.value * 0.15) * (1 - drag.lift))
                .scaledBy(x: KuroRig.gengarScale, y: KuroRig.gengarScale)
                .translatedBy(x: -KuroRig.gengarArtCenterX, y: -KuroRig.gengarArtSeatY)
            body = drag.hangingBody(seated, localGrip: CGPoint(x: 100, y: KuroRig.gengarArtGripY),
                                    canvasGrip: scruffGrip, maxAngle: 0.16)
            torso = CGAffineTransform(translationX: 100, y: KuroRig.gengarArtGripY)
                .scaledBy(x: 1, y: 1 + drag.lift * 0.055)
                .translatedBy(x: -100, y: -KuroRig.gengarArtGripY)
            face = CGAffineTransform(translationX: 100 + p.headYaw.value * 4,
                                     y: KuroRig.gengarFaceCenterY + p.headPitch.value * 2 + sin(p.time * 2.1) * 0.35)
                .rotated(by: p.headTilt.value * 0.18)
                .scaledBy(x: 1 - abs(p.headYaw.value) * 0.025, y: 1)
                .translatedBy(x: -100, y: -KuroRig.gengarFaceCenterY)
        }

        func wrists(_ p: CatPhysics) -> (left: CGPoint, right: CGPoint) {
            func wrist(_ paw: CGPoint, rest: CGPoint, side: CGFloat, y: CGFloat) -> CGPoint {
                let progress = min(1, hypot(paw.x - rest.x, paw.y - rest.y) / 10)
                let reach = progress * progress * (3 - 2 * progress)
                let idle = CGPoint(x: 100 + side * KuroRig.gengarIdleWristSpread, y: KuroRig.gengarIdleWristY)
                let target = paw.applying(body.inverted())
                let seated = CGPoint(x: idle.x + (target.x - idle.x) * reach,
                                     y: idle.y + (target.y - idle.y) * reach)
                return drag.wrist(seated, hanging: CGPoint(x: 100 + side * KuroRig.gengarWristSpread, y: y))
            }
            return (wrist(p.leftPaw.point, rest: CatPhysics.leftPawRest, side: -1, y: KuroRig.gengarWristY),
                    wrist(p.rightPaw.point, rest: CatPhysics.rightPawRest, side: 1, y: KuroRig.gengarKeyboardWristY))
        }

        func footTransform(side: CGFloat) -> CGAffineTransform {
            let spread = KuroRig.gengarFootSpread + seated * KuroRig.gengarFootSeatSpread
            let y = KuroRig.gengarFootY + drag.lift * KuroRig.gengarFootDrop - seated * KuroRig.gengarFootSeatRise
            let angle = KuroRig.gengarFootTilt + drag.lift * KuroRig.gengarFootLiftTilt + seated * KuroRig.gengarFootSeatTurn
            return CGAffineTransform(translationX: 100 + side * spread, y: y)
                .rotated(by: side * angle)
                .scaledBy(x: side * (1 - drag.lift * KuroRig.gengarFootLiftNarrow), y: 1)
        }

        func arm(wrist: CGPoint, side: CGFloat, physics p: CatPhysics) -> Arm {
            let paw = side < 0 ? p.leftPaw : p.rightPaw
            func overKeys(_ point: CGPoint) -> CGFloat {
                func approach(_ distance: CGFloat, over range: CGFloat) -> CGFloat {
                    let t = max(0, min(1, distance / range))
                    return t * t * (3 - 2 * t)
                }
                return approach(point.x - KuroRig.gengarKeyboardApproachX, over: KuroRig.gengarKeyboardApproachWidth)
                    * approach(point.y - KuroRig.gengarKeyboardApproachY, over: KuroRig.gengarKeyboardApproachDepth)
            }
            // Align as soon as a key is targeted, then follow the paw back off the keyboard.
            let holdingPen = side < 0 && p.leftPawOnMouse && p.isTabletActive
            let typing = holdingPen ? 0 : max(overKeys(paw.target), overKeys(paw.point)) * seated
            return Arm(wrist: wrist, side: side, typing: typing, bodyAngle: atan2(body.b, body.a))
        }
    }

    static func dragHands(_ p: CatPhysics) -> (left: CGPoint, right: CGPoint) {
        let pose = Pose(p), wrists = pose.wrists(p)
        return (wrists.left.applying(pose.body), wrists.right.applying(pose.body))
    }

    static func hitTest(point: CGPoint, physics: CatPhysics) -> CatHitZone? {
        let pose = Pose(physics)
        let local = point.applying(pose.body.inverted()).applying(pose.torso.inverted())
        if GengarArt.posedBody(pose.seated).contains(local) { return local.y < KuroRig.gengarHeadHitY ? .head : .body }
        let foot = GengarArt.posedFoot(pose.seated)
        for side: CGFloat in [-1, 1] {
            if foot.contains(local.applying(pose.footTransform(side: side).inverted())) { return .body }
        }
        let hands = pose.wrists(physics), armPoint = point.applying(pose.body.inverted())
        if pose.arm(wrist: hands.left, side: -1, physics: physics).outline.contains(armPoint) ||
            pose.arm(wrist: hands.right, side: 1, physics: physics).outline.contains(armPoint) { return .body }
        return nil
    }

    static func draw(in ctx: CGContext, physics p: CatPhysics, eyeColor: CGColor,
                     keyboardDeck: CGPath, drawHeldPointer: (() -> Void)? = nil) {
        let pose = Pose(p)
        ctx.saveGState()
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.saveGState()
        ctx.concatenate(pose.body)
        let visible = CGMutablePath()
        visible.addRect(CGRect(origin: .zero, size: CatPhysics.canvasSize), transform: pose.body.inverted())
        visible.addPath(keyboardDeck, transform: pose.body.inverted())
        ctx.addPath(visible); ctx.clip(using: .evenOdd)
        ctx.concatenate(pose.torso)
        let body = GengarArt.posedBody(pose.seated)
        paint(body, in: ctx, rgb: GengarArt.bodyColor)
        paint(GengarArt.posedRightSideShadow(pose.seated), in: ctx, rgb: GengarArt.shadowColor, clippedTo: body)
        paint(GengarArt.posedBellyShadow(pose.seated), in: ctx, rgb: GengarArt.shadowColor, clippedTo: body)
        paint(GengarArt.crestLight, in: ctx, rgb: GengarArt.highlightColor, clippedTo: body)
        paint(GengarArt.cheekLight, in: ctx, rgb: GengarArt.highlightColor, clippedTo: body)
        // Expose only the soles at the base of the body.
        let foot = GengarArt.posedFoot(pose.seated)
        let footShadow = GengarArt.posedFootShadow(pose.seated)
        let footLight = GengarArt.posedFootLight(pose.seated)
        let heelColor = mixRGB(GengarArt.shadowColor, GengarArt.footSeatShadowColor, amount: pose.seated)
        for side: CGFloat in [-1, 1] {
            ctx.saveGState()
            ctx.concatenate(pose.footTransform(side: side))
            paint(foot, in: ctx, rgb: GengarArt.footColor)
            paint(footShadow, in: ctx, rgb: heelColor, clippedTo: foot)
            if pose.seated > 0 {
                ctx.setStrokeColor(color(GengarArt.footSeatEdgeColor))
                ctx.setLineWidth(KuroRig.gengarFootSeatEdgeWidth * pose.seated)
                ctx.addPath(foot)
                ctx.strokePath()
                ctx.addPath(foot)
                ctx.clip()
            }
            if side > 0 { ctx.scaleBy(x: -1, y: 1) }
            paint(footLight, in: ctx, rgb: GengarArt.footLightColor)
            ctx.restoreGState()
        }
        ctx.restoreGState()

        drawHeldPointer?()
        ctx.concatenate(pose.body)
        let hands = pose.wrists(p)
        drawArm(in: ctx, arm: pose.arm(wrist: hands.left, side: -1, physics: p))
        drawArm(in: ctx, arm: pose.arm(wrist: hands.right, side: 1, physics: p))
        ctx.concatenate(pose.face)
        drawEyes(in: ctx, physics: p)
        paint(GengarArt.grin, in: ctx, rgb: GengarArt.toothColor, outline: 0.55)
        ctx.saveGState()
        ctx.addPath(GengarArt.grin); ctx.clip()
        paint(GengarArt.toothShadow, in: ctx, rgb: GengarArt.toothShadeColor)
        ctx.addPath(GengarArt.teeth); ctx.setStrokeColor(color(GengarArt.toothLineColor)); ctx.setLineWidth(1); ctx.strokePath()
        ctx.restoreGState()
        ctx.addPath(GengarArt.smile); ctx.setStrokeColor(ink); ctx.setLineWidth(1.05); ctx.strokePath()
        ctx.restoreGState()
    }

    struct Arm {
        struct Section {
            let center: CGPoint
            let normal: CGVector

            func at(_ offset: CGFloat) -> CGPoint {
                CGPoint(x: center.x + offset * normal.dx, y: center.y + offset * normal.dy)
            }
        }

        let sections: [Section]
        let side: CGFloat

        init(wrist: CGPoint, side: CGFloat, typing: CGFloat = 0, bodyAngle: CGFloat = 0) {
            self.side = side
            let start = CGPoint(x: KuroRig.gengarArtCenterX + side * KuroRig.gengarShoulderSpread,
                                y: KuroRig.gengarShoulderY)
            let angle = bodyAngle * typing
            let down = CGVector(dx: sin(angle), dy: cos(angle))
            let end = CGPoint(x: wrist.x + down.dx * KuroRig.gengarArmClawJoinY,
                              y: wrist.y + down.dy * KuroRig.gengarArmClawJoinY)
            let height = max(1, end.y - start.y)
            let lead = height * KuroRig.gengarArmControlHeight
            let bendFraction = 1 - typing * KuroRig.gengarArmStraightReach
            let straight = height * (1 - bendFraction)
            let bendEnd = CGPoint(x: end.x - down.dx * straight, y: end.y - down.dy * straight)
            let relaxed = CGPoint(x: start.x + side * KuroRig.gengarArmShoulderBend, y: start.y + lead)
            let bendLead = lead * bendFraction
            let forearm = CGPoint(x: bendEnd.x - down.dx * bendLead, y: bendEnd.y - down.dy * bendLead)
            let aligned = CGPoint(x: forearm.x - down.dx * bendLead, y: forearm.y - down.dy * bendLead)
            let shoulder = CGPoint(x: relaxed.x + (aligned.x - relaxed.x) * typing,
                                   y: relaxed.y + (aligned.y - relaxed.y) * typing)
            // Offset both sides from one centerline so reaching and lifting cannot thin the arm.
            sections = (0...20).map { step in
                let progress = CGFloat(step) / 20
                if progress > bendFraction {
                    let remaining = height * (1 - progress)
                    return Section(center: CGPoint(x: end.x - down.dx * remaining, y: end.y - down.dy * remaining),
                                   normal: CGVector(dx: side * down.dy, dy: -side * down.dx))
                }
                let t = progress / bendFraction, u = 1 - t
                func cubic(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
                    u*u*u*a + 3*u*u*t*b + 3*u*t*t*c + t*t*t*d
                }
                func tangent(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
                    u*u*(b-a) + 2*u*t*(c-b) + t*t*(d-c)
                }
                let dx = tangent(start.x, shoulder.x, forearm.x, bendEnd.x)
                let dy = tangent(start.y, shoulder.y, forearm.y, bendEnd.y)
                let length = hypot(dx, dy)
                return Section(center: CGPoint(x: cubic(start.x, shoulder.x, forearm.x, bendEnd.x),
                                               y: cubic(start.y, shoulder.y, forearm.y, bendEnd.y)),
                               normal: CGVector(dx: side * dy / length, dy: -side * dx / length))
            }
        }

        var outline: CGPath {
            let halfWidth = KuroRig.gengarArmHalfWidth
            let path = CGMutablePath()
            path.move(to: sections[0].at(halfWidth))
            for section in sections.dropFirst() { path.addLine(to: section.at(halfWidth)) }
            let join = sections[sections.count - 1]
            let claws = CGAffineTransform(a: -join.normal.dx * halfWidth, b: -join.normal.dy * halfWidth,
                                         c: -side * join.normal.dy, d: side * join.normal.dx,
                                         tx: join.center.x, ty: join.center.y)
            // The claw's first and last points meet the two offsets at the wrist.
            GengarArt.hand.applyWithBlock { element in
                let segment = element.pointee
                switch segment.type {
                case .addLineToPoint: path.addLine(to: segment.points[0].applying(claws))
                case .addQuadCurveToPoint:
                    path.addQuadCurve(to: segment.points[1].applying(claws), control: segment.points[0].applying(claws))
                case .addCurveToPoint:
                    path.addCurve(to: segment.points[2].applying(claws), control1: segment.points[0].applying(claws),
                                  control2: segment.points[1].applying(claws))
                default: break
                }
            }
            for section in sections.dropLast().reversed() { path.addLine(to: section.at(-halfWidth)) }
            path.closeSubpath()
            return path
        }

        func edge(width: CGFloat) -> CGPath {
            let halfWidth = KuroRig.gengarArmHalfWidth
            let path = CGMutablePath()
            path.move(to: sections[0].at(halfWidth))
            for section in sections.dropFirst() { path.addLine(to: section.at(halfWidth)) }
            for index in sections.indices.reversed() {
                let t = CGFloat(index) / CGFloat(sections.count - 1)
                let taper = min(1, t * 4, (1 - t) * 6)
                path.addLine(to: sections[index].at(halfWidth - width * taper))
            }
            path.closeSubpath()
            return path
        }
    }

    private static func drawArm(in ctx: CGContext, arm: Arm) {
        paint(arm.outline, in: ctx, rgb: GengarArt.bodyColor)
        let width = arm.side < 0 ? KuroRig.gengarArmLeftLightWidth : KuroRig.gengarArmRightShadowWidth
        paint(arm.edge(width: width), in: ctx, rgb: arm.side < 0 ? GengarArt.highlightColor : GengarArt.shadowColor)
    }

    private static func drawEyes(in ctx: CGContext, physics p: CatPhysics) {
        let closure = max(0, min(1, p.effectiveEyeClosure))
        let eyeY = KuroRig.gengarEyeY
        for (path, lid, shade, x) in [(GengarArt.leftEye, GengarArt.leftLid, GengarArt.leftEyeShadow, KuroRig.gengarLeftEyeX),
                                      (GengarArt.rightEye, GengarArt.rightLid, GengarArt.rightEyeShadow, KuroRig.gengarRightEyeX)] {
            if closure >= 0.72 {
                ctx.addPath(lid); ctx.setStrokeColor(ink); ctx.setLineWidth(1.7); ctx.strokePath()
                continue
            }
            ctx.saveGState()
            ctx.translateBy(x: x, y: eyeY); ctx.scaleBy(x: 1, y: max(0.15, 1 - closure))
            ctx.translateBy(x: -x, y: -eyeY)
            paint(path, in: ctx, rgb: GengarArt.eyeColor, outline: 1.05)
            ctx.addPath(path); ctx.clip()
            paint(shade, in: ctx, rgb: GengarArt.eyeShadowColor)
            if x == KuroRig.gengarLeftEyeX { paint(GengarArt.eyeGlint, in: ctx, rgb: GengarArt.toothColor) }
            ctx.setFillColor(color(GengarArt.pupilColor))
            let gaze = p.eyeGaze.point
            let pupil = CGPoint(x: x + gaze.x * 3, y: eyeY + gaze.y * 2)
            ctx.saveGState()
            ctx.translateBy(x: pupil.x, y: pupil.y)
            ctx.addPath(GengarArt.pupil)
            ctx.fillPath()
            ctx.restoreGState()
            ctx.setFillColor(color(GengarArt.toothColor))
            ctx.fillEllipse(in: CGRect(x: pupil.x - 0.5, y: pupil.y - 1.8, width: 1.3, height: 4))
            ctx.restoreGState()
        }
    }

    private static func color(_ rgb: Int, alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255, alpha: alpha)
    }

    private static func mixRGB(_ start: Int, _ end: Int, amount: CGFloat) -> Int {
        [16, 8, 0].reduce(0) { rgb, shift in
            let a = (start >> shift) & 255
            let b = (end >> shift) & 255
            let channel = Int((CGFloat(a) + CGFloat(b - a) * amount).rounded())
            return rgb | (channel << shift)
        }
    }

    private static func paint(_ path: CGPath, in ctx: CGContext, rgb: Int, outline: CGFloat = 0, clippedTo: CGPath? = nil) {
        if let clippedTo {
            ctx.saveGState()
            ctx.addPath(clippedTo); ctx.clip()
        }
        ctx.addPath(path); ctx.setFillColor(color(rgb)); ctx.fillPath()
        if outline > 0 {
            ctx.addPath(path); ctx.setStrokeColor(ink); ctx.setLineWidth(outline); ctx.strokePath()
        }
        if clippedTo != nil { ctx.restoreGState() }
    }
}
