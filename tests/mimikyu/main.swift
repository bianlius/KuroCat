// Native Mimikyu pose parity, bottom-hand masking, input simulation and rendered previews.
// Built and run by scripts/check-mimikyu.sh without changing application preferences.
import AppKit
import CoreGraphics
import ImageIO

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
 var flipHorizontal = false
 var rotationDeg: CGFloat = 0
 let whiteOutline = false
 let outlineColor = "#FFFFFF"
 let overrideSkinIris = false
 let isEditMode = false
 let isEnglish = false
 let scale: CGFloat = 1.0
}

let output=URL(fileURLWithPath:CommandLine.arguments[1])
try! FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
func pose(_ raw:CGFloat,_ swing:CGFloat,_ vertical:CGFloat,_ sleep:CGFloat,_ action:Bool)->CatPhysics {
    let p=CatPhysics();p.scruffDrag.value=raw;p.scruffSwing.value=swing;p.scruffSwingY.value=vertical;p.lieIntensity.value=sleep
    p.headYaw.value=swing*0.6;p.headPitch.value=vertical*0.5;p.headTilt.value=0.2;p.time=1.2
    p.eyeGaze=Spring2D(CGPoint(x:swing*0.8,y:vertical*0.8))
    p.sleepiness=sleep
    p.leftPawReach.value=action ? 1:0;p.rightPawReach.value=action ? 1:0
    if action{p.leftPaw.x.value=78;p.leftPaw.y.value=252;p.rightPaw.x.value=240;p.rightPaw.y.value=268;p.leftPawOnMouse=true;p.rightPawTyping=true}
    return p
}
var count=0
for row in try! String(contentsOfFile:CommandLine.arguments[2],encoding:.utf8).split(separator:"\n") {
    KeyboardLayout.levelKeyboard=true
    let v=row.split(separator:" ").map{CGFloat(Double($0)!)}
    let p=pose(v[0],v[1],v[2],v[3],v[4]>0)
    let t=MimikyuRenderer.Pose(p)
    var actual=[CGFloat]()
    for m in [t.body,t.torso,t.head,t.tail,t.keyboardTransform,t.pointerTransform,t.face,t.bellyEyes]{actual += [m.a,m.b,m.c,m.d,m.tx,m.ty]}
    for q in [t.left,t.right,t.root(-1),t.root(1),t.control(-1),t.control(1)]{actual += [q.x,q.y]}
    let rimScene=MimikyuRenderer.scene(t)
    for layers in [rimScene.whiteBack,rimScene.whiteFront,rimScene.whiteOnKeys] {
        for layer in layers {
            precondition(layer.color==0xFFFFFF && layer.stroke>0)
            let m=layer.transform,start=layer.path.currentPoint
            actual += [m.a,m.b,m.c,m.d,m.tx,m.ty,layer.stroke,start.x,start.y]
        }
    }
    for layer in rimScene.whiteFront {
        precondition(abs(layer.stroke*hypot(layer.transform.a,layer.transform.b)-2*KuroRig.mimikyuOutlineWidth)<0.0001,"Hand rim changes thickness")
    }
    precondition(actual.count==v.count-5,"Swift/C++ scene layer counts differ")
    for (a,b) in zip(actual,v.dropFirst(5)){precondition(abs(a-b)<0.0001,"Swift/C++ Mimikyu pose differs: \(a) vs \(b)")}
    for side:CGFloat in [-1,1] {
        let arm=MimikyuRenderer.Arm(t,side)
        let root=arm.centers[0].applying(t.torso.inverted())
        precondition(MimikyuArt.body.contains(root),"Shadow hand is not under the cloth")
        precondition(root.y>KuroRig.mimikyuArtSeatY-25,"Hand grew from the shoulder")
        let scene=MimikyuRenderer.scene(t)
        precondition(!scene.front[side<0 ? 0:2].clip!.contains(arm.centers[0]),"Cloth mask exposes the hand root")
        for i in 0...24 {
            let a=arm.offset(i,1).applying(t.body),b=arm.offset(i,-1).applying(t.body)
            precondition(abs(hypot(a.x-b.x,a.y-b.y)-KuroRig.mimikyuArmWidth*KuroRig.mimikyuScale)<0.0001,"Arm narrowed during animation")
        }
        let hand=(side<0 ? t.left:t.right).applying(t.body)
        precondition(MimikyuRenderer.hitTest(point:hand,physics:p) == .body,"Hand hit area lost")
    }
    for level in [true,false] {
        KeyboardLayout.levelKeyboard=level
        let layoutPose=MimikyuRenderer.Pose(p)
        let hand=layoutPose.right.applying(layoutPose.body)
        let keyboard=layoutPose.keyboardTransform
        precondition(abs(hypot(keyboard.a,keyboard.b)-1)<0.0001,"Carried keyboard changed size")
        let grip=layoutPose.state.rightDesk.applying(keyboard)
        if layoutPose.carry>0 {
            precondition(hypot(grip.x-hand.x,grip.y-hand.y)<0.0001,"Carried keyboard misses its hand")
            let leftGrip=layoutPose.state.leftDesk.applying(layoutPose.pointerTransform),leftHand=layoutPose.left.applying(layoutPose.body)
            precondition(hypot(leftGrip.x-leftHand.x,leftGrip.y-leftHand.y)<0.0001,"Carried pointer misses its hand")
            precondition(MimikyuRenderer.scene(layoutPose).onKeys.count==2,"Arm shaft is replayed over the carried keyboard")
        } else {
            precondition(keyboard.isIdentity,"Keyboard moves before the hand has reached the edge")
        }
        for uv in [CGPoint(x:-0.012,y:-0.04),CGPoint(x:1.012,y:-0.04),CGPoint(x:1.016,y:1.04),CGPoint(x:-0.016,y:1.04)] {
            let point=KeyboardLayout.screenQuadPoint(su:uv.x,sv:uv.y)
            // Include the renderer's 4.5-unit chassis depth and 3-unit lower shadow.
            for depth:CGFloat in [0,7.5] {
                let corner=CGPoint(x:point.x,y:point.y+depth).applying(keyboard)
                precondition(CGRect(origin:.zero,size:CatPhysics.canvasSize).insetBy(dx:2,dy:2).contains(corner),"Carried keyboard chassis/shadow leaves the canvas")
            }
        }
    }
    count += 1
}
KeyboardLayout.levelKeyboard=true
print("PASS: \(count) Swift/C++ Mimikyu poses agree; fixed arm width and full-size keyboards remain inside the canvas for both layouts")
precondition(KuroRig.mimikyuBellyGazeX>=4 && KuroRig.mimikyuBellyGazeY>=3 && KuroRig.mimikyuBellyGazeDownY>=8,
             "Eye travel is too subtle to read")
