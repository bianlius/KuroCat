import AppKit
import CoreGraphics

/// Three front-facing mice with independently mounted forearms.
enum MausholdRenderer {
    static let scruffGrip = CGPoint(x: KuroRig.seatX + KuroRig.mausholdSeatOffsetX,
                                    y: KuroRig.mausholdCanvasGripY)

    struct Layer {
        let path: CGPath
        let transform: CGAffineTransform
        let color: CGColor
        let stroke: CGFloat
        let clip: CGPath?
    }

    private static func color(_ rgb: Int) -> CGColor {
        CGColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
    private static let ink = color(MausholdArt.inkColor)
    private static let line = color(MausholdArt.lineColor)
    private static let earColor = color(MausholdArt.earColor)
    private static let earShadeColor = color(MausholdArt.earShadeColor)
    private static let bodyColor = color(MausholdArt.bodyColor)
    private static let clothColor = color(MausholdArt.clothColor)
    private static let clothShadeColor = color(MausholdArt.clothShadeColor)

    private static func ease(_ v: CGFloat) -> CGFloat {
        let x = max(0, min(1, v)); return x * x * (3 - 2 * x)
    }
    private static func clamp(_ v: CGFloat, _ limit: CGFloat = 1) -> CGFloat {
        max(-limit, min(limit, v))
    }
    private static func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
    private static func rotation(_ angle: CGFloat, around p: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: -p.x, y: -p.y)
            .concatenating(CGAffineTransform(rotationAngle: angle))
            .concatenating(CGAffineTransform(translationX: p.x, y: p.y))
    }
    private static func rimmed(_ path: CGPath, _ t: CGAffineTransform) -> CGPath {
        var transform = t
        return path.copy(using: &transform) ?? path
    }

    struct Arm {
        let outline: CGPath
        let paw: CGAffineTransform
    }

    struct Pose {
        let body, torso, head: CGAffineTransform
        let paws: [CGPoint]
        let lean: [CGPoint]
        let mounts: [CGAffineTransform]
        let pupSide: CGFloat
        let nearPaw: CGPoint
        var left: CGPoint { paws[0] }
        var right: CGPoint { paws[2] }
        let lift, swing, vertical, sleep, closure, yaw, pitch, tilt, time: CGFloat
        let lookDelta: [CGPoint]
        let gaze: CGPoint
        let headAngle: CGFloat

        var world: CGAffineTransform { torso.concatenating(body) }
        var headWorld: CGAffineTransform { head.concatenating(world) }

