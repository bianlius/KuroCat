#pragma once
#include "MimikyuArt.hpp"
#include "Rig.hpp"

// Original vector artwork; only the general path/matrix primitives are shared with other characters.
namespace kuromimikyu {
using kurogengar::Point; using kurogengar::Matrix; using kurogengar::Path; using kurogengar::Layer;
using kurogengar::ellipse; using kurogengar::mix; using kurogengar::ease; using kurogengar::transformed;
struct State : kurogengar::State {
    float sleep=0,fold=0,leftReach=0,rightReach=0;
    bool leftTyping=false,rightTyping=false,leftOnMouse=false,tablet=false;
    Point leftDesk{},rightDesk{};
    template<class Physics> static State from(const Physics& p,Point keyboardGrip) {
        State s;static_cast<kurogengar::State&>(s)=kurogengar::State::from(p);
        s.sleep=ease(p.lieIntensity.value);s.fold=p.earFold.value;
        s.leftReach=ease(p.leftPawReach.value);s.rightReach=ease(p.rightPawReach.value);
        s.leftTyping=p.leftPawTyping;s.rightTyping=p.rightPawTyping;s.leftOnMouse=p.leftPawOnMouse;
        s.tablet=p.isTabletActive;
        s.rightDesk=keyboardGrip;
        const auto offset=p.mouseOffset.point();
        if(p.isTabletActive){const auto desk=Physics::tabletQuadPoint(.62f,.12f);s.leftDesk={desk.x,desk.y};}
        else s.leftDesk={Physics::MouseBaseCenter.x+offset.x,Physics::MouseBaseCenter.y+offset.y-10};
        return s;
    }
};
inline Point quad(Point a,Point b,Point c,float t) {float u=1-t;return {u*u*a.x+2*u*t*b.x+t*t*c.x,u*u*a.y+2*u*t*b.y+t*t*c.y};}
inline Point tangent(Point a,Point b,Point c,float t) {return {(1-t)*(b.x-a.x)+t*(c.x-b.x),(1-t)*(b.y-a.y)+t*(c.y-b.y)};}
struct Pose {
    State state;Matrix body,torso,head,tail;Point left,right;float grasp,carry;
    explicit Pose(State s):state(s) {
        using namespace kurorig;
        grasp=ease(s.lift/MimikyuPickupReachEnd);
        carry=ease((s.lift-MimikyuPickupReachEnd)/(1-MimikyuPickupReachEnd));
        auto seated=Matrix::translate(SeatX+MimikyuSeatOffsetX+s.bodyShift,MimikyuSeatY)*Matrix::rotate(s.bodyTilt*MimikyuBodyTiltGain*(1-s.lift))
            *Matrix::scale(MimikyuScale,MimikyuScale)*Matrix::translate(-MimikyuArtCenterX,-MimikyuArtSeatY);
        const Point grip=seated.map({MimikyuArtCenterX,MimikyuArtGripY});
        const Point pin=mix(grip,{SeatX,MimikyuCanvasGripY},s.lift);
        body=Matrix::translate(pin.x,pin.y)*Matrix::rotate(s.swing*s.lift*MimikyuSwingGain)*Matrix::translate(-grip.x,-grip.y)*seated;
        torso=Matrix::translate(MimikyuArtCenterX,MimikyuArtSeatY)*Matrix::scale(1,1+s.lift*MimikyuTorsoStretch-s.sleep*MimikyuSleepBodySquash)*Matrix::translate(-MimikyuArtCenterX,-MimikyuArtSeatY);
        const auto offset=CharacterHeadTurn(s.yaw,s.pitch,s.lift).offset(MimikyuHeadDepth,MimikyuHeadDepth);
        head=Matrix::translate(MimikyuArtCenterX+offset.x,MimikyuHeadCenterY+s.sleep*MimikyuSleepHeadDrop+offset.y)
            *Matrix::rotate(s.tilt*MimikyuHeadTiltGain)*Matrix::translate(-MimikyuArtCenterX,-MimikyuHeadCenterY);
        tail=Matrix::translate(MimikyuTailRootX,MimikyuTailRootY)
            *Matrix::rotate(std::sin(s.time*1.7f)*MimikyuTailWagGain*(1-s.sleep)+s.sleep*MimikyuTailSleepAngle+s.swing*s.lift*.08f)
            *Matrix::translate(-MimikyuTailRootX,-MimikyuTailRootY);
        left=wrist(s.left,{164,235},-1);right=wrist(s.right,{204,235},1);
    }
    Point wrist(Point paw,Point rest,float side) const {
        using namespace kurorig;
        const float reach=std::max(side<0?state.leftReach:state.rightReach,ease(std::hypot(paw.x-rest.x,paw.y-rest.y)/MimikyuReachDistance))*(1-state.sleep);
        Point idle{MimikyuArtCenterX+side*MimikyuIdleWristX,MimikyuIdleWristY};
        const Point target=body.inverse().map(paw);
        Point seat=mix(idle,target,reach);
        const auto desk=side<0?state.leftDesk:state.rightDesk;
        const bool mouse=side<0&&!state.tablet;
        const auto hanging=body.map({MimikyuArtCenterX+side*(mouse?MimikyuMouseHangingWristX:MimikyuHangingWristX)-state.swing*MimikyuWristSwing,(mouse?MimikyuMouseHangingWristY:MimikyuHangingWristY)+state.vertical*MimikyuWristVertical});
        auto hand=mix(mix(body.map(seat),desk,grasp),hanging,carry);
        if(side>0&&carry>0)hand.y=desk.y+(MimikyuKeyboardCarryY-desk.y)*ease(carry/MimikyuKeyboardLoweringEnd);
        return body.inverse().map(hand);
    }
    Point root(float side) const {return torso.map({kurorig::MimikyuArtCenterX+side*kurorig::MimikyuRootX,kurorig::MimikyuRootY});}
    Point control(float side) const {
        const auto a=root(side),b=side<0?left:right;
        const bool typing=side<0?state.leftTyping:state.rightTyping;
        // The reach spring restores the relaxed bend after the key is released.
        const float straight=typing?1.f:(side<0&&state.leftOnMouse?0.f:(side<0?state.leftReach:state.rightReach));
        const float bend=kurorig::MimikyuArmBend*(1-state.lift)*(1-straight);
        const Point relaxed{(a.x+b.x)*.5f+side*bend,(a.y+b.y)*.5f+bend*.4f};
        if(side>=0||state.tablet||grasp==0)return relaxed;
        // The forearm arrives tangent to the mouse axis rather than turning sideways at the wrist.
        const float angle=kurorig::MimikyuMouseAxisAngle+(kurorig::MimikyuMouseCarryAngle+state.swing*kurorig::MimikyuDeviceSwingGain)*carry;
        const auto root=body.map(a),wrist=body.map(b);
        const float length=std::hypot(wrist.x-root.x,wrist.y-root.y)*.5f;
        const auto aligned=body.inverse().map({wrist.x+std::sin(angle)*length,wrist.y-std::cos(angle)*length});
        return mix(relaxed,aligned,grasp);
    }
    Matrix device(Point desk,Point hand,float angle,float swingGain=kurorig::MimikyuDeviceSwingGain) const {
        const auto target=carry>0?hand:desk;
        return Matrix::translate(target.x,target.y)*Matrix::rotate((angle+state.swing*swingGain)*carry)*Matrix::translate(-desk.x,-desk.y);
    }
    Matrix keyboardTransform() const {return device(state.rightDesk,body.map(right),kurorig::MimikyuKeyboardCarryAngle,kurorig::MimikyuKeyboardSwingGain);}
    Matrix pointerTransform() const {return device(state.leftDesk,body.map(left),state.tablet?kurorig::MimikyuPointerCarryAngle:kurorig::MimikyuMouseCarryAngle);}
};
struct Arm {
    std::array<Point,25> centers,normals;float radius=kurorig::MimikyuArmWidth*.5f;Matrix paw;
    Arm(const Pose& p,float side) {
        const auto a=p.root(side),b=p.control(side),c=side<0?p.left:p.right;
        for(int i=0;i<=24;++i) {float t=i/24.f;centers[i]=quad(a,b,c,t);const auto v=tangent(a,b,c,t);float len=std::max(.001f,std::hypot(v.x,v.y));normals[i]={-v.y/len,v.x/len};}
        const auto v=tangent(a,b,c,1);paw=Matrix::translate(c.x,c.y)*Matrix::rotate(std::atan2(v.y,v.x)-1.570796327f);
    }
    Path outline() const {
        Path out;
        for(int i=0;i<=24;++i) {const auto p=Point{centers[i].x+normals[i].x*radius,centers[i].y+normals[i].y*radius};out.push_back({i?'L':'M',{p.x,p.y}});}
        for(int i=24;i>=0;--i) {const auto p=Point{centers[i].x-normals[i].x*radius,centers[i].y-normals[i].y*radius};out.push_back({'L',{p.x,p.y}});}
        out.push_back({'Z',{}});return out;
    }
    Path edge(float side) const {Path out;for(int i=4;i<=24;++i){auto p=Point{centers[i].x+normals[i].x*radius*side,centers[i].y+normals[i].y*radius*side};out.push_back({i==4?'M':'L',{p.x,p.y}});}return out;}
};
struct Scene {std::vector<Layer> back,front,onKeys,whiteBack,whiteFront,whiteOnKeys;};
inline Scene scene(const Pose& p) {
    using namespace kurorig;Scene out;const auto& s=p.state;
    auto add=[](std::vector<Layer>& layers,const Path& path,Matrix m,uint32_t color,float stroke=0,const Path* clip=nullptr){layers.push_back({path,m,color,0,stroke,clip?*clip:Path{},std::nullopt});};
    auto paint=[&](std::vector<Layer>& layers,const Path& path,Matrix m,uint32_t color,float width=1.2f){add(layers,path,m,color);if(width>0)add(layers,path,m,art::inkColor,width);};
    // The reference cloth is flat two-tone with a narrow soft rim. Eight shrinking strokes of the
    // boundary reproduce that ramp; the clip is the silhouette minus the cream region, so the rim
    // only ever paints over the tan side and never mirrors back into the cream.
    auto soften=[&](const Path& edge,Matrix m,const Path& silhouette,const Path& hole){
        Path clip=silhouette;clip.insert(clip.end(),hole.begin(),hole.end());
        for(const auto& stroke:art::clothRamp) add(out.back,edge,m,stroke.color,stroke.width,&clip);
    };
    const auto torso=p.body*p.torso,tail=p.body*p.tail,head=p.body*p.head;
    auto rim=[&](const Path& path,Matrix transform,float ink){
        add(out.whiteBack,transformed(path,transform),{},0xFFFFFF,2*MimikyuOutlineWidth+ink*MimikyuScale);
    };
    rim(art::tail,tail,1.2f);rim(art::body,torso,1.2f);
    rim(art::leftEar,head,1.2f);rim(art::rightEar,head,1.2f);rim(art::head,head,1.3f);
    paint(out.back,art::tail,tail,art::woodColor);
    add(out.back,art::tailGrain,tail,art::woodDarkColor,.8f,&art::tail);
    // Flat tan cloth, a cream belly dome under the collar, then the rim last so the outline keeps
    // its full width wherever the cream reaches the silhouette.
    add(out.back,art::body,torso,art::clothColor);
    add(out.back,art::bodyBelly,torso,art::lightColor,0,&art::body);
    soften(art::bodyEdge,torso,art::body,art::bodyBasinHole);
    add(out.back,art::body,torso,art::inkColor,1.2f);
    const auto gaze=torso*Matrix::translate(s.gaze.x*MimikyuBellyGazeX,s.gaze.y*MimikyuBellyGazeY);
    if(s.closure>=MimikyuEyeClosedAt) add(out.back,art::bellyLids,gaze,art::blackColor,1.2f);
    else {
        const auto blink=gaze*Matrix::translate(0,MimikyuBellyBlinkY)*Matrix::scale(1,std::max(.04f,1-s.closure))*Matrix::translate(0,-MimikyuBellyBlinkY);
        add(out.back,art::bellyEyes,blink,art::blackColor);
    }
    for(const auto& pair:{std::make_pair(&art::leftEar,&art::leftTip),std::make_pair(&art::rightEar,&art::rightTip)}) {
        paint(out.back,*pair.first,head,art::headColor);add(out.back,*pair.second,head,art::blackColor,0,pair.first);
    }
    // The reference cloth is two flat tones: the whole disguise is tan, and only the lower-left of
    // the face plus the belly dome turn to cream. No third tone, no turning-away band.
    add(out.back,art::head,head,art::headColor);
    add(out.back,art::headLight,head,art::lightColor,0,&art::head);
    soften(art::headEdge,head,art::head,art::headBasinHole);
    add(out.back,art::head,head,art::inkColor,1.3f);
    const auto face=head*Matrix::translate(s.yaw*MimikyuFaceDepth,s.pitch*MimikyuFaceDepth);
    add(out.back,art::leftEye,face,art::eyeInkColor,1.7f);add(out.back,art::rightEye,face,art::eyeInkColor,1.7f);
    add(out.back,art::leftCheek,face,art::cheekColor);add(out.back,art::rightCheek,face,art::cheekColor);
    add(out.back,art::cheekGrain,face,art::cheekLightColor);
    add(out.back,art::mouth,face,art::inkColor,3.1f);
    Path outside={{'M',{-1000,-1000}},{'L',{-1000,1000}},{'L',{1000,1000}},{'L',{1000,-1000}},{'Z',{}}};
    const auto hole=transformed(art::bodyHole,p.torso);outside.insert(outside.end(),hole.begin(),hole.end());
    for(float side:{-1.f,1.f}) {
        const Arm arm(p,side);add(out.front,arm.outline(),p.body,art::blackColor,0,&outside);
        const auto clip=transformed(outside,arm.paw.inverse());
        add(out.front,art::claw,p.body*arm.paw,art::blackColor,0,&clip);
        const float rimWidth=2*MimikyuOutlineWidth/MimikyuScale;
        add(out.whiteFront,arm.outline(),p.body,0xFFFFFF,rimWidth,&outside);
        add(out.whiteFront,art::claw,p.body*arm.paw,0xFFFFFF,rimWidth,&clip);
        if(p.carry==0)add(out.whiteOnKeys,arm.outline(),p.body,0xFFFFFF,rimWidth);
        add(out.whiteOnKeys,art::claw,p.body*arm.paw,0xFFFFFF,rimWidth);
        if(p.carry==0)add(out.onKeys,arm.outline(),p.body,art::blackColor);
        add(out.onKeys,art::claw,p.body*arm.paw,art::blackColor);
    }
    return out;
}
inline int hitZone(Point canvas,const Pose& pose) {
    const auto q=pose.body.inverse().map(canvas),local=pose.head.inverse().map(q);
    if(kurogengar::contains(art::head,local)||kurogengar::contains(art::leftEar,local)||kurogengar::contains(art::rightEar,local))return 1;
    if(kurogengar::contains(art::body,pose.torso.inverse().map(q))||kurogengar::contains(art::tail,pose.tail.inverse().map(q)))return 2;
    for(float side:{-1.f,1.f})if(kurogengar::contains(Arm(pose,side).outline(),q)||kurogengar::contains(art::claw,Arm(pose,side).paw.inverse().map(q)))return 2;
    return 0;
}
} // namespace kuromimikyu
