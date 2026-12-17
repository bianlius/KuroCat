import AppKit
import CoreGraphics

/// Articulated, front-facing seated Dimo (洛克王国 迪莫) traced from the sitting reference.
/// Tail, torso, ears, head, eyes and both split forelimbs are animated separately;
/// nothing is a whole-image translation or a .kurocat cat skin.
enum MiaoRenderer {
    static let scruffGrip = CGPoint(x: KuroRig.seatX, y: KuroRig.miaoCanvasGripY)

    private struct Layer {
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
    private static let ink = color(MiaoArt.inkColor)
    private static let line = color(MiaoArt.lineColor)
    private static let bodyColor = color(MiaoArt.bodyColor)
    private static let shadowColor = color(MiaoArt.shadowColor)
    private static let lightColor = color(MiaoArt.lightColor)
    private static let whiteColor = color(MiaoArt.whiteColor)
    private static let whiteShadeColor = color(MiaoArt.whiteShadeColor)
    private static let warmLineColor = color(MiaoArt.warmLineColor)
    private static let yellowColor = color(MiaoArt.yellowColor)
    private static let yellowShadeColor = color(MiaoArt.yellowShadeColor)
    private static let cheekColor = color(MiaoArt.cheekColor)
    private static let irisColor = color(MiaoArt.irisColor)
    private static let irisLightColor = color(MiaoArt.irisLightColor)
    private static let mouthColor = color(MiaoArt.mouthColor)
    private static let tongueColor = color(MiaoArt.tongueColor)
    private static let glintColor = color(MiaoArt.glintColor)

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
    private static func translated(_ path: CGPath, _ x: CGFloat, _ y: CGFloat) -> CGPath {
        var t = CGAffineTransform(translationX: x, y: y)
        return path.copy(using: &t) ?? path
    }
    private static func rimmed(_ path: CGPath, _ t: CGAffineTransform) -> CGPath {
        var transform = t
        return path.copy(using: &transform) ?? path
    }

    struct ArmTransform {
        let lower: CGAffineTransform
        let root, axis, lateral: CGPoint
        let shoulderZone, shoulderBlend, restLen, shaftLen, angle, shaftScale: CGFloat

