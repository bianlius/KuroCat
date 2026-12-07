#pragma once
#include "GengarArt.hpp"
#include "CharacterHeadTurn.hpp"
#include "Rig.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <optional>
#include <utility>

namespace kurogengar {
struct Point { float x = 0, y = 0; };
struct Matrix {
    float a=1,b=0,c=0,d=1,tx=0,ty=0;
    Point map(Point p) const { return {a*p.x+c*p.y+tx,b*p.x+d*p.y+ty}; }
    Matrix operator*(const Matrix& r) const {
        return {a*r.a+c*r.b,b*r.a+d*r.b,a*r.c+c*r.d,b*r.c+d*r.d,
                a*r.tx+c*r.ty+tx,b*r.tx+d*r.ty+ty};
    }
    Matrix inverse() const {
        const float det=a*d-b*c;
        return {d/det,-b/det,-c/det,a/det,(c*ty-d*tx)/det,(b*tx-a*ty)/det};
    }
    static Matrix translate(float x,float y) { return {1,0,0,1,x,y}; }
    static Matrix scale(float x,float y) { return {x,0,0,y,0,0}; }
    static Matrix rotate(float t) { return {std::cos(t),std::sin(t),-std::sin(t),std::cos(t),0,0}; }
};
inline Point mix(Point a,Point b,float t) { return {a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t}; }
inline float ease(float x) { x=std::clamp(x,0.0f,1.0f);return x*x*(3-2*x); }
struct State {
    float lift=0,swing=0,vertical=0,bodyShift=0,bodyTilt=0,dizzy=0,yaw=0,pitch=0,tilt=0,time=0,closure=0;
    Point left{164,235},right{204,235},gaze{};
    Point leftTarget{164,235}, rightTarget{204,235};
    bool leftHoldingPen = false;
    template<class Physics> static State from(const Physics& p) {
        State s;
        s.lift=ease(p.scruffDrag.value);s.swing=std::clamp(p.scruffSwing.value,-1.0f,1.0f);
        s.vertical=std::clamp(p.scruffSwingY.value,-1.0f,1.0f);
        s.bodyShift=p.bodyShiftX.value;s.bodyTilt=p.bodyTilt.value;s.dizzy=p.dizzyIntensity.value;
        s.yaw=p.headYaw.value;s.pitch=p.headPitch.value;s.tilt=p.headTilt.value;s.time=p.time;
        s.closure=std::clamp(p.effectiveEyeClosure(),0.0f,1.0f);
        auto l=p.leftPaw.point(),r=p.rightPaw.point(),g=p.eyeGaze.point();
        s.left={l.x,l.y};s.right={r.x,r.y};s.gaze={g.x,g.y};
        s.leftTarget = {p.leftPaw.x.target, p.leftPaw.y.target};
        s.rightTarget = {p.rightPaw.x.target, p.rightPaw.y.target};
        s.leftHoldingPen = p.leftPawOnMouse && p.isTabletActive;
        return s;
    }
};
struct Arm;
struct Pose {
    Matrix body,torso,face;
    Point left,right;
    State state;
    float leftKeyReach, rightKeyReach;
    explicit Pose(State s):state(s) {
        using namespace kurorig;
        const auto overKeys = [](Point point) {
            return ease((point.x - GengarKeyboardApproachX) / GengarKeyboardApproachWidth)
                * ease((point.y - GengarKeyboardApproachY) / GengarKeyboardApproachDepth);
        };
        leftKeyReach = s.leftHoldingPen ? 0 : std::max(overKeys(s.leftTarget), overKeys(s.left));
        rightKeyReach = std::max(overKeys(s.rightTarget), overKeys(s.right));
        const auto seated=Matrix::translate(SeatX+s.bodyShift,SeatY+GengarSeatOffsetY)
            *Matrix::rotate((s.bodyTilt*0.4f-s.dizzy*0.15f)*(1-s.lift))
            *Matrix::scale(GengarScale,GengarScale)*Matrix::translate(-GengarArtCenterX,-GengarArtSeatY);
        const auto features = CharacterHeadTurn(s.yaw, s.pitch, s.lift).offset(GengarHeadDepth, GengarHeadDepth);
        const auto grip=seated.map({GengarArtCenterX,GengarArtGripY});
        const auto target=mix(grip,{SeatX,GengarCanvasGripY},s.lift);
        body=Matrix::translate(target.x,target.y)*Matrix::rotate(s.swing*s.lift*0.16f)
            *Matrix::translate(-grip.x,-grip.y)*seated;
        torso=Matrix::translate(GengarArtCenterX,GengarArtGripY)*Matrix::scale(1,1+s.lift*0.055f)
            *Matrix::translate(-GengarArtCenterX,-GengarArtGripY);
        // The forehead and torso share a silhouette. Move the face over that surface.
        face=Matrix::translate(GengarArtCenterX+s.yaw*4+features.x,
            GengarFaceCenterY+s.pitch*2+std::sin(s.time*2.1f)*0.35f+features.y)
            *Matrix::rotate(s.tilt*0.18f)*Matrix::translate(-GengarArtCenterX,-GengarFaceCenterY);
        left=wrist(s.left,{164,235},-1,GengarWristY);right=wrist(s.right,{204,235},1,GengarKeyboardWristY);
    }
    Point wrist(Point paw,Point rest,float side,float y) const {
        using namespace kurorig;
        float reach=ease(std::min(1.0f,std::hypot(paw.x-rest.x,paw.y-rest.y)/10));
        Point seated=mix({100+side*GengarIdleWristSpread,GengarIdleWristY},body.inverse().map(paw),reach);
        return mix(seated,{100+side*GengarWristSpread-state.swing*4,y+state.vertical*4},state.lift);
    }
    Matrix foot(float side) const {
        using namespace kurorig;
        const float seated = 1 - state.lift;
        const float spread = GengarFootSpread + seated * GengarFootSeatSpread;
        const float y = GengarFootY + state.lift * GengarFootDrop - seated * GengarFootSeatRise;
        const float angle = GengarFootTilt + state.lift * GengarFootLiftTilt + seated * GengarFootSeatTurn;
        return Matrix::translate(100 + side * spread, y) * Matrix::rotate(side * angle)
            * Matrix::scale(side * (1 - state.lift * GengarFootLiftNarrow), 1);
    }
    Matrix device(Point desk,Point hand,float angle) const {
        Point target=mix(desk,hand,state.lift);
        return Matrix::translate(target.x,target.y)*Matrix::rotate((angle+state.swing*0.23f)*state.lift)*Matrix::translate(-desk.x,-desk.y);
    }
    Arm arm(float side) const;
};
inline Point pupilCenter(float eyeX, Point gaze) {
    using namespace kurorig;
    const float dx = gaze.x * GengarPupilTravelX;
    const float inward = eyeX == GengarLeftEyeX ? dx : -dx;
    const float browLimit = GengarPupilMinY + inward * GengarPupilBrowSlope;
    return {eyeX + dx, std::max(browLimit, GengarEyeY + gaze.y * GengarPupilTravelY)};
}
struct FillFade {
    float startY, endY, startOpacity;
    Path overlap;
};
/// Linear two-stop fill in local (pre-transform) coordinates. Ends are padded, so a shape whose
/// edge sits past either stop shows no seam.
struct FillGradient {
    Point p0, p1;
    uint32_t color0 = 0, color1 = 0;
};
struct Layer {
    Path path;
    Matrix transform;
    uint32_t color=0;
    float outline=0,stroke=0;
    Path clip;
    std::optional<FillFade> fade;
    std::optional<FillGradient> gradient;
};
struct Scene { std::vector<Layer> back,front; };
inline Path ellipse(float x,float y,float w,float h) {
    float rx=w/2,ry=h/2,cx=x+rx,cy=y+ry,k=0.55228475f;
    return {{'M',{cx+rx,cy}},{'C',{cx+rx,cy+k*ry,cx+k*rx,cy+ry,cx,cy+ry}},
            {'C',{cx-k*rx,cy+ry,cx-rx,cy+k*ry,cx-rx,cy}},
            {'C',{cx-rx,cy-k*ry,cx-k*rx,cy-ry,cx,cy-ry}},
            {'C',{cx+k*rx,cy-ry,cx+rx,cy-k*ry,cx+rx,cy}},{'Z',{}}};
}
inline Path transformed(Path path, Matrix matrix) {
    for(auto& command:path) {
        const int count=command.op=='C'?6:command.op=='Q'?4:command.op=='M'||command.op=='L'?2:0;
        for (int i = 0; i < count; i += 2) {
            const auto point = matrix.map({command.v[i], command.v[i + 1]});
            command.v[i] = point.x;
            command.v[i + 1] = point.y;
        }
    }
    return path;
}
inline Path translated(Path path, float x, float y) {
    return transformed(std::move(path), Matrix::translate(x, y));
}
struct Arm {
    struct Section {
        Point center, normal;
        Point at(float offset) const { return {center.x + offset * normal.x, center.y + offset * normal.y}; }
    };