func matches(_ a:CGAffineTransform,_ b:CGAffineTransform)->Bool {
    for q in [CGPoint.zero,CGPoint(x:1,y:0),CGPoint(x:0,y:1),CGPoint(x:37,y:91)] {
        let x=q.applying(a),y=q.applying(b)
        if hypot(x.x-y.x,x.y-y.y)>0.0001 {return false}
    }
    return true
}
for gx:CGFloat in [-1,0,1] {for gy:CGFloat in [-1,0,1] {
    let p=CatPhysics();p.eyeGaze.x.value=gx;p.eyeGaze.y.value=gy
    let t=MimikyuRenderer.Pose(p)
    let dy:CGFloat = gy>=0 ? gy*KuroRig.mimikyuBellyGazeDownY:gy*KuroRig.mimikyuBellyGazeY
    precondition(matches(t.bellyEyes,CGAffineTransform(translationX:gx*KuroRig.mimikyuBellyGazeX,
                                                       y:dy).concatenating(t.torsoWorld)),
                 "Living eyes do not follow the shared gaze")
    let still=CatPhysics();still.headYaw.value=p.headYaw.value;still.headPitch.value=p.headPitch.value
    precondition(matches(t.face,MimikyuRenderer.Pose(still).face),"Painted eyes must not follow the gaze")
    // At neutral head yaw/pitch the artwork-space offset is just the gaze translation.
    let living=CGAffineTransform(translationX:gx*KuroRig.mimikyuBellyGazeX,y:dy)
    for path in [MimikyuArt.leftEye,MimikyuArt.rightEye] {
        precondition(MimikyuArt.head.contains(CGPoint(x:path.boundingBox.midX,y:path.boundingBox.midY)),
                     "Painted eyes leave the disguise")
    }
    let box=MimikyuArt.bellyEyes.boundingBox
    precondition(MimikyuArt.body.contains(CGPoint(x:box.midX,y:box.midY).applying(living)),
                 "Living eyes leave the cloth")
}}
let typingGaze=CatPhysics();typingGaze.eyeGaze.y.value=0.78
let typedPose=MimikyuRenderer.Pose(typingGaze)
let typingTravel:CGFloat = 0.78*KuroRig.mimikyuBellyGazeDownY
precondition(typingTravel>=6.5
             && matches(typedPose.bellyEyes,CGAffineTransform(translationX:0,y:typingTravel).concatenating(typedPose.torsoWorld)),
             "Typing still looks too slightly downward")
