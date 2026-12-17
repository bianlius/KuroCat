import AppKit
import CoreGraphics

final class RenderSettings {
    static let shared = RenderSettings()
    var coatTheme = CatCoatTheme.gengar
    var characterCoat: CatCoatTheme? { coatTheme.supportsFootEasterEgg ? nil : coatTheme }
    var activeSkin: SkinSpec { SkinSpec.builtIn(coatTheme) }
    var eyeTheme = EyeColorTheme.warmAmber
    var keyboardTheme = KeyboardTheme.classicMilk
    var activeKeyboardSkin: KeyboardSkinSpec { KeyboardSkinSpec.builtIn(keyboardTheme) }
    var rotationDeg: CGFloat = 0
    let whiteOutline = true
    let outlineColor = "#FFFFFF"
    let overrideSkinIris = false
    var showKeyLegends = true
    let showKeyBadges = false
    let keyboardMarquee = false
    var showsKeyboardMarquee: Bool { keyboardMarquee && obsCaptureMode != 2 }
    let obsCaptureMode = 0
    var flipHorizontal = false
    let isEditMode = false
    let isEnglish = false
    let appLanguage = AppLanguage.zh
    let skinSwapAnimation = false
    let alwaysHunt = false
    let trackpadMode = 0
    let scale: CGFloat = 1
    let showMouseBadges = false
    let enableDragAnimation = true
    let petInteraction = true
    let enableAnger = false
    let footEasterEgg = false
    let tailEasterEgg = false
    let tabletMode = 2
    let marqueeMode = KeyboardMarqueeMode.all
    let autoHeadphonesOnMusic = false
}