        // Tangency points lie bend units either side of the virtual pivot.
        let bend = KuroRig.miaoArmBendLimit
        private var shoulderEnd: CGFloat { shoulderZone + shoulderBlend }
        /// Axial warp: rigid marking, smooth ramp, then constant shaft stretch.
        private func warp(_ s: CGFloat) -> CGFloat {
            let a = shoulderZone, b = shoulderEnd
            if s >= restLen - KuroRig.miaoArmWristZone { return shaftLen + (s - restLen) }
            if s <= a { return s }
            if s < b { return s + (shaftScale - 1) * (s - a) * (s - a) / (2 * max(0.001, shoulderBlend)) }
            return s + (shaftScale - 1) * (shoulderBlend * 0.5 + (s - b))
        }
        private func unwarp(_ sw: CGFloat) -> CGFloat {
            let a = shoulderZone, b = shoulderEnd
            if sw >= shaftLen - KuroRig.miaoArmWristZone { return restLen + (sw - shaftLen) }
            if sw <= a { return sw }
            let wb = warp(b)
            if sw >= wb { return b + (sw - wb) / shaftScale }
            let c = (shaftScale - 1) / (2 * max(0.001, shoulderBlend))
            if abs(c) < 1e-6 { return sw }
            return a + (-1 + sqrt(max(0, 1 + 4 * c * (sw - a)))) / (2 * c)
        }
        // The traced seated outline has its own corner. Match the chest
        // and forearm tangents with a cubic on the outer edge, translating
        // the whole cross-section so both edges keep their original spacing.
        private func shoulderShift(_ s: CGFloat, radius: CGFloat) -> CGFloat {
            let left = root.x < KuroRig.miaoArtCenterX
            let outward = left ? angle : -angle
            if outward <= 0 { return 0 }
            let edge = left ? MiaoArt.leftShoulderProfile : MiaoArt.rightShoulderProfile
            func sample(_ x: CGFloat) -> (CGFloat, CGFloat) {
                for i in 1..<edge.count where x <= edge[i].x {
                    let a = edge[i - 1], b = edge[i]
                    let slope = (b.y - a.y) / (b.x - a.x)
                    return (a.y + (x - a.x) * slope, slope)
                }
                return (edge[edge.count - 1].y, 0)
            }
            let (a, da) = sample(-bend), (b, db) = sample(bend)
            let t = (s + bend) / (2 * bend), u = 1 - t
            let slope = u * da * (radius - a) - t * db * (radius - b)
            let target = a + (b - a) * t * t * (3 - 2 * t) + angle * t * u * slope
            return (target - sample(s).0) * MiaoRenderer.ease(outward / KuroRig.miaoArmSmoothAngle)
        }
        // Join the seated tangent to the reaching shaft with a circular arc.
        // Offset each cross-section along the normal, preserving its width.
        func map(_ p: CGPoint) -> CGPoint {
            let dx = p.x - root.x, dy = p.y - root.y
            let s = dx * axis.x + dy * axis.y
            let n = dx * lateral.x + dy * lateral.y
            if s <= -bend { return p }
            if s < bend {
                if abs(angle) < 1e-6 { return p }
                let phi = angle * (s + bend) / (2 * bend)
                let radius = bend / tan(angle * 0.5)
                let shifted = n + shoulderShift(s, radius: radius)
                let along = (radius - shifted) * sin(phi) - bend
                let across = shifted + (radius - shifted) * 2 * pow(sin(phi * 0.5), 2)
                return CGPoint(x: root.x + axis.x * along + lateral.x * across,
                               y: root.y + axis.y * along + lateral.y * across)
            }
            let sw = warp(s)
            let c = cos(angle), sn = sin(angle)
            let ax = axis.x * sw + lateral.x * n
            let ay = axis.y * sw + lateral.y * n
            return CGPoint(x: root.x + c * ax - sn * ay, y: root.y + sn * ax + c * ay)
        }
        func inverseMap(_ p: CGPoint) -> CGPoint {
            let dx = p.x - root.x, dy = p.y - root.y
            let x = dx * axis.x + dy * axis.y, y = dx * lateral.x + dy * lateral.y
            if x <= -bend { return p }
            let c = cos(angle), sn = sin(angle)
            let sw = c * x + sn * y
            let s, n: CGFloat
            if sw < bend {
                if abs(angle) < 1e-6 { return p }
                let k = tan(angle * 0.5) / bend
                let phi = atan2((x + bend) * k, 1 - y * k)
                s = (2 * bend) * phi / angle - bend
                n = y - (x + bend) * tan(phi * 0.5) - shoulderShift(s, radius: 1 / k)
            } else {
                s = unwarp(sw)
                n = -sn * x + c * y
            }
            return CGPoint(x: root.x + axis.x * s + lateral.x * n, y: root.y + axis.y * s + lateral.y * n)
        }
        /// Warp the upper-limb artwork. Long straight edges are subdivided
        /// before mapping because the shoulder blend is non-linear: a chord
        /// between two mapped endpoints would peel away from the curved ink
        /// lines and leave a transparent slit through the arm.
        func mapPath(_ path: CGPath) -> CGPath {
            let out = CGMutablePath()
            let step: CGFloat = 2.0
            var current = CGPoint.zero
            path.applyWithBlock { element in
                let e = element.pointee
                switch e.type {
                case .moveToPoint:
                    current = e.points[0]
                    out.move(to: map(current))
                case .addLineToPoint:
                    let target = e.points[0]
                    let dx = target.x - current.x, dy = target.y - current.y
                    let dist = hypot(dx, dy)
                    if dist > step {
                        let n = Int(ceil(dist / step))
                        for i in 1..<n {
                            let t = CGFloat(i) / CGFloat(n)
                            out.addLine(to: map(CGPoint(x: current.x + dx * t, y: current.y + dy * t)))
                        }
                    }
                    out.addLine(to: map(target))
                    current = target
                case .addQuadCurveToPoint:
                    out.addQuadCurve(to: map(e.points[1]), control: map(e.points[0]))
                    current = e.points[1]
                case .addCurveToPoint:
                    out.addCurve(to: map(e.points[2]), control1: map(e.points[0]), control2: map(e.points[1]))
                    current = e.points[2]
                case .closeSubpath:
                    out.closeSubpath()
                @unknown default:
                    break
                }
            }
            return out
        }
    }