        // Art-space centres of the three mice (left pup, left adult, right adult) and their spread offsets. Each mouse is drawn with its own
        // transform so the family reads as three separate pets, not one blob.
        static let headCenters: [CGPoint] = [
            CGPoint(x: KuroRig.mausholdMouse0X, y: KuroRig.mausholdPupEyeY),
            CGPoint(x: KuroRig.mausholdMouse1X, y: KuroRig.mausholdAdultEyeY),
            CGPoint(x: KuroRig.mausholdMouse2X, y: KuroRig.mausholdAdultEyeY),
        ]
        static let spreads: [CGPoint] = [
            CGPoint(x: KuroRig.mausholdMouse0SpreadX, y: KuroRig.mausholdMouse0SpreadY),
            CGPoint(x: KuroRig.mausholdMouse1SpreadX, y: KuroRig.mausholdMouse1SpreadY),
            CGPoint(x: KuroRig.mausholdMouse2SpreadX, y: KuroRig.mausholdMouse2SpreadY),
        ]
        static func idleTransform(_ index: Int, time: CGFloat, lift: CGFloat, sleep: CGFloat) -> CGAffineTransform {
            let phase: [CGFloat] = [0.0, 1.9, 3.4]
            let amp: [CGFloat] = [0.9, 0.7, 0.75]
            let calm = (1 - lift) * (1 - sleep)
            let bob = sin(time * KuroRig.mausholdIdleBobSpeed + phase[index])
                * KuroRig.mausholdIdleBobGain * amp[index] * calm
            let sway = sin(time * KuroRig.mausholdIdleSwaySpeed + phase[index] * 1.3)
                * KuroRig.mausholdIdleSwayGain * amp[index] * calm
            return rotation(sway, around: headCenters[index])
                .concatenating(CGAffineTransform(translationX: 0, y: bob))
        }
        func mouseTransform(_ index: Int) -> CGAffineTransform { mounts[index] }
        // Solve both paws together. Only the reach beyond a comfortable arm span
        // moves the shoulders. The two key springs also drive the return to rest.
        static let reachLimit = KuroRig.mausholdTypingReachRatio * (
            hypot(KuroRig.mausholdAdultPawOffset - KuroRig.mausholdAdultNeckOffset,
                  KuroRig.mausholdAdultPawY - KuroRig.mausholdAdultNeckY) + KuroRig.mausholdAdultArmRadius)
        static func typingLean(_ i: Int, _ keys: [CatPhysics.MausholdKey], _ base: CGAffineTransform,
                               _ activity: CGFloat) -> CGPoint {
            let inverse = base.inverted()
            var lateral: CGFloat = 0, weight: CGFloat = 0, drop: CGFloat = 0
            func demand(_ side: CGFloat, _ shift: CGFloat) -> (CGFloat, CGFloat) {
                let key = keys[i - 1 + ((i == 1) == (side < 0) ? 0 : 2)]
                let reach = max(0, min(1, key.reach.value)) * activity
                let target = key.point.applying(inverse)
                let dx = target.x - headCenters[i].x - side*KuroRig.mausholdAdultNeckOffset - shift
                let span = sqrt(max(0, reachLimit*reachLimit - dx*dx))
                return (dx, max(0, target.y - KuroRig.mausholdAdultNeckY - span)*reach)
            }
            for side: CGFloat in [-1, 1] {
                let (dx, need) = demand(side, 0)
                lateral += dx*need
                weight += need
            }
            let x = clamp(lateral/max(weight, KuroRig.mausholdTypingDropLimit), KuroRig.mausholdTypingSideLimit*activity)
            for side: CGFloat in [-1, 1] { drop = max(drop, demand(side, x).1) }
            return CGPoint(x: x, y: min(drop, KuroRig.mausholdTypingDropLimit*activity))
        }
        func skullTransform(_ i: Int) -> CGAffineTransform {
            let k: CGFloat = i == 0 ? KuroRig.mausholdPupGazeScale : 1
            let cx = Pose.headCenters[i].x
            let neck = i == 0 ? KuroRig.mausholdPupNeckY : KuroRig.mausholdAdultNeckY
            let x = clamp(yaw + lookDelta[i].x), y = clamp(pitch + lookDelta[i].y)
            let bow = lean[i].y / KuroRig.mausholdTypingDropLimit * KuroRig.mausholdTypingPitch
            return CGAffineTransform(translationX: -cx, y: -neck)
                .concatenating(CGAffineTransform(scaleX: 1 - KuroRig.mausholdHeadYawForeshorten*x*x,
                                                 y: cos(bow) - KuroRig.mausholdHeadPitchForeshorten*y*y))
                .concatenating(CGAffineTransform(rotationAngle: headAngle + KuroRig.mausholdHeadRoll*x))
                .concatenating(CGAffineTransform(translationX: cx + x*KuroRig.mausholdHeadYawTravel*k,
                                                 y: neck + y*KuroRig.mausholdHeadPitchTravel*k))
        }
        // Head and body share a contour. Fade the turn out at the fixed shoulder joins.
        func turned(_ path: CGPath, _ i: Int) -> CGPath {
            let skull = skullTransform(i)
            let neck = i == 0 ? KuroRig.mausholdPupNeckY : KuroRig.mausholdAdultNeckY
            let span = (neck - Pose.headCenters[i].y) * KuroRig.mausholdNeckBlendRatio
            return mapPath(path) { q, _ in
                if i != 0 && q.y > neck {
                    let t = min(1, (q.y-neck)/(KuroRig.mausholdTypingFootY-neck))
                    return CGPoint(x: q.x - t*lean[i].x, y: q.y - t*min(lean[i].y, KuroRig.mausholdTypingCrouch))
                }
                return lerp(q, q.applying(skull), ease((neck - q.y) / span))
            }
        }
        func silhouette(_ i: Int) -> CGPath {
            let base = i == 0 ? pupPath(MausholdArt.mouse0Silhouette, MausholdArt.sideSilhouette)
                : (i == 1 ? MausholdArt.mouse1Silhouette : MausholdArt.mouse2Silhouette)
            return turned(base, i)
        }
        func headTransform(_ index: Int) -> CGAffineTransform {
            let k: CGFloat = index == 0 ? KuroRig.mausholdPupGazeScale : 1
            let d = lookDelta[index]
            return CGAffineTransform(translationX: clamp(yaw + d.x) * KuroRig.mausholdYawShiftGain * k,
                                     y: clamp(pitch + d.y) * KuroRig.mausholdPitchShiftGain * k)
                .concatenating(skullTransform(index))
        }
        func eyeTransform(_ index: Int) -> CGAffineTransform {
            let k: CGFloat = index == 0 ? KuroRig.mausholdPupGazeScale : 1
            let d = lookDelta[index]
            let x = clamp(gaze.x + d.x * 0.88), y = clamp(gaze.y + d.y * 0.85)
            let travel = y > 0 ? KuroRig.mausholdPupilTravelDownY : KuroRig.mausholdPupilTravelY
            return CGAffineTransform(translationX: x * KuroRig.mausholdPupilTravelX * k, y: y * travel * k)
                .concatenating(headTransform(index))
        }