let output = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func render(_ physics: CatPhysics, isolated: Bool = false) -> CGImage {
    let context = CGContext(data: nil, width: 720, height: 640, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.translateBy(x: 0, y: 640)
    context.scaleBy(x: 2, y: -2)
    if isolated {
        GengarRenderer.draw(in: context, physics: physics, eyeColor: EyeColorTheme.warmAmber.primaryColor.cgColor,
                            keyboardDeck: CGMutablePath())
    } else {
        CatRenderer.draw(in: context, physics: physics, showPermissionPill: false)
    }
    return context.makeImage()!
}

func save(_ image: CGImage, as name: String) throws {
    let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    try data.write(to: output.appendingPathComponent(name + ".png"))
}

var images = [CGImage]()
for index in 0..<12 {
    let p = CatPhysics()
    if index == 1 { p.headYaw.value = -1; p.eyeGaze.x.value = -1 }
    if index == 2 { p.headYaw.value = 1; p.eyeGaze.x.value = 1 }
    if index == 3 { p.leftPaw.x.value = 78; p.leftPaw.y.value = 252; p.rightPaw.x.value = 240; p.rightPaw.y.value = 268 }
    if index == 4 { p.petHeadIntensity = 0.95 }
    if index == 5 { p.sleepiness = 1 }
    if index >= 6 && index < 10 { p.scruffDrag.value = 1; p.scruffSwing.value = CGFloat(index-7) * 0.5; p.scruffSwingY.value = 0.3 }
    if index == 9 { p.isTabletActive = true }
    if index == 11 {
        let left = KeyboardLayout.canvasPoint(for: .j)
        let right = KeyboardLayout.canvasPoint(for: .d)
        p.leftPaw.x.value = left.x; p.leftPaw.y.value = left.y
        p.rightPaw.x.value = right.x; p.rightPaw.y.value = right.y
        p.bodyTilt.value = 0.12
        p.eyeGaze.x.value = 0.35; p.eyeGaze.y.value = 0.78
    }
    let image = render(p, isolated: index == 10)
    images.append(image)
    try save(image, as: "gengar-\(index)")
}
print("PASS: Gengar renders idle, gaze, typing, petting, sleep and carried-device poses")

let rows = try String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8).split(separator: "\n")
for row in rows {
    let values = row.split(separator: " ").map { CGFloat(Double($0)!) }
    let p = CatPhysics()
    p.scruffDrag.value = values[0]; p.scruffSwing.value = values[1]; p.scruffSwingY.value = values[2]
    p.headYaw.value = values[1] * 0.5; p.headPitch.value = values[2] * 0.3; p.headTilt.value = 0.25; p.time = 1.2
    if values[3] == 1 { p.leftPaw.x.value = 78; p.leftPaw.y.value = 252; p.rightPaw.x.value = 240; p.rightPaw.y.value = 268 }
    let pose = GengarRenderer.Pose(p), hands = GengarRenderer.dragHands(p)
    let wrists = pose.wrists(p)
    for (wrist, side) in [(wrists.left, CGFloat(-1)), (wrists.right, 1)] {
        let arm = pose.arm(wrist: wrist, side: side)
        let outline = arm.outline
        let halfWidth = KuroRig.gengarArmHalfWidth
        for section in arm.sections.dropFirst(3).dropLast(3) {
            for edge: CGFloat in [-1, 1] {
                precondition(outline.contains(section.at(edge * (halfWidth - 0.5))) &&
                             !outline.contains(section.at(edge * (halfWidth + 0.5))),
                             "Arm thickness changed during a reach or lift")
            }
        }
    }
    var actual = [CGFloat]()
    let feet = [-1, 1].map { side in
        pose.footTransform(side: CGFloat(side)).concatenating(pose.torso).concatenating(pose.body)
    }
    for m in [pose.body, pose.face] + feet { actual += [m.a,m.b,m.c,m.d,m.tx,m.ty] }
    actual += [hands.left.x,hands.left.y,hands.right.x,hands.right.y]
    let gaze = CGPoint(x: values[1] * 0.7, y: values[2] * 0.7)
    for x in [KuroRig.gengarLeftEyeX, KuroRig.gengarRightEyeX] {
        let pupil = GengarRenderer.pupilCenter(eyeX: x, gaze: gaze)
        actual += [pupil.x, pupil.y]
    }
    precondition(GengarRenderer.hitTest(point: hands.left, physics: p) == .body)
    precondition(GengarRenderer.hitTest(point: hands.right, physics: p) == .body)
    for (index, value) in actual.enumerated() {
        precondition(abs(value - values[index + 4]) < 0.002, "Swift and C++ Gengar poses diverge")
    }
    for foot in feet {
        precondition(GengarRenderer.hitTest(point: CGPoint(x: 3, y: 10).applying(foot), physics: p) == .body)
    }
    if values[0] == 1 {
        let grip = CGPoint(x: 100, y: KuroRig.gengarArtGripY).applying(pose.body)
        precondition(hypot(grip.x - GengarRenderer.scruffGrip.x, grip.y - GengarRenderer.scruffGrip.y) < 0.001)
        precondition(GengarRenderer.hitTest(point: grip, physics: p) == .head)
    }
    for level in [true, false] {
        KeyboardLayout.levelKeyboard = level
        let keyboard = pose.drag.keyboardTransform(to: hands.right, isPikachu: false, isGengar: true)
        precondition(abs(hypot(keyboard.a,keyboard.b)-1) < 0.001)
        for (u,v) in [(-0.016,-0.04),(1.016,-0.04),(-0.016,1.04),(1.016,1.04)] as [(CGFloat,CGFloat)] {
            var corner = KeyboardLayout.screenQuadPoint(su:u,sv:v); if v > 1 { corner.y += 7.5 }
            let position = corner.applying(keyboard)
            precondition(CGRect(origin:.zero,size:CatPhysics.canvasSize).contains(position), "Gengar's keyboard leaves the canvas")
        }
    }
}

// The face turns inside the silhouette. Compare actual raster alpha as well as pose math.
let headCheck = CatPhysics()
let frontImage = render(headCheck, isolated: true)
headCheck.headYaw.value = 1
headCheck.headPitch.value = -0.5
let turnedImage = render(headCheck, isolated: true)
let frontPixels = frontImage.dataProvider!.data! as Data
let turnedPixels = turnedImage.dataProvider!.data! as Data
let sameSilhouette = frontPixels.withUnsafeBytes { (front: UnsafeRawBufferPointer) in
    turnedPixels.withUnsafeBytes { (turned: UnsafeRawBufferPointer) in
        stride(from: 3, to: front.count, by: 4).allSatisfy { front[$0] == turned[$0] }
    }
}
precondition(sameSilhouette && frontPixels != turnedPixels, "Gengar turns without changing the silhouette")