    struct Pose {
        let body, torso, head, tail, leftEar, rightEar: CGAffineTransform
        /// Target paw centres in art space (after reach / lift blending).
        let left, right: CGPoint
        let lift, swing, vertical, sleep, closure, yaw, pitch, tilt, time: CGFloat
        let leftKeyReach, rightKeyReach: CGFloat
        /// 0 = hind paws rest in the traced pose, 1 = tucked behind the haunches
        /// while the front paws reach for the mouse or keyboard.
        let gaze: CGPoint

        var world: CGAffineTransform { torso.concatenating(body) }
        var headWorld: CGAffineTransform { head.concatenating(world) }
        var tailWorld: CGAffineTransform { tail.concatenating(world) }

        static func root(_ side: CGFloat) -> CGPoint {
            CGPoint(x: side < 0 ? KuroRig.miaoArmLeftRootX : KuroRig.miaoArmRightRootX,
                    y: KuroRig.miaoArmRootY)
        }
        static func wristRest(_ side: CGFloat) -> CGPoint {
            CGPoint(x: side < 0 ? KuroRig.miaoArmLeftWristX : KuroRig.miaoArmRightWristX,
                    y: KuroRig.miaoArmWristY)
        }
        static func pawRest(_ side: CGFloat) -> CGPoint {
            CGPoint(x: side < 0 ? KuroRig.miaoArmLeftPawX : KuroRig.miaoArmRightPawX,
                    y: side < 0 ? KuroRig.miaoArmLeftPawY : KuroRig.miaoArmRightPawY)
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
            let fold = max(0, min(1, p.earFold.value))

            func overKeys(_ point: CGPoint) -> CGFloat {
                func approach(_ d: CGFloat, _ range: CGFloat) -> CGFloat { ease(d / range) }
                return approach(point.x - KuroRig.miaoKeyboardApproachX, KuroRig.miaoKeyboardApproachWidth)
                     * approach(point.y - KuroRig.miaoKeyboardApproachY, KuroRig.miaoKeyboardApproachDepth)
            }
            let holdingPen = p.leftPawOnMouse && p.isTabletActive
            let leftReach = holdingPen ? 0 : max(overKeys(p.leftPaw.target), overKeys(p.leftPaw.point))
            let rightReach = max(overKeys(p.rightPaw.target), overKeys(p.rightPaw.point))

            let seated = CGAffineTransform(translationX: CatPhysics.seatAnchor.x + p.bodyShiftX.value,
                                            y: CatPhysics.seatAnchor.y + KuroRig.miaoSeatOffsetY)
                .rotated(by: p.bodyTilt.value * KuroRig.miaoBodyTiltGain * (1 - lift))
                .scaledBy(x: KuroRig.miaoScale, y: KuroRig.miaoScale)
                .translatedBy(x: -KuroRig.miaoArtCenterX, y: -KuroRig.miaoArtSeatY)
            let grip = CGPoint(x: KuroRig.miaoArtGripX, y: KuroRig.miaoArtGripY).applying(seated)
            let pin = lerp(grip, scruffGrip, lift)
            let suspension = CGAffineTransform(translationX: -grip.x, y: -grip.y)
                .concatenating(CGAffineTransform(rotationAngle: swing * lift * KuroRig.miaoSwingGain))
                .concatenating(CGAffineTransform(translationX: pin.x, y: pin.y))
            let bodyValue = seated.concatenating(suspension)
            let torsoValue = CGAffineTransform(translationX: 0,
                                               y: sin(time * 2.1) * KuroRig.miaoBreathBob + sleep * KuroRig.miaoSleepBodyDrop)
            let turn = CharacterHeadTurn(yaw: p.headYaw.value, pitch: p.headPitch.value, lift: lift)
            let offset = turn.offset(depthX: KuroRig.miaoHeadDepth, depthY: KuroRig.miaoHeadDepth)
            let hc = CGPoint(x: KuroRig.miaoHeadCenterX, y: KuroRig.miaoHeadCenterY)
            let headValue = rotation(tilt * KuroRig.miaoHeadTiltGain + yaw * 0.04, around: hc)
                .concatenating(CGAffineTransform(translationX: offset.x + yaw * 1.5,
                                                 y: offset.y + sleep * KuroRig.miaoSleepHeadDrop))
            let sway = sin(time * 1.8) * KuroRig.miaoSwayAngle + swing * lift * 0.06 - tilt * 0.05
            let leftEarValue = rotation(-fold * KuroRig.miaoEarFoldGain + sway,
                                        around: CGPoint(x: KuroRig.miaoEarLeftPivotX, y: KuroRig.miaoEarLeftPivotY))
            let rightEarValue = rotation(fold * KuroRig.miaoEarFoldGain + sway,
                                         around: CGPoint(x: KuroRig.miaoEarRightPivotX, y: KuroRig.miaoEarRightPivotY))
            let tailValue = rotation(sin(time * 1.7) * KuroRig.miaoTailWagGain * (1 - sleep)
                                + sleep * KuroRig.miaoTailSleepAngle + swing * lift * KuroRig.miaoLiftSwingTail,
                            around: CGPoint(x: KuroRig.miaoTailPivotX, y: KuroRig.miaoTailPivotY))

            let w = torsoValue.concatenating(bodyValue)
            func reachAmount(_ paw: CGPoint, rest: CGPoint, spring: CGFloat) -> CGFloat {
                max(ease(spring), ease(hypot(paw.x - rest.x, paw.y - rest.y) / KuroRig.miaoReachDistance))
                    * (1 - sleep)
            }
            func pawTarget(_ paw: CGPoint, rest: CGPoint, spring: CGFloat, side: CGFloat) -> CGPoint {
                let reach = reachAmount(paw, rest: rest, spring: spring)
                let idle = Pose.pawRest(side)
                let seat = lerp(idle, paw.applying(w.inverted()), reach)
                let hanging = CGPoint(x: idle.x + side * KuroRig.miaoHangingSpread - swing * KuroRig.miaoHangingSwing,
                                      y: idle.y + KuroRig.miaoHangingDrop + vertical * KuroRig.miaoHangingVertical)
                return lerp(seat, hanging, lift)
            }
            let leftValue = pawTarget(p.leftPaw.point, rest: CatPhysics.leftPawRest,
                                      spring: p.leftPawReach.value, side: -1)
            let rightValue = pawTarget(p.rightPaw.point, rest: CatPhysics.rightPawRest,
                                       spring: p.rightPawReach.value, side: 1)

            self.body = bodyValue
            self.torso = torsoValue
            self.head = headValue
            self.tail = tailValue
            self.leftEar = leftEarValue
            self.rightEar = rightEarValue
            self.left = leftValue
            self.right = rightValue
            self.lift = lift
            self.swing = swing
            self.vertical = vertical
            self.sleep = sleep
            self.closure = closure
            self.yaw = yaw
            self.pitch = pitch
            self.tilt = tilt
            self.time = time
            self.gaze = gaze
            self.leftKeyReach = leftReach
            self.rightKeyReach = rightReach
        }