    static constexpr int Steps = 20;
    std::array<Section, Steps + 1> sections;
    float side;
    float typing, shadeStartY;

    Arm(Point wrist, float side, float typing = 0)
        : side(side), typing(typing) {
        using namespace kurorig;
        shadeStartY = GengarShoulderY + (GengarKeyboardArmShadeY - GengarShoulderY) * typing;
        const Point start{GengarArtCenterX + side * GengarShoulderSpread, GengarShoulderY};
        // The whole arm points along the line from the fixed shoulder to the wrist.
        const float angle = std::atan2(wrist.x - start.x, wrist.y - start.y) * typing;
        const Point down{std::sin(angle), std::cos(angle)};
        const Point end{wrist.x + down.x * GengarArmClawJoinY, wrist.y + down.y * GengarArmClawJoinY};
        const float lead = std::max(1.0f, end.y - start.y) * GengarArmControlHeight;
        const Point relaxed{start.x + side * GengarArmShoulderBend, start.y + lead};
        const Point aligned{start.x + down.x * lead, start.y + down.y * lead};
        const Point shoulder = mix(relaxed, aligned, typing);
        const Point forearm{end.x - down.x * lead, end.y - down.y * lead};
        // Both silhouettes are fixed offsets from the same centerline.
        for (int step = 0; step <= Steps; ++step) {
            const float t = float(step) / Steps, u = 1 - t;
            const auto cubic = [=](float a, float b, float c, float d) {
                return u*u*u*a + 3*u*u*t*b + 3*u*t*t*c + t*t*t*d;
            };
            const auto tangent = [=](float a, float b, float c, float d) {
                return u*u*(b-a) + 2*u*t*(c-b) + t*t*(d-c);
            };
            const float dx = tangent(start.x, shoulder.x, forearm.x, end.x);
            const float dy = tangent(start.y, shoulder.y, forearm.y, end.y);
            const float length = std::hypot(dx, dy);
            sections[step] = {{cubic(start.x, shoulder.x, forearm.x, end.x),
                               cubic(start.y, shoulder.y, forearm.y, end.y)},
                              {side * dy / length, -side * dx / length}};
        }
    }