print("PASS: 9 Swift gaze directions and keyboard typing keep the living eyes on the cloth with the painted eyes fixed")
func checkStraightArm(_ pose:MimikyuRenderer.Pose,_ side:CGFloat) {
    let arm=MimikyuRenderer.Arm(pose,side),a=arm.centers.first!,b=arm.centers.last!
    let dx=b.x-a.x,dy=b.y-a.y,length=hypot(dx,dy)
    precondition(length>0.001)
    for (i,q) in arm.centers.enumerated() {
        precondition(abs((q.x-a.x)*dy-(q.y-a.y)*dx)/length<0.0001,"Typing arm still bends")
        let l=arm.offset(i,1).applying(pose.body),r=arm.offset(i,-1).applying(pose.body)
        precondition(abs(hypot(l.x-r.x,l.y-r.y)-KuroRig.mimikyuArmWidth*KuroRig.mimikyuScale)<0.0001,"Straight arm changes width")
    }
    let wrist=CGPoint.zero.applying(arm.paw),tip=CGPoint(x:0,y:1).applying(arm.paw)
    precondition(((tip.x-wrist.x)*dx+(tip.y-wrist.y)*dy)/length>0.9999,"Hand does not face along the arm")
}
var keyCount=0
for level in [true,false] {
    KeyboardLayout.levelKeyboard=level
    for tilt:CGFloat in [-0.12,0,0.12] {
        for cap in KeyboardLayout.keycaps {
            let key=KeyboardLayout.canvasPoint(for:cap.key)
            for side:CGFloat in [-1,1] {
                for reach:CGFloat in [0,0.25,0.5,0.75,1] {
                    let p=CatPhysics();p.bodyTilt.value=tilt
                    if side<0 {p.leftPawTyping=true;p.leftPawReach.value=reach;p.leftPaw.x.value=key.x;p.leftPaw.y.value=key.y}
                    else {p.rightPawTyping=true;p.rightPawReach.value=reach;p.rightPaw.x.value=key.x;p.rightPaw.y.value=key.y}
                    let t=MimikyuRenderer.Pose(p);checkStraightArm(t,side)
                    if reach==1 {
                        let wrist=(side<0 ? t.left:t.right).applying(t.body)
                        precondition(hypot(wrist.x-key.x,wrist.y-key.y)<0.0001,"Straight hand misses the key")
                    }
                    keyCount+=1
                }
            }
        }
    }
}
KeyboardLayout.levelKeyboard=true
print("PASS: \(keyCount) reaches across every key, both hands and layouts retain straight arms, aligned hands and fixed width")
RenderSettings.shared.coatTheme = .mimikyu
RenderSettings.shared.eyeTheme = .warmAmber
RenderSettings.shared.showKeyLegends = true
@discardableResult
func save(_ p:CatPhysics,_ name:String,_ characterOnly:Bool=false) -> CGImage {
    let ctx=CGContext(data:nil,width:720,height:640,bitsPerComponent:8,bytesPerRow:2880,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x:0,y:640);ctx.scaleBy(x:2,y:-2)
    if characterOnly{MimikyuRenderer.draw(in:ctx,physics:p,keyboardDeck:CGMutablePath())}
    else{CatRenderer.draw(in:ctx,physics:p,showPermissionPill:false)}
    let img=ctx.makeImage()!
    let pixels=ctx.data!.assumingMemoryBound(to:UInt8.self)
    for x in 0..<720 {precondition(pixels[x*4+3]==0 && pixels[(639*720+x)*4+3]==0,"Rendered keyboard/character clips the canvas vertically: \(name)")}
    for y in 0..<640 {precondition(pixels[(y*720)*4+3]==0 && pixels[(y*720+719)*4+3]==0,"Rendered keyboard/character clips the canvas horizontally: \(name)")}
    try! NSBitmapImageRep(cgImage:img).representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(name+".png"))
    return img
}
let idle=CatPhysics();idle.time=1.2
save(idle,"mimikyu-preview");save(idle,"mimikyu-character",true)
save(pose(1,0,0,0,false),"lift-character",true)
save(pose(0,0,0,1,false),"sleep-character",true)
for (name,yaw,pitch) in [("look-left",CGFloat(-1),CGFloat(0)),("look-right",1,0),("look-up",0,-1),("look-down",0,1)] {
    let p=CatPhysics();p.headYaw.value=yaw;p.headPitch.value=pitch;p.eyeGaze.x.value=yaw;p.eyeGaze.y.value=pitch;save(p,name)
}
let typing=pose(0,0,0,0,true);save(typing,"typing")
// Real keyboard-only input settles near gaze.y = 0.78; preview that direction explicitly.
let typingDown=pose(0,0,0,0,true)
typingDown.eyeGaze=Spring2D(CGPoint(x:0,y:0.78));typingDown.headPitch.value=0.25
save(typingDown,"typing-down")
let mouse=CatPhysics();mouse.leftPawOnMouse=true;mouse.leftPaw.x.value=78;mouse.leftPaw.y.value=252;save(mouse,"mouse")
mouse.isTabletActive=true;save(mouse,"tablet")
for i in 0...8 {
    let progress=CGFloat(i)/8,p=CatPhysics()
    p.leftPaw.x.value=164+(78-164)*progress;p.leftPaw.y.value=235+(252-235)*progress
    p.rightPaw.x.value=204+(240-204)*progress;p.rightPaw.y.value=235+(268-235)*progress
    p.leftPawOnMouse=true;p.rightPawTyping=true
    save(p,"reach-\(i)")
}
let pet=CatPhysics();pet.petHeadIntensity=0.8;pet.earFold.value=0.6;save(pet,"pet")
let closed=CatPhysics();closed.blinkProgress=1;save(closed,"closed")
for closure:CGFloat in [0.25,0.5,0.75,0.9] {
    let blink=CatPhysics();blink.blinkProgress=closure;save(blink,"blink-\(Int(closure*100))")
}
for i in 1...4 {save(pose(CGFloat(i)/4,0,0,0,false),"lift-\(i)")}
for side:CGFloat in [-1,1] {save(pose(1,side,0.6,0,false),side<0 ? "swing-left":"swing-right")}
for i in 0...11 {save(pose(0,0,0,CGFloat(i)/11,false),"sleep-\(i)")}
// Even a key exactly at a standard paw rest must bring the hand onto the keyboard.
let restKey=CatPhysics();restKey.rightPawReach.value=1
let restPose=MimikyuRenderer.Pose(restKey)
let contact=restPose.right.applying(restPose.body)
precondition(hypot(contact.x-CatPhysics.rightPawRest.x,contact.y-CatPhysics.rightPawRest.y)<0.0001)
save(restKey,"rest-position-key")
for i in 0...16 {
    let p=CatPhysics(),f=CGFloat(i)/16
    p.leftPawReach.value=f;p.rightPawReach.value=f
    p.leftPaw.x.value=164+(120-164)*f;p.leftPaw.y.value=235+(261-235)*f
    p.rightPaw.x.value=204+(243-204)*f;p.rightPaw.y.value=235+(266-235)*f
    save(p,"typing-\(i)")
}
print("PASS: 270 matching poses, cloth-hidden bottom roots, constant shadow-arm width, rest-position keys and rendered input/lift/sleep transitions")