        /// Split forelimb transform in art space: the paw only rotates and translates
        /// (fixed shape) while the upper limb follows the seated shoulder tangent
        /// and only the shaft stretches along the arm axis (width stays constant).
        func arm(_ side: CGFloat) -> ArmTransform {
            let target = side < 0 ? left : right
            let s = Pose.root(side), w0 = Pose.wristRest(side), p0 = Pose.pawRest(side)
            let d0x = w0.x - s.x, d0y = w0.y - s.y
            let restLen = max(0.001, hypot(d0x, d0y))
            let phi0 = atan2(d0y, d0x)
            let offX = p0.x - w0.x, offY = p0.y - w0.y
            let r = max(0.0001, hypot(offX, offY))
            let beta = atan2(offY, offX) - phi0
            let cb = cos(beta), sb = sin(beta)
            let minLen = restLen * KuroRig.miaoArmMinStretch
            let maxLen = restLen * KuroRig.miaoArmMaxStretch
            func reachM(_ l: CGFloat) -> CGFloat { sqrt(l * l + r * r + 2 * l * r * cb) }
            let mMin = reachM(minLen), mMax = reachM(maxLen)
            var dx = target.x - s.x, dy = target.y - s.y
            var m = hypot(dx, dy)
            if m < 0.0001 { dx = d0x; dy = d0y; m = restLen }
            let mc = max(mMin, min(mMax, m))
            if mc != m { dx *= mc / m; dy *= mc / m; m = mc }
            // Closed-form two-point solve: shoulder S, wrist cut W and paw centre P0
            // keep |W - P0| fixed while W slides along the arm axis.
            let disc = max(0, m * m - r * r * sb * sb)
            let l = max(0.001, -r * cb + sqrt(disc))
            let psi = atan2(dy, dx) - atan2(r * sb, l + r * cb)
            let theta = psi - phi0
            let wt = CGPoint(x: s.x + l * cos(psi), y: s.y + l * sin(psi))
            let c = cos(theta), sn = sin(theta)
            let ux = d0x / restLen, uy = d0y / restLen
            // Keep the full gold marking above the stretch transition.
            let zone = KuroRig.miaoArmShoulderZone
            let blend = KuroRig.miaoArmShoulderBlend
            let flexible = restLen - KuroRig.miaoArmWristZone - zone - blend * 0.5
            let shaftScale = 1 + (l - restLen) / flexible
            let lower = CGAffineTransform(a: c, b: sn, c: -sn, d: c,
                                          tx: wt.x - (c * w0.x - sn * w0.y),
                                          ty: wt.y - (sn * w0.x + c * w0.y))
            return ArmTransform(lower: lower, root: s, axis: CGPoint(x: ux, y: uy),
                                lateral: CGPoint(x: -uy, y: ux), shoulderZone: zone,
                                shoulderBlend: blend, restLen: restLen, shaftLen: l,
                                angle: theta, shaftScale: shaftScale)
        }