        static func joint(_ i: Int, paw: Bool) -> CGPoint {
            let adult = i == 1 || i == 2
            let dx = adult
                ? (paw ? KuroRig.mausholdAdultPawOffset : KuroRig.mausholdAdultRootOffset)
                : (paw ? KuroRig.mausholdPupPawOffset : KuroRig.mausholdPupRootOffset)
            let y = adult
                ? (paw ? KuroRig.mausholdAdultPawY : KuroRig.mausholdAdultRootY)
                : (paw ? KuroRig.mausholdPupPawY : KuroRig.mausholdPupRootY)
            return CGPoint(x: headCenters[i].x + (i == 1 ? -dx : dx), y: y)
        }
        // Matching path topology is verified by build-maushold-art.py.
        func pupPath(_ front: CGPath, _ side: CGPath) -> CGPath {
            if pupSide <= 0 { return front }
            if pupSide >= 1 { return side }
            var points: [CGPoint] = []
            front.applyWithBlock { element in
                let e = element.pointee
                let count = e.type == .addCurveToPoint ? 3 : e.type == .addQuadCurveToPoint ? 2 : e.type == .closeSubpath ? 0 : 1
                for j in 0..<count { points.append(e.points[j]) }
            }
            return mapPath(side) { q, i in lerp(points[i], q, pupSide) }
        }
        private func mapPath(_ source: CGPath, _ transform: @escaping (CGPoint, Int) -> CGPoint) -> CGPath {
            var i = 0
            let path = CGMutablePath()
            source.applyWithBlock { element in
                let e = element.pointee
                func point(_ j: Int) -> CGPoint { transform(e.points[j], i+j) }
                switch e.type {
                case .moveToPoint: path.move(to: point(0)); i += 1
                case .addLineToPoint: path.addLine(to: point(0)); i += 1
                case .addQuadCurveToPoint: path.addQuadCurve(to: point(1), control: point(0)); i += 2
                case .addCurveToPoint: path.addCurve(to: point(2), control1: point(0), control2: point(1)); i += 3
                case .closeSubpath: path.closeSubpath()
                @unknown default: break
                }
            }
            return path
        }
        // A mirrored rest pose with an independent target for each adult paw.
        func arm(_ i: Int, primary: Bool) -> Arm {
            let center = Pose.headCenters[i].x
            let side: CGFloat = (i == 1) == primary ? -1 : 1
            let root = Pose.joint(i, paw: false)
            let near = i == 0 && !primary ? pupSide : 0
            let end = primary ? paws[i] : (i == 0 ? nearPaw : paws[i+2])
            let r = i == 0 ? KuroRig.mausholdPupArmRadius : KuroRig.mausholdAdultArmRadius
            let neckX = i == 0 ? KuroRig.mausholdPupNeckOffset : KuroRig.mausholdAdultNeckOffset
            let neckY = i == 0 ? KuroRig.mausholdPupNeckY : KuroRig.mausholdAdultNeckY
            // With a far and a near key held together, tuck the near elbow up
            // and let the forearm point across the keyboard without folding over.
            let y = i == 0 ? root.y : min(root.y, max(neckY, end.y - 1.5*r))
            let dy = end.y - y
            let tuck: CGFloat = i == 0 ? 0 : ease((root.y + 2*r - end.y)/(2*r))
            let extensionY = max(0, end.y - Pose.joint(i, paw: true).y)
            let turn: CGFloat = i == 0 ? pupSide : 0
            let shoulder = primary ? KuroRig.mausholdPupFarShoulder : KuroRig.mausholdPupNearShoulder
            let rootX = abs(root.x-center) * (1-turn) + shoulder * turn
            let x = rootX - r*KuroRig.mausholdArmShoulderInset*ease(extensionY/(r*5))
            let dx = side*(end.x-center) - x
            // A relaxed upper arm and a wrist that turns back towards the key.
            let start = (1-tuck)*min(dy*KuroRig.mausholdArmShoulderSlope, r*KuroRig.mausholdArmElbowLimit) + tuck*dx
            let bend = primary ? -KuroRig.mausholdPupFarElbowBend : KuroRig.mausholdPupElbowBend
            let finish = (1-tuck)*(dx*KuroRig.mausholdArmWristSlope - min(dy*0.32, r*KuroRig.mausholdArmWristLimit)) + tuck*dx
            let c = 3*dx - 2*start - finish
            let d = start + finish - 2*dx
            func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint { CGPoint(x: center + side*u, y: v) }
            let path = CGMutablePath()
            var inner: [CGPoint] = []
            var nx: CGFloat = 0, ny: CGFloat = 0
            // Offset the cubic centerline by the same radius at every section.
            for j in 0...12 {
                let t = CGFloat(j)/12
                // In profile the elbow drops below the shoulder-to-wrist line.
                // Blend the centreline and its derivative before offsetting both edges.
                let arc = bend*t*(1-t), slope = bend*(1-2*t)
                let u = x + (1-turn)*t*(start + t*(c + t*d)) + turn*(t*dx + arc*dy)
                let v = y + t*dy - turn*arc*dx
                nx = dy - turn*slope*dx
                ny = -((1-turn)*(start + t*(2*c + 3*t*d)) + turn*(dx + slope*dy))
                let scale = r / max(0.001, hypot(nx, ny))
                nx *= scale
                ny *= scale
                let outer = point(u+nx, v+ny)
                if j == 0 {
                    // End the shoulder on the arm tangent, including inward reaches.
                    // The visible shoulder on the chest starts with a rounded open arc.
                    path.move(to: lerp(point(neckX, neckY), point(u+ny, v-nx), near))
                    let tangent = point(u+ny+nx*0.55, v-nx+ny*0.55)
                    path.addCurve(to: outer, control1: lerp(point(neckX+r*0.55, neckY+r*0.28), tangent, near),
                                  control2: point(u+nx+ny*0.7, v+ny-nx*0.7))
                } else {
                    path.addLine(to: outer)
                }
                inner.append(point(u-nx, v-ny))
            }
            let tip = point(x+dx, end.y)
            let paw = CGAffineTransform(a: side*nx, b: ny, c: -side*ny, d: nx, tx: tip.x, ty: tip.y)
            // Continue the same open outline through the fingers, without a wrist seam.
            MausholdArt.pawTip.applyWithBlock { element in
                guard element.pointee.type == .addCurveToPoint else { return }
                let pts = element.pointee.points
                path.addCurve(to: pts[2].applying(paw), control1: pts[0].applying(paw),
                              control2: pts[1].applying(paw))
            }
            for q in inner.dropLast().reversed() { path.addLine(to: q) }
            return Arm(outline: path, paw: paw)
        }

