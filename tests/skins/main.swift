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
 var whiteOutline = true
 var outlineColor = "#FFFFFF"
 let overrideSkinIris = false
 let isEditMode = false
 let isEnglish = false
 let scale: CGFloat = 1.0
}
let output = URL(fileURLWithPath: CommandLine.arguments[1])
try! FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
func frame(_ coat: CatCoatTheme,_ eye:EyeColorTheme,_ state:Int,_ legacy:Bool = false,_ pose:Int = 0,_ occludedMuzzle:Bool = false,_ pointyChin:Bool = false)->CGContext {
 let p=CatPhysics()
 switch state {
 case 1: p.headYaw.value = -1; p.headPitch.value = -0.65; p.headTilt.value = -0.13
 case 2: p.headYaw.value = 1; p.headPitch.value = 0.65; p.headTilt.value = 0.13
 case 12: p.passwordFieldFocused = true
 case 11:
  p.headYaw.value=CGFloat(pose % 3 - 1);p.headPitch.value=CGFloat(pose / 3 - 1)
 case 10:
  p.headYaw.value=1;p.headPitch.value=1;p.headTilt.value=0.07
  p.eyeGaze.x.value=0.88;p.eyeGaze.y.value=0.85
 case 3:
  p.leftPaw.x.value=78;p.leftPaw.y.value=252;p.leftPawOnMouse=true
  p.rightPaw.x.value=240;p.rightPaw.y.value=268;p.rightPawTyping=true
  p.hindFootActive.value=1;p.hindFoot.x.value=164;p.hindFoot.y.value=270
  p.bodyTilt.value=0.12;p.bodySquash.value=0.90;p.tailPhase=2
 case 8,9:
  p.headYaw.value = -0.65;p.headPitch.value = 0.2;p.headTilt.value = -0.08
  if pose > 0 {
   p.headYaw.value = pose % 2 == 0 ? -1 : 1
   p.headPitch.value = pose % 4 < 2 ? -1 : 1
   p.headTilt.value = pose % 2 == 0 ? -0.18 : 0.18
   p.bodyTilt.value = pose % 2 == 0 ? -0.15 : 0.15
   p.bodySquash.value = pose % 4 < 2 ? 0.85 : 1.08
   p.headOffsetY.value = 14
  }
  if state == 8 {
   p.leftPaw.x.value=78;p.leftPaw.y.value=252;p.leftPawOnMouse=true
   if pose > 3 {p.rightPaw.x.value=240;p.rightPaw.y.value=262;p.rightPawTyping=true}
  }
 case 4:p.sleepiness=1;p.earFold.value=0.25
 case 5:p.petHeadIntensity=0.8;p.earFold.value=0.6
 case 6:p.petBodyIntensity=0.8
 case 7:p.huntIntensity.value=1;p.pupilScale.value=1.12;p.eyeGaze.x.value=0.7;p.eyeGaze.y.value = -0.4
 default:break
 }
 let s=RenderSettings.shared;s.coatTheme=coat;s.eyeTheme=eye
 let ctx=CGContext(data:nil,width:720,height:640,bitsPerComponent:8,bytesPerRow:720*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
 ctx.translateBy(x:0,y:640);ctx.scaleBy(x:2,y:-2)
 if legacy {LegacyRenderer.draw(in:ctx,physics:p,showPermissionPill:false)} else {CurrentRenderer.draw(in:ctx,physics:p,showPermissionPill:false)}
 return ctx
}
func pixels(_ c:CGContext)->[UInt8] {Array(UnsafeBufferPointer(start:c.data!.assumingMemoryBound(to:UInt8.self),count:720*640*4))}
func save(_ c:CGContext,_ name:String){let rep=NSBitmapImageRep(cgImage:c.makeImage()!);try! rep.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(name))}
// Password-focus coverage uses the normal seated renderer.
func irisPixels(_ data: [UInt8]) -> Int {
    var count = 0
    for y in 210..<284 {
        for x in 300..<440 {
            let i = (y * 720 + x) * 4
            if data[i + 1] > 150 && Int(data[i + 1]) - Int(data[i + 2]) > 55 { count += 1 }
        }
    }
    return count
}
let openIris = irisPixels(pixels(frame(.classicBlack, .neonChartreuse, 0)))
let closedIris = irisPixels(pixels(frame(.classicBlack, .neonChartreuse, 12)))
precondition(openIris > 0 && closedIris < openIris / 2, "Password focus should close the eyes")

let focusedPhysics = CatPhysics()
let typing = ScriptedFrameInput(now: 100, activeKeys: [.a, .l], orderedKeys: [.a, .l], mouseScreenPos: .zero,
                                mouseVelocity: .zero, leftMouseDown: false, rightMouseDown: false,
                                lastMouseMoveTime: 90, lastMouseClickTime: 90, lastKeyActivityTime: 100)
let testFrame = CGRect(origin: .zero, size: CatPhysics.canvasSize)
focusedPhysics.keyGlow[.a] = 1
focusedPhysics.passwordFieldFocused = true
focusedPhysics.step(dt: 1.0 / 60, windowFrameInScreen: testFrame, scripted: typing)
precondition(focusedPhysics.effectiveEyeClosure == 1 && focusedPhysics.keyGlow.isEmpty)
precondition(!focusedPhysics.leftPawTyping && !focusedPhysics.rightPawTyping, "Protected keys animated the paws")
focusedPhysics.passwordFieldFocused = false
focusedPhysics.step(dt: 1.0 / 60, windowFrameInScreen: testFrame, scripted: typing)
precondition(focusedPhysics.effectiveEyeClosure < 1 && (focusedPhysics.leftPawTyping || focusedPhysics.rightPawTyping),
             "Typing animation should resume when the password field loses focus")
print("PASS: password focus closes the eyes and suppresses key visuals until focus changes")

var n=0
let aboveKeyboard = 720 * 460 * 4
for coat in [CatCoatTheme.siamese] {
 for eye in [EyeColorTheme.neonChartreuse,.siameseBlue,.warmAmber,.iceCyan] {
  for state in [0,1,2,4,5,6,7] {
   let current = pixels(frame(coat,eye,state))
   let old = pixels(frame(coat,eye,state,true))
   // Universal sticker-style white outer outline only extends outside the silhouette, and aligned
   // idle front legs share the typing shoulder root (x: 312...423, y >= 352); all remaining opaque
   // pixels above the keyboard (head, ears, face, neck, back, tail) must stay unchanged.
   for i in stride(from: 0, to: aboveKeyboard, by: 4) where old[i + 3] == 255 {
    let px = i / 4
    let x = px % 720, y = px / 720
    if (312...423).contains(x) && y >= 352 { continue }
    precondition(abs(Int(current[i]) - Int(old[i])) <= 2 && abs(Int(current[i+1]) - Int(old[i+1])) <= 2 && abs(Int(current[i+2]) - Int(old[i+2])) <= 2 && current[i+3] == 255,
                 "Existing skin interior changed: \(coat), \(eye), \(state) at \(i)")
   }
   // Mechanical keycaps intentionally replaced v1.3.5 flat keys; verify the cached keyboard renders cleanly.
   let opaqueKeyboardPixels = stride(from: aboveKeyboard, to: current.count, by: 4).reduce(0) {
    $0 + (current[$1 + 3] > 200 ? 1 : 0)
   }
   precondition(opaqueKeyboardPixels > 15000,
                "Keyboard region missing pixels: \(coat), \(eye), \(state)")
   n += 1
  }
 }
}
for (name,coat) in [("shorthair",CatCoatTheme.shorthair),("orangeWhite",.orangeWhite)] {
 for state in 0..<8 {
  let c=frame(coat,.referenceHazel,state)
  precondition(pixels(c).filter{$0 != 0}.count>10000,"Empty action render")
  save(c,"\(name)-\(state).png")
 }
}
for (name,coat) in [("black",CatCoatTheme.classicBlack),("siamese",.siamese)] {save(frame(coat,coat == .siamese ? .siameseBlue : .neonChartreuse,0),name+".png")}
save(frame(.shorthair,.softAmber,0),"shorthair-amber.png")
print("PASS: \(n) legacy skin/eye/action frames match upstream v1.3.5 above the keyboard and preserve keyboard appearance; rendered 16 new skin/action frames.")

for (name,coat) in [("shorthair",CatCoatTheme.shorthair),("orangeWhite",.orangeWhite)] {
 save(frame(coat,.softAmber,8),name+"-shoulder-after.png")
 save(frame(coat,.softAmber,8,true),name+"-upstream-shoulder.png")
}

let catCoats = CatCoatTheme.allCases.filter { $0.supportsFootEasterEgg }
for coat in catCoats {
 let active = pixels(frame(coat,.softAmber,8)), idle = pixels(frame(coat,.softAmber,9))
 for y in 160..<316 {
  for x in 240..<490 {
   let i=(y*720+x)*4
   precondition(Array(active[i..<i+4]) == Array(idle[i..<i+4]),"Reaching arm changes face pixels: \(coat)")
  }
 }
}
print("PASS: reaching arms leave the face unchanged across all four skins")

for coat in catCoats {
 for pose in 1...8 {
  let active=pixels(frame(coat,.referenceHazel,8,false,pose)),idle=pixels(frame(coat,.referenceHazel,9,false,pose))
  let yaw:CGFloat=pose % 2 == 0 ? -1 : 1, tilt:CGFloat=pose % 2 == 0 ? -0.15 : 0.15
  let pitch:CGFloat=pose % 4 < 2 ? -1 : 1
  let cx=184+tilt*36+yaw*7.5,cy=126+14+pitch*4.8
  for y in Int((cy-35)*2)..<Int((cy+32)*2) {
   for x in Int((cx-52)*2)..<Int((cx+52)*2) {
    let i=(y*720+x)*4
    precondition(Array(active[i..<i+4]) == Array(idle[i..<i+4]),"Arm intrudes on turned face: \(coat), pose \(pose)")
   }
  }
 }
}
print("PASS: 32 extreme turn/tilt/squash poses preserve face pixels during mouse and typing actions")

