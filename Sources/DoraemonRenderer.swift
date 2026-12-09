import CoreGraphics
import Foundation
import ImageIO

struct DoraemonRenderer {
    private let head: CGImage
    private let body: CGImage
    private let collar: CGImage
    private let bell: CGImage
    private let hand: CGImage
    private let rightFoot: CGImage
    private let shoulderMask: CGImage

    // These layers share the seated pose drawn by scripts/generate-doraemon-pose.swift.
    static let bundled: DoraemonRenderer? = {
        func image(_ name: String) -> CGImage? {
            guard let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Doraemon"),
                  let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            return CGImageSourceCreateImageAtIndex(source, 0, [
                kCGImageSourceShouldCacheImmediately: true
            ] as CFDictionary)
        }
        guard let head = image("head"), let body = image("body"), let collar = image("collar"), let bell = image("bell"),
              let hand = image("hand"), let rightFoot = image("foot-right"), let shoulderMask = image("shoulder-mask")
        else { return nil }
        return DoraemonRenderer(head: head, body: body, collar: collar, bell: bell, hand: hand,
                               rightFoot: rightFoot, shoulderMask: shoulderMask)
    }()

    private static let ink = CGColor(srgbRed: 0.044, green: 0.067, blue: 0.085, alpha: 1)
    private static let restingOutlineFade = CGGradient(colorsSpace: nil,
                                                      colors: [ink.copy(alpha: 0)!, ink] as CFArray,
                                                      locations: nil)
    private static let coatBlue = CGColor(srgbRed: 0, green: 159.0/255, blue: 222.0/255, alpha: 1)
    private static let handCenter = CGPoint(x: 99, y: 107.2)
    private static let bodyScale: CGFloat = 1.6
    static let figureArtwork = CGAffineTransform(translationX: 64, y: 128)
        .scaledBy(x: 1.12, y: 1.12)
        .translatedBy(x: -64, y: -128)
    private static let shoulderMaskTransform = figureArtwork.translatedBy(x: 0, y: 128).scaledBy(x: 1, y: -1)
    private static let shoulderMaskBounds = CGRect(x: -64, y: -64, width: 256, height: 256)
    static let scruffGrip = CGPoint(x: KuroRig.seatX, y: KuroRig.doraemonCanvasGripY)

    struct Pose {
        let body: CGAffineTransform
        let head: CGAffineTransform
        let face: FaceSurface
        let torso: CGAffineTransform
        let drag: CharacterDragPose

