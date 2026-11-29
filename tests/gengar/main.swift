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
    let rotationDeg: CGFloat = 0
    let whiteOutline = true
    let overrideSkinIris = false
    var showKeyLegends = true
    let showKeyBadges = false
    let keyboardMarquee = false
    let obsCaptureMode = 0
    let flipHorizontal = false
    let isEditMode = false
    let isEnglish = false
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
        let arm = pose.arm(wrist: wrist, side: side, physics: p)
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
for level in [true, false] {
    KeyboardLayout.levelKeyboard = level
    for tilt: CGFloat in [-0.12, 0.12] {
        for cap in KeyboardLayout.keycaps {
            let p = CatPhysics()
            let key = KeyboardLayout.canvasPoint(for: cap.key)
            p.leftPaw.x.value = key.x; p.leftPaw.y.value = key.y
            p.rightPaw.x.value = key.x; p.rightPaw.y.value = key.y
            p.bodyTilt.value = tilt
            let pose = GengarRenderer.Pose(p), wrists = pose.wrists(p)
            for (wrist, side) in [(wrists.left, CGFloat(-1)), (wrists.right, 1)] {
                let sections = pose.arm(wrist: wrist, side: side, physics: p).sections
                let hand = sections.last!
                let halfWidth = KuroRig.gengarArmHalfWidth
                let a = hand.at(-halfWidth).applying(pose.body)
                let b = hand.at(halfWidth).applying(pose.body)
                precondition(abs(a.y - b.y) < 0.001 &&
                             abs(abs(b.x - a.x) - 2 * halfWidth * KuroRig.gengarScale) < 0.001,
                             "Hand tilts or narrows on \(cap.key)")
                let targetX = wrist.applying(pose.body).x
                let distances = sections.map { abs($0.center.applying(pose.body).x - targetX) }
                precondition(distances.last! < 0.001 && zip(distances.dropFirst(), distances).allSatisfy { $0 <= $1 + 0.001 },
                             "Forearm bends away from \(cap.key)")
            }
        }
    }
}

// Use the same input callback and physics step as the app, including the short-tap hold window.
for level in [true, false] {
    KeyboardLayout.levelKeyboard = level
    for (key, heldFrames, movingMouse) in [(PhysicalKey.h, 2, false), (.h, 18, true), (.g, 2, false)] {
        let p = CatPhysics()
        let window = CGRect(origin: .zero, size: CatPhysics.canvasSize)
        var input = ScriptedFrameInput(now: 100, activeKeys: [], orderedKeys: [], mouseScreenPos: CGPoint(x: 184, y: 196),
                                       mouseVelocity: .zero, leftMouseDown: false, rightMouseDown: false,
                                       lastMouseMoveTime: movingMouse ? 99.5 : 0, lastMouseClickTime: 0, lastKeyActivityTime: 0)
        var checkedFrames = 0
        for frame in -18..<45 {
            input.now = 100 + CGFloat(frame) / 60
            if frame == 0 {
                p.triggerKeyDown(key, at: input.now)
                input.activeKeys = [key]
                input.orderedKeys = [key]
                input.lastKeyActivityTime = input.now
            } else if frame == heldFrames {
                input.activeKeys = []
                input.orderedKeys = []
            }
            p.step(dt: 1 / 60, windowFrameInScreen: window, scripted: input)
            let left = key.prefersLeftPaw
            let paw = left ? p.leftPaw.point : p.rightPaw.point
            let tapping = left ? p.leftPawTyping : p.rightPawTyping
            guard frame >= 0, tapping || (paw.y >= 240 && paw.x >= 104) else { continue }
            let pose = GengarRenderer.Pose(p), wrists = pose.wrists(p)
            let arm = pose.arm(wrist: left ? wrists.left : wrists.right, side: left ? -1 : 1, physics: p)
            let end = arm.sections.last!.center.applying(pose.body)
            for section in arm.sections.suffix(9) {
                let a = section.at(-KuroRig.gengarArmHalfWidth).applying(pose.body)
                let b = section.at(KuroRig.gengarArmHalfWidth).applying(pose.body)
                precondition(abs(section.center.applying(pose.body).x - end.x) < 0.001 && abs(a.y - b.y) < 0.001,
                             "Forearm leans on \(key), frame \(frame)")
                precondition(abs(abs(b.x - a.x) - 2 * KuroRig.gengarArmHalfWidth * KuroRig.gengarScale) < 0.001,
                             "Forearm narrows on \(key), frame \(frame)")
            }
            checkedFrames += 1
            if level && key == .h && !movingMouse && [0, 3, 8, 12].contains(frame) {
                try save(render(p), as: "gengar-h-\(frame)")
            }
        }
        precondition(checkedFrames > heldFrames, "Missing animated frames for \(key)")
    }
}
KeyboardLayout.levelKeyboard = true
precondition(GengarRenderer.hitTest(point: CGPoint(x:10,y:10),physics:CatPhysics()) == nil)
let neutral = GengarRenderer.Pose(CatPhysics())
func pixel(_ point: CGPoint) -> [UInt8] {
    let rect = CGRect(x: floor(point.x * 2), y: floor(point.y * 2), width: 1, height: 1)
    let ctx = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
    ctx.draw(images[10].cropping(to: rect)!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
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
    let actual = pixel(point.applying(neutral.body))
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
print("PASS: 90 Swift/C++ pose matches; constant arm width, lighting, hit testing, petting, face preservation and keyboard bounds")
print("PASS: Both hands align with every key on level and angled keyboards, including with body tilt")
print("PASS: Forearms stay upright at their original width through actual H and G press and release frames")