precondition(EyeColorTheme.saved("淡金青绿（参考图）") == .referenceHazel)
for eye in EyeColorTheme.allCases {precondition(EyeColorTheme.saved(eye.rawValue) == eye)}
print("PASS: renamed hazel theme restores both old and current saved settings")

let swatch=CGContext(data:nil,width:1,height:1,bitsPerComponent:8,bytesPerRow:4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
swatch.setFillColor(NSColor(calibratedRed:216.0/255,green:170.0/255,blue:115.0/255,alpha:1).cgColor)
swatch.fill(CGRect(x:0,y:0,width:1,height:1))
let ginger=Array(UnsafeBufferPointer(start:swatch.data!.assumingMemoryBound(to:UInt8.self),count:4))
for pose in 1...8 {
 let buffer=pixels(frame(.orangeWhite,.referenceHazel,9,false,pose))
 let yaw:CGFloat=pose % 2 == 0 ? -1 : 1,tilt:CGFloat=pose % 2 == 0 ? -0.15 : 0.15
 let pitch:CGFloat=pose % 4 < 2 ? -1 : 1,roll:CGFloat=pose % 2 == 0 ? -0.18 : 0.18
 let cx=184+tilt*36+yaw*7.5,cy=126+14+pitch*4.8
 let x = -yaw*38,y:CGFloat = -8
 let px=Int((cx+x*cos(roll)-y*sin(roll))*2),py=Int((cy+x*sin(roll)+y*cos(roll))*2)
 let offset=(py*720+px)*4
 for channel in 0..<4 {precondition(abs(Int(buffer[offset+channel])-Int(ginger[channel])) <= 2,"Orange-white rear head exposed in pose \(pose)")}
}
print("PASS: orange-white rear head remains orange through left/right, pitch and roll poses")

// Turned-down cheek intersected a body spot in v1.3.3; sample its interior, not an antialiased edge.
swatch.setFillColor(NSColor(calibratedRed:242.0/255,green:238.0/255,blue:228.0/255,alpha:1).cgColor)
swatch.fill(CGRect(x:0,y:0,width:1,height:1))
let milk=Array(UnsafeBufferPointer(start:swatch.data!.assumingMemoryBound(to:UInt8.self),count:4))
let chin=pixels(frame(.orangeWhite,.referenceHazel,2))
// Track material points on the moving cheek instead of fixed screen pixels:
// changing its smooth depth legitimately moves the cheek on screen.
let chinPose=CatPhysics();chinPose.headYaw.value=1;chinPose.headPitch.value=0.65;chinPose.headTilt.value=0.13
let chinCenter=CGPoint(x:191.5,y:126+0.65*4.8)
for y in 24...26 {for x in 10...12 {
 let pt=CurrentRenderer.coatMarkPoint(CGPoint(x:x,y:y),headSurface:true,skull:false,coat:.orangeWhite,seatX:184,seatY:226,head:chinCenter,physics:chinPose,whiteSurface:true)
 let i=(Int(pt.y*2)*720+Int(pt.x*2))*4
 for ch in 0..<4 {precondition(abs(Int(chin[i+ch])-Int(milk[ch]))<=2,"Body spot visible through cheek material")}
}}
print("PASS: 9 cheek material points remain opaque white")

let neck=CoatPatterns.orangeWhite.first{$0.head && !$0.skull && $0.rgb==0xF2EEE4 && $0.points.contains{abs($0.x)>46}}!
for side:CGFloat in [-1,1] {
 let pose=CatPhysics();pose.headYaw.value=side
 var edge=neck.points.filter{$0.x*side>=29 && $0.y>=20 && $0.y<=28}
 if side>0 {edge.reverse()}
 var last:CGFloat = -CGFloat.infinity
 for pt in edge {
  let q=CurrentRenderer.coatMarkPoint(pt,headSurface:true,skull:false,coat:.orangeWhite,seatX:0,seatY:0,head:.zero,physics:pose,whiteSurface:true).x*side
  precondition(q>=last-0.001,"White neck contour folds into an orange point")
  last=q
 }
}
print("PASS: left/right white cheek rim has no contour folds")

for coat in [CatCoatTheme.shorthair,.orangeWhite] {
 let marks=CoatPatterns.marks(for:coat)
 let lastBody=marks.lastIndex(where:{!$0.head})!
 let firstPattern=marks.firstIndex(where:{$0.head && !$0.skull && $0.rgb != 0xF2EEE4})!
 precondition(firstPattern>lastBody,"Body element painted above head pattern")
 let face=marks.last!
 precondition(face.head && !face.skull && face.rgb==0xF2EEE4 && face.alpha==1 && face.width==0,"Cheek/chin must be the opaque foreground coat layer")
}
func cheekPath(_ points:[CGPoint])->CGPath {
 let p=CGMutablePath();p.addLines(between:points);p.closeSubpath();return p
}
let roundedCheek=cheekPath(CoatPatterns.shorthair.last!.points)
precondition(roundedCheek.contains(CGPoint(x:0,y:34)),"Rounded chin lost its central arc")
precondition(!roundedCheek.contains(CGPoint(x:14,y:34)),"Shorthair lower chin still has a flat wide edge")
print("PASS: all body marks behind head patterns; opaque foreground cheeks; small rounded shorthair chin")
for coat in [CatCoatTheme.shorthair,.orangeWhite] {
 let now=CoatPatterns.marks(for:coat)
 let old=BaselinePatterns.marks(for:coat)
 let body=now.filter{!$0.head},oldBody=old.filter{!$0.head}
 precondition(body.count==oldBody.count)
 for (index,pair) in zip(body,oldBody).enumerated() {
 let (a,b)=pair
 if coat == .orangeWhite && index == 0 {
  precondition(Array(a.points.prefix(25)) == Array(b.points.prefix(25)),"Rounded inner body-spot boundary changed")
  precondition(a.points.map{$0.x}.max()! > 80,"Outer orange spot does not bleed beyond silhouette")
  continue
 }
 precondition(a.points==b.points && a.rgb==b.rgb && a.width==b.width && a.alpha==b.alpha,"Original body coat artwork changed")}
 let patterns=now.filter{$0.head && !$0.skull && $0.rgb != 0xF2EEE4}
 let oldPatterns=old.filter{$0.head && !$0.skull && $0.rgb != 0xF2EEE4}
 precondition(patterns.count==oldPatterns.count)
 for (a,b) in zip(patterns,oldPatterns) {precondition(a.points==b.points && a.rgb==b.rgb && a.width==b.width && a.alpha==b.alpha,"Original head pattern changed")}
}
print("PASS: rounded body-spot inner edges, tabby stripes and forehead preserved; right outer spot covers silhouette")

let rightDown=pixels(frame(.orangeWhite,.referenceHazel,10))
for y in 313...315 {for x in 429...431 {
 let i=(y*720+x)*4
 for ch in 0..<4 {precondition(abs(Int(rightDown[i+ch])-Int(milk[ch]))<=2,"Body spot exposed in extreme right-down cheek overlap")}
}}
print("PASS: extreme right-down face covers all 9 formerly exposed body-spot pixels")

let frontBody=pixels(frame(.orangeWhite,.referenceHazel,0))
for y in 313...315 {for x in 430...432 {
 let i=(y*720+x)*4
 for ch in 0..<4 {precondition(abs(Int(frontBody[i+ch])-Int(ginger[ch]))<=2,"Extra chin coverage hides front-facing body spot")}
}}
print("PASS: front-facing body spot remains visible while extreme right-down cheek stays opaque")

RenderSettings.shared.showKeyLegends = false
let withoutLegends = pixels(frame(.orangeWhite,.referenceHazel,0))
RenderSettings.shared.showKeyLegends = true
let withLegends = pixels(frame(.orangeWhite,.referenceHazel,0))
precondition(withoutLegends != withLegends,"Keyboard legend toggle has no effect")
for y in 160..<342 { for x in 240..<490 { let i=(y*720+x)*4
 precondition(Array(withoutLegends[i..<i+4]) == Array(withLegends[i..<i+4]),"Keyboard legends change face artwork")
}}
RenderSettings.shared.showKeyLegends = false
print("PASS: keyboard legend toggle changes keys without changing face pixels")

// The nose and both mouth lobes stay visible at all nine full yaw/pitch poses.
func hasInk(_ data:[UInt8],_ at:CGPoint,_ nose:Bool)->Bool {
 let px=Int(at.x*2),py=Int(at.y*2)
 for y in (py-2)...(py+2) {for x in (px-2)...(px+2) {
  let i=(y*720+x)*4; let rgb=Array(data[i..<i+3]).map{Int($0)}
  if nose && rgb[0]>200 && rgb[0]-rgb[1]>35 && rgb[2]-rgb[1]>5 && rgb[2]<200 {return true}
  if !nose && rgb.min()! > 85 && rgb.max()! < 205 && rgb.max()!-rgb.min()! < 20 {return true}
 }}
 return false
}
for (name,coat) in [("shorthair",CatCoatTheme.shorthair),("orangeWhite",.orangeWhite)] {
 for pose in 0..<9 {
  let yaw=CGFloat(pose % 3 - 1),pitch=CGFloat(pose / 3 - 1)
  let c=frame(coat,.referenceHazel,11,false,pose),data=pixels(c)
  let center=CGPoint(x:184+yaw*7.5,y:126+pitch*4.8)
  func location(_ x:CGFloat,_ y:CGFloat)->CGPoint {
   let p=CurrentRenderer.projectHead3D(x:x,y:y,z:30,yawRad:yaw*0.5,pitchRad:pitch*0.36).pt
   return CGPoint(x:center.x+p.x,y:center.y+p.y)
  }
  precondition(hasInk(data,location(0,9.8),true),"Nose lost at pose \(pose), \(coat)")
  precondition(hasInk(data,location(-3.025,17.0875),false),"Left mouth lost at pose \(pose), \(coat)")
  precondition(hasInk(data,location(3.025,17.0875),false),"Right mouth lost at pose \(pose), \(coat)")
  save(c,"\(name)-muzzle-view-\(pose).png")
 }
}
print("PASS: noses and both mouth lobes visible in all 18 extreme yaw/pitch renders")

// MARK: - .kurocat skins (docs/skin-format.md)
let repoRoot = ProcessInfo.processInfo.environment["KUROCAT_ROOT"].map { URL(fileURLWithPath: $0) }
    ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let templates: [(String, CatCoatTheme, EyeColorTheme)] = [("black", .classicBlack, .neonChartreuse), ("siamese", .siamese, .siameseBlue),
                                                          ("shorthair", .shorthair, .softAmber), ("orangeWhite", .orangeWhite, .referenceHazel)]
for (file, coat, eye) in templates {
 let spec = try! SkinSpec.load(contentsOf: repoRoot.appendingPathComponent("skins/\(file).kurocat"))
 precondition(spec.name == SkinSpec.builtIn(coat).name, "Template name mismatch: \(file)")
 for state in [0, 2, 3, 7] {
  RenderSettings.shared.overrideSkin = nil
  let builtIn = pixels(frame(coat, eye, state))
  RenderSettings.shared.overrideSkin = spec
  let imported = pixels(frame(coat, eye, state))
  var far = 0
  for i in stride(from: 0, to: builtIn.count, by: 4) where (0..<4).contains(where: { abs(Int(builtIn[i + $0]) - Int(imported[i + $0])) > 6 }) { far += 1 }
  precondition(far < 200, "Template \(file) drifts from the built-in coat in state \(state): \(far) px")
 }
}
let demo = try! SkinSpec.load(contentsOf: repoRoot.appendingPathComponent("skins/samples/curve-regions-demo.kurocat"))
precondition(demo.regions.count >= 3 && demo.shape.bodyWidth > 1.2, "Sample skin lost its curve regions / chubby shape")
RenderSettings.shared.overrideSkin = demo
for state in [0, 1, 2, 3, 8] {
 let c = frame(.classicBlack, .softAmber, state, false, state == 8 ? 3 : 0)
 precondition(pixels(c).filter { $0 != 0 }.count > 10000, "Empty sample-skin render")
 save(c, "curve-regions-demo-\(state).png")
}
// Self-drawn Umbreon: traced front-facing seated articulated character.
func umbreonFrame(_ state: Int, gazeX: CGFloat = 0, whiteOutline: Bool = true, outlineColor: String = "#FFFFFF") -> CGContext {
 let p = CatPhysics()
 p.eyeGaze.x.value = gazeX
 switch state {
 case 1: p.headYaw.value = -1; p.headPitch.value = -0.6; p.headTilt.value = -0.12
 case 2: p.headYaw.value = 1; p.headPitch.value = 0.6; p.headTilt.value = 0.12
 case 5: p.blinkProgress = 0.5
 case 6: p.passwordFieldFocused = true
 case 7: p.scruffDrag.value = 1; p.scruffSwing.value = 0.7
 case 8: p.earFold.value = 1
 case 3:
  p.leftPaw.x.value = 132; p.leftPaw.y.value = 262; p.leftPawOnMouse = true
  p.rightPaw.x.value = 236; p.rightPaw.y.value = 258; p.rightPawTyping = true
 case 4: p.sleepiness = 1; p.lieIntensity.value = 1; p.lieIntensity.target = 1
 default: break
 }
 let ctx = CGContext(data: nil, width: 720, height: 640, bitsPerComponent: 8, bytesPerRow: 720 * 4,
                     space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
 ctx.translateBy(x: 0, y: 640); ctx.scaleBy(x: 2, y: -2)
 UmbreonRenderer.draw(in: ctx, physics: p, eyeColor: NSColor.orange.cgColor,
                      keyboardDeck: CGMutablePath(), whiteOutline: whiteOutline,
                      outlineColor: OutlineColor.nsColor(outlineColor, alpha: 1.0).cgColor,
                      drawHeldPointer: nil)
 return ctx
}
for state in 0...8 {
 save(umbreonFrame(state), "umbreon-drawn-\(state).png")
}
func umbreonRedPixels(_ context: CGContext) -> Int {
 let data = pixels(context)
 return stride(from: 0, to: data.count, by: 4).filter {
  data[$0 + 3] > 180 && data[$0] > 150 && data[$0 + 1] < 125 && data[$0 + 2] < 125
 }.count
}
func umbreonGoldPixels(_ context: CGContext) -> Int {
 let data = pixels(context)
 return stride(from: 0, to: data.count, by: 4).filter {
  data[$0 + 3] > 180 && data[$0] > 190 && data[$0 + 1] > 150 && data[$0 + 2] < 110
 }.count
}
precondition(umbreonRedPixels(umbreonFrame(0)) > 100, "Umbreon open eyes lost their red irises")
precondition(umbreonRedPixels(umbreonFrame(6)) == 0, "Umbreon privacy closure must hide the irises")
precondition(umbreonGoldPixels(umbreonFrame(0)) > 1000, "Umbreon lost its gold rings")
// Sample each pupil below its highlight. The vacated side must turn red
// again as gaze moves, without a second pupil baked into the iris.
do {
 let pose = UmbreonRenderer.Pose(CatPhysics())
 for gaze: CGFloat in [-1, 0, 1] {
  let data = pixels(umbreonFrame(0, gazeX: gaze))
  for cx: CGFloat in [84.35, 114.35] {
   let center = CGPoint(x: cx, y: 87.5).applying(pose.headWorld)
   let row = Int(center.y * 2)
   let x = Int(center.x * 2)
   let dark = (-10...10).filter { data[(row * 720 + x + $0) * 4] < 90 }
   precondition((7...10).contains(dark.count), "Umbreon pupil doubled or clipped")
   let offset = CGFloat(dark.reduce(0, +)) / CGFloat(dark.count)
   let expected = 2 * KuroRig.umbreonScale * KuroRig.umbreonPupilTravelX * gaze
   precondition(abs(offset - expected) < 1, "Umbreon pupil does not track gaze")
  }
 }
 print("PASS: Umbreon has one moving pupil per eye at left, center and right gaze")
}
func umbreonTintPixels(_ context: CGContext, _ test: (Int, Int, Int) -> Bool) -> Int {
 let data = pixels(context)
 return stride(from: 0, to: data.count, by: 4).filter {
  let a = Int(data[$0 + 3])
  guard a > 180 else { return false }
  return test(Int(data[$0]) * 255 / a, Int(data[$0 + 1]) * 255 / a, Int(data[$0 + 2]) * 255 / a)
 }.count
}
do {
 let plain = umbreonFrame(0, whiteOutline: false)
 let rimmed = umbreonFrame(0)
 let white: (Int, Int, Int) -> Bool = { $0 > 240 && $1 > 240 && $2 > 240 }
 let amber: (Int, Int, Int) -> Bool = { $0 > 200 && $1 > 130 && $1 < 195 && $2 < 90 }
 let whiteOff = umbreonTintPixels(plain, white), whiteOn = umbreonTintPixels(rimmed, white)
 precondition(whiteOn > whiteOff + 800, "Umbreon sticker white outline missing: \(whiteOn) vs \(whiteOff)")
 let amberOff = umbreonTintPixels(plain, amber), amberOn = umbreonTintPixels(umbreonFrame(0, outlineColor: "#E6A23C"), amber)
 precondition(amberOn > amberOff + 800, "Umbreon configurable outlineColor not applied: \(amberOn) vs \(amberOff)")
 print("PASS: Umbreon sticker outline adds \(whiteOn - whiteOff) white rim pixels and honors custom outlineColor (+\(amberOn - amberOff) amber pixels)")
}
if let poseFile = ProcessInfo.processInfo.environment["KUROCAT_UMBREON_POSES"] {
 let rows = try! String(contentsOfFile: poseFile, encoding: .utf8).split(separator: "\n")
 for row in rows {
  let values = row.split(separator: " ").map { CGFloat(Double($0)!) }
  let p = CatPhysics()
  p.scruffDrag.value = values[0]; p.scruffSwing.value = values[1]
  p.lieIntensity.value = values[2]; p.sleepiness = values[2]
  p.headYaw.value = values[1] * 0.5; p.headPitch.value = values[2] * 0.3; p.headTilt.value = 0.25
  p.earFold.value = 0.4
  if values[3] == 1 {
   p.leftPaw.x.value = 132; p.leftPaw.y.value = 262
   p.rightPaw.x.value = 236; p.rightPaw.y.value = 258
  } else if values[3] == 2 {
   p.leftPaw.x.value = 66; p.leftPaw.y.value = 251
   p.rightPaw.x.value = 257; p.rightPaw.y.value = 265
  }
  let pose = UmbreonRenderer.Pose(p)
  let world = pose.world, headT = pose.headWorld, tailT = pose.tailWorld
  let leftEarT = pose.leftEar.concatenating(headT)
  let pointer = pose.pointerTransform(CGPoint(x: 72, y: 250))
  let keyboard = pose.keyboardTransform(CGPoint(x: 216, y: 260))
  let leftArm = pose.arm(-1), rightArm = pose.arm(1)
  var actual: [CGFloat] = []
  for m in [pose.body, pose.torso, pose.head, pose.tail, pose.leftEar, pose.rightEar, pointer, keyboard,
            leftArm.lower, rightArm.lower] {
   actual += [m.a, m.b, m.c, m.d, m.tx, m.ty]
  }
  for arm in [leftArm, rightArm] {
   actual += [arm.root.x, arm.root.y, arm.axis.x, arm.axis.y, arm.lateral.x, arm.lateral.y,
              arm.shoulderZone, arm.shoulderBlend, arm.restLen, arm.shaftLen, arm.angle, arm.shaftScale]
   let shoulder = arm.map(arm.root)
   actual += [arm.bend, shoulder.x, shoulder.y]
  }
  actual += [pose.left.x, pose.left.y, pose.right.x, pose.right.y]
  precondition(actual.count == values.count - 4, "Unexpected Umbreon pose row width")
  for (index, value) in actual.enumerated() {
   precondition(abs(value - values[index + 4]) < 0.002, "Swift/C++ Umbreon transform mismatch in row \(row) index \(index): \(value) vs \(values[index + 4])")
  }
  precondition(UmbreonRenderer.hitTest(point: CGPoint(x: 100, y: 80).applying(headT), physics: p) == .head)
  precondition(UmbreonRenderer.hitTest(point: CGPoint(x: 50, y: 25).applying(leftEarT), physics: p) == .head)
  precondition(UmbreonRenderer.hitTest(point: CGPoint(x: 100, y: 165).applying(world), physics: p) == .body)
  precondition(UmbreonRenderer.hitTest(point: CGPoint(x: 150, y: 135).applying(tailT), physics: p) == .body)
  precondition(UmbreonRenderer.hitTest(point: CGPoint(x: 250, y: 10).applying(world), physics: p) == nil)
  if values[0] == 1 {
   let grip = CGPoint(x: KuroRig.umbreonArtGripX, y: KuroRig.umbreonArtGripY).applying(pose.body)
   precondition(hypot(grip.x - UmbreonRenderer.scruffGrip.x, grip.y - UmbreonRenderer.scruffGrip.y) < 0.002)
  }
 }
 print("PASS: \(rows.count) Swift/C++ traced seated Umbreon part, split-limb, pickup and device transforms match; head/ear/tail hits follow the artwork")
}
print("PASS: Umbreon renders seated open, partial-blink, closed, sleep, ear-fold and pickup previews")

// Self-drawn Dimo (洛克王国 迪莫): traced front-facing seated articulated character.
precondition(CatCoatTheme.saved("喵喵") == .miao && CatCoatTheme.saved("迪莫") == .miao)
precondition(SkinSpec.builtIn(.miao).id == "builtin:miao" && SkinSpec.builtIn(.miao).name == "迪莫")
func miaoPhysics(_ state: Int, gazeX: CGFloat = 0) -> CatPhysics {
 let p = CatPhysics()
 p.eyeGaze.x.value = gazeX
 switch state {
 case 12, 13, 14, 15:
  p.headYaw.value = state.isMultiple(of: 2) ? -1 : 1
  p.headTilt.value = p.headYaw.value * 0.25
  p.headPitch.value = state < 14 ? -1 : 1
 case 1: p.headYaw.value = -1; p.headPitch.value = -0.6; p.headTilt.value = -0.12
 case 2: p.headYaw.value = 1; p.headPitch.value = 0.6; p.headTilt.value = 0.12
 case 5: p.blinkProgress = 0.5
 case 6: p.passwordFieldFocused = true
 case 7: p.scruffDrag.value = 1; p.scruffSwing.value = 0.7
 case 11: p.earFold.value = 0.5
 case 8: p.earFold.value = 1
 case 9, 10:
  let world = MiaoRenderer.Pose(p).world
  let t: CGFloat = state == 9 ? 0.5 : 1
  let left = MiaoRenderer.Pose.pawRest(-1).applying(world)
  let right = MiaoRenderer.Pose.pawRest(1).applying(world)
  p.leftPaw.x.value = left.x + (66 - left.x) * t
  p.leftPaw.y.value = left.y + (251 - left.y) * t
  p.rightPaw.x.value = right.x + (257 - right.x) * t
  p.rightPaw.y.value = right.y + (265 - right.y) * t
 case 3:
  p.leftPaw.x.value = 132; p.leftPaw.y.value = 262; p.leftPawOnMouse = true
  p.rightPaw.x.value = 236; p.rightPaw.y.value = 258; p.rightPawTyping = true
 case 4: p.sleepiness = 1; p.lieIntensity.value = 1; p.lieIntensity.target = 1
 default: break
 }
 return p
}
func miaoFrame(_ state: Int, gazeX: CGFloat = 0, whiteOutline: Bool = true, outlineColor: String = "#FFFFFF") -> CGContext {
 let p = miaoPhysics(state, gazeX: gazeX)
 let ctx = CGContext(data: nil, width: 720, height: 640, bitsPerComponent: 8, bytesPerRow: 720 * 4,
                     space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
 ctx.translateBy(x: 0, y: 640); ctx.scaleBy(x: 2, y: -2)
 MiaoRenderer.draw(in: ctx, physics: p, eyeColor: NSColor.orange.cgColor,
                   keyboardDeck: CGMutablePath(), whiteOutline: whiteOutline,
                   outlineColor: OutlineColor.nsColor(outlineColor, alpha: 1.0).cgColor,
                   drawHeldPointer: nil)
 return ctx
}
for state in 0...8 {
 save(miaoFrame(state), "miao-drawn-\(state).png")
}
// Sample across the wrist cut, including positions where the white sticker
// used to peek through between the deforming shaft and the rigid paw.
for state in [0, 3, 7, 9, 10] {
 let data = pixels(miaoFrame(state))
 let pose = MiaoRenderer.Pose(miaoPhysics(state))
 for side: CGFloat in [-1, 1] {
  let wrist = MiaoRenderer.Pose.wristRest(side)
  let transform = pose.arm(side).lower.concatenating(pose.world)
  for x in -5...5 {
   for dy: CGFloat in [-0.5, 0, 0.5] {
    let q = CGPoint(x: wrist.x + CGFloat(x), y: wrist.y + dy).applying(transform)
    let i = (Int(q.y * 2) * 720 + Int(q.x * 2)) * 4
    precondition(abs(Int(data[i])-88) < 8 && abs(Int(data[i+1])-150) < 8 && data[i+3] == 255,
                 "Miao wrist seam in pose \(state) on side \(side)")
   }
  }
 }
}
// A sticker rim can hide a missing torso. Check the actual opaque body
// between the haunches without an outline at half and full extension.
for state in [3, 9, 10] {
 let frame = miaoFrame(state, whiteOutline: false)
 if state > 8 { save(frame, "miao-drawn-\(state).png") }
 let data = pixels(frame)
 let world = MiaoRenderer.Pose(CatPhysics()).world
 for y in 164...192 {
  for x in 74...126 {
   let pt = CGPoint(x: x, y: y).applying(world)
   let i = (Int(pt.y * 2) * 720 + Int(pt.x * 2)) * 4
   precondition(data[i + 3] > 245, "Miao torso gap in pose \(state) at \(x),\(y)")
  }
 }
}
// Check both moving ear roots in native pixels without the sticker rim.
for state in [0, 11, 8] {
 let frame = miaoFrame(state, whiteOutline: false)
 let data = pixels(frame)
 let head = MiaoRenderer.Pose(CatPhysics()).headWorld
 for x in [60, 66, 72, 78, 122, 128, 134, 140] {
  for y in 39...57 {
   let point = CGPoint(x: x, y: y).applying(head)
   let i = (Int(point.y * 2) * 720 + Int(point.x * 2)) * 4
   precondition(data[i + 3] > 245, "Miao ear gap at \(x),\(y) in pose \(state)")
  }
 }
}
// The fur between jaw and chest must stay opaque and neutral even at
// maximum yaw/pitch. A blue neck or the sticker rim cannot pass this check.
for state in 12...15 {
 let frame = miaoFrame(state, whiteOutline: false)
 save(frame, "miao-drawn-\(state).png")
 let data = pixels(frame)
 let world = MiaoRenderer.Pose(CatPhysics()).world
 for x in 79...121 {
  for y in 118...129 {
   let point = CGPoint(x: x, y: y).applying(world)
   let i = (Int(point.y * 2) * 720 + Int(point.x * 2)) * 4
   // At full downward pitch the dark mouth outline reaches y=120.
   let aboveNeck = state >= 14 && y <= 120
   precondition(data[i+3] > 245 && (aboveNeck || Int(data[i+2]) - Int(data[i]) < 38),
                "Miao exposed neck at \(x),\(y) in pose \(state)")
  }
 }
}
func miaoYellowPixels(_ context: CGContext) -> Int {
 let data = pixels(context)
 return stride(from: 0, to: data.count, by: 4).filter {
  data[$0 + 3] > 180 && data[$0] > 190 && data[$0 + 1] > 140 && data[$0 + 2] < 110
 }.count
}
precondition(miaoYellowPixels(miaoFrame(0)) > 800, "Miao lost its yellow ear tips and forehead mark")
// Iris pixels inside the eye boxes must vanish when the eyes close.
do {
 let openPose = MiaoRenderer.Pose(CatPhysics())
 let closedPhysics = CatPhysics(); closedPhysics.passwordFieldFocused = true
 let closedPose = MiaoRenderer.Pose(closedPhysics)
 func irisCount(_ context: CGContext, _ pose: MiaoRenderer.Pose) -> Int {
  let data = pixels(context)
  var count = 0
  for eyeX: CGFloat in [KuroRig.miaoLeftEyeX, KuroRig.miaoRightEyeX] {
   let center = CGPoint(x: eyeX, y: KuroRig.miaoEyeY).applying(pose.headWorld)
   let cx = Int(center.x * 2), cy = Int(center.y * 2), radius = Int(9 * KuroRig.miaoScale * 2)
   for dy in -radius...radius {
    for dx in -radius...radius {
     let i = ((cy + dy) * 720 + cx + dx) * 4
     let r = Int(data[i]) * 255 / max(1, Int(data[i + 3]))
     let g = Int(data[i + 1]) * 255 / max(1, Int(data[i + 3]))
     let b = Int(data[i + 2]) * 255 / max(1, Int(data[i + 3]))
     if r > 70 && r < 150 && g > 35 && g < 100 && b > 40 && b < 105 && r > g + 12 { count += 1 }
    }
   }
  }
  return count
 }
 precondition(irisCount(miaoFrame(0), openPose) > 100, "Miao open eyes lost their irises")
 precondition(irisCount(miaoFrame(6), closedPose) == 0, "Miao privacy closure must hide the irises")
 print("PASS: Miao open eyes show brown irises and privacy closure hides them")
}
// A static eye outline can survive even when the iris count is zero.
// Once the opening narrows, both old lower rims must be plain facial fur.
do {
 let head = MiaoRenderer.Pose(CatPhysics()).headWorld
 for state in [5, 6] {
  let data = pixels(miaoFrame(state))
  for x in [74...80, 120...126] {
   for u in x {
    for v in 98...101 {
     let q = CGPoint(x: u, y: v).applying(head)
     let i = (Int(q.y * 2) * 720 + Int(q.x * 2)) * 4
     precondition(data[i] > 190 && data[i+1] > 190 && data[i+2] > 180 && data[i+3] == 255,
                  "Miao retained an open-eye rim at \(u),\(v) in pose \(state)")
    }
   }
  }
 }
 print("PASS: Miao half and full blinks leave no fixed lower eye outline")
}
// The eye highlight follows the shared gaze input without leaving the eye.
do {
 let pose = MiaoRenderer.Pose(CatPhysics())
 var centers: [CGFloat] = []
 for gaze: CGFloat in [-1, 0, 1] {
  let data = pixels(miaoFrame(0, gazeX: gaze))
  let center = CGPoint(x: KuroRig.miaoLeftEyeX, y: KuroRig.miaoEyeY).applying(pose.headWorld)
  let cx = Int(center.x * 2), cy = Int(center.y * 2), radius = Int(10 * KuroRig.miaoScale * 2)
  var sumX = 0, count = 0
  for dy in -radius...radius {
   for dx in -radius...radius {
    let i = ((cy + dy) * 720 + cx + dx) * 4
    if data[i + 3] > 200 && data[i] > 245 && data[i + 1] > 245 && data[i + 2] > 245 { sumX += dx; count += 1 }
   }
  }
  precondition(count > 10, "Miao eye highlight missing")
  centers.append(CGFloat(sumX) / CGFloat(count))
 }
 let expected = 2 * KuroRig.miaoScale * KuroRig.miaoPupilTravelX * KuroRig.miaoGlintTravelGain
 precondition(abs((centers[2] - centers[0]) - 2 * expected) < 1.5, "Miao eye highlight does not track gaze: \(centers)")
 print("PASS: Miao eye highlights track left, center and right gaze")
}
func miaoTintPixels(_ context: CGContext, _ test: (Int, Int, Int) -> Bool) -> Int {
 let data = pixels(context)
 return stride(from: 0, to: data.count, by: 4).filter {
  let a = Int(data[$0 + 3])
  guard a > 180 else { return false }
  return test(Int(data[$0]) * 255 / a, Int(data[$0 + 1]) * 255 / a, Int(data[$0 + 2]) * 255 / a)
 }.count
}
do {
 let plain = miaoFrame(0, whiteOutline: false)
 let rimmed = miaoFrame(0)
 let white: (Int, Int, Int) -> Bool = { $0 > 240 && $1 > 240 && $2 > 240 }
 let amber: (Int, Int, Int) -> Bool = { $0 > 200 && $1 > 130 && $1 < 195 && $2 < 90 }
 let whiteOff = miaoTintPixels(plain, white), whiteOn = miaoTintPixels(rimmed, white)
 precondition(whiteOn > whiteOff + 800, "Miao sticker white outline missing: \(whiteOn) vs \(whiteOff)")
 let amberOff = miaoTintPixels(plain, amber), amberOn = miaoTintPixels(miaoFrame(0, outlineColor: "#E6A23C"), amber)
 precondition(amberOn > amberOff + 800, "Miao configurable outlineColor not applied: \(amberOn) vs \(amberOff)")
 print("PASS: Miao sticker outline adds \(whiteOn - whiteOff) white rim pixels and honors custom outlineColor (+\(amberOn - amberOff) amber pixels)")
}
if let poseFile = ProcessInfo.processInfo.environment["KUROCAT_MIAO_POSES"] {
 let rows = try! String(contentsOfFile: poseFile, encoding: .utf8).split(separator: "\n")
 for row in rows {
  let values = row.split(separator: " ").map { CGFloat(Double($0)!) }
  let p = CatPhysics()
  p.scruffDrag.value = values[0]; p.scruffSwing.value = values[1]
  p.lieIntensity.value = values[2]; p.sleepiness = values[2]
  p.headYaw.value = values[1] * 0.5; p.headPitch.value = values[2] * 0.3; p.headTilt.value = 0.25
  p.earFold.value = 0.4
  if values[3] == 1 {
   p.leftPaw.x.value = 132; p.leftPaw.y.value = 262
   p.rightPaw.x.value = 236; p.rightPaw.y.value = 258
  } else if values[3] == 2 {
   p.leftPaw.x.value = 66; p.leftPaw.y.value = 251
   p.rightPaw.x.value = 257; p.rightPaw.y.value = 265
  }
  let pose = MiaoRenderer.Pose(p)
  let world = pose.world, headT = pose.headWorld, tailT = pose.tailWorld
  let leftEarT = pose.leftEar.concatenating(headT)
  let pointer = pose.pointerTransform(CGPoint(x: 72, y: 250))
  let keyboard = pose.keyboardTransform(CGPoint(x: 216, y: 260))
  let leftArm = pose.arm(-1), rightArm = pose.arm(1)
  var actual: [CGFloat] = []
  for m in [pose.body, pose.torso, pose.head, pose.tail, pose.leftEar, pose.rightEar, pointer, keyboard,
            leftArm.lower, rightArm.lower] {
   actual += [m.a, m.b, m.c, m.d, m.tx, m.ty]
  }
  for arm in [leftArm, rightArm] {
   actual += [arm.root.x, arm.root.y, arm.axis.x, arm.axis.y, arm.lateral.x, arm.lateral.y,
              arm.shoulderZone, arm.shoulderBlend, arm.restLen, arm.shaftLen, arm.angle, arm.shaftScale]
   let shoulder = arm.map(arm.root)
   actual += [arm.bend, shoulder.x, shoulder.y]
  }
  actual += [pose.left.x, pose.left.y, pose.right.x, pose.right.y]
  precondition(actual.count == values.count - 4, "Unexpected Miao pose row width")
  for (index, value) in actual.enumerated() {
   precondition(abs(value - values[index + 4]) < 0.002, "Swift/C++ Miao transform mismatch in row \(row) index \(index): \(value) vs \(values[index + 4])")
  }
  precondition(MiaoRenderer.hitTest(point: CGPoint(x: 100, y: 80).applying(headT), physics: p) == .head)
  precondition(MiaoRenderer.hitTest(point: CGPoint(x: 50, y: 25).applying(leftEarT), physics: p) == .head)
  precondition(MiaoRenderer.hitTest(point: CGPoint(x: 100, y: 170).applying(world), physics: p) == .body)
  precondition(MiaoRenderer.hitTest(point: CGPoint(x: 30, y: 100).applying(tailT), physics: p) == .body)
  precondition(MiaoRenderer.hitTest(point: CGPoint(x: 250, y: 10).applying(world), physics: p) == nil)
  if values[0] == 1 {
   let grip = CGPoint(x: KuroRig.miaoArtGripX, y: KuroRig.miaoArtGripY).applying(pose.body)
   precondition(hypot(grip.x - MiaoRenderer.scruffGrip.x, grip.y - MiaoRenderer.scruffGrip.y) < 0.002)
  }
 }
 print("PASS: \(rows.count) Swift/C++ traced seated Miao part, split-limb, pickup and device transforms match; head/ear/tail hits follow the artwork")
}
print("PASS: Miao renders seated open, partial-blink, closed, sleep, ear-fold and pickup previews")

// Family-of-Three Maushold: three complete independently drawn mice in a front-facing row.
precondition(CatCoatTheme.saved("一家鼠") == .maushold)
precondition(SkinSpec.builtIn(.maushold).id == "builtin:maushold" && SkinSpec.builtIn(.maushold).name == "一家鼠")
func mausholdPhysics(_ state: Int) -> CatPhysics {
 let p = CatPhysics()
 switch state {
 case 1: p.headYaw.value = -1; p.headTilt.value = -0.25; p.headPitch.value = -0.6
 case 2: p.headYaw.value = 1; p.headTilt.value = 0.25; p.headPitch.value = 0.6
 case 3: p.blinkProgress = 0.5
 case 4: p.passwordFieldFocused = true
 case 5: p.sleepiness = 1; p.lieIntensity.value = 1; p.lieIntensity.target = 1
 case 6: p.scruffDrag.value = 1; p.scruffSwing.value = 0.7
 case 16: p.scruffDrag.value = 0.5
 case 17:
  p.leftPawOnMouse = true
  p.leftPawReach.value = 1
  p.mousePressLeft.value = 1
 case 13, 14, 15:
  p.leftPawOnMouse = true
  p.leftPawReach.value = state == 13 ? 0.5 : 1
  p.mouseOffset.x.value = state == 14 ? -5.5 : 5.5
  p.mouseOffset.y.value = state == 14 ? -4.5 : 4.5
 case 9: p.time = 1.12 // held-hands sway to one side
 case 10: p.time = 3.25 // held-hands sway to the other side
 case 7, 8, 11, 12, 18, 19:
  let t: CGFloat = state == 7 ? 0.5 : 1
  let keys: [PhysicalKey]
  switch state {
  case 19: keys = [.escape, .backspace, .rightCommand, .space]
  case 18: keys = [.escape, .backspace]
  case 11: keys = [.h, .j]
  case 12: keys = [.h, .j, .a, .enter]
  default: keys = [.a, .enter]
  }
  p.stepMausholdKeys(keys, now: 1, dt: 1/60, tapHoldWindow: 0.14)
  for key in keys {
   let zone = CatPhysics.mausholdHand(KeyboardLayout.canvasPoint(for: key).x)
   precondition(p.mausholdKeys[zone].point == KeyboardLayout.canvasPoint(for: key))
   precondition(p.mausholdKeys[zone].reach.target == 1)
   p.mausholdKeys[zone].reach.value = t
   p.keyGlow[key] = 1
  }
  if state == 11 {
   precondition(p.mausholdKeys.map { $0.reach.target } == [0,0,1,1])
  }
  p.leftPawOnMouse = true
  p.leftPawReach.value = t
 default: break
 }
 return p
}
do {
 let p = CatPhysics()
 for key in PhysicalKey.allCases {
  let point = KeyboardLayout.canvasPoint(for: key)
  let zone = CatPhysics.mausholdHand(point.x), adult = zone % 2 + 1
  p.mausholdKeys[zone].point = point
  p.mausholdKeys[zone].reach.value = 1
  let pose = MausholdRenderer.Pose(p)
  let hit = pose.paws[zone+1].applying(pose.mouseTransform(adult))
  precondition(hypot(hit.x-point.x, hit.y-point.y) < 0.01, "Missed key \(key) at \(point), hit \(hit)")
  precondition(pose.lean[3-adult] == .zero)
  p.mausholdKeys[zone].reach.value = 0
 }
 p.stepMausholdKeys([.enter, .quote], now: 1, dt: 1/60, tapHoldWindow: 0.14)
 precondition(p.mausholdKeys[0].target == KeyboardLayout.canvasPoint(for: .enter))
 precondition(p.mausholdKeys[2].target == KeyboardLayout.canvasPoint(for: .quote))
 print("PASS: Maushold reaches each keyboard target without moving the other adult")
}
func mausholdFrame(_ state: Int, desk: Bool = false, whiteOutline: Bool = true, outlineColor: String = "#FFFFFF") -> CGContext {
 let p = mausholdPhysics(state)
 let ctx = CGContext(data: nil, width: 720, height: 640, bitsPerComponent: 8, bytesPerRow: 720 * 4,
                     space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
 ctx.translateBy(x: 0, y: 640); ctx.scaleBy(x: 2, y: -2)
 if desk {
  let settings = RenderSettings.shared
  let previous = (settings.coatTheme, settings.overrideSkin, settings.showKeyLegends)
  settings.coatTheme = .maushold
  settings.overrideSkin = nil
  settings.showKeyLegends = true
  CurrentRenderer.draw(in: ctx, physics: p, showPermissionPill: false)
  (settings.coatTheme, settings.overrideSkin, settings.showKeyLegends) = previous
  return ctx
 }
 MausholdRenderer.draw(in: ctx, physics: p, eyeColor: NSColor.orange.cgColor,
                   keyboardDeck: CGMutablePath(), whiteOutline: whiteOutline,
                   outlineColor: OutlineColor.nsColor(outlineColor, alpha: 1.0).cgColor,
                   drawHeldPointer: nil)
 return ctx
}
for state in 0...10 { save(mausholdFrame(state), "maushold-drawn-\(state).png") }
for state in [0, 6, 7, 8, 11, 12, 13, 14, 15, 16, 17, 18, 19] { save(mausholdFrame(state, desk: true), "maushold-desk-\(state).png") }
do {
 let settings = CatSettings.shared
 let old = (settings.coatTheme, settings.customSkin)
 defer { (settings.coatTheme, settings.customSkin) = old }
 settings.customSkin = ""
 settings.coatTheme = .maushold
 let oldDrag = settings.enableDragAnimation
 defer { settings.enableDragAnimation = oldDrag }
 settings.enableDragAnimation = true
 let drag = CatPhysics()
 drag.setDragging(true, dragDx: 24, dragDy: -12)
 drag.step(dt: 1/60, windowFrameInScreen: testFrame, scripted: typing)
 precondition(!drag.isScruffDragging && drag.scruffDrag.value == 0 && drag.scruffSwing.value == 0)
 drag.setDragging(false)
 settings.coatTheme = .miao
 precondition(settings.shouldAnimateDrag)
 settings.coatTheme = .maushold
 // Compare at identical animation times so idle sway cannot mask a shared slide.
 for keys: [PhysicalKey] in [[], [.a], [.enter]] {
  let still = CatPhysics(), moving = CatPhysics()
  var frame = typing
  frame.activeKeys = Set(keys)
  frame.orderedKeys = keys
  if keys.isEmpty { frame.lastKeyActivityTime = 90 }
  for tick in 0..<36 {
   frame.now += 1/60
   still.step(dt: 1/60, windowFrameInScreen: testFrame, scripted: frame)
   var slide = frame
   slide.lastMouseMoveTime = frame.now
   slide.mouseVelocity = CGVector(dx: tick < 18 ? -900 : 900, dy: 120)
   moving.step(dt: 1/60, windowFrameInScreen: testFrame, scripted: slide)
   let a = MausholdRenderer.Pose(still), b = MausholdRenderer.Pose(moving)
   precondition(moving.bodyShiftX.value == 0 && moving.bodyTilt.value == 0)
   for i in 1...2 { precondition(a.mouseTransform(i) == b.mouseTransform(i)) }
  }
  precondition(moving.leftPawOnMouse && moving.leftPawReach.value > 0.9)
  let lean = MausholdRenderer.Pose(moving).lean
  precondition((lean[1].y > 0) == keys.contains(.enter) && (lean[2].y > 0) == keys.contains(.a))
 }
 print("PASS: Maushold mouse motion leaves both adult mounts unchanged, including while typing")
 let p = CatPhysics()
 var input = typing
 input.activeKeys = []; input.orderedKeys = []; input.lastKeyActivityTime = 90
 func track(_ x: CGFloat, _ y: CGFloat, _ frames: Int = 32) -> [CGPoint] {
  input.mouseScreenPos = CGPoint(x: x, y: testFrame.height - y)
  for _ in 0..<frames {
   input.now += 1/60
   p.step(dt: 1/60, windowFrameInScreen: testFrame, scripted: input)
  }
  let pose = MausholdRenderer.Pose(p)
  return (0..<3).map { i in
   let c = MausholdRenderer.Pose.headCenters[i], e = c.applying(pose.eyeTransform(i))
   return CGPoint(x: e.x - c.x, y: e.y - c.y)
  }
 }
 for (name,x,y) in [("left",-600,180),("right",900,180),("up",180,-600),("down",180,900),("near",195,170)] {
  let d = track(CGFloat(x), CGFloat(y))
  if name == "near" { precondition(d[0].x > 0 && d[1].x > 0 && d[2].x < 0) }
  else {
   for (i, delta) in d.enumerated() {
    let projection = delta.x * CGFloat(x-180) + delta.y * CGFloat(y-180)
    precondition(projection > 900)
    if i == 0 {
     let pose = MausholdRenderer.Pose(p)
     let outline = pose.silhouette(0)
     for eye in [MausholdArt.eye0Silhouette, MausholdArt.eye1Silhouette] {
      let bounds = eye.boundingBoxOfPath.applying(pose.eyeTransform(0))
      for x in [bounds.minX, bounds.maxX] {
       precondition(outline.contains(CGPoint(x: x, y: bounds.midY)))
      }
     }
    }
   }
  }
  p.blinkProgress = 0
  let ctx = mausholdFrame(0)
  ctx.clear(testFrame)
  MausholdRenderer.draw(in: ctx, physics: p, eyeColor: NSColor.orange.cgColor,
      keyboardDeck: CGMutablePath(), whiteOutline: true, outlineColor: NSColor.white.cgColor, drawHeldPointer: nil)
  save(ctx, "maushold-look-\(name).png")
 }
 p.triggerKeyDown(.a, at: input.now)
 input.activeKeys = [.a]; input.orderedKeys = [.a]; input.lastKeyActivityTime = input.now
 let key = track(900,-600)
 input.lastMouseMoveTime = input.now
 let mixed = track(900,-600)
 input.activeKeys = []; input.orderedKeys = []
 let cursor = track(900,-600,55)
 for i in 0..<3 {
  precondition(key[i].y > 0 && key[i].y > mixed[i].y && mixed[i].y > cursor[i].y && cursor[i].y < 0)
 }
 print("PASS: independent Maushold gaze, keyboard, mixed input and pointer recovery")
}
func mausholdTintPixels(_ context: CGContext, _ test: (Int, Int, Int) -> Bool) -> Int {
 let data = pixels(context)
 return stride(from: 0, to: data.count, by: 4).filter {
  let a = Int(data[$0 + 3]); guard a > 180 else { return false }
  return test(Int(data[$0]) * 255 / a, Int(data[$0 + 1]) * 255 / a, Int(data[$0 + 2]) * 255 / a)
 }.count
}
do {
 let plain = mausholdFrame(0, whiteOutline: false)
 let rimmed = mausholdFrame(0)
 let white: (Int, Int, Int) -> Bool = { $0 > 240 && $1 > 240 && $2 > 240 }
 let amber: (Int, Int, Int) -> Bool = { $0 > 200 && $1 > 130 && $1 < 195 && $2 < 90 }
 let whiteOff = mausholdTintPixels(plain, white), whiteOn = mausholdTintPixels(rimmed, white)
 precondition(whiteOn > whiteOff + 500, "Maushold sticker white outline missing: \(whiteOn) vs \(whiteOff)")
 let amberOff = mausholdTintPixels(plain, amber), amberOn = mausholdTintPixels(mausholdFrame(0, outlineColor: "#E6A23C"), amber)
 precondition(amberOn > amberOff + 500, "Maushold configurable outlineColor not applied: \(amberOn) vs \(amberOff)")
 print("PASS: Maushold sticker outline adds \(whiteOn - whiteOff) white rim pixels and honors custom outlineColor (+\(amberOn - amberOff) amber pixels)")
}
if let poseFile = ProcessInfo.processInfo.environment["KUROCAT_MAUSHOLD_POSES"] {
 let rows = try! String(contentsOfFile: poseFile, encoding: .utf8).split(separator: "\n")
 for row in rows {
  let values = row.split(separator: " ").map { CGFloat(Double($0)!) }
  let p = CatPhysics()
  p.scruffDrag.value = values[0]; p.scruffSwing.value = values[1]
  p.scruffSwingY.value = values[1] * 0.3
  p.lieIntensity.value = values[2]; p.sleepiness = values[2]
  p.headYaw.value = values[1] * 0.5; p.headPitch.value = values[2] * 0.3; p.headTilt.value = 0.25
  if values[3] > 0 {
   let reach: CGFloat = values[3] == 1 ? 0.5 : 1
   p.mouseOffset.x.value = values[3] == 1 ? 0 : 12
   p.mouseOffset.y.value = values[3] == 1 ? 0 : 8
   p.leftPawOnMouse = true
   p.leftPawReach.value = reach
   for (i, point) in [CGPoint(x: 110,y: 280), CGPoint(x: 282,y: 288), CGPoint(x: 188,y: 263), CGPoint(x: 199,y: 263)].enumerated() {
    p.mausholdKeys[i].point = point
    p.mausholdKeys[i].reach.value = reach
   }
  }
  p.eyeGaze.x.value = values[1] * 0.88
  p.eyeGaze.y.value = values[2] - 0.5
  p.mausholdLookDelta[0].x.value = 0.2
  p.mausholdLookDelta[0].y.value = -0.1
  let pose = MausholdRenderer.Pose(p)
  let pointer = pose.pointerTransform(CGPoint(x: 72, y: 250))
  let keyboard = pose.keyboardTransform(CGPoint(x: 216, y: 260))
  var actual: [CGFloat] = []
  for m in [pose.body, pose.torso, pose.head, pointer, keyboard, pose.eyeTransform(0), pose.eyeTransform(1), pose.eyeTransform(2), pose.skullTransform(0), pose.skullTransform(1), pose.skullTransform(2), pose.mouseTransform(0), pose.mouseTransform(1), pose.mouseTransform(2), pose.arm(0, primary: false).paw] {
   actual += [m.a, m.b, m.c, m.d, m.tx, m.ty]
  }
  for paw in pose.paws { actual += [paw.x, paw.y] }
  precondition(actual.count == values.count - 4, "Unexpected Maushold pose row width")
  for (index, value) in actual.enumerated() {
   precondition(abs(value - values[index + 4]) < 0.002, "Swift/C++ Maushold transform mismatch in row \(index): \(value) vs \(values[index + 4])")
  }
  for i in MausholdRenderer.Pose.headCenters.indices {
   let centre = MausholdRenderer.Pose.headCenters[i].applying(pose.mouseTransform(i))
   precondition(MausholdRenderer.hitTest(point: centre, physics: p) != nil)
  }
  if values[0] == 1 {
   let grip = CGPoint(x: KuroRig.mausholdArtGripX, y: KuroRig.mausholdArtGripY).applying(pose.body)
   precondition(hypot(grip.x - MausholdRenderer.scruffGrip.x, grip.y - MausholdRenderer.scruffGrip.y) < 0.002)
  }
 }
 print("PASS: \(rows.count) Swift/C++ Maushold transforms match; seated/turn/blink/sleep/pickup/reach verified")
}
print("PASS: Maushold renders seated, turned, blinked, sleeping, picked-up and reaching previews")
func rejects(_ json: String, _ fragment: String) {
 do { _ = try SkinSpec.parse(Data(json.utf8)); preconditionFailure("Accepted invalid skin: \(json)") }
 catch { precondition(error.localizedDescription.contains(fragment), "Unexpected error for \(json): \(error.localizedDescription)") }
}
rejects("{", "JSON")
rejects("[]", "JSON 对象")
rejects(##"{"name":"x","palette":{"body":"#000000"}}"##, "formatVersion")
rejects(##"{"formatVersion":3,"name":"x","palette":{"body":"#000000"}}"##, "升级")
rejects(##"{"formatVersion":2,"minAppVersion":"bad","name":"x","palette":{"body":"#000000"}}"##, "minAppVersion")
precondition(SkinSpec.compareVersions("1.5.3", "1.5.2") > 0 && SkinSpec.compareVersions("1.5.10", "1.5.9") > 0, "compareVersions broken")
_ = try! SkinSpec.parse(Data(##"{"formatVersion":2,"minAppVersion":"1.5.3","name":"v2","palette":{"body":"#000000"}}"##.utf8))
rejects(##"{"formatVersion":1,"name":"x","palette":{"body":"pink"}}"##, "palette.body")
rejects(##"{"formatVersion":1,"name":"x","palette":{}}"##, "palette.body")
rejects(##"{"formatVersion":1,"name":"x","palette":{"body":"#000000"},"regions":[{"space":123,"fill":"#FFFFFF","anchors":[]}]}"##, "regions[0].space")
rejects(##"{"formatVersion":1,"name":"x","palette":{"body":"#000000"},"shape":{"bodyWidth":"fat"}}"##, "shape.bodyWidth")
let clamped = try! SkinSpec.parse(Data(##"{"formatVersion":1,"name":"  胖  ","palette":{"body":"#112233","hindLeg":"#223344","hindPaw":"#334455"},"shape":{"bodyWidth":9},"unknownField":true,"marks":[{"space":"hindLeg","kind":"polygon","color":"#FFFFFF","points":[[10,0],[50,5],[80,-5]]},{"space":"wing","kind":"polygon","color":"#FFFFFF","points":[[10,0],[50,5],[80,-5]]}]}"##.utf8))
precondition(clamped.shape.bodyWidth == 1.35 && clamped.name == "胖", "Clamping / trimming / unknown-field rules broken")
precondition(clamped.marks.count == 1 && clamped.marks[0].space == .hindLeg && clamped.palette.hindLeg != nil && clamped.palette.hindPaw != nil, "hindLeg support / forward-compat unknown-space skip broken")
print("PASS: 4 .kurocat templates match their built-in coats, curve-regions sample renders, invalid files are rejected in Chinese")

// MARK: - A sleeping cat lying still is not animating
let sitting=CatPhysics()
precondition(!sitting.isChangingLie,"A sitting cat counts as changing its lie")
let lyingStill=CatPhysics();lyingStill.lieIntensity.value=1;lyingStill.lieIntensity.target=1
precondition(!lyingStill.isChangingLie,"A cat lying still counts as changing its lie")
let lyingDown=CatPhysics();lyingDown.lieIntensity.value=0.4;lyingDown.lieIntensity.target=1
precondition(lyingDown.isChangingLie,"Lying down does not count as changing the lie")
let sittingUp=CatPhysics();sittingUp.lieIntensity.value=0.7;sittingUp.lieIntensity.target=0
precondition(sittingUp.isChangingLie,"Sitting up does not count as changing the lie")
let settling=CatPhysics();settling.lieIntensity.value=1;settling.lieIntensity.target=1;settling.lieIntensity.velocity=0.3
precondition(settling.isChangingLie,"A lying cat still in motion does not count as changing the lie")
print("PASS: lying down, sitting up and settling count as lie changes; sitting or lying still does not")

// MARK: - Issue #125: custom black cat skins stay seamless at neck, shoulders & paws when looking up and typing
do {
    func encodeRGBA(_ bytes: [UInt8], w: Int, h: Int) -> String {
        var mutable = bytes
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(data: &mutable, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
        let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
        return rep.representation(using: .png, properties: [:])!.base64EncodedString()
    }
    func solidBlackPNG(_ w: Int, _ h: Int) -> String {
        var b = [UInt8](repeating: 0, count: w * h * 4)
        for i in 0..<(w * h) { b[i*4] = 22; b[i*4+1] = 22; b[i*4+2] = 24; b[i*4+3] = 255 }
        return encodeRGBA(b, w: w, h: h)
    }
    func bodyBelowNeutralChinPNG() -> String {
        let w = 144, h = 156
        var b = [UInt8](repeating: 0, count: w * h * 4)
        for py in 0..<h {
            let bodyY = -132.0 + (Double(py) + 0.5) / Double(h) * 156.0
            for px in 0..<w {
                let bodyX = -72.0 + (Double(px) + 0.5) / Double(w) * 144.0
                if bodyY >= Double(SkinPartTexture.neutralJawY(CGFloat(abs(bodyX)))) {
                    let o = (py * w + px) * 4
                    b[o] = 22; b[o+1] = 22; b[o+2] = 24; b[o+3] = 255
                }
            }
        }
        return encodeRGBA(b, w: w, h: h)
    }
    func neutralHeadPNG() -> String {
        let w = 152, h = 132
        var b = [UInt8](repeating: 0, count: w * h * 4)
        for py in 0..<h {
            let hy = -66.0 + (Double(py) + 0.5) / Double(h) * 132.0
            for px in 0..<w {
                let hx = -76.0 + (Double(px) + 0.5) / Double(w) * 152.0
                let ry = hy < 5.0 ? 35.0 : 29.0
                if (hx / 42.5) * (hx / 42.5) + ((hy - 5.0) / ry) * ((hy - 5.0) / ry) <= 1.0 {
                    let o = (py * w + px) * 4
                    b[o] = 22; b[o+1] = 22; b[o+2] = 24; b[o+3] = 255
                }
            }
        }
        return encodeRGBA(b, w: w, h: h)
    }
    func armZeroToTipPNG() -> String {
        let w = 130, h = 28
        var b = [UInt8](repeating: 0, count: w * h * 4)
        for py in 0..<h {
            for px in 0..<w {
                let xCoord = -8.0 + (Double(px) + 0.5) / Double(w) * 130.0
                if xCoord >= 0.0 && xCoord <= 122.0 {
                    let o = (py * w + px) * 4
                    b[o] = 22; b[o+1] = 22; b[o+2] = 24; b[o+3] = 255
                }
            }
        }
        return encodeRGBA(b, w: w, h: h)
    }
    func renderCustom(_ spec: SkinSpec, pitch: CGFloat, yaw: CGFloat, tilt: CGFloat, typing: Bool) -> [UInt8] {
        RenderSettings.shared.overrideSkin = spec
        let p = CatPhysics()
        p.headPitch.value = pitch; p.headYaw.value = yaw; p.headTilt.value = tilt
        if typing {
            p.leftPaw.x.value = 148; p.leftPaw.y.value = 246; p.leftPawTyping = true
            p.rightPaw.x.value = 225; p.rightPaw.y.value = 248; p.rightPawTyping = true
            p.bodySquash.value = 0.92
        }
        let ctx = CGContext(data: nil, width: 720, height: 640, bitsPerComponent: 8, bytesPerRow: 720 * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.translateBy(x: 0, y: 640); ctx.scaleBy(x: 2, y: -2)
        CurrentRenderer.draw(in: ctx, physics: p, showPermissionPill: false)
        return pixels(ctx)
    }
    func brightInteriorCount(_ buf: [UInt8], x0: Int, y0: Int, x1: Int, y1: Int) -> Int {
        var count = 0
        for y in (y0 * 2)..<(y1 * 2) {
            for x in (x0 * 2)..<(x1 * 2) {
                let i = (y * 720 + x) * 4
                if buf[i + 3] > 220 && buf[i] > 180 && buf[i + 1] > 180 && buf[i + 2] > 180 { count += 1 }
            }
        }
        return count
    }

    let solidBlack = solidBlackPNG(64, 64)
    let partTexBlack = try! SkinSpec.parse(Data("""
    {"formatVersion":2,"name":"CustomBlackPartTex","palette":{"body":"#FAF7F1","belly":"#FFFFFF","legs":"#FAF7F1","paws":"#FFFFFF","earOuter":"#F4EFE6","tail":"#F4EFE6"},
     "partTextures":{"head":"\(neutralHeadPNG())","body":"\(bodyBelowNeutralChinPNG())","leftArm":"\(armZeroToTipPNG())","rightArm":"\(armZeroToTipPNG())","leftEar":"\(solidBlack)","rightEar":"\(solidBlack)","tail":"\(solidBlack)","leftHindPaw":"\(solidBlack)","rightHindPaw":"\(solidBlack)"}}
    """.utf8))
    let ptUpType = renderCustom(partTexBlack, pitch: -1, yaw: 0.5, tilt: 0.1, typing: true)
    precondition(brightInteriorCount(ptUpType, x0: 148, y0: 142, x1: 222, y1: 185) == 0,
                 "Custom black partTextures skin exposed white neck block when looking up")
    precondition(brightInteriorCount(ptUpType, x0: 142, y0: 170, x1: 230, y1: 228) == 0,
                 "Custom black partTextures skin exposed white shoulder block when typing")
    // Paws above the keyboard outline (y: 239...245 around left paw x: 144...152 and right paw x: 221...229) must have no winding-cancellation white hole
    precondition(brightInteriorCount(ptUpType, x0: 144, y0: 239, x1: 152, y1: 246) == 0 &&
                 brightInteriorCount(ptUpType, x0: 221, y0: 241, x1: 229, y1: 248) == 0,
                 "Custom black partTextures skin exposed white wrist/paw hole when typing")
    RenderSettings.shared.whiteOutline = false
    let ptDown = renderCustom(partTexBlack, pitch: 1, yaw: -0.6, tilt: 0, typing: false)
    RenderSettings.shared.whiteOutline = true
    precondition(brightInteriorCount(ptDown, x0: 148, y0: 96, x1: 222, y1: 122) == 0,
                 "Custom black partTextures skin exposed white crown rim when looking down")

    let marksBlack = try! SkinSpec.parse(Data("""
    {"formatVersion":1,"name":"CustomBlackMarks","palette":{"body":"#FAF7F1","belly":"#FFFFFF","legs":"#FAF7F1","paws":"#161618","earOuter":"#161618","tail":"#161618"},
     "marks":[
       {"space":"head","kind":"polygon","color":"#161618","points":[[-70,-60],[70,-60],[70,40],[-70,40]]},
       {"space":"body","kind":"polygon","color":"#161618","points":[[-50,-92],[-31,-74],[-17,-68],[0,-66],[17,-68],[31,-74],[50,-92],[70,30],[-70,30]]},
       {"space":"leftArm","kind":"polygon","color":"#161618","points":[[0,-12],[25,-12],[50,-12],[75,-12],[100,-12],[100,12],[75,12],[50,12],[25,12],[0,12]]},
       {"space":"rightArm","kind":"polygon","color":"#161618","points":[[0,-12],[25,-12],[50,-12],[75,-12],[100,-12],[100,12],[75,12],[50,12],[25,12],[0,12]]}
     ]}
    """.utf8))
    let mkUpType = renderCustom(marksBlack, pitch: -1, yaw: 0.5, tilt: 0.1, typing: true)
    precondition(brightInteriorCount(mkUpType, x0: 148, y0: 142, x1: 222, y1: 185) == 0,
                 "Custom black marks skin exposed white neck block when looking up")
    precondition(brightInteriorCount(mkUpType, x0: 145, y0: 170, x1: 226, y1: 225) == 0,
                 "Custom black marks skin exposed white shoulder block when typing")

    let bellyBlack = try! SkinSpec.parse(Data("""
    {"formatVersion":1,"name":"CustomBlackWhiteBelly","palette":{"body":"#161618","belly":"#FFFFFF","legs":"#161618","paws":"#141416","earOuter":"#161618","tail":"#161618"}}
    """.utf8))
    let blUpType = renderCustom(bellyBlack, pitch: -1, yaw: 0.5, tilt: 0.1, typing: true)
    precondition(brightInteriorCount(blUpType, x0: 142, y0: 170, x1: 230, y1: 225) == 0,
                 "Custom black skin with white belly / distinct paws exposed white shoulder block when typing")

    RenderSettings.shared.overrideSkin = nil
    print("PASS: Issue #125 custom black skins (partTextures, marks, white belly/paws) stay seamless at neck, shoulders & wrists")
}

// Regression test: configurable outlineColor parsing, fallback, and rendered outer rim color
do {
    precondition(OutlineColor.normalizeHex(nil) == "#FFFFFF")
    precondition(OutlineColor.normalizeHex("") == "#FFFFFF")
    precondition(OutlineColor.normalizeHex("#FFF") == "#FFFFFF")
    precondition(OutlineColor.normalizeHex("1F2328") == "#FFFFFF")
    precondition(OutlineColor.normalizeHex("#GGGGGG") == "#FFFFFF")
    precondition(OutlineColor.normalizeHex("#1f2328") == "#1F2328")
    precondition(OutlineColor.normalizeHex("  #e6a23c\n") == "#E6A23C")

    let whiteCat = try! SkinSpec.parse(Data("""
    {"formatVersion":1,"name":"WhiteCatOutlineCheck","palette":{"body":"#FFFFFF","belly":"#FFFFFF","legs":"#FFFFFF","paws":"#FFFFFF","earOuter":"#FFFFFF","tail":"#FFFFFF"}}
    """.utf8))
    RenderSettings.shared.overrideSkin = whiteCat
    RenderSettings.shared.whiteOutline = true
    RenderSettings.shared.outlineColor = "#E6A23C"
    let ctx = frame(.classicBlack, .neonChartreuse, 0)
    // Scan crown/ear silhouette band for warm gold (#E6A23C: high R, mid G, low B) outer rim pixels
    let ptr = ctx.data!.assumingMemoryBound(to: UInt8.self)
    let w = ctx.width, h = ctx.height, bpr = ctx.bytesPerRow
    var goldRimPixels = 0
    for y in (65 * 2)..<(145 * 2) where y < h {
        for x in (115 * 2)..<(255 * 2) where x < w {
            let off = y * bpr + x * 4
            let a = Int(ptr[off + 3])
            if a < 180 { continue }
            let r = Int(ptr[off]) * 255 / a
            let g = Int(ptr[off + 1]) * 255 / a
            let b = Int(ptr[off + 2]) * 255 / a
            if r > 200 && g > 130 && g < 195 && b < 90 {
                goldRimPixels += 1
            }
        }
    }
    RenderSettings.shared.outlineColor = "#FFFFFF"
    RenderSettings.shared.overrideSkin = nil
    precondition(goldRimPixels > 60, "Expected custom #E6A23C outline pixels on white cat silhouette, got \(goldRimPixels)")
    print("PASS: Configurable outlineColor renders \(goldRimPixels) custom #E6A23C rim pixels on white cat")
}