        init(_ p: CatPhysics) {
            let lift = ease(p.scruffDrag.value)
            let swing = clamp(p.scruffSwing.value)
            let vertical = clamp(p.scruffSwingY.value)
            let sleep = ease(p.lieIntensity.value)
            let closure = max(0, min(1, p.effectiveEyeClosure))
            let yaw = clamp(p.headYaw.value), pitch = clamp(p.headPitch.value), tilt = p.headTilt.value
            let time = p.time
            let gaze = p.eyeGaze.point

            let mouseTarget = p.isTabletActive || p.isTrackpadActive ? p.leftPaw.target :
                CGPoint(x: KuroRig.mausholdPupMouseBaseX + p.mouseOffset.point.x,
                        y: KuroRig.mausholdPupMouseBaseY + p.mouseOffset.point.y)

            let seated = CGAffineTransform(translationX: CatPhysics.seatAnchor.x + p.bodyShiftX.value + KuroRig.mausholdSeatOffsetX,
                                            y: CatPhysics.seatAnchor.y + KuroRig.mausholdSeatOffsetY)
                .rotated(by: (p.bodyTilt.value * KuroRig.mausholdBodyTiltGain - p.dizzyIntensity.value * 0.15) * (1 - lift))
                .scaledBy(x: KuroRig.mausholdScale, y: KuroRig.mausholdScale)
                .translatedBy(x: -KuroRig.mausholdArtCenterX, y: -KuroRig.mausholdArtSeatY)
            let grip = CGPoint(x: KuroRig.mausholdArtGripX, y: KuroRig.mausholdArtGripY).applying(seated)
            let pin = lerp(grip, scruffGrip, lift)
            // Idle motion is per-mouse (see idleTransform); the body itself
            // only follows the user's drag/swing so the family no longer rocks together.
            let suspension = CGAffineTransform(translationX: -grip.x, y: -grip.y)
                .concatenating(CGAffineTransform(rotationAngle: swing * lift * KuroRig.mausholdSwingGain))
                .concatenating(CGAffineTransform(translationX: pin.x, y: pin.y))
            let bodyValue = seated.concatenating(suspension)
            let torsoValue = CGAffineTransform(translationX: 0,
                                               y: sin(time * 2.1) * KuroRig.mausholdBreathBob + sleep * KuroRig.mausholdSleepBodyDrop)
            let hc = CGPoint(x: KuroRig.mausholdHeadCenterX, y: KuroRig.mausholdHeadCenterY)
            let headAngleValue = tilt * KuroRig.mausholdHeadTiltGain
            let headValue = rotation(headAngleValue, around: hc)

            let w = torsoValue.concatenating(bodyValue)
            // The mouse moves under the hands, independently of the standing pup.
            let mouse = !p.isTabletActive && !p.isTrackpadActive
            let side: CGFloat = mouse ? 1-lift : 0
            let push = max(0, min(1, p.leftPawReach.value)) * (1-sleep)
            let c = Pose.headCenters[0]
            let base = Pose.idleTransform(0, time: time, lift: lift, sleep: sleep).concatenating(w)
            let pivot = c.applying(base)
            let standing = CGPoint(x: KuroRig.mausholdPupMouseBaseX + KuroRig.mausholdPupSideX,
                                   y: KuroRig.mausholdPupMouseBaseY + KuroRig.mausholdPupSideY)
            let mount0 = base.concatenating(CGAffineTransform(translationX: (standing.x-pivot.x)*side, y: (standing.y-pivot.y)*side))
            self.pupSide = side
            let press = max(p.mousePressLeft.value, p.mousePressRight.value, p.mousePressMiddle.value)
            // Slide across the mouse shell to absorb part of the travel, keeping the click stroke.
            func gripSlide(_ delta: CGFloat) -> CGFloat {
                clamp(delta * KuroRig.mausholdPupGripSlide, KuroRig.mausholdPupGripSlideLimit)
            }
            let gripCenter = CGPoint(
                x: mouseTarget.x - gripSlide(p.mouseOffset.point.x),
                y: mouseTarget.y - gripSlide(p.mouseOffset.point.y) + press * KuroRig.mausholdPupPressDrop)
            let edge = CGPoint(x: gripCenter.x + KuroRig.mausholdPupEdgeGripX, y: gripCenter.y + KuroRig.mausholdPupEdgeGripY)
            let rest = CGPoint(x: c.x - KuroRig.mausholdPupPawOffset + side * (KuroRig.mausholdPupPawOffset + KuroRig.mausholdPupNearRestX),
                               y: KuroRig.mausholdPupPawY)
            self.nearPaw = lerp(rest, edge.applying(mount0.inverted()), side * push)
            let top = mouse ? CGPoint(x: gripCenter.x + KuroRig.mausholdPupTopGripX, y: gripCenter.y + KuroRig.mausholdPupTopGripY) : mouseTarget
            var mounts = [mount0]
            var shifts = [CGPoint.zero]
            for i in 1...2 {
                let idle = Pose.idleTransform(i, time: time, lift: lift, sleep: sleep).concatenating(w)
                let spread = Pose.spreads[i]
                let base = CGAffineTransform(translationX: spread.x, y: spread.y).concatenating(idle)
                let shift = Pose.typingLean(i, p.mausholdKeys, base, (1-lift)*(1-sleep))
                shifts.append(shift)
                mounts.append(CGAffineTransform(translationX: shift.x, y: shift.y).concatenating(base))
            }
            self.mounts = mounts
            self.lean = shifts
            self.paws = (0..<5).map { slot -> CGPoint in
                let i = slot > 2 ? slot-2 : slot
                var idle = Pose.joint(i, paw: true)
                if slot > 2 { idle.x = 2*Pose.headCenters[i].x - idle.x }
                let target = slot == 0 ? top : p.mausholdKeys[slot-1].point
                let spring = slot == 0 ? p.leftPawReach.value : p.mausholdKeys[slot-1].reach.value
                let reach = max(0, min(1, spring)) * (1 - sleep)
                let mount = mounts[i]
                var seat = lerp(idle, target.applying(mount.inverted()), reach)
                let radius = i == 0 ? KuroRig.mausholdPupArmRadius : KuroRig.mausholdAdultArmRadius
                let arc = i == 0 && mouse ? 0 : radius * KuroRig.mausholdArmArc * 4 * reach * (1-reach)
                seat.x += idle.x < Pose.headCenters[i].x ? -arc : arc
                seat.y -= arc
                if i != 0 {
                    let shoulder = CGPoint(x: Pose.headCenters[i].x + (idle.x < Pose.headCenters[i].x ? -1 : 1)*KuroRig.mausholdAdultNeckOffset,
                                           y: KuroRig.mausholdAdultNeckY)
                    let distance = hypot(seat.x-shoulder.x, seat.y-shoulder.y)
                    if distance > Pose.reachLimit { seat = lerp(shoulder, seat, Pose.reachLimit/distance) }
                }
                if slot != 0 && slot != 2 { return lerp(seat, idle, lift) }
                let side: CGFloat = i == 0 ? -1 : 1
                let hanging = CGPoint(x: idle.x + side * KuroRig.mausholdHangingSpread - swing * KuroRig.mausholdHangingSwing,
                                      y: idle.y + (i == 0 ? KuroRig.mausholdHangingDrop : KuroRig.mausholdAdultHangingDrop) + vertical * KuroRig.mausholdHangingVertical)
                return lerp(seat, hanging, lift)
            }

            self.body = bodyValue
            self.torso = torsoValue
            self.head = headValue
            self.lift = lift
            self.swing = swing
            self.vertical = vertical
            self.sleep = sleep
            self.closure = closure
            self.yaw = yaw
            self.pitch = pitch
            self.tilt = tilt
            self.time = time
            self.lookDelta = p.mausholdLookDelta.map { $0.point }
            self.gaze = gaze
            self.headAngle = headAngleValue
        }