        init(_ physics: CatPhysics) {
            let seat = CatPhysics.seatAnchor
            let drag = CharacterDragPose(physics)
            self.drag = drag
            let seated = CGAffineTransform(translationX: seat.x + physics.bodyShiftX.value, y: seat.y + 24)
                .rotated(by: physics.bodyTilt.value * 0.65 * (1 - drag.lift))
                .scaledBy(x: bodyScale, y: bodyScale)
                .translatedBy(x: -64, y: -128)

            let yaw = physics.headYaw.value
            let pitch = physics.headPitch.value
            let turn = CharacterHeadTurn(yaw: yaw, pitch: pitch, lift: drag.lift)
            let pivot = CGPoint(x: 64, y: KuroRig.doraemonHeadPivotY)
            let breath = sin(physics.time * 2.1) * 0.55
            let downward = min(1, max(0, pitch))
            let pitchDepth = KuroRig.doraemonHeadPitchDepth
                + downward * (KuroRig.doraemonHeadDownPitchDepth - KuroRig.doraemonHeadPitchDepth)
            let shell = turn.offset(depthX: KuroRig.doraemonHeadYawDepth, depthY: pitchDepth)
            torso = drag.torso(shoulderY: KuroRig.doraemonTorsoPivotY)
            let collarY = KuroRig.doraemonCollarCenterY
            let collar = CGPoint(x: pivot.x, y: collarY).applying(figureArtwork)
            let stretchedCollarY = collarY + (collar.applying(torso).y - collar.y) / figureArtwork.d
            let tilt = physics.headTilt.value * 0.45
            let chinDrop = (KuroRig.doraemonChinCenterY - pivot.y) * cos(tilt)
            let contactWidth = KuroRig.doraemonNeckContactHalfWidth + abs(shell.x)
            // Reserve overlap along the collar even when one side of the tilted chin rises.
            let minHeadY = stretchedCollarY + KuroRig.doraemonNeckMinOverlap
                + abs(sin(tilt)) * contactWidth - chinDrop
            let desiredY = pivot.y + pitch * 0.85 + breath + shell.y
            let riseRoom = pivot.y - minHeadY
            // Ease into the neck's travel limit so the head doesn't stop abruptly during a pitch.
            let headY = desiredY < pivot.y && riseRoom > 0
                ? pivot.y + riseRoom * tanh((desiredY - pivot.y) / riseRoom)
                : max(desiredY, minHeadY)
            // Fade the tuck at the ends of the nod and as the chin approaches the bell.
            let seatRoom = stretchedCollarY + KuroRig.doraemonNeckMaxSeatOverlap - (headY + chinDrop)
            let maxSeat = KuroRig.doraemonHeadSeatOffset
            let clearance = min(1, max(0, seatRoom / (2 * maxSeat)))
            let headSeat = maxSeat * max(0, 1 - pitch * pitch)
                * clearance * clearance * (3 - 2 * clearance)
            head = CGAffineTransform(translationX: pivot.x + shell.x, y: headY + headSeat)
                .rotated(by: tilt)
                .translatedBy(x: -pivot.x, y: -pivot.y)
            face = FaceSurface(yaw: yaw, pitch: pitch, lift: drag.lift)
            let grip = CGPoint(x: 64, y: KuroRig.doraemonArtGripY).applying(head).applying(figureArtwork)
            body = drag.hangingBody(seated, localGrip: grip, canvasGrip: scruffGrip)
        }

        fileprivate func wrists(_ physics: CatPhysics) -> (left: Wrist, right: Wrist) {
            let toSprite = body.inverted()
            let left = wristPose(paw: physics.leftPaw.point, rest: CatPhysics.leftPawRest,
                                 idleHand: CGPoint(x: 27.5, y: 98.1), toSprite: toSprite)
            let right = wristPose(paw: physics.rightPaw.point, rest: CatPhysics.rightPawRest,
                                  idleHand: CGPoint(x: 100.5, y: 98.1), toSprite: toSprite)
            func suspend(_ wrist: Wrist, side: CGFloat, y: CGFloat) -> Wrist {
                let hanging = CGPoint(x: 64 + side * KuroRig.doraemonWristSpread, y: y)
                return (drag.wrist(wrist.point, hanging: hanging), wrist.reach * (1 - drag.lift))
            }
            return (suspend(left, side: -1, y: KuroRig.doraemonWristY),
                    suspend(right, side: 1, y: KuroRig.doraemonKeyboardWristY))
        }
    }

    fileprivate typealias Wrist = (point: CGPoint, reach: CGFloat)

    static func dragHands(_ physics: CatPhysics) -> (left: CGPoint, right: CGPoint) {
        let pose = Pose(physics)
        let hands = pose.wrists(physics)
        return (hands.left.point.applying(pose.body), hands.right.point.applying(pose.body))
    }

    static func hitTest(point: CGPoint, physics: CatPhysics) -> CatHitZone? {
        let pose = Pose(physics)
        let local = point.applying(pose.body.inverted())
        let face = local.applying(figureArtwork.inverted()).applying(pose.head.inverted())
        if pow((face.x - 64) / 39, 2) + pow((face.y - 46) / 34, 2) <= 1 { return .head }
        let body = local.applying(pose.torso.inverted()).applying(figureArtwork.inverted())
        if pow((body.x - 64) / 44, 2) + pow((body.y - 105) / 24, 2) <= 1 { return .body }
        return nil
    }

