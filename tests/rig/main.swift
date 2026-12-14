// Checks CatRenderer.headPoint / bodyPoint (macOS) against tests/rig/golden.tsv.
// Built and run by scripts/check-rig.sh on macOS (needs swiftc); see that script for the source list.
import AppKit
import CoreGraphics

final class RenderSettings {
    let alwaysHunt = false
 static let shared = RenderSettings()
 var coatTheme = CatCoatTheme.classicBlack
 var eyeTheme = EyeColorTheme.neonChartreuse
 var keyboardTheme = KeyboardTheme.classicMilk
 var activeKeyboardSkin: KeyboardSkinSpec { KeyboardSkinSpec.builtIn(keyboardTheme) }
 var showKeyLegends = false
 var overrideSkin: SkinSpec?
 var characterCoat: CatCoatTheme? { overrideSkin == nil && !coatTheme.supportsFootEasterEgg ? coatTheme : nil }
 var activeSkin: SkinSpec { overrideSkin ?? SkinSpec.builtIn(coatTheme) }
 let showKeyBadges = false
 let keyboardMarquee = false
 var showsKeyboardMarquee: Bool { keyboardMarquee && obsCaptureMode != 2 }
 let obsCaptureMode = 0
 let flipHorizontal = false
 let rotationDeg: CGFloat = 0
 let whiteOutline = true
 let outlineColor = "#FFFFFF"
 let overrideSkinIris = false
 let isEditMode = false
 let isEnglish = false
 let scale: CGFloat = 1.0
}

let lines = try! String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8).split(separator: "\n")
let tol: CGFloat = 1e-6
var bad = 0
for line in lines where !line.isEmpty {
    let parts = line.split(separator: "\t")
    let v = parts.dropFirst().map { CGFloat(Double(String($0))!) }
    var skin = SkinSpec.builtIn(.classicBlack)
    let p = CatPhysics()
    let got: CGPoint
    if parts[0] == "lanceEar" {
        got = KuroRig.lanceEarUV(v[0],v[1])
    } else if parts[0] == "lanceTail" {
        got = KuroRig.lanceTailPoint(CGPoint(x:v[0],y:v[1]),t:v[2],length:v[3],wag1:v[4],wag2:v[5])
    } else if parts[0] == "sleepTail" {
        got = KuroRig.tuckLanceTailPoint(root: CGPoint(x: v[0], y: v[1]), point: CGPoint(x: v[2], y: v[3]),
                                         tip: CGPoint(x: v[4], y: v[5]), progress: v[6])
    } else if parts[0] == "earFit" {
        got = KuroRig.fitLanceEarTip(base:CGPoint(x:v[0],y:v[1]),tip:CGPoint(x:v[2],y:v[3]),center:CGPoint(x:v[4],y:v[5]),scale:v[6],tilt:v[7],side:v[8])
    } else if parts[0] == "rigidMark" {
        got = KuroRig.rigidArmMarkPoint(CGPoint(x:v[0],y:v[1]), anchor:CGPoint(x:v[2],y:v[3]), tangent:CGPoint(x:v[4],y:v[5]), across:CGPoint(x:v[6],y:v[7]))
    } else if parts[0] == "taper" {
        let gain = KuroRig.tailProfileScale(v[0], v[1]); got = CGPoint(x: gain, y: 5.5 * gain)
    } else if parts[0] == "faceJaw" {
        got = SkinSpec.jawSide(head: true, cheekFullness: v[0], faceTaper: v[1])[Int(v[2])]
    } else if parts[0] == "head" {
        skin.headSurface = v[3] != 0 ? .dome : .plane
        skin.shape.headScale = v[4]
        p.headYaw.value = v[5]; p.headPitch.value = v[6]; p.headTilt.value = v[7]
        got = CurrentRenderer.headPoint(CGPoint(x: v[0], y: v[1]), skull: v[2] != 0, skin: skin,
                                        head: CGPoint(x: v[8], y: v[9]), physics: p)
    } else if parts[0] == "jaw" {
        got = CurrentRenderer.roundNeckJawPoint(turned: CGPoint(x: v[0], y: v[1]),
            flat: CGPoint(x: v[2], y: v[3]), neckWidth: v[4])
    } else if parts[0] == "neck" {
        got = CurrentRenderer.roundNeckHandle(cheek: CGPoint(x: v[0], y: v[1]),
            upper: CGPoint(x: v[2], y: v[3]), legacy: CGPoint(x: v[4], y: v[5]), neckWidth: v[6])
        if v[6] == KuroRig.neckMinimumWidth {
            let cross = (v[0] - v[2]) * (got.y - v[1]) - (v[1] - v[3]) * (got.x - v[0])
            precondition(abs(cross) < 1e-8, "Neck join has a corner")
        }
    } else {
        skin.shape.bodyWidth = v[2]
        p.bodySquash.value = v[3]; p.lieIntensity.value = v[4]; p.bodyTilt.value = v[5]
        got = CurrentRenderer.bodyPoint(CGPoint(x: v[0], y: v[1]), skin: skin, seatX: v[6], seatY: v[7], physics: p)
    }
    let ex = v[v.count - 2], ey = v[v.count - 1]
    if abs(got.x - ex) > tol || abs(got.y - ey) > tol {
        bad += 1
        if bad <= 10 { print("MISMATCH \(line) -> got (\(got.x), \(got.y))") }
    }
}
if bad > 0 { print("Swift rig: \(bad) of \(lines.count) cases differ"); exit(1) }
print("Swift rig (Sources/CatRenderer.swift): \(lines.count) cases match")