        func deviceTransform(_ desk: CGPoint, _ hand: CGPoint, _ angle: CGFloat, _ swingGain: CGFloat) -> CGAffineTransform {
            let target = lerp(desk, hand, lift)
            return CGAffineTransform(translationX: -desk.x, y: -desk.y)
                .concatenating(CGAffineTransform(rotationAngle: (angle + swing * swingGain) * lift))
                .concatenating(CGAffineTransform(translationX: target.x, y: target.y))
        }
        func keyboardTransform(_ grip: CGPoint) -> CGAffineTransform {
            deviceTransform(grip, right.applying(mouseTransform(2)), KuroRig.mausholdKeyboardCarryAngle, KuroRig.mausholdKeyboardSwingGain)
        }
        func pointerTransform(_ desk: CGPoint) -> CGAffineTransform {
            deviceTransform(desk, left.applying(mouseTransform(0)), KuroRig.mausholdPointerCarryAngle, KuroRig.mausholdDeviceSwingGain)
        }
    }

    static func dragHands(_ p: CatPhysics) -> (left: CGPoint, right: CGPoint) {
        let pose = Pose(p)
        return (pose.left.applying(pose.mouseTransform(0)), pose.right.applying(pose.mouseTransform(2)))
    }

    static func pointerTransform(_ p: CatPhysics) -> CGAffineTransform {
        let pose = Pose(p)
        let offset = p.mouseOffset.point
        let desk = p.isTabletActive
            ? CatPhysics.tabletQuadPoint(u: 0.62, v: 0.12)
            : CGPoint(x: KuroRig.mausholdPupMouseBaseX + offset.x,
                      y: KuroRig.mausholdPupMouseBaseY + offset.y - 10)
        return pose.pointerTransform(desk)
    }

