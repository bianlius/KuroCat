import AppKit
import CoreGraphics

/// Independently drawn, articulated character. No standard-cat silhouette or skin recoloring is used.
enum MimikyuRenderer {
    static let scruffGrip = CGPoint(x: KuroRig.seatX, y: KuroRig.mimikyuCanvasGripY)
    struct State {
        var lift, swing, vertical, bodyShift, bodyTilt, yaw, pitch, tilt, time, closure, sleep, fold: CGFloat
        var leftReach, rightReach: CGFloat
        var leftTyping, rightTyping, leftOnMouse, tablet: Bool
        var left, right, gaze, leftDesk, rightDesk: CGPoint
        init(_ p: CatPhysics) {
            lift = ease(p.scruffDrag.value); swing = max(-1,min(1,p.scruffSwing.value)); vertical = max(-1,min(1,p.scruffSwingY.value))
            bodyShift=p.bodyShiftX.value;bodyTilt=p.bodyTilt.value;yaw=p.headYaw.value;pitch=p.headPitch.value;tilt=p.headTilt.value
            time=p.time;closure=max(0,min(1,p.effectiveEyeClosure));sleep=ease(p.lieIntensity.value)
            fold=p.earFold.value;leftReach=ease(p.leftPawReach.value);rightReach=ease(p.rightPawReach.value)
            leftTyping=p.leftPawTyping;rightTyping=p.rightPawTyping;leftOnMouse=p.leftPawOnMouse
            tablet=p.isTabletActive
            left=p.leftPaw.point;right=p.rightPaw.point;gaze=p.eyeGaze.point
            rightDesk=KeyboardLayout.screenQuadPoint(su:KuroRig.mimikyuKeyboardGripU,sv:KuroRig.mimikyuKeyboardGripV)
            leftDesk=p.isTabletActive ? CatPhysics.tabletQuadPoint(u:0.62,v:0.12)
                : CGPoint(x:CatPhysics.mouseBaseCenter.x+p.mouseOffset.point.x,y:CatPhysics.mouseBaseCenter.y+p.mouseOffset.point.y-10)
        }
    }
    struct Pose {
        let state: State
        let body, torso, head, tail: CGAffineTransform
        var grasp:CGFloat {ease(state.lift/KuroRig.mimikyuPickupReachEnd)}
        var carry:CGFloat {ease((state.lift-KuroRig.mimikyuPickupReachEnd)/(1-KuroRig.mimikyuPickupReachEnd))}
        var left: CGPoint { wrist(state.left, rest: CatPhysics.leftPawRest, side: -1) }
        var right: CGPoint { wrist(state.right, rest: CatPhysics.rightPawRest, side: 1) }
        init(_ p: CatPhysics) {
            state=State(p);let s=state
            let seated=CGAffineTransform(translationX: KuroRig.seatX+KuroRig.mimikyuSeatOffsetX+s.bodyShift,y: KuroRig.mimikyuSeatY)
                .rotated(by:s.bodyTilt*KuroRig.mimikyuBodyTiltGain*(1-s.lift)).scaledBy(x:KuroRig.mimikyuScale,y:KuroRig.mimikyuScale)
                .translatedBy(x:-KuroRig.mimikyuArtCenterX,y:-KuroRig.mimikyuArtSeatY)
            let grip=CGPoint(x:KuroRig.mimikyuArtCenterX,y:KuroRig.mimikyuArtGripY).applying(seated)
            let pin=mix(grip,scruffGrip,s.lift)
            body=seated.concatenating(CGAffineTransform(translationX:-grip.x,y:-grip.y)
                .concatenating(CGAffineTransform(rotationAngle:s.swing*s.lift*KuroRig.mimikyuSwingGain))
                .concatenating(CGAffineTransform(translationX:pin.x,y:pin.y)))
            torso=CGAffineTransform(translationX:KuroRig.mimikyuArtCenterX,y:KuroRig.mimikyuArtSeatY)
                .scaledBy(x:1,y:1+s.lift*KuroRig.mimikyuTorsoStretch-s.sleep*KuroRig.mimikyuSleepBodySquash)
                .translatedBy(x:-KuroRig.mimikyuArtCenterX,y:-KuroRig.mimikyuArtSeatY)
            let offset=CharacterHeadTurn(yaw:s.yaw,pitch:s.pitch,lift:s.lift).offset(depthX:KuroRig.mimikyuHeadDepth,depthY:KuroRig.mimikyuHeadDepth)
            head=CGAffineTransform(translationX:KuroRig.mimikyuArtCenterX+offset.x,y:KuroRig.mimikyuHeadCenterY+s.sleep*KuroRig.mimikyuSleepHeadDrop+offset.y)
                .rotated(by:s.tilt*KuroRig.mimikyuHeadTiltGain).translatedBy(x:-KuroRig.mimikyuArtCenterX,y:-KuroRig.mimikyuHeadCenterY)
            tail=CGAffineTransform(translationX:KuroRig.mimikyuTailRootX,y:KuroRig.mimikyuTailRootY)
                .rotated(by:sin(s.time*1.7)*KuroRig.mimikyuTailWagGain*(1-s.sleep)+s.sleep*KuroRig.mimikyuTailSleepAngle+s.swing*s.lift*0.08)
                .translatedBy(x:-KuroRig.mimikyuTailRootX,y:-KuroRig.mimikyuTailRootY)
        }
        func wrist(_ paw:CGPoint,rest:CGPoint,side:CGFloat)->CGPoint {
            let reach=max(side<0 ? state.leftReach:state.rightReach,ease(hypot(paw.x-rest.x,paw.y-rest.y)/KuroRig.mimikyuReachDistance))*(1-state.sleep)
            let idle=CGPoint(x:KuroRig.mimikyuArtCenterX+side*KuroRig.mimikyuIdleWristX,y:KuroRig.mimikyuIdleWristY)
            let seat=mix(idle,paw.applying(body.inverted()),reach)
            let desk=side<0 ? state.leftDesk:state.rightDesk
            let mouse=side<0 && !state.tablet
            let hanging=CGPoint(x:KuroRig.mimikyuArtCenterX+side*(mouse ? KuroRig.mimikyuMouseHangingWristX:KuroRig.mimikyuHangingWristX)-state.swing*KuroRig.mimikyuWristSwing,y:(mouse ? KuroRig.mimikyuMouseHangingWristY:KuroRig.mimikyuHangingWristY)+state.vertical*KuroRig.mimikyuWristVertical).applying(body)
            var hand=mix(mix(seat.applying(body),desk,grasp),hanging,carry)
            if side>0 && carry>0 {hand.y=desk.y+(KuroRig.mimikyuKeyboardCarryY-desk.y)*ease(carry/KuroRig.mimikyuKeyboardLoweringEnd)}
            return hand.applying(body.inverted())
        }
        func device(from desk:CGPoint,to hand:CGPoint,angle:CGFloat,swingGain:CGFloat=KuroRig.mimikyuDeviceSwingGain)->CGAffineTransform {
            let target=carry>0 ? hand:desk
            return CGAffineTransform(translationX:target.x,y:target.y)
                .rotated(by:(angle+state.swing*swingGain)*carry).translatedBy(x:-desk.x,y:-desk.y)
        }
        var keyboardTransform:CGAffineTransform {device(from:state.rightDesk,to:right.applying(body),angle:KuroRig.mimikyuKeyboardCarryAngle,swingGain:KuroRig.mimikyuKeyboardSwingGain)}
        var pointerTransform:CGAffineTransform {device(from:state.leftDesk,to:left.applying(body),angle:state.tablet ? KuroRig.mimikyuPointerCarryAngle:KuroRig.mimikyuMouseCarryAngle)}
        func root(_ side:CGFloat)->CGPoint {CGPoint(x:KuroRig.mimikyuArtCenterX+side*KuroRig.mimikyuRootX,y:KuroRig.mimikyuRootY).applying(torso)}
        func control(_ side:CGFloat)->CGPoint {
            let a=root(side),b=side<0 ? left:right
            let typing=side<0 ? state.leftTyping:state.rightTyping
            // Stay straight while pressing a key; the reach spring eases the bend back during retraction.
            let straight:CGFloat=typing ? 1 : (side<0 && state.leftOnMouse ? 0 : (side<0 ? state.leftReach:state.rightReach))
            let bend=KuroRig.mimikyuArmBend*(1-state.lift)*(1-straight)
            let relaxed=CGPoint(x:(a.x+b.x)*0.5+side*bend,y:(a.y+b.y)*0.5+bend*0.4)
            guard side<0 && !state.tablet && grasp>0 else{return relaxed}
            // Approach along the mouse's long axis, so the wrist and fingers share its grip direction.
            let angle=KuroRig.mimikyuMouseAxisAngle+(KuroRig.mimikyuMouseCarryAngle+state.swing*KuroRig.mimikyuDeviceSwingGain)*carry
            let root=a.applying(body),wrist=b.applying(body),length=hypot(wrist.x-root.x,wrist.y-root.y)*0.5
            let aligned=CGPoint(x:wrist.x+sin(angle)*length,y:wrist.y-cos(angle)*length).applying(body.inverted())
            return mix(relaxed,aligned,grasp)
        }
    }
    struct Arm {
        let centers, normals: [CGPoint]
        let paw: CGAffineTransform
        var radius:CGFloat {KuroRig.mimikyuArmWidth*0.5}
        init(_ p:Pose,_ side:CGFloat) {
            let a=p.root(side),b=p.control(side),c=side<0 ? p.left:p.right
            centers=(0...24).map{quad(a,b,c,CGFloat($0)/24)}
            normals=(0...24).map{step in
                let v=tangent(a,b,c,CGFloat(step)/24),length=max(0.001,hypot(v.x,v.y))
                return CGPoint(x:-v.y/length,y:v.x/length)
            }
            let v=tangent(a,b,c,1)
            paw=CGAffineTransform(translationX:c.x,y:c.y).rotated(by:atan2(v.y, v.x) - .pi / 2)
        }
        var outline:CGPath {
            let path=CGMutablePath()
            for i in 0...24 {let pt=offset(i,1);if i==0 {path.move(to:pt)}else{path.addLine(to:pt)}}
            for i in (0...24).reversed(){path.addLine(to:offset(i,-1))};path.closeSubpath();return path
        }
        func offset(_ i:Int,_ side:CGFloat)->CGPoint {CGPoint(x:centers[i].x+normals[i].x*radius*side,y:centers[i].y+normals[i].y*radius*side)}
        func edge(_ side:CGFloat)->CGPath {let path=CGMutablePath();path.move(to:offset(4,side));for i in 5...24{path.addLine(to:offset(i,side))};return path}
    }
    /// Linear two-stop fill in local coordinates. Both ends are padded, so a shape edge past either
    /// stop shows no seam — the tone is carried entirely by the gradient.
    struct GradientFill {let from:Int;let to:Int;let p0:CGPoint;let p1:CGPoint}
    struct Layer {let path:CGPath;let transform:CGAffineTransform;let color:Int;var stroke:CGFloat=0;var clip:CGPath?;var gradient:GradientFill?}
    struct Scene {
        var back=[Layer]();var front=[Layer]();var onKeys=[Layer]()
        var whiteBack=[Layer]();var whiteFront=[Layer]();var whiteOnKeys=[Layer]()
    }
    static func scene(_ p:Pose)->Scene {
        var out=Scene();let s=p.state
        func layer(_ path:CGPath,_ m:CGAffineTransform,_ color:Int,_ stroke:CGFloat=0,_ clip:CGPath?=nil)->Layer{Layer(path:path,transform:m,color:color,stroke:stroke,clip:clip)}
        func paint(_ layers:inout [Layer],_ path:CGPath,_ m:CGAffineTransform,_ color:Int,_ width:CGFloat=1.2){layers.append(layer(path,m,color));if width>0{layers.append(layer(path,m,MimikyuArt.inkColor,width))}}
        func shade(_ path:CGPath,_ m:CGAffineTransform,_ from:Int,_ to:Int,_ p0:CGPoint,_ p1:CGPoint,_ clip:CGPath){out.back.append(Layer(path:path,transform:m,color:from,stroke:0,clip:clip,gradient:GradientFill(from:from,to:to,p0:p0,p1:p1)))}
        let torso=p.torso.concatenating(p.body)
        let tail=p.tail.concatenating(p.body)
        let head=p.head.concatenating(p.body)
        // Paint all outer rims before their colour group, so overlaps retain a continuous silhouette.
        for (path,m,ink) in [(MimikyuArt.tail,tail,CGFloat(1.2)),(MimikyuArt.body,torso,1.2),
                              (MimikyuArt.leftEar,head,1.2),(MimikyuArt.rightEar,head,1.2),(MimikyuArt.head,head,1.3)] {
            var transform=m
            out.whiteBack.append(layer(path.copy(using:&transform)!, .identity,0xFFFFFF,
                                       2*KuroRig.mimikyuOutlineWidth+ink*KuroRig.mimikyuScale))
        }
        paint(&out.back,MimikyuArt.tail,tail,MimikyuArt.woodColor)
        out.back.append(Layer(path:MimikyuArt.tailShade,transform:tail,color:MimikyuArt.woodColor,stroke:0,clip:MimikyuArt.tail,
                              gradient:GradientFill(from:MimikyuArt.woodColor,to:MimikyuArt.woodDarkColor,
                                                    p0:CGPoint(x:168,y:172),p1:CGPoint(x:168,y:216))))
        out.back.append(layer(MimikyuArt.tailGrain,tail,MimikyuArt.woodDarkColor,0.8,MimikyuArt.tail))
        paint(&out.back,MimikyuArt.body,torso,MimikyuArt.clothColor)
        // Cream belly below the collar, then the cloth turning away along the left edge.
        shade(MimikyuArt.bodyBelly,torso,MimikyuArt.clothColor,MimikyuArt.lightColor,
              CGPoint(x:100,y:192),CGPoint(x:100,y:214),MimikyuArt.body)
        shade(MimikyuArt.bodyShade,torso,MimikyuArt.clothColor,MimikyuArt.bodyShadowColor,
              CGPoint(x:96,y:170),CGPoint(x:44,y:170),MimikyuArt.body)
        let gaze=CGAffineTransform(translationX:s.gaze.x*KuroRig.mimikyuBellyGazeX,y:s.gaze.y*KuroRig.mimikyuBellyGazeY).concatenating(torso)
        if s.closure>=KuroRig.mimikyuEyeClosedAt {
            out.back.append(layer(MimikyuArt.bellyLids,gaze,MimikyuArt.blackColor,1.2))
        } else {
            let blink=CGAffineTransform(translationX:0,y:KuroRig.mimikyuBellyBlinkY).scaledBy(x:1,y:max(0.04,1-s.closure)).translatedBy(x:0,y:-KuroRig.mimikyuBellyBlinkY).concatenating(gaze)
            out.back.append(layer(MimikyuArt.bellyEyes,blink,MimikyuArt.blackColor))
        }
        for (ear,tip) in [(MimikyuArt.leftEar,MimikyuArt.leftTip),(MimikyuArt.rightEar,MimikyuArt.rightTip)] {
            paint(&out.back,ear,head,MimikyuArt.headColor)
            out.back.append(layer(tip,head,MimikyuArt.blackColor,0,ear))
        }
        paint(&out.back,MimikyuArt.head,head,MimikyuArt.headColor,1.3)
        // The right cheek turns away, then the cream face basin lightens everything below the eyes.
        shade(MimikyuArt.headShade,head,MimikyuArt.headColor,MimikyuArt.shadowColor,
              CGPoint(x:112,y:140),CGPoint(x:152,y:140),MimikyuArt.head)
        shade(MimikyuArt.headLight,head,MimikyuArt.headColor,MimikyuArt.lightColor,
              CGPoint(x:100,y:146),CGPoint(x:100,y:168),MimikyuArt.head)
        let face=CGAffineTransform(translationX:s.yaw*KuroRig.mimikyuFaceDepth,y:s.pitch*KuroRig.mimikyuFaceDepth).concatenating(head)
        // These eyes are pigment on the disguise. The living eyes below the head blink and follow input.
        out.back.append(layer(MimikyuArt.leftEye,face,MimikyuArt.eyeInkColor,1.7))
        out.back.append(layer(MimikyuArt.rightEye,face,MimikyuArt.eyeInkColor,1.7))
        out.back.append(layer(MimikyuArt.leftCheek,face,MimikyuArt.cheekColor))
        out.back.append(layer(MimikyuArt.rightCheek,face,MimikyuArt.cheekColor))
        out.back.append(layer(MimikyuArt.cheekGrain,face,MimikyuArt.cheekLightColor))
        out.back.append(layer(MimikyuArt.mouth,face,MimikyuArt.inkColor,3.1))
        // Opposite winding cuts the cloth out of the arm layer: the roots are genuinely under the hem.
        let outside=CGMutablePath();outside.move(to:CGPoint(x:-1000,y:-1000));outside.addLine(to:CGPoint(x:-1000,y:1000));outside.addLine(to:CGPoint(x:1000,y:1000));outside.addLine(to:CGPoint(x:1000,y:-1000));outside.closeSubpath()
        outside.addPath(MimikyuArt.bodyHole,transform:p.torso)
        for side:CGFloat in [-1,1] {
            let arm=Arm(p,side)
            out.front.append(layer(arm.outline,p.body,MimikyuArt.blackColor,0,outside))
            let paw=arm.paw.concatenating(p.body)
            let clip=CGMutablePath();clip.addPath(outside,transform:arm.paw.inverted())
            out.front.append(layer(MimikyuArt.claw,paw,MimikyuArt.blackColor,0,clip))
            let rimWidth=2*KuroRig.mimikyuOutlineWidth/KuroRig.mimikyuScale
            out.whiteFront.append(layer(arm.outline,p.body,0xFFFFFF,rimWidth,outside))
            out.whiteFront.append(layer(MimikyuArt.claw,paw,0xFFFFFF,rimWidth,clip))
            if p.carry==0 {out.whiteOnKeys.append(layer(arm.outline,p.body,0xFFFFFF,rimWidth))}
            out.whiteOnKeys.append(layer(MimikyuArt.claw,paw,0xFFFFFF,rimWidth))
            if p.carry==0 {out.onKeys.append(layer(arm.outline,p.body,MimikyuArt.blackColor))}
            out.onKeys.append(layer(MimikyuArt.claw,paw,MimikyuArt.blackColor))
        }
        return out
    }
    static func dragHands(_ p:CatPhysics)->(left:CGPoint,right:CGPoint) {let pose=Pose(p);return(pose.left.applying(pose.body),pose.right.applying(pose.body))}
    static func draw(in ctx:CGContext,physics p:CatPhysics,keyboardDeck:CGPath,drawHeldPointer:(()->Void)?=nil) {
        let pose=Pose(p),scene=scene(pose);ctx.saveGState()
        let visible=CGMutablePath();visible.addRect(CGRect(origin:.zero,size:CatPhysics.canvasSize));visible.addPath(keyboardDeck)
        ctx.addPath(visible);ctx.clip(using:.evenOdd);draw(scene.whiteBack,in:ctx);draw(scene.back,in:ctx);ctx.restoreGState()
        drawHeldPointer?();ctx.saveGState()
        if pose.carry>0 {ctx.addPath(visible);ctx.clip(using:.evenOdd)}
        draw(scene.whiteFront,in:ctx);draw(scene.front,in:ctx);ctx.restoreGState()
        if !keyboardDeck.isEmpty {ctx.saveGState();ctx.addPath(keyboardDeck);ctx.clip();draw(scene.whiteOnKeys,in:ctx);draw(scene.onKeys,in:ctx);ctx.restoreGState()}
    }
    static func draw(_ layers:[Layer],in ctx:CGContext) {
        for layer in layers {
            ctx.saveGState();ctx.concatenate(layer.transform);ctx.setLineJoin(.round);ctx.setLineCap(.round)
            if let clip=layer.clip{ctx.addPath(clip);ctx.clip()}
            let rgb=layer.color;let color=CGColor(srgbRed:CGFloat((rgb>>16)&255)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
            if layer.stroke>0{
                ctx.addPath(layer.path);ctx.setStrokeColor(color);ctx.setLineWidth(layer.stroke);ctx.strokePath()
            }else if let g=layer.gradient,let grad=cachedGradient(g){
                ctx.saveGState();ctx.addPath(layer.path);ctx.clip()
                ctx.drawLinearGradient(grad,start:g.p0,end:g.p1,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
                ctx.restoreGState()
            }else{
                ctx.addPath(layer.path);ctx.setFillColor(color);ctx.fillPath()
            }
            ctx.restoreGState()
        }
    }
    private static var gradientCache:[String:CGGradient]=[:]
    private static func cachedGradient(_ g:GradientFill)->CGGradient? {
        let key="\(g.from)-\(g.to)"
        if let hit=gradientCache[key]{return hit}
        func color(_ rgb:Int)->CGColor{CGColor(srgbRed:CGFloat((rgb>>16)&255)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)}
        guard let grad=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:[color(g.from),color(g.to)] as CFArray,locations:[0,1]) else{return nil}
        gradientCache[key]=grad
        return grad
    }
    static func hitTest(point:CGPoint,physics p:CatPhysics)->CatHitZone? {
        let pose=Pose(p),q=point.applying(pose.body.inverted())
        let local=q.applying(pose.head.inverted())
        if MimikyuArt.head.contains(local)||MimikyuArt.leftEar.contains(local)||MimikyuArt.rightEar.contains(local){return .head}
        if MimikyuArt.body.contains(q.applying(pose.torso.inverted()))||MimikyuArt.tail.contains(q.applying(pose.tail.inverted())){return .body}
        for side:CGFloat in [-1,1]{let arm=Arm(pose,side);if arm.outline.contains(q)||MimikyuArt.claw.contains(q.applying(arm.paw.inverted())){return .body}}
        return nil
    }
    private static func ease(_ v:CGFloat)->CGFloat {let t=max(0,min(1,v));return t*t*(3-2*t)}
    private static func mix(_ a:CGPoint,_ b:CGPoint,_ t:CGFloat)->CGPoint {CGPoint(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t)}
    private static func quad(_ a:CGPoint,_ b:CGPoint,_ c:CGPoint,_ t:CGFloat)->CGPoint {let u=1-t;return CGPoint(x:u*u*a.x+2*u*t*b.x+t*t*c.x,y:u*u*a.y+2*u*t*b.y+t*t*c.y)}
    private static func tangent(_ a:CGPoint,_ b:CGPoint,_ c:CGPoint,_ t:CGFloat)->CGPoint {CGPoint(x:(1-t)*(b.x-a.x)+t*(c.x-b.x),y:(1-t)*(b.y-a.y)+t*(c.y-b.y))}
    private static func ellipse(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGPath {CGPath(ellipseIn:CGRect(x:x,y:y,width:w,height:h),transform:nil)}
}