    func draw(in ctx: CGContext, physics: CatPhysics, eyeColor: CGColor, alwaysHunt: Bool, keyboardDeck: CGPath,
              drawHeldPointer: (() -> Void)? = nil) {
        let pose = Pose(physics)
        let behindKeyboard = CGMutablePath()
        behindKeyboard.addRect(CGRect(origin: .zero, size: CatPhysics.canvasSize))
        behindKeyboard.addPath(keyboardDeck)

        ctx.saveGState()
        ctx.saveGState()
        ctx.interpolationQuality = .high
        ctx.addPath(behindKeyboard)
        ctx.clip(using: .evenOdd)
        ctx.concatenate(pose.body)
        ctx.concatenate(pose.torso)
        ctx.concatenate(Self.figureArtwork)
        drawSprite(body, in: ctx)
        drawSprite(rightFoot, in: ctx)
        ctx.restoreGState()

        // Carried peripherals sit in front of the feet and behind the gripping hands.
        // Run the scene callback in canvas space before entering the arm transform.
        drawHeldPointer?()
        ctx.interpolationQuality = .high
        ctx.saveGState()
        ctx.concatenate(pose.body)
        let (leftHand, rightHand) = pose.wrists(physics)
        drawSleeve(in: ctx, wrist: leftHand.point, reach: leftHand.reach, lift: pose.drag.lift, isLeft: true)
        drawSleeve(in: ctx, wrist: rightHand.point, reach: rightHand.reach, lift: pose.drag.lift, isLeft: false)
        drawHand(in: ctx, at: leftHand.point)
        drawHand(in: ctx, at: rightHand.point)

        // Cover the sleeve roots with the band, then draw the chin over it.
        ctx.saveGState()
        ctx.concatenate(pose.torso)
        ctx.concatenate(Self.figureArtwork)
        drawSprite(collar, in: ctx)
        ctx.restoreGState()

        ctx.concatenate(Self.figureArtwork)
        ctx.concatenate(pose.head)
        drawSprite(head, in: ctx)
        drawFace(in: ctx, surface: pose.face, physics: physics, tint: eyeColor, alwaysHunt: alwaysHunt)
        ctx.restoreGState()

        // Draw the bell on top of the band, with the same keyboard cutout as the torso.
        ctx.addPath(behindKeyboard)
        ctx.clip(using: .evenOdd)
        ctx.concatenate(pose.body)
        ctx.concatenate(pose.torso)
        ctx.concatenate(Self.figureArtwork)
        drawSprite(bell, in: ctx)
        ctx.restoreGState()
    }

    private static func wristPose(paw: CGPoint, rest: CGPoint, idleHand: CGPoint,
                                  toSprite: CGAffineTransform) -> Wrist {
        let distance = hypot(paw.x - rest.x, paw.y - rest.y)
        let progress = min(1, distance / 10)
        let reach = progress * progress * (3 - 2 * progress)
        let target = paw.applying(toSprite)
        let point = CGPoint(x: idleHand.x + (target.x - idleHand.x) * reach,
                            y: idleHand.y + (target.y - idleHand.y) * reach)
        return (point, reach)
    }

    private func drawHand(in ctx: CGContext, at point: CGPoint) {
        drawSprite(hand, in: ctx, offset: CGPoint(x: point.x - Self.handCenter.x, y: point.y - Self.handCenter.y))
    }