    static func keyboardTransform(_ p: CatPhysics) -> CGAffineTransform {
        let pose = Pose(p)
        let grip = KeyboardLayout.screenQuadPoint(su: KuroRig.mausholdKeyboardGripU, sv: KuroRig.keyboardGripV)
        return pose.keyboardTransform(grip)
    }

    static func hitTest(point: CGPoint, physics p: CatPhysics) -> CatHitZone? {
        let pose = Pose(p)
        for i in 0..<3 {
            let q = point.applying(pose.mouseTransform(i).inverted())
            if pose.silhouette(i).contains(q) {
                let neckline = Pose.joint(i, paw: false).y
                return q.y < neckline ? .head : .body
            }
            if pose.arm(i, primary: true).outline.contains(q) || pose.arm(i, primary: false).outline.contains(q) { return .body }
        }
        return nil
    }

    private static func add(_ layers: inout [Layer], _ path: CGPath, _ t: CGAffineTransform,
                            _ color: CGColor, stroke: CGFloat = 0, clip: CGPath? = nil) {
        layers.append(Layer(path: path, transform: t, color: color, stroke: stroke, clip: clip))
    }
    private static func paint(_ layers: [Layer], in ctx: CGContext) {
        for layer in layers {
            ctx.saveGState()
            ctx.concatenate(layer.transform)
            if let clip = layer.clip { ctx.addPath(clip); ctx.clip() }
            ctx.addPath(layer.path)
            if layer.stroke > 0 {
                ctx.setStrokeColor(layer.color); ctx.setLineWidth(layer.stroke); ctx.strokePath()
            } else {
                ctx.setFillColor(layer.color); ctx.fillPath()
            }
            ctx.restoreGState()
        }
    }