// Compare the shared gaze spring with the same input on the classic skin.
let gazeWindow = CGRect(origin: CGPoint(x: 140, y: 260), size: CGSize(width: 252, height: 224))
let gazePhysics = CatPhysics()
let classicPhysics = CatPhysics()
var gazeInput = ScriptedFrameInput(now: 100, activeKeys: [], orderedKeys: [], mouseScreenPos: .zero,
                                   mouseVelocity: .zero, leftMouseDown: false, rightMouseDown: false,
                                   lastMouseMoveTime: 0, lastMouseClickTime: 0, lastKeyActivityTime: 0)
func advanceGaze(frames: Int) {
    for _ in 0..<frames {
        gazeInput.now += 1 / 60
        gazePhysics.step(dt: 1 / 60, windowFrameInScreen: gazeWindow, scripted: gazeInput)
        RenderSettings.shared.coatTheme = .classicBlack
        classicPhysics.step(dt: 1 / 60, windowFrameInScreen: gazeWindow, scripted: gazeInput)
        RenderSettings.shared.coatTheme = .mimikyu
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
    precondition(hypot(actual.x - expected.x, actual.y - expected.y) < 0.01, "Mimikyu differs from the classic gaze during \(action)")
    precondition(abs(gazePhysics.headYaw.value - classicPhysics.headYaw.value) < 0.01
                 && abs(gazePhysics.headPitch.value - classicPhysics.headPitch.value) < 0.01,
                 "Mimikyu differs from the classic head turn during \(action)")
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
KeyboardLayout.levelKeyboard = true
print("PASS: Mimikyu shares keyboard-only, mixed-input and restored-pointer gaze with the classic skin")

let sheet=CGContext(data:nil,width:1440,height:1080,bitsPerComponent:8,bytesPerRow:5760,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
sheet.translateBy(x:0,y:1080);sheet.scaleBy(x:1,y:-1)
sheet.setFillColor(NSColor(calibratedWhite:0.94,alpha:1).cgColor);sheet.fill(CGRect(x:0,y:0,width:1440,height:1080))
let twoHands=CatPhysics()
let leftKey=KeyboardLayout.canvasPoint(for:.a),rightKey=KeyboardLayout.canvasPoint(for:.l)
twoHands.leftPaw.x.value=leftKey.x;twoHands.leftPaw.y.value=leftKey.y
twoHands.rightPaw.x.value=rightKey.x;twoHands.rightPaw.y.value=rightKey.y
twoHands.leftPawReach.value=1;twoHands.rightPawReach.value=1
twoHands.leftPawTyping=true;twoHands.rightPawTyping=true
save(twoHands,"typing-both")
let gallery:[(String,CatPhysics)] = [("待机 · 手藏在布下",idle),("打字 · 从底部伸出",twoHands),("键鼠同用",typing),("数位板",mouse),("拎起 · 携带道具",pose(1,0.4,0,0,false)),("睡眠",pose(0,0,0,1,false))]
RenderSettings.shared.coatTheme = .mimikyu
for (i,entry) in gallery.enumerated() {
    let x=CGFloat(i%3)*480,y=CGFloat(i/3)*540
    sheet.saveGState();sheet.translateBy(x:x+6,y:y+48);sheet.scaleBy(x:1.3,y:1.3)
    CatRenderer.draw(in:sheet,physics:entry.1,showPermissionPill:false);sheet.restoreGState()
    sheet.saveGState();sheet.translateBy(x:0,y:1080);sheet.scaleBy(x:1,y:-1)
    NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=NSGraphicsContext(cgContext:sheet,flipped:false)
    (entry.0 as NSString).draw(at:CGPoint(x:x+28,y:1080-y-38),withAttributes:[.font:NSFont.systemFont(ofSize:22,weight:.medium),.foregroundColor:NSColor.darkGray])
    NSGraphicsContext.restoreGraphicsState();sheet.restoreGState()
}
try! NSBitmapImageRep(cgImage:sheet.makeImage()!).representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent("mimikyu-actions.png"))

// Run the real spring/input loop: extend from the hem, tap both hands, and retract smoothly.
let animated=CatPhysics()
var animationInput=ScriptedFrameInput(now:200,activeKeys:[.a,.l],orderedKeys:[.a,.l],mouseScreenPos:screenPoint(CGPoint(x:490,y:-265),flipped:false,angle:0),mouseVelocity:.zero,leftMouseDown:false,rightMouseDown:false,lastMouseMoveTime:0,lastMouseClickTime:0,lastKeyActivityTime:200)
let destination=CGImageDestinationCreateWithURL(output.appendingPathComponent("mimikyu-typing.gif") as CFURL,"com.compuserve.gif" as CFString,24,nil)!
CGImageDestinationSetProperties(destination,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
for i in 0..<120 {
    animationInput.now += 1 / 60
    if i==48 {animationInput.activeKeys=[];animationInput.orderedKeys=[]}
    animated.step(dt:1/60,windowFrameInScreen:gazeWindow,scripted:animationInput)
    let frame=MimikyuRenderer.Pose(animated)
    for side:CGFloat in [-1,1] {
        if side<0 ? animated.leftPawTyping:animated.rightPawTyping {checkStraightArm(frame,side)}
        let arm=MimikyuRenderer.Arm(frame,side)
        for j in 0...24 {
            let a=arm.offset(j,1).applying(frame.body),b=arm.offset(j,-1).applying(frame.body)
            precondition(abs(hypot(a.x-b.x,a.y-b.y)-KuroRig.mimikyuArmWidth*KuroRig.mimikyuScale)<0.0001)
        }
    }
    if i%5==0 {
        let cg=save(animated,"live-typing-\(i)")
        CGImageDestinationAddImage(destination,cg,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:Double(5)/60]] as CFDictionary)
    }
}
precondition(CGImageDestinationFinalize(destination))
print("PASS: actual two-key input and retraction retain fixed shaft width for every section of 120 simulated frames")

// Compare the native outlined character against its original colour layers on a transparent canvas.
// This catches interior white seams and verifies the added pixels are a white exterior rim.
func rimPixels(_ p:CatPhysics,_ outlined:Bool)->[UInt8] {
    let ctx=CGContext(data:nil,width:360,height:320,bitsPerComponent:8,bytesPerRow:1440,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x:0,y:320);ctx.scaleBy(x:1,y:-1)
    if outlined {MimikyuRenderer.draw(in:ctx,physics:p,keyboardDeck:CGMutablePath())}
    else {
        let scene=MimikyuRenderer.scene(MimikyuRenderer.Pose(p))
        MimikyuRenderer.draw(scene.back,in:ctx);MimikyuRenderer.draw(scene.front,in:ctx)
    }
    return Array(UnsafeBufferPointer(start:ctx.data!.assumingMemoryBound(to:UInt8.self),count:360*320*4))
}
var whitePixels=0,insidePixels=0
for p in [idle,twoHands,typing,mouse,pose(1,0.4,0,0,false),pose(0,0,0,1,false)] {
    let original=rimPixels(p,false),outlined=rimPixels(p,true)
    var exterior=0
    for y in 0..<320 {for x in 0..<360 {
        let i=(y*360+x)*4
        if x==0 || x==359 || y==0 || y==319 {precondition(outlined[i+3]==0,"White rim leaves the canvas")}
        if original[i+3]==0 && outlined[i+3]>240 {
            precondition((0..<3).allSatisfy {outlined[i+$0]>=outlined[i+3]-2},"Exterior rim is not white")
            exterior+=1
        }
        if x>=3 && x<357 && y>=3 && y<317 && original[i+3]==255 {
            let inside=(-3...3).allSatisfy {dy in (-3...3).allSatisfy {dx in original[((y+dy)*360+x+dx)*4+3]==255}}
            if inside {
                precondition((0..<4).allSatisfy {abs(Int(original[i+$0])-Int(outlined[i+$0]))<=1},"White line leaked inside the character")
                insidePixels+=1
            }
        }
    }}
    precondition(exterior>50,"White exterior rim is missing")
    whitePixels+=exterior
}
print("PASS: six native action renders add \(whitePixels) white exterior pixels while preserving \(insidePixels) interior pixels and canvas margins")

var carrySamples=0,largestCarryStep:CGFloat=0,minimumBodyGap=CGFloat.greatestFiniteMagnitude
var mouseGripSamples=0
func checkMouseGrip(_ t:MimikyuRenderer.Pose) {
    let arm=MimikyuRenderer.Arm(t,-1),paw=arm.paw.concatenating(t.body)
    let wrist=CGPoint.zero.applying(paw),finger=CGPoint(x:0,y:1).applying(paw)
    let mouseAxis=CGAffineTransform(rotationAngle:KuroRig.mimikyuMouseAxisAngle).concatenating(t.pointerTransform)
    let origin=CGPoint.zero.applying(mouseAxis),forward=CGPoint(x:0,y:1).applying(mouseAxis)
    let dx=forward.x-origin.x,dy=forward.y-origin.y,length=hypot(finger.x-wrist.x,finger.y-wrist.y)
    precondition(((finger.x-wrist.x)*dx+(finger.y-wrist.y)*dy)/length>0.9999,"Claw turns across the held mouse")
    let end=arm.centers[24].applying(t.body),before=arm.centers[23].applying(t.body)
    let tangentLength=hypot(end.x-before.x,end.y-before.y)
    precondition(((end.x-before.x)*dx+(end.y-before.y)*dy)/tangentLength>0.999,"Forearm kinks where it joins the mouse hand")
    // Check the actual mouse ellipse, including its built-in 0.22-radian rotation.
    let center=CGPoint(x:t.state.leftDesk.x,y:t.state.leftDesk.y+10)
    let mouse=CGAffineTransform(rotationAngle:0.22).concatenating(CGAffineTransform(translationX:center.x,y:center.y)).concatenating(t.pointerTransform)
    for tip in [CGPoint(x:-8,y:12),CGPoint(x:-3,y:15),CGPoint(x:3,y:13)] {
        let q=tip.applying(paw).applying(mouse.inverted())
        precondition(pow(q.x/13.5,2)+pow(q.y/16.5,2)<1,"Fingers float off the held mouse")
    }
    if t.state.lift==1 {
        precondition(wrist.y-t.root(-1).applying(t.body).y>20,"Mouse hand remains raised beside the cloth")
    }
    mouseGripSamples+=1
}
for level in [true,false] {
    KeyboardLayout.levelKeyboard=level
    for swing:CGFloat in [-1,0,1] {for vertical:CGFloat in [-1,0,1] {
        var last:[CGPoint]?
        for step in Array(0...100)+Array((0..<100).reversed()) {
            let p=pose(CGFloat(step)/100,swing,vertical,0,false),t=MimikyuRenderer.Pose(p)
            let keyGrip=t.state.rightDesk.applying(t.keyboardTransform),pointerGrip=t.state.leftDesk.applying(t.pointerTransform)
            let hands=[t.left.applying(t.body),t.right.applying(t.body)]
            if t.carry>0 {
                checkMouseGrip(t)
                precondition(hypot(keyGrip.x-hands[1].x,keyGrip.y-hands[1].y)<0.0001,"Keyboard slips during pickup/release")
                precondition(hypot(pointerGrip.x-hands[0].x,pointerGrip.y-hands[0].y)<0.0001,"Pointer slips during pickup/release")
                precondition(keyGrip.y>t.state.rightDesk.y,"Carried keyboard rises into the body instead of moving down")
            } else {precondition(t.keyboardTransform.isIdentity && t.pointerTransform.isIdentity,"Device moves before grasping")}
            let points=hands+[keyGrip,pointerGrip]
            if let last {
                for (a,b) in zip(points,last) {
                    let distance=hypot(a.x-b.x,a.y-b.y);largestCarryStep=max(largestCarryStep,distance)
                    precondition(distance<8,"Carry transition teleports")
                }
            }
            let corners=[CGPoint(x:-0.012,y:-0.04),CGPoint(x:1.012,y:-0.04),CGPoint(x:1.016,y:1.04),CGPoint(x:-0.016,y:1.04)].map {KeyboardLayout.screenQuadPoint(su:$0.x,sv:$0.y).applying(t.keyboardTransform)}
            for corner in corners {
                precondition(CGRect(origin:.zero,size:CatPhysics.canvasSize).insetBy(dx:2,dy:2).contains(corner),"Keyboard clips during transition")
            }
            for uv in [CGPoint(x:-0.016,y:1.04),CGPoint(x:1.016,y:1.04)] {
                let point=KeyboardLayout.screenQuadPoint(su:uv.x,sv:uv.y)
                precondition(CGRect(origin:.zero,size:CatPhysics.canvasSize).insetBy(dx:2,dy:2).contains(CGPoint(x:point.x,y:point.y+7.5).applying(t.keyboardTransform)),"Keyboard shadow clips during transition")
            }
            if t.carry>=0.25 {
                var transform=t.torso.concatenating(t.body)
                let hem=MimikyuArt.body.copy(using:&transform)!.boundingBoxOfPath.maxY+KuroRig.mimikyuOutlineWidth+0.6*KuroRig.mimikyuScale
                let gap=corners.map(\.y).min()!-hem
                precondition(gap>=3,"Carried keyboard is still touching the cloth/white rim")
                minimumBodyGap=min(minimumBodyGap,gap)
            }
            last=points;carrySamples+=1
        }
    }}
}
KeyboardLayout.levelKeyboard=true
print("PASS: \(carrySamples) pickup/release states keep device grips attached, maintain canvas margins and move continuously; largest 1% step \(largestCarryStep)")
print("PASS: carried keyboard stays below the cloth and white rim from the middle of pickup in both layouts; minimum gap \(minimumBodyGap)")
print("PASS: \(mouseGripSamples) carried mouse poses keep the wrist smooth, fingers on the mouse and the hanging hand below the cloth")

for level in [true,false] {for raw:CGFloat in [0.1,0.3,0.5,0.75,1] {for swing:CGFloat in [-1,0,1] {
    KeyboardLayout.levelKeyboard=level
    let p=pose(raw,swing,0,0,false);p.isTabletActive=true
    let t=MimikyuRenderer.Pose(p),grip=t.state.leftDesk.applying(t.pointerTransform),hand=t.left.applying(t.body)
    precondition(abs(hypot(t.pointerTransform.a,t.pointerTransform.b)-1)<0.0001,"Carried tablet changed size")
    if t.carry>0 {precondition(hypot(grip.x-hand.x,grip.y-hand.y)<0.0001,"Tablet slips away from the claw")}
}}}
KeyboardLayout.levelKeyboard=true
let liftedTablet=pose(1,0.4,0.2,0,false);liftedTablet.isTabletActive=true;save(liftedTablet,"lift-tablet")
let middleTablet=pose(0.5,-0.4,0,0,false);middleTablet.isTabletActive=true;save(middleTablet,"pickup-tablet-mid")
print("PASS: 30 tablet pickup states keep the grip attached and retain original device size")
for level in [true,false] {for raw:CGFloat in [0.5,1] {
    KeyboardLayout.levelKeyboard=level
    save(pose(raw,-1,-1,0,false),"lowered-keyboard-\(level ? "level":"angled")-\(raw==1 ? "full":"mid")")
}}
KeyboardLayout.levelKeyboard=true

// Cover the middle of both arms with a solid test board: only claws may appear above it.
let testDeck=CGPath(rect:CGRect(x:115,y:195,width:165,height:95),transform:nil)
let clearHands:CGFloat=KuroRig.mimikyuOutlineWidth+3
var hiddenShaftSamples=0
for raw:CGFloat in [0.5,0.75,1] {for swing:CGFloat in [-0.5,0.5] {
    let p=pose(raw,swing,0,0,false),t=MimikyuRenderer.Pose(p),scene=MimikyuRenderer.scene(t)
    let ctx=CGContext(data:nil,width:360,height:320,bitsPerComponent:8,bytesPerRow:1440,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x:0,y:320);ctx.scaleBy(x:1,y:-1)
    ctx.setFillColor(CGColor(srgbRed:1,green:0,blue:1,alpha:1));ctx.addPath(testDeck);ctx.fillPath()
    MimikyuRenderer.draw(in:ctx,physics:p,keyboardDeck:testDeck)
    let bitmap=NSBitmapImageRep(cgImage:ctx.makeImage()!)
    let hands=scene.onKeys.map {layer -> CGRect in var m=layer.transform;return layer.path.copy(using:&m)!.boundingBoxOfPath.insetBy(dx:-clearHands,dy:-clearHands)}
    for side:CGFloat in [-1,1] {for point in MimikyuRenderer.Arm(t,side).centers.prefix(19) {
        let q=point.applying(t.body)
        if testDeck.boundingBoxOfPath.insetBy(dx:3,dy:3).contains(q) && !hands.contains(where:{$0.contains(q)}) {
            let c=bitmap.colorAt(x:Int(q.x.rounded()),y:Int(q.y.rounded()))!.usingColorSpace(.deviceRGB)!
            precondition(c.redComponent>0.99 && c.greenComponent<0.01 && c.blueComponent>0.99,"Arm or white rim penetrates the carried keyboard")
            hiddenShaftSamples+=1
        }
    }}
}}
precondition(hiddenShaftSamples>20)
print("PASS: carried keyboard occludes \(hiddenShaftSamples) shaft/outline samples; claws remain in the foreground")

let carryGif=CGImageDestinationCreateWithURL(output.appendingPathComponent("mimikyu-pickup.gif") as CFURL,"com.compuserve.gif" as CFString,41,nil)!
CGImageDestinationSetProperties(carryGif,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
for i in 0...40 {
    let progress=CGFloat(i<=20 ? i:40-i)/20
    let image=save(pose(progress,0.4,0.2,0,false),"pickup-\(i)")
    CGImageDestinationAddImage(carryGif,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.08]] as CFDictionary)
}
precondition(CGImageDestinationFinalize(carryGif))