    Path outline() const {
        const float halfWidth = kurorig::GengarArmHalfWidth;
        Path path = outerEdge();
        const auto& join = sections.back();
        const Matrix claws{-join.normal.x * halfWidth, -join.normal.y * halfWidth,
                           -side * join.normal.y, side * join.normal.x, join.center.x, join.center.y};
        for (auto it = art::hand.begin() + 1; it != art::hand.end(); ++it) {
            auto command = *it;
            const int count = command.op == 'C' ? 6 : command.op == 'Q' ? 4 : 2;
            for (int i = 0; i < count; i += 2) {
                const auto point = claws.map({command.v[i], command.v[i+1]});
                command.v[i] = point.x;
                command.v[i+1] = point.y;
            }
            path.push_back(command);
        }
        for (int step = Steps - 1; step >= 0; --step) {
            const auto point = sections[step].at(-halfWidth);
            path.push_back({'L', {point.x, point.y}});
        }
        path.push_back({'Z', {}});
        return path;
    }

    Path edge(float width) const {
        const float halfWidth = kurorig::GengarArmHalfWidth;
        Path path = outerEdge();
        for (int step = Steps; step >= 0; --step) {
            const float t = float(step) / Steps;
            const float taper = std::min({1.0f, t * 4, (1 - t) * 6});
            const auto point = sections[step].at(halfWidth - width * taper);
            path.push_back({'L', {point.x, point.y}});
        }
        path.push_back({'Z', {}});
        return path;
    }

private:
    Path outerEdge() const {
        Path path;
        path.reserve(2 * sections.size() + art::hand.size());
        for (const auto& section : sections) {
            const auto point = section.at(kurorig::GengarArmHalfWidth);
            path.push_back({path.empty() ? 'M' : 'L', {point.x, point.y}});
        }
        return path;
    }
};
inline Arm Pose::arm(float side) const {
    const float seated = 1 - state.lift;
    const float keyReach = side < 0 ? leftKeyReach : rightKeyReach;
    return {side < 0 ? left : right, side, keyReach * seated};
}
inline uint32_t mixRGB(uint32_t start, uint32_t end, float amount) {
    uint32_t rgb = 0;
    for (int shift : {16, 8, 0}) {
        const int a = (start >> shift) & 255;
        const int b = (end >> shift) & 255;
        const auto channel = static_cast<uint32_t>(std::lround(a + (b - a) * amount));
        rgb |= channel << shift;
    }
    return rgb;
}
inline Scene scene(const Pose& p) {
    constexpr uint32_t ink=art::inkColor;
    Scene result;
    const auto& s=p.state;
    auto add=[](std::vector<Layer>& out,const Path& path,Matrix m,uint32_t color,
                float outline=0,float stroke=0,const Path* clip=nullptr) {
        out.push_back({path,m,color,outline,stroke,clip ? *clip : Path{},std::nullopt});
    };
    const Matrix torso=p.body*p.torso;
    const float seated = 1 - s.lift;
    const Path body = art::posedBody(seated);
    add(result.back,body,torso,art::bodyColor);
    add(result.back,art::posedRightSideShadow(seated),torso,art::shadowColor,0,0,&body);
    add(result.back,art::posedBellyShadow(seated),torso,art::shadowColor,0,0,&body);
    add(result.back,art::crestLight,torso,art::highlightColor,0,0,&body);
    add(result.back,art::cheekLight,torso,art::highlightColor,0,0,&body);
    // Expose only the soles at the base of the body.
    const Path footOutline = art::posedFoot(seated);
    const Path footShadow = art::posedFootShadow(seated);
    const Path footLight = art::posedFootLight(seated);
    const uint32_t heelColor = mixRGB(art::shadowColor, art::footSeatShadowColor, seated);
    for(float side:{-1.0f,1.0f}) {
        const Matrix foot=torso*p.foot(side);
        add(result.back,footOutline,foot,art::footColor);
        add(result.back,footShadow,foot,heelColor,0,0,&footOutline);
        if (seated > 0) {
            add(result.back,footOutline,foot,art::footSeatEdgeColor,0,kurorig::GengarFootSeatEdgeWidth * seated);
            Path light = footLight;
            if (side > 0) for (auto& command : light) for (int index : {0, 2, 4}) command.v[index] *= -1;
            add(result.back,light,foot,art::footLightColor,0,0,&footOutline);
        } else {
            add(result.back,footLight,foot*Matrix::scale(side>0?-1:1,1),art::footLightColor);
        }
    }
    for(float side:{-1.0f,1.0f}) {
        const Arm arm = p.arm(side);
        add(result.front,arm.outline(),p.body,art::bodyColor);
        if (arm.typing > 0) {
            const float shoulderY = kurorig::GengarTypingShoulderFadeY;
            result.front.back().fade = FillFade{shoulderY, shoulderY + kurorig::GengarTypingShoulderFadeDepth,
                                                1 - arm.typing, transformed(body, p.torso)};
        }
        const float width=side<0?kurorig::GengarArmLeftLightWidth:kurorig::GengarArmRightShadowWidth;
        add(result.front,arm.edge(width),p.body,side<0?art::highlightColor:art::shadowColor);
        if (arm.typing > 0) {
            result.front.back().fade = FillFade{arm.shadeStartY, arm.shadeStartY + kurorig::GengarKeyboardArmShadeDepth,
                                                1 - arm.typing, {}};
        }
    }
    const Matrix face = p.body * p.face;
    for(int index=0;index<2;++index) {
        float x=index?kurorig::GengarRightEyeX:kurorig::GengarLeftEyeX;
        const float y=kurorig::GengarEyeY;
        const Path& eye=index?art::rightEye:art::leftEye;
        if(s.closure>=kurorig::GengarEyeClosedAt) {
            add(result.front,index?art::rightLid:art::leftLid,face,ink,0,1.7f);
            continue;
        }
        Matrix m=face*Matrix::translate(x,y)*Matrix::scale(1,std::max(0.15f,1-s.closure))*Matrix::translate(-x,-y);
        add(result.front,eye,m,art::eyeColor,1.05f);
        add(result.front,index?art::rightEyeShadow:art::leftEyeShadow,m,art::eyeShadowColor,0,0,&eye);
        if(index==0) add(result.front,art::eyeGlint,m,art::toothColor,0,0,&eye);
        const Point pupil = pupilCenter(x, s.gaze);
        add(result.front,translated(art::pupil,pupil.x,pupil.y),m,art::pupilColor,0,0,&eye);
        add(result.front,ellipse(pupil.x-0.5f,pupil.y-1.8f,1.3f,4),m,art::toothColor,0,0,&eye);
    }
    if (s.closure < kurorig::GengarEyeClosedAt) {
        const Path grin = art::posedGrin(ease(s.closure / kurorig::GengarEyeClosedAt));
        add(result.front,grin,face,art::toothColor,0.55f);
        add(result.front,art::toothShadow,face,art::toothShadeColor,0,0,&grin);
        add(result.front,art::teeth,face,art::toothLineColor,0,1,&grin);
    }
    add(result.front,art::smile,face,ink,0,1.05f);
    return result;
}
inline bool contains(const Path& path,Point p) {
    std::vector<Point> polygon;Point current{},start{};
    for(const auto& command:path) {
        auto v=command.v;
        if(command.op=='M') { current=start={v[0],v[1]};polygon.push_back(current); }
        else if(command.op=='L') { current={v[0],v[1]};polygon.push_back(current); }
        else if(command.op=='C'||command.op=='Q') {
            const bool cubic=command.op=='C';Point end=cubic?Point{v[4],v[5]}:Point{v[2],v[3]};
            for(int step=1;step<=16;++step) {
                float t=step/16.0f,u=1-t;
                polygon.push_back(cubic?Point{u*u*u*current.x+3*u*u*t*v[0]+3*u*t*t*v[2]+t*t*t*end.x,
                                               u*u*u*current.y+3*u*u*t*v[1]+3*u*t*t*v[3]+t*t*t*end.y}
                                       :Point{u*u*current.x+2*u*t*v[0]+t*t*end.x,u*u*current.y+2*u*t*v[1]+t*t*end.y});
            }
            current=end;
        } else if(command.op=='Z') { current=start;polygon.push_back(current); }
    }
    bool inside=false;
    if(polygon.empty()) return false;
    for(size_t i=0,j=polygon.size()-1;i<polygon.size();j=i++) {
        auto a=polygon[i],b=polygon[j];
        if((a.y>p.y)!=(b.y>p.y) && p.x<(b.x-a.x)*(p.y-a.y)/(b.y-a.y)+a.x) inside=!inside;
    }
    return inside;
}
inline int hitZone(Point canvas,const Pose& pose) {
    Point p=(pose.body*pose.torso).inverse().map(canvas);
    const float seated = 1 - pose.state.lift;
    if(contains(art::posedBody(seated),p)) return p.y<kurorig::GengarHeadHitY?1:2;
    const Path foot = art::posedFoot(seated);
    for(float side:{-1.0f,1.0f}) if(contains(foot,pose.foot(side).inverse().map(p))) return 2;
    const auto armPoint=pose.body.inverse().map(canvas);
    if(contains(pose.arm(-1).outline(),armPoint)||contains(pose.arm(1).outline(),armPoint)) return 2;
    return 0;
}
} // namespace kurogengar