    struct Scene {
        var back: [Layer] = []
        var front: [Layer] = []
        var whiteBack: [Layer] = []
        var whiteOnKeys: [Layer] = []
    }

    static func scene(_ pose: Pose, rimColor: CGColor) -> Scene {
        var back: [Layer] = [], front: [Layer] = [], whiteBack: [Layer] = [], whiteOnKeys: [Layer] = []
        let rim = 2 * KuroRig.mausholdOutlineWidth

        // The pup keeps both eyes visible even when its torso turns.
        let eyeX: [CGFloat] = (0..<6).map { idx in
            let dx = (2...5).contains(idx) ? KuroRig.mausholdAdultEyeOffset : KuroRig.mausholdPupEyeOffset
            return Pose.headCenters[idx/2].x + (idx % 2 == 0 ? -dx : dx)
        }
        let eyeY = (0..<6).map { Pose.headCenters[$0/2].y }
        let eyes: [CGPath] = [MausholdArt.eye0Silhouette, MausholdArt.eye1Silhouette,
                              MausholdArt.eye2Silhouette, MausholdArt.eye3Silhouette,
                              MausholdArt.eye4Silhouette, MausholdArt.eye5Silhouette]
        let glints: [CGPath] = [MausholdArt.eye0Glint, MausholdArt.eye1Glint,
                                MausholdArt.eye2Glint, MausholdArt.eye3Glint,
                                MausholdArt.eye4Glint, MausholdArt.eye5Glint]
        let sil = (0..<3).map { pose.silhouette($0) }
        let linePaths = [pose.pupPath(MausholdArt.mouse0Line, MausholdArt.sideLine), MausholdArt.mouse1Line, MausholdArt.mouse2Line]
        let detailPaths = [MausholdArt.mouse0Detail, MausholdArt.mouse1Detail, MausholdArt.mouse2Detail]
        let facePaths = [MausholdArt.mouse0Face, MausholdArt.mouse1Face, MausholdArt.mouse2Face]
        let tailPaths = [pose.pupPath(MausholdArt.mouse0Tail, MausholdArt.sideTail), MausholdArt.mouse1Tail, MausholdArt.mouse2Tail]
        let shadePaths = [pose.pupPath(MausholdArt.mouse0Shade, MausholdArt.sideShade), MausholdArt.mouse1Shade, MausholdArt.mouse2Shade]
        let earPaths = [MausholdArt.mouse0Ear, MausholdArt.mouse1Ear, MausholdArt.mouse2Ear]
        let clothPaths = [MausholdArt.mouse0Cloth, MausholdArt.mouse1Cloth, MausholdArt.mouse2Cloth]
        let clothShadePaths = [MausholdArt.mouse0ClothShade, MausholdArt.mouse1ClothShade, MausholdArt.mouse2ClothShade]
        let width = KuroRig.mausholdLineWidth
        func drawArm(_ i: Int, _ primary: Bool, into layers: inout [Layer]) {
            let mount = pose.mouseTransform(i)
            let arm = pose.arm(i, primary: primary)
            let path = arm.outline
            let border = rimmed(path, mount)
            add(&whiteBack, border, .identity, rimColor, stroke: rim)
            add(&whiteOnKeys, border, .identity, rimColor, stroke: rim)
            add(&layers, path, mount, bodyColor)
            add(&layers, rimmed(MausholdArt.pawShade, arm.paw), mount, earColor, clip: path)
            add(&layers, rimmed(MausholdArt.pawCrease, arm.paw), mount, line, stroke: width*0.8)
            add(&layers, path, mount, line, stroke: width)
        }
        let farBehind = pose.pupSide == 1
        for i in [1, 2, 0] {
            let mt = pose.mouseTransform(i)
            let tail = i == 0 ? tailPaths[i] : pose.turned(tailPaths[i], i)
            let headT = pose.headTransform(i).concatenating(mt)
            add(&whiteBack, rimmed(sil[i], mt), .identity, rimColor, stroke: rim)
            if i == 1 || i == 2 {
                add(&back, tail, mt, bodyColor)
                add(&back, tail, mt, line, stroke: width)
            } else {
                add(&back, tail, mt, line, stroke: width * 2.6)
                add(&back, tail, mt, bodyColor, stroke: width)
            }
            if i == 0 && farBehind { drawArm(0, true, into: &back) }
            add(&back, sil[i], mt, bodyColor)
            add(&back, pose.turned(earPaths[i], i), mt, earColor, clip: sil[i])
            add(&back, pose.turned(shadePaths[i], i), mt, earColor, clip: sil[i])
            add(&back, pose.turned(clothPaths[i], i), mt, clothColor, clip: sil[i])
            add(&back, pose.turned(clothShadePaths[i], i), mt, clothShadeColor, clip: sil[i])
            add(&back, sil[i], mt, line, stroke: width)
            add(&back, pose.turned(linePaths[i], i), mt, line, stroke: width)
            add(&back, pose.turned(detailPaths[i], i), mt, earShadeColor, stroke: width * 0.85)
            if i == 1 || i == 2 {
                add(&back, facePaths[i], headT, earShadeColor, stroke: width * 0.85)
                add(&back, i == 1 ? MausholdArt.mouse1Nose : MausholdArt.mouse2Nose, headT, ink)
            } else {
                add(&back, facePaths[i], headT, ink, stroke: width)
            }

            let eyesMount = pose.eyeTransform(i).concatenating(mt)
            if pose.closure >= KuroRig.mausholdEyeClosedAt {
                for e in 0..<2 {
                    let idx = i * 2 + e
                    let adult = (i == 1 || i == 2)
                    let w: CGFloat = adult ? 2.0 : 1.3
                    let arc = CGMutablePath()
                    arc.move(to: CGPoint(x: eyeX[idx] - w, y: eyeY[idx]))
                    arc.addQuadCurve(to: CGPoint(x: eyeX[idx] + w, y: eyeY[idx]),
                                     control: CGPoint(x: eyeX[idx], y: eyeY[idx] + 1.0))
                    add(&back, arc, eyesMount, ink, stroke: 1.1)
                }
            } else {
                let sy = max(0.16, 1 - pose.closure)
                for e in 0..<2 {
                    let idx = i * 2 + e
                    let blink = CGAffineTransform(translationX: -eyeX[idx], y: -eyeY[idx])
                        .concatenating(CGAffineTransform(scaleX: 1, y: sy))
                        .concatenating(CGAffineTransform(translationX: eyeX[idx], y: eyeY[idx]))
                    let eyesT = blink.concatenating(eyesMount)
                    add(&back, eyes[idx], eyesT, ink)
                    add(&back, glints[idx], eyesT, bodyColor, clip: eyes[idx])
                }
            }
        }

        if !farBehind { drawArm(0, true, into: &front) }
        drawArm(0, false, into: &front)
        for i in 1...2 {
            drawArm(i, false, into: &front)
            drawArm(i, true, into: &front)
        }
        return Scene(back: back, front: front, whiteBack: whiteBack, whiteOnKeys: whiteOnKeys)
    }

    static func draw(in ctx: CGContext, physics p: CatPhysics, eyeColor: CGColor,
                     keyboardDeck: CGPath, whiteOutline: Bool = true,
                     outlineColor: CGColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
                     drawHeldPointer: (() -> Void)? = nil) {
        let pose = Pose(p)
        let layers = scene(pose, rimColor: outlineColor)
        ctx.saveGState()
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.saveGState()
        let visible = CGMutablePath()
        visible.addRect(CGRect(origin: .zero, size: CatPhysics.canvasSize))
        visible.addPath(keyboardDeck)
        ctx.addPath(visible); ctx.clip(using: .evenOdd)
        if whiteOutline { paint(layers.whiteBack, in: ctx) }
        paint(layers.back, in: ctx)
        ctx.restoreGState()
        drawHeldPointer?()
        if whiteOutline && !keyboardDeck.isEmpty {
            ctx.saveGState()
            ctx.addPath(keyboardDeck); ctx.clip()
            paint(layers.whiteOnKeys, in: ctx)
            ctx.restoreGState()
        }
        paint(layers.front, in: ctx)
        ctx.restoreGState()
    }
}