func checkStraightArm(_ arm: GengarRenderer.Arm, wrist: CGPoint, during action: String) {
    let start = arm.sections.first!.center
    let shoulderX = KuroRig.gengarArtCenterX + arm.side * KuroRig.gengarShoulderSpread
    precondition(start == CGPoint(x: shoulderX, y: KuroRig.gengarShoulderY), "Shoulder shifts during \(action)")
    let length = hypot(wrist.x - start.x, wrist.y - start.y)
    let dx = (wrist.x - start.x) / length
    let dy = (wrist.y - start.y) / length
    let halfWidth = KuroRig.gengarArmHalfWidth
    for section in arm.sections {
        let x = section.center.x - start.x
        let y = section.center.y - start.y
        precondition(abs(x * dy - y * dx) < 0.001, "Arm bends between shoulder and wrist during \(action)")
        precondition(abs(section.normal.dx * dx + section.normal.dy * dy) < 0.001,
                     "Arm twists away from its axis during \(action)")
        let a = section.at(-halfWidth)
        let b = section.at(halfWidth)
        precondition(abs(hypot(b.x - a.x, b.y - a.y) - 2 * halfWidth) < 0.001, "Arm narrows during \(action)")
    }
    let outline = arm.outline
    for section in arm.sections.dropFirst(3).dropLast(3) {
        for edge: CGFloat in [-1, 1] {
            precondition(outline.contains(section.at(edge * (halfWidth - 0.5))) &&
                         !outline.contains(section.at(edge * (halfWidth + 0.5))),
                         "Arm outline folds during \(action)")
        }
    }
    let join = arm.sections.last!
    let offset = KuroRig.gengarArmClawJoinY
    precondition(hypot(join.center.x - wrist.x - dx * offset, join.center.y - wrist.y - dy * offset) < 0.001,
                 "Claw misses its wrist during \(action)")
}

func checkRelaxedArm(_ arm: GengarRenderer.Arm, wrist: CGPoint, during action: String) {
    let relaxed = GengarRenderer.Arm(wrist: wrist, side: arm.side)
    precondition(arm.typing == 0 && zip(arm.sections, relaxed.sections).allSatisfy {
        $0.center == $1.center && $0.normal.dx == $1.normal.dx && $0.normal.dy == $1.normal.dy
    }, "The other arm changes pose during \(action)")
}

let seatedBody = GengarArt.posedBody(1)
for level in [true, false] {
    KeyboardLayout.levelKeyboard = level
    for tilt: CGFloat in [-0.12, 0.12] {
        for cap in KeyboardLayout.keycaps {
            let key = KeyboardLayout.canvasPoint(for: cap.key)
            for left in [true, false] {
                let p = CatPhysics()
                if left {
                    p.leftPaw.x.value = key.x; p.leftPaw.y.value = key.y
                } else {
                    p.rightPaw.x.value = key.x; p.rightPaw.y.value = key.y
                }
                p.bodyTilt.value = tilt
                let pose = GengarRenderer.Pose(p), wrists = pose.wrists(p)
                for (wrist, side) in [(wrists.left, CGFloat(-1)), (wrists.right, 1)] {
                    let arm = pose.arm(wrist: wrist, side: side)
                    if (side < 0) == left {
                        checkStraightArm(arm, wrist: wrist, during: "\(cap.key)")
                    } else {
                        checkRelaxedArm(arm, wrist: wrist, during: "\(cap.key)")
                    }
                    let shoulder = arm.sections.first!
                    let halfWidth = KuroRig.gengarArmHalfWidth
                    precondition(seatedBody.contains(shoulder.at(-halfWidth)) && seatedBody.contains(shoulder.at(halfWidth)),
                                 "Shoulder leaves the torso on \(cap.key)")
                }
            }
        }
    }
}