        func deviceTransform(_ desk: CGPoint, _ hand: CGPoint, _ angle: CGFloat, _ swingGain: CGFloat) -> CGAffineTransform {
            let target = lerp(desk, hand, lift)
            return CGAffineTransform(translationX: -desk.x, y: -desk.y)
                .concatenating(CGAffineTransform(rotationAngle: (angle + swing * swingGain) * lift))
                .concatenating(CGAffineTransform(translationX: target.x, y: target.y))
        }
        func keyboardTransform(_ grip: CGPoint) -> CGAffineTransform {
            deviceTransform(grip, right.applying(world), KuroRig.miaoKeyboardCarryAngle, KuroRig.miaoKeyboardSwingGain)
        }
        func pointerTransform(_ desk: CGPoint) -> CGAffineTransform {
            deviceTransform(desk, left.applying(world), KuroRig.miaoPointerCarryAngle, KuroRig.miaoDeviceSwingGain)
        }
    }

    static func dragHands(_ p: CatPhysics) -> (left: CGPoint, right: CGPoint) {
        let pose = Pose(p)
        return (pose.left.applying(pose.world), pose.right.applying(pose.world))
    }

    static func pointerTransform(_ p: CatPhysics) -> CGAffineTransform {
        let pose = Pose(p)
        let offset = p.mouseOffset.point
        let desk = p.isTabletActive
            ? CatPhysics.tabletQuadPoint(u: 0.62, v: 0.12)
            : CGPoint(x: CatPhysics.mouseBaseCenter.x + offset.x,
                      y: CatPhysics.mouseBaseCenter.y + offset.y - 10)
        return pose.pointerTransform(desk)
    }