    private func drawSleeve(in ctx: CGContext, wrist: CGPoint, reach: CGFloat, lift: CGFloat, isLeft: Bool) {
        let side: CGFloat = isLeft ? -1 : 1
        let relaxed = 1 - reach
        let shoulder = CGPoint(x: 64 + side * (20 + 0.5 * relaxed), y: 86).applying(Self.figureArtwork)
        let dx = wrist.x - shoulder.x
        let dy = wrist.y - shoulder.y
        // In the resting pose the upper arm angles out toward the hand from the collar.
        let shoulderOutward = side * (0.38 + 0.30 * relaxed)
        let shoulderDown = 0.925 - 0.192 * relaxed
        let shoulderCurveLength = min(hypot(dx, dy) * 0.35, 10)
        let shoulderControl = CGPoint(x: shoulder.x + shoulderOutward * shoulderCurveLength,
                                      y: shoulder.y + shoulderDown * shoulderCurveLength)
        let wristControl = CGPoint(x: wrist.x - dx * 0.33, y: wrist.y - dy * 0.33)

        let tangentLength = hypot(shoulderOutward, shoulderDown)
        let rootOverlap = KuroRig.doraemonSleeveRootOverlap * lift
        let root = CGPoint(x: shoulder.x - shoulderOutward / tangentLength * rootOverlap,
                           y: shoulder.y - shoulderDown / tangentLength * rootOverlap)
        let sleeve = CGMutablePath()
        sleeve.move(to: root)
        if rootOverlap > 0 { sleeve.addLine(to: shoulder) }
        sleeve.addCurve(to: wrist, control1: shoulderControl, control2: wristControl)
        let sleeveWidth: CGFloat = 10.9
        let outlineWidth: CGFloat = 1.45

        ctx.saveGState()
        ctx.setLineCap(.butt)
        ctx.setStrokeColor(Self.ink)
        ctx.setLineWidth(sleeveWidth + outlineWidth)

        // The seated shoulder mask hides the inner edge of a downward, hanging arm.
        // Fade in its full outline as it lifts, before painting the blue sleeve.
        if lift > 0 {
            ctx.saveGState()
            ctx.setAlpha(lift)
            ctx.addPath(sleeve)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Keep the short inner edge visible just above the hand in the resting pose.
        if relaxed > 0, let fade = Self.restingOutlineFade {
            ctx.saveGState()
            let innerEdge = CGRect(x: wrist.x - side * 8 - 7, y: wrist.y - 11, width: 14, height: 16)
            ctx.addEllipse(in: innerEdge)
            ctx.clip()
            ctx.setAlpha(relaxed)
            ctx.addPath(sleeve)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            ctx.drawLinearGradient(fade, start: CGPoint(x: wrist.x, y: wrist.y - 9),
                                   end: CGPoint(x: wrist.x, y: wrist.y - 4), options: .drawsAfterEndLocation)
            ctx.restoreGState()
        }

        // Preserve the arm outline where it overlaps the belly or feet.
        ctx.saveGState()
        let maskTransform = isLeft ? Self.shoulderMaskTransform
            : Self.shoulderMaskTransform.translatedBy(x: 128, y: 0).scaledBy(x: -1, y: 1)
        ctx.concatenate(maskTransform)
        ctx.clip(to: Self.shoulderMaskBounds, mask: shoulderMask)
        ctx.concatenate(maskTransform.inverted())
        ctx.addPath(sleeve)
        ctx.strokePath()
        ctx.restoreGState()

        // Overlap the blue fill past the outlined butt cap. Ending both strokes
        // on the same diagonal leaves a dark antialias fringe across the shoulder.
        let blueSleeve = CGMutablePath()
        let overlap = outlineWidth * 0.5 * lift
        blueSleeve.move(to: CGPoint(x: root.x - shoulderOutward / tangentLength * overlap,
                                   y: root.y - shoulderDown / tangentLength * overlap))
        if overlap > 0 { blueSleeve.addLine(to: root) }
        if rootOverlap > 0 { blueSleeve.addLine(to: shoulder) }
        blueSleeve.addCurve(to: wrist, control1: shoulderControl, control2: wristControl)
        ctx.addPath(blueSleeve)
        ctx.setStrokeColor(Self.coatBlue)
        ctx.setLineWidth(sleeveWidth - outlineWidth)
        ctx.strokePath()
        ctx.restoreGState()
    }

    struct FaceSurface {
        private let downward: CGFloat
        private let turn: CharacterHeadTurn
        private let squeeze: CGFloat

        init(yaw: CGFloat, pitch: CGFloat, lift: CGFloat) {
            downward = min(1, max(0, pitch))
            let pitchGain = KuroRig.doraemonFacePitchGain
                + downward * (KuroRig.doraemonFaceDownPitchGain - KuroRig.doraemonFacePitchGain)
            turn = CharacterHeadTurn(yaw: yaw * KuroRig.doraemonFaceYawGain,
                                     pitch: pitch * pitchGain, lift: lift)
            // The white face is a patch on the front of a sphere: as the head turns it
            // narrows toward the far side, so more of the blue shell stays visible.
            squeeze = KuroRig.doraemonFaceYawSqueeze * min(1, abs(yaw)) * (1 - lift)
        }

        func project(_ point: CGPoint) -> CGPoint {
            let rawX = point.x - KuroRig.doraemonFaceCenterX
            let y = point.y - KuroRig.doraemonFaceCenterY
            let u = rawX / KuroRig.doraemonFaceRadiusX, v = y / KuroRig.doraemonFaceRadiusY
            let sphere = sqrt(max(0, 1 - u * u - v * v))
            let depth = KuroRig.doraemonFaceDepth * sphere

            // A sphere keeps its round outline when it turns, so the shell must not be scaled.
            // The turn has to come from the surface: the patch narrows toward the far side
            // (squeeze) while its centre, being the closest point, slides furthest sideways
            // (sinYaw * depth). That sideways lead is what reads as the middle of the face
            // bulging out of the ball instead of sliding as a flat disc.
            let x = rawX * (1 - squeeze)
            let shift = turn.anchorOffset(CGPoint(x: x, y: y),
                                          depth: depth - downward * KuroRig.doraemonFaceDownPivotDepth)
            return CGPoint(x: point.x + shift.x, y: point.y + shift.y)
        }

        func path(_ nodes: [(op: Character, points: [CGFloat])]) -> CGPath {
            let result = CGMutablePath()
            var current = CGPoint.zero
            for (op, points) in nodes {
                switch op {
                case "M":
                    current = CGPoint(x: points[0], y: points[1])
                    result.move(to: project(current))
                case "L":
                    let end = CGPoint(x: points[0], y: points[1])
                    for step in 1...8 {
                        let t = CGFloat(step) / 8
                        result.addLine(to: project(CGPoint(x: current.x + (end.x - current.x) * t,
                                                            y: current.y + (end.y - current.y) * t)))
                    }
                    current = end
                case "Q":
                    let control = CGPoint(x: points[0], y: points[1])
                    let end = CGPoint(x: points[2], y: points[3])
                    for step in 1...16 {
                        let t = CGFloat(step) / 16, u = 1 - t
                        result.addLine(to: project(CGPoint(x: u * u * current.x + 2 * u * t * control.x + t * t * end.x,
                                                            y: u * u * current.y + 2 * u * t * control.y + t * t * end.y)))
                    }
                    current = end
                case "C":
                    let end = CGPoint(x: points[4], y: points[5])
                    for step in 1...16 {
                        let t = CGFloat(step) / 16, u = 1 - t
                        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                        let x = a * current.x + b * points[0] + c * points[2] + d * end.x
                        let y = a * current.y + b * points[1] + c * points[3] + d * end.y
                        result.addLine(to: project(CGPoint(x: x, y: y)))
                    }
                    current = end
                default:
                    result.closeSubpath()
                }
            }
            return result
        }

        func ellipse(_ rect: CGRect) -> CGPath {
            let path = CGMutablePath()
            for step in 0..<32 {
                let angle = CGFloat(step) * .pi / 16
                let point = project(CGPoint(x: rect.midX + cos(angle) * rect.width / 2,
                                            y: rect.midY + sin(angle) * rect.height / 2))
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
            return path
        }
    }

    private static let faceClip: (shell: CGPath, outlineCutout: CGPath) = {
        let shell = FaceSurface(yaw: 0, pitch: 0, lift: 0).path(KuroRig.doraemonFaceShell)
        // The fill overlaps the inner antialiasing of the ink and hides the blue seam.
        let edge = shell.copy(strokingWithWidth: 2 * KuroRig.doraemonFaceClipInset,
                              lineCap: .round, lineJoin: .round, miterLimit: 1)
        let clip = CGMutablePath()
        clip.addPath(shell)
        clip.addPath(edge)
        return (shell, clip)
    }()
    private static let faceWhite = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    // Keep the face a flat pure white: no bluish edge shading.
    private static let faceEdge = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    private static let faceLight = CGGradient(colorsSpace: nil, colors: [faceWhite, faceEdge] as CFArray,
                                             locations: [0.37, 1])!
    private static let noseRed = CGColor(srgbRed: 0.88, green: 0.11, blue: 0.15, alpha: 1)


    private func drawFace(in ctx: CGContext, surface: FaceSurface, physics: CatPhysics, tint: CGColor,
                          alwaysHunt: Bool) {
        func paint(_ path: CGPath, fill: CGColor? = nil, line: CGFloat) {
            ctx.setStrokeColor(Self.ink)
            ctx.setLineWidth(line)
            ctx.addPath(path)
            if let fill {
                ctx.setFillColor(fill)
                ctx.drawPath(using: .fillStroke)
            } else {
                ctx.strokePath()
            }
        }
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        // The white face extends past the chin so the head outline supplies its lower edge.
        ctx.addPath(Self.faceClip.shell); ctx.clip()
        ctx.addPath(Self.faceClip.outlineCutout); ctx.clip(using: .evenOdd)
        let mask = surface.path(KuroRig.doraemonFaceMask)
        ctx.saveGState()
        ctx.addPath(mask); ctx.clip()
        let light = surface.project(CGPoint(x: 59, y: 48))
        ctx.drawRadialGradient(Self.faceLight, startCenter: light, startRadius: 0,
                               endCenter: light, endRadius: 36, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
        paint(mask, line: 1.2)

        for x: CGFloat in [47.8, 64] {
            paint(surface.ellipse(CGRect(x: x, y: 23.4, width: 16.2, height: 21)), fill: Self.faceWhite, line: 1.1)
        }
        paint(surface.path(KuroRig.doraemonFaceFeatures), line: 1.35)
        paint(surface.ellipse(CGRect(x: 58.4, y: 39.3, width: 11.2, height: 10.7)), fill: Self.noseRed, line: 1.25)
        ctx.setFillColor(Self.faceWhite)
        ctx.addPath(surface.ellipse(CGRect(x: 60.7, y: 41, width: 2.8, height: 2.5)))
        ctx.fillPath()

        let closure = physics.effectiveEyeClosure
        let hunt = alwaysHunt ? min(1, max(0, physics.huntIntensity.value)) : 0
        let gaze = physics.eyeGaze.point
        for side: CGFloat in [-1, 1] {
            let center = CGPoint(x: 64 + side * 8.1, y: 34.4)
            if closure >= 0.62 {
                let lid = surface.path([("M", [center.x - 4, center.y + 2]),
                                        ("Q", [center.x, center.y - (physics.isHappyClosedEyes ? 3 : 0),
                                               center.x + 4, center.y + 2])])
                paint(lid, line: 1.6)
            } else {
                let x = center.x - side + gaze.x * 2.4
                let y = center.y + 1.4 + gaze.y * 2.4
                let w = (2.1 + hunt * 1.8) * physics.pupilScale.value
                let h = (3.1 + hunt * 0.8) * (1 - closure)
                let pupil = CGRect(x: x - w, y: y - h, width: w * 2, height: h * 2)
                ctx.saveGState()
                ctx.addPath(surface.ellipse(CGRect(x: center.x - 7.3, y: center.y - 8.7, width: 14.6, height: 16.5)))
                ctx.clip()
                if hunt > 0.01 {
                    ctx.setFillColor(tint.copy(alpha: hunt * 0.85) ?? tint)
                    ctx.addPath(surface.ellipse(pupil.insetBy(dx: -1.1, dy: -1.1)))
                    ctx.fillPath()
                }
                ctx.setFillColor(Self.ink)
                ctx.addPath(surface.ellipse(pupil))
                ctx.fillPath()
                ctx.restoreGState()
            }
        }
        ctx.restoreGState()
    }

    private func drawSprite(_ image: CGImage, in ctx: CGContext, offset: CGPoint = .zero) {
        ctx.saveGState()
        ctx.translateBy(x: offset.x, y: 128 + offset.y)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: 128, height: 128))
        ctx.restoreGState()
    }
}