// Use the same input callback and physics step as the app, including the short-tap hold window.
let keystrokes: [(name: String, keys: [PhysicalKey], hold: Int, mouseRecent: Bool)] = [
    ("f", [.f], 2, false), ("f-mouse", [.f], 18, true),
    ("h", [.h], 2, false), ("h-mouse", [.h], 18, true), ("g-mouse", [.g], 2, true),
    ("h-g", [.h, .g], 28, false)
]
func onKeyboard(_ paw: CGPoint) -> Bool {
    paw.x >= KuroRig.gengarKeyboardApproachX + KuroRig.gengarKeyboardApproachWidth &&
        paw.y >= KuroRig.gengarKeyboardApproachY + KuroRig.gengarKeyboardApproachDepth
}
for level in [true, false] {
    KeyboardLayout.levelKeyboard = level
    for (name, keys, heldFrames, movingMouse) in keystrokes {
        let p = CatPhysics()
        let window = CGRect(origin: .zero, size: CatPhysics.canvasSize)
        var input = ScriptedFrameInput(now: 100, activeKeys: [], orderedKeys: [], mouseScreenPos: CGPoint(x: 184, y: 196),
                                       mouseVelocity: .zero, leftMouseDown: false, rightMouseDown: false,
                                       lastMouseMoveTime: movingMouse ? 99.5 : 0, lastMouseClickTime: 0, lastKeyActivityTime: 0)
        var checkedFrames = 0
        var sawReleaseWhileOtherHeld = false
        for frame in -18..<45 {
            input.now = 100 + CGFloat(frame) / 60
            if frame == 0 {
                for key in keys { p.triggerKeyDown(key, at: input.now) }
                input.activeKeys = Set(keys)
                input.orderedKeys = keys
                input.lastKeyActivityTime = input.now
            } else if name == "h-g" && frame == 9 {
                input.activeKeys = [.g]
                input.orderedKeys = [.g]
            } else if frame == heldFrames {
                input.activeKeys = []
                input.orderedKeys = []
            }
            p.step(dt: 1 / 60, windowFrameInScreen: window, scripted: input)
            guard frame >= 0, p.leftPawTyping || p.rightPawTyping ||
                onKeyboard(p.leftPaw.point) || onKeyboard(p.rightPaw.point) else { continue }
            let pose = GengarRenderer.Pose(p), wrists = pose.wrists(p)
            for (wrist, side, paw, tapping) in [
                (wrists.left, CGFloat(-1), p.leftPaw.point, p.leftPawTyping),
                (wrists.right, 1, p.rightPaw.point, p.rightPawTyping)
            ] {
                let arm = pose.arm(wrist: wrist, side: side)
                if tapping || onKeyboard(paw) {
                    checkStraightArm(arm, wrist: wrist, during: "\(name), frame \(frame), side \(side)")
                } else if paw.x <= KuroRig.gengarKeyboardApproachX || paw.y <= KuroRig.gengarKeyboardApproachY {
                    checkRelaxedArm(arm, wrist: wrist, during: "\(name), frame \(frame), side \(side)")
                    if name == "h-g" && side < 0 && input.activeKeys == [.g] {
                        sawReleaseWhileOtherHeld = true
                    }
                }
            }
            checkedFrames += 1
            if level && [0, 3, 8, 12].contains(frame) {
                let image = render(p)
                if name == "f" && frame == 8 {
                    let arm = pose.arm(wrist: wrists.right, side: 1)
                    let join = arm.sections.last!
                    let center = join.center.applying(pose.body)
                    let shoulder = arm.sections.first!.center.applying(pose.body)
                    let edge = KuroRig.gengarArmHalfWidth - KuroRig.gengarArmRightShadowWidth * 0.5
                    let shade = [102.0, 118.0, 154.0].map { y in
                        let section = arm.sections.min(by: { abs($0.center.y - y) < abs($1.center.y - y) })!
                        return pixel(section.at(edge).applying(pose.body), in: image)[0]
                    }
                    precondition(shade[0] > shade[1] && shade[1] > shade[2], "Arm shadow begins abruptly at the torso")

                    let startY = shoulder.y + (center.y - shoulder.y) * 0.6
                    for row in Int(ceil(startY * 2))..<Int(floor(center.y * 2)) {
                        let y = CGFloat(row) / 2
                        let fraction = (y - shoulder.y) / (center.y - shoulder.y)
                        let x = shoulder.x + (center.x - shoulder.x) * fraction
                        let rgba = pixel(CGPoint(x: x, y: y), in: image)
                        precondition(rgba[3] == 255, "Translucent line across the arm at the torso")
                    }
                }
                try save(image, as: "gengar-\(name)-\(frame)")
            }
        }
        precondition(checkedFrames > heldFrames, "Missing animated frames for \(name)")
        if name == "h-g" { precondition(sawReleaseWhileOtherHeld, "Missing independent key release") }
    }
}
KeyboardLayout.levelKeyboard = true
precondition(GengarRenderer.hitTest(point: CGPoint(x:10,y:10),physics:CatPhysics()) == nil)
let neutral = GengarRenderer.Pose(CatPhysics())
func pixel(_ point: CGPoint, in image: CGImage) -> [UInt8] {
    let rect = CGRect(x: floor(point.x * 2), y: floor(point.y * 2), width: 1, height: 1)
    let ctx = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
    ctx.draw(image.cropping(to: rect)!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return Array(UnsafeBufferPointer(start: ctx.data!.assumingMemoryBound(to: UInt8.self), count: 4))
}
let idleWrists = neutral.wrists(CatPhysics())
let leftArm = GengarRenderer.Arm(wrist: idleWrists.left, side: -1)
let rightArm = GengarRenderer.Arm(wrist: idleWrists.right, side: 1)
let lightingSamples: [(CGPoint, Int)] = [
    (CGPoint(x: 100, y: 36), GengarArt.bodyColor),
    (CGPoint(x: 39, y: 12), GengarArt.highlightColor),
    (leftArm.sections[10].at(KuroRig.gengarArmHalfWidth - 1.5), GengarArt.highlightColor),
    (rightArm.sections[10].at(KuroRig.gengarArmHalfWidth - 4), GengarArt.shadowColor),
    (CGPoint(x: 100, y: 181), GengarArt.shadowColor),
    (CGPoint(x: 64, y: 58), GengarArt.eyeShadowColor),
    (CGPoint(x: 64, y: 70), GengarArt.toothColor),
    (CGPoint(x: 95, y: 95), GengarArt.toothShadeColor),
    (CGPoint(x: 95, y: 105), GengarArt.toothColor),
]
for (point, rgb) in lightingSamples {
    let actual = pixel(point.applying(neutral.body), in: images[10])
    let expected = [(rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255]
    precondition(actual[3] == 255 && zip(actual, expected).allSatisfy { abs(Int($0) - $1) <= 2 },
                 "Gengar lighting at \(point): expected \(expected), got \(actual)")
}
let eyes = GengarArt.leftEye.boundingBoxOfPath.union(GengarArt.rightEye.boundingBoxOfPath)
    .insetBy(dx: -2, dy: -2).applying(neutral.face).applying(neutral.body)
    .applying(CGAffineTransform(scaleX: 2, y: 2)).integral
func crop(_ image: CGImage) -> Data {
    let cropped = image.cropping(to: eyes)!
    let ctx = CGContext(data: nil, width: cropped.width, height: cropped.height, bitsPerComponent: 8,
                        bytesPerRow: cropped.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: cropped.width, height: cropped.height))
    return Data(bytes: ctx.data!, count: ctx.bytesPerRow * ctx.height)
}
precondition(crop(images[0]) == crop(images[3]), "Typing changes Gengar's face")
precondition(crop(images[0]) != crop(images[4]), "Petting fails to close Gengar's eyes")

func checkMouthPixel(_ local: CGPoint, in image: CGImage, color rgb: Int) {
    let actual = pixel(local.applying(neutral.face).applying(neutral.body), in: image)
    let expected = [(rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255]
    precondition(zip(actual, expected).allSatisfy { abs(Int($0) - $1) <= 2 },
                 "Gengar mouth at \(local): expected \(expected), got \(actual)")
}
let blinkPose = CatPhysics()
blinkPose.blinkProgress = KuroRig.gengarEyeClosedAt / 2
let halfClosedMouth = render(blinkPose, isolated: true)
checkMouthPixel(CGPoint(x: 95, y: 100), in: halfClosedMouth, color: GengarArt.toothColor)
checkMouthPixel(CGPoint(x: 95, y: 106), in: halfClosedMouth, color: GengarArt.bodyColor)
blinkPose.blinkProgress = KuroRig.gengarEyeClosedAt
let closedMouth = render(blinkPose, isolated: true)
for image in [closedMouth, images[4], images[5]] {
    checkMouthPixel(CGPoint(x: 95, y: 100), in: image, color: GengarArt.bodyColor)
}
checkMouthPixel(CGPoint(x: 100, y: 93.25), in: closedMouth, color: GengarArt.inkColor)
blinkPose.blinkProgress = 0
checkMouthPixel(CGPoint(x: 95, y: 106), in: render(blinkPose, isolated: true), color: GengarArt.toothColor)
try save(closedMouth, as: "gengar-blink-mouth")
try save(halfClosedMouth, as: "gengar-half-closed-mouth")

// Compare the shared gaze spring with the same input on the classic skin.
let gazeWindow = CGRect(origin: CGPoint(x: 140, y: 260), size: CGSize(width: 252, height: 224))
let gazePhysics = CatPhysics()
let classicPhysics = CatPhysics()
var gazeInput = ScriptedFrameInput(now: 100, activeKeys: [], orderedKeys: [], mouseScreenPos: .zero,
                                   mouseVelocity: .zero, leftMouseDown: false, rightMouseDown: false,
                                   lastMouseMoveTime: 0, lastMouseClickTime: 0, lastKeyActivityTime: 0)
func advanceGaze(frames: Int) {
    let coat = RenderSettings.shared.coatTheme
    for _ in 0..<frames {
        gazeInput.now += 1 / 60
        gazePhysics.step(dt: 1 / 60, windowFrameInScreen: gazeWindow, scripted: gazeInput)
        RenderSettings.shared.coatTheme = .classicBlack
        classicPhysics.step(dt: 1 / 60, windowFrameInScreen: gazeWindow, scripted: gazeInput)
        RenderSettings.shared.coatTheme = coat
    }
}

func screenPoint(_ canvas: CGPoint, flipped: Bool, angle: CGFloat) -> CGPoint {
    let center = CGPoint(x: CatPhysics.canvasSize.width / 2, y: CatPhysics.canvasSize.height / 2)
    let x = (canvas.x - center.x) * (flipped ? -1 : 1), y = canvas.y - center.y
    let rotation = angle * .pi / 180
    let fit = 1 - abs(sin(rotation)) * 0.14
    let scale = gazeWindow.width / CatPhysics.canvasSize.width
    return CGPoint(x: gazeWindow.midX + (x * cos(rotation) - y * sin(rotation)) * fit * scale,
                   y: gazeWindow.midY - (x * sin(rotation) + y * cos(rotation)) * fit * scale)
}

func checkSharedGaze(during action: String) {
    let expected = classicPhysics.eyeGaze.point
    let actual = gazePhysics.eyeGaze.point
    precondition(hypot(actual.x - expected.x, actual.y - expected.y) < 0.01, "\(RenderSettings.shared.coatTheme) differs from the classic gaze during \(action)")
    precondition(abs(gazePhysics.headYaw.value - classicPhysics.headYaw.value) < 0.01
                 && abs(gazePhysics.headPitch.value - classicPhysics.headPitch.value) < 0.01,
                 "\(RenderSettings.shared.coatTheme) differs from the classic head turn during \(action)")
}

let upperCursor = CGPoint(x: 490, y: -265)
for (flipped, angle) in [(false, CGFloat(0)), (true, 29), (false, -36)] {
    RenderSettings.shared.flipHorizontal = flipped
    RenderSettings.shared.rotationDeg = angle
    gazeInput.mouseScreenPos = screenPoint(upperCursor, flipped: flipped, angle: angle)
    advanceGaze(frames: 28)
    checkSharedGaze(during: "pointer tracking with a canvas transform")
    precondition(gazePhysics.eyeGaze.x.value > 0.4 && gazePhysics.eyeGaze.y.value < -0.5)
}
RenderSettings.shared.flipHorizontal = false
RenderSettings.shared.rotationDeg = 0
let mouseOnly = gazePhysics.eyeGaze.point
gazeInput.mouseScreenPos = screenPoint(CGPoint(x: -1900, y: 110), flipped: false, angle: 0)
advanceGaze(frames: 28)
precondition(gazePhysics.eyeGaze.x.value < -0.8, "Pupils fail to follow the cursor in the opposite direction")

for coat in [CatCoatTheme.miao, .gengar] {
    RenderSettings.shared.coatTheme = coat
    for (level, key, heldFrames) in [(true, PhysicalKey.f, 48), (false, .l, 2)] {
        KeyboardLayout.levelKeyboard = level
        gazePhysics.triggerKeyDown(key, at: gazeInput.now)
        classicPhysics.triggerKeyDown(key, at: gazeInput.now)
        gazeInput.activeKeys = [key]
        gazeInput.orderedKeys = [key]
        gazeInput.lastKeyActivityTime = gazeInput.now
        gazeInput.lastMouseMoveTime = gazeInput.now - 2
        gazeInput.mouseScreenPos = screenPoint(upperCursor, flipped: false, angle: 0)
        advanceGaze(frames: heldFrames)
        if heldFrames == 2 {
            gazeInput.activeKeys = []
            gazeInput.orderedKeys = []
            advanceGaze(frames: 25)
        }
        checkSharedGaze(during: "keyboard-only input")
        precondition(gazePhysics.eyeGaze.y.value > 0.55, "Typing alone should look down toward the keyboard")

        gazeInput.lastMouseMoveTime = gazeInput.now
        advanceGaze(frames: 8)
        checkSharedGaze(during: "simultaneous keyboard and mouse input")
        let mixedY = gazePhysics.eyeGaze.y.target
        precondition(mixedY < -0.05 && mixedY > mouseOnly.y + 0.08, "Mixed input should blend the keyboard and cursor")

        gazeInput.activeKeys = []
        gazeInput.orderedKeys = []
        advanceGaze(frames: 54)
        checkSharedGaze(during: "pointer tracking after typing")
        precondition(gazePhysics.eyeGaze.y.value < -0.5, "Pupils stay on the keyboard after typing")
    }
}
KeyboardLayout.levelKeyboard = true

let pupilRGB = [GengarArt.pupilColor >> 16, (GengarArt.pupilColor >> 8) & 255, GengarArt.pupilColor & 255]
for (index, cursor) in [
    CGPoint(x: 184, y: -140), CGPoint(x: 380, y: -80), CGPoint(x: 480, y: 112), CGPoint(x: 380, y: 350),
    CGPoint(x: 184, y: 440), CGPoint(x: -65, y: 350), CGPoint(x: -180, y: 112), CGPoint(x: -65, y: -80),
].enumerated() {
    gazeInput.mouseScreenPos = screenPoint(cursor, flipped: false, angle: 0)
    advanceGaze(frames: 28)
    // Sample open pupils. The closed-eye render is checked separately.
    gazePhysics.blinkProgress = 0
    let pose = GengarRenderer.Pose(gazePhysics)
    let image = render(gazePhysics, isolated: true)
    for x in [KuroRig.gengarLeftEyeX, KuroRig.gengarRightEyeX] {
        var pupil = GengarRenderer.pupilCenter(eyeX: x, gaze: gazePhysics.eyeGaze.point)
        pupil.y += 4.5
        let actual = pixel(pupil.applying(pose.face).applying(pose.body), in: image)
        precondition(zip(actual, pupilRGB).allSatisfy { abs(Int($0) - $1) <= 2 },
                     "Pupil loses its solid center in cursor direction \(index): \(actual)")
    }
    try save(image, as: "gengar-gaze-\(index)")
}
print("PASS: 90 Swift/C++ pose matches; constant arm width, lighting, hit testing, petting, face preservation and keyboard bounds")
print("PASS: Each pressing arm is straight and full width from its fixed shoulder to every key on both layouts")
print("PASS: Idle and mouse arms stay relaxed during F, H and staggered H + G press and release")
print("PASS: The F-key arm has smooth edge shading and full opacity across the torso boundary")
print("PASS: Dimo, Gengar and the classic skin share keyboard-only, mixed-input and pointer gaze. Both Gengar pupils render in all eight directions")
print("PASS: Gengar smoothly closes the mouth in a blink, during petting and in sleep, and restores its open grin")