    static func keyboardTransform(_ p: CatPhysics) -> CGAffineTransform {
        let pose = Pose(p)
        let grip = KeyboardLayout.screenQuadPoint(su: KuroRig.miaoKeyboardGripU, sv: KuroRig.keyboardGripV)
        return pose.keyboardTransform(grip)
    }

    static func hitTest(point: CGPoint, physics p: CatPhysics) -> CatHitZone? {
        let pose = Pose(p)
        let q = point.applying(pose.world.inverted())
        let headLocal = q.applying(pose.head.inverted())
        if MiaoArt.headSilhouette.contains(headLocal) { return .head }
        if MiaoArt.leftEarSilhouette.contains(headLocal.applying(pose.leftEar.inverted())) ||
            MiaoArt.rightEarSilhouette.contains(headLocal.applying(pose.rightEar.inverted())) {
            return .head
        }
        if MiaoArt.bodySilhouette.contains(q) { return .body }
        if MiaoArt.tailSilhouette.contains(q.applying(pose.tail.inverted())) { return .body }
        for side: CGFloat in [-1, 1] {
            let arm = pose.arm(side)
            let upperQ = arm.inverseMap(q)
            let lowerQ = q.applying(arm.lower.inverted())
            let upper = side < 0 ? MiaoArt.leftArmUpperSilhouette : MiaoArt.rightArmUpperSilhouette
            let lower = side < 0 ? MiaoArt.leftArmLowerSilhouette : MiaoArt.rightArmLowerSilhouette
            if upper.contains(upperQ) || lower.contains(lowerQ) {
                return .body
            }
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

    private struct Scene {
        var back: [Layer] = []
        var front: [Layer] = []
        var whiteBack: [Layer] = []
        var whiteOnKeys: [Layer] = []
    }

    private static func scene(_ pose: Pose, rimColor: CGColor) -> Scene {
        var back: [Layer] = [], front: [Layer] = [], whiteBack: [Layer] = [], whiteOnKeys: [Layer] = []
        let rim = 2 * KuroRig.miaoOutlineWidth
        let bodyT = pose.world
        let headT = pose.headWorld
        let tailT = pose.tailWorld
        let leftEarT = pose.leftEar.concatenating(headT)
        let rightEarT = pose.rightEar.concatenating(headT)

        // Sticker rim: one stroke per silhouette, painted behind every part so
        // only the outer union contour shows. Arms go in the same pass and again
        // clipped to the keyboard deck below.
        add(&whiteBack, rimmed(MiaoArt.tailSilhouette, tailT), .identity, rimColor, stroke: rim)
        add(&whiteBack, rimmed(MiaoArt.bodySilhouette, bodyT), .identity, rimColor, stroke: rim)
        add(&whiteBack, rimmed(MiaoArt.leftEarSilhouette, leftEarT), .identity, rimColor, stroke: rim)
        add(&whiteBack, rimmed(MiaoArt.rightEarSilhouette, rightEarT), .identity, rimColor, stroke: rim)
        add(&whiteBack, rimmed(MiaoArt.headRim, headT), .identity, rimColor, stroke: rim)

        // 1. Star tail behind the seated torso.
        add(&back, MiaoArt.tailSilhouette, tailT, line)
        add(&back, MiaoArt.tailFill, tailT, bodyColor)
        add(&back, MiaoArt.tailShadow, tailT, shadowColor)
        add(&back, MiaoArt.tailLight, tailT, lightColor)
        add(&back, MiaoArt.tailYellow, tailT, yellowColor)
        add(&back, MiaoArt.tailYellowShade, tailT, yellowShadeColor)

        // 2. Torso extends behind the moving jaw and forelimbs; chest fluff is a
        // static marking painted over the body.
        add(&back, MiaoArt.bodySilhouette, bodyT, line)
        add(&back, MiaoArt.bodyFill, bodyT, bodyColor)
        add(&back, MiaoArt.bodyShadow, bodyT, shadowColor)
        add(&back, MiaoArt.bodyLight, bodyT, lightColor)
        add(&back, MiaoArt.chestFill, bodyT, whiteColor)
        add(&back, MiaoArt.chestShade, bodyT, whiteShadeColor)
        add(&back, MiaoArt.chestInk, bodyT, warmLineColor)

        // 3. The full ear roots rotate behind the continuous crown.
        for (sil, fill, shadow, light, yellow, yellowShade, earT) in [
            (MiaoArt.leftEarSilhouette, MiaoArt.leftEarFill, MiaoArt.leftEarShadow, MiaoArt.leftEarLight,
             MiaoArt.leftEarYellow, MiaoArt.leftEarYellowShade, leftEarT),
            (MiaoArt.rightEarSilhouette, MiaoArt.rightEarFill, MiaoArt.rightEarShadow, MiaoArt.rightEarLight,
             MiaoArt.rightEarYellow, MiaoArt.rightEarYellowShade, rightEarT)] {
            add(&back, sil, earT, line)
            add(&back, fill, earT, bodyColor)
            add(&back, shadow, earT, shadowColor)
            add(&back, light, earT, lightColor)
            add(&back, yellow, earT, yellowColor)
            add(&back, yellowShade, earT, yellowShadeColor)
        }

        // 4. Head and face details move independently of the torso.
        add(&back, MiaoArt.headSilhouette, headT, line)
        add(&back, MiaoArt.headFill, headT, bodyColor)
        add(&back, MiaoArt.headShadow, headT, shadowColor)
        add(&back, MiaoArt.headLight, headT, lightColor)
        add(&back, MiaoArt.headWhite, headT, whiteColor)
        add(&back, MiaoArt.headWhiteShade, headT, whiteShadeColor)
        add(&back, MiaoArt.jawLine, headT, warmLineColor)
        add(&back, MiaoArt.headYellow, headT, yellowColor)
        add(&back, MiaoArt.headYellowShade, headT, yellowShadeColor)
        add(&back, MiaoArt.headCheek, headT, cheekColor)
        add(&back, MiaoArt.headInk, headT, ink)
        add(&back, MiaoArt.headNose, headT, ink)
        add(&back, MiaoArt.headMouth, headT, mouthColor)
        add(&back, MiaoArt.headTongue, headT, tongueColor)
        add(&back, MiaoArt.headTeeth, headT, whiteColor)

        // 5. Narrow the eye opening on blink; only the pupil and glint slide
        // inside the fixed eye aperture to follow the shared gaze input.
        if pose.closure >= KuroRig.miaoEyeClosedAt {
            add(&back, MiaoArt.closedEyes, headT, ink, stroke: 1.8)
        } else {
            let sy = max(0.12, 1 - pose.closure)
            let eyeY = KuroRig.miaoEyeY
            let gx = pose.gaze.x * KuroRig.miaoPupilTravelX
            let gy = pose.gaze.y * (pose.gaze.y > 0 ? KuroRig.miaoPupilTravelDownY : KuroRig.miaoPupilTravelY)
            let gain = KuroRig.miaoGlintTravelGain
            for (sil, iris, irisLight, pupil, glint, eyeX) in [
                (MiaoArt.leftEyeSilhouette, MiaoArt.leftEyeIris, MiaoArt.leftEyeIrisLight, MiaoArt.leftEyePupil,
                 MiaoArt.leftGlint, KuroRig.miaoLeftEyeX),
                (MiaoArt.rightEyeSilhouette, MiaoArt.rightEyeIris, MiaoArt.rightEyeIrisLight, MiaoArt.rightEyePupil,
                 MiaoArt.rightGlint, KuroRig.miaoRightEyeX)] {
                let blink = CGAffineTransform(translationX: -eyeX, y: -eyeY)
                    .concatenating(CGAffineTransform(scaleX: 1, y: sy))
                    .concatenating(CGAffineTransform(translationX: eyeX, y: eyeY))
                let eyesT = blink.concatenating(headT)
                add(&back, sil, eyesT, ink)
                var apertureTransform = blink
                let aperture = sil.copy(using: &apertureTransform) ?? sil
                add(&back, iris, headT, irisColor, clip: aperture)
                add(&back, irisLight, headT, irisLightColor, clip: aperture)
                add(&back, translated(pupil, gx, gy), headT, ink, clip: aperture)
                add(&back, translated(glint, gx * gain, gy * gain), headT, glintColor, clip: aperture)
            }
        }

        // 6. Split forelimbs in front: warped upper limb + rigid paw.
        for side: CGFloat in [-1, 1] {
            let arm = pose.arm(side)
            let lowerT = arm.lower.concatenating(bodyT)
            let upSil = side < 0 ? MiaoArt.leftArmUpperSilhouette : MiaoArt.rightArmUpperSilhouette
            let upFill = side < 0 ? MiaoArt.leftArmUpperFill : MiaoArt.rightArmUpperFill
            let upShadow = side < 0 ? MiaoArt.leftArmUpperShadow : MiaoArt.rightArmUpperShadow
            let upLight = side < 0 ? MiaoArt.leftArmUpperLight : MiaoArt.rightArmUpperLight
            let loSil = side < 0 ? MiaoArt.leftArmLowerSilhouette : MiaoArt.rightArmLowerSilhouette
            let loFill = side < 0 ? MiaoArt.leftArmLowerFill : MiaoArt.rightArmLowerFill
            let loShadow = side < 0 ? MiaoArt.leftArmLowerShadow : MiaoArt.rightArmLowerShadow
            let loLight = side < 0 ? MiaoArt.leftArmLowerLight : MiaoArt.rightArmLowerLight
            let upSilPath = arm.mapPath(upSil)
            let upFillPath = arm.mapPath(upFill)
            let upShadowPath = arm.mapPath(upShadow)
            let upLightPath = arm.mapPath(upLight)
            add(&whiteBack, rimmed(upSilPath, bodyT), .identity, rimColor, stroke: rim)
            add(&whiteBack, rimmed(loSil, lowerT), .identity, rimColor, stroke: rim)
            add(&whiteOnKeys, rimmed(upSilPath, bodyT), .identity, rimColor, stroke: rim)
            add(&whiteOnKeys, rimmed(loSil, lowerT), .identity, rimColor, stroke: rim)
            add(&front, upSilPath, bodyT, line)
            add(&front, upFillPath, bodyT, bodyColor)
            add(&front, upShadowPath, bodyT, shadowColor)
            add(&front, upLightPath, bodyT, lightColor)
            add(&front, loSil, lowerT, line)
            add(&front, loFill, lowerT, bodyColor)
            add(&front, loShadow, lowerT, shadowColor)
            add(&front, loLight, lowerT, lightColor)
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
