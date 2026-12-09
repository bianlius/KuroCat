#include "../../shared/MimikyuScene.hpp"
#include <cassert>
#include <fstream>
#include <iomanip>
#include <iostream>
static void checkStraight(const kuromimikyu::Pose& p,float side) {
    using namespace kuromimikyu;
    const Arm arm(p,side);const auto a=arm.centers.front(),b=arm.centers.back();
    const float dx=b.x-a.x,dy=b.y-a.y,length=std::hypot(dx,dy);assert(length>.001f);
    for(const auto q:arm.centers)assert(std::abs((q.x-a.x)*dy-(q.y-a.y)*dx)/length<.0001f);
    const auto wrist=arm.paw.map({0,0}),tip=arm.paw.map({0,1});
    assert(((tip.x-wrist.x)*dx+(tip.y-wrist.y)*dy)/length>.9999f);
}
int main(int argc,char** argv) {
    assert(argc==2);std::ofstream out(argv[1]);out<<std::setprecision(10);int count=0;
    using namespace kuromimikyu;
    for(float raw:{0.f,.25f,.5f,.75f,1.f})for(float swing:{-1.f,0.f,1.f})for(float vertical:{-1.f,0.f,1.f})
    for(float sleep:{0.f,.5f,1.f})for(int action:{0,1}) {
        State s;s.lift=ease(raw);s.swing=swing;s.vertical=vertical;s.sleep=ease(sleep);
        s.yaw=swing*.6f;s.pitch=vertical*.5f;s.gaze={swing*.8f,vertical*.8f};s.tilt=.2f;s.time=1.2f;s.closure=sleep;
        s.leftDesk={78,248};s.rightDesk={109+172*kurorig::MimikyuKeyboardGripU,242};
        if(action){s.left={78,252};s.right={240,268};s.leftReach=s.rightReach=1;s.leftOnMouse=true;s.rightTyping=true;}
        const Pose p(s);auto layers=scene(p);
        assert(!layers.back.empty()&&layers.front.size()==4);
        if(raw==1){auto grip=p.body.map({100,kurorig::MimikyuArtGripY});assert(std::hypot(grip.x-kurorig::SeatX,grip.y-kurorig::MimikyuCanvasGripY)<.001f);}
        for(float side:{-1.f,1.f}) {
            const Arm arm(p,side);const auto root=p.torso.inverse().map(arm.centers[0]);
            assert(kurogengar::contains(art::body,root)&&root.y>kurorig::MimikyuArtSeatY-25);
            for(int i=0;i<=24;++i){auto n=arm.normals[i];assert(std::abs(std::hypot(n.x,n.y)-1)<.0001f);
                auto a=p.body.map({arm.centers[i].x+n.x*arm.radius,arm.centers[i].y+n.y*arm.radius});
                auto b=p.body.map({arm.centers[i].x-n.x*arm.radius,arm.centers[i].y-n.y*arm.radius});
                assert(std::abs(std::hypot(a.x-b.x,a.y-b.y)-kurorig::MimikyuArmWidth*kurorig::MimikyuScale)<.0001f);
            }
            const auto hand=p.body.map(side<0?p.left:p.right);assert(hitZone(hand,p)==2);
            if(side>0&&action)checkStraight(p,side);
        }
        int neckOverlap=0;
        for(float x=80;x<=120;x+=4)for(float y=160;y<=252;y+=4) {
            const Point q{x,y};
            if(kurogengar::contains(art::head,p.head.inverse().map(q))&&kurogengar::contains(art::body,p.torso.inverse().map(q)))++neckOverlap;
        }
        assert(neckOverlap>=4&&"Head detached from the cloth body");
        const auto tailRoot=p.tail.map({art::tail[0].v[0],art::tail[0].v[1]});
        assert(kurogengar::contains(art::body,p.torso.inverse().map(tailRoot))&&"Wooden tail detached from the body");
        const auto center=(p.body*p.head).map({100,125});assert(hitZone(center,p)==1);
        assert(hitZone({5,310},p)==0);
        for(const auto* list:{&layers.back,&layers.front})for(const auto& layer:*list)for(auto cmd:layer.path)for(float v:cmd.v)assert(std::isfinite(v));
        out<<raw<<' '<<swing<<' '<<vertical<<' '<<sleep<<' '<<action;
        for(auto m:{p.body,p.torso,p.head,p.tail,p.keyboardTransform(),p.pointerTransform(),p.face,p.bellyEyes})for(float v:{m.a,m.b,m.c,m.d,m.tx,m.ty})out<<' '<<v;
        if(p.carry>0) {
            const Arm arm(p,-1);const auto paw=p.body*arm.paw;
            const auto wrist=paw.map({0,0}),finger=paw.map({0,1});
            const auto axis=p.pointerTransform()*Matrix::rotate(kurorig::MimikyuMouseAxisAngle);
            const auto origin=axis.map({0,0}),forward=axis.map({0,1});
            const float dx=forward.x-origin.x,dy=forward.y-origin.y;
            assert(((finger.x-wrist.x)*dx+(finger.y-wrist.y)*dy)/std::hypot(finger.x-wrist.x,finger.y-wrist.y)>.9999f);
            const auto mouse=p.pointerTransform()*Matrix::translate(s.leftDesk.x,s.leftDesk.y+10)*Matrix::rotate(.22f);
            for(const Point tip:std::array<Point,3>{{{-8,12},{-3,15},{3,13}}}) {
                const auto q=mouse.inverse().map(paw.map(tip));
                assert(q.x*q.x/(13.5f*13.5f)+q.y*q.y/(16.5f*16.5f)<1&&"Fingers leave the mouse shell");
            }
            for(auto pair:{std::make_pair(p.keyboardTransform().map(s.rightDesk),p.body.map(p.right)),std::make_pair(p.pointerTransform().map(s.leftDesk),p.body.map(p.left))})
                assert(std::hypot(pair.first.x-pair.second.x,pair.first.y-pair.second.y)<.0001f);
            assert(layers.onKeys.size()==2&&layers.whiteOnKeys.size()==2);
        } else {
            const auto grip=p.keyboardTransform().map(s.rightDesk);
            assert(std::hypot(grip.x-s.rightDesk.x,grip.y-s.rightDesk.y)<.0001f);
        }
        for(auto q:{p.left,p.right,p.root(-1),p.root(1),p.control(-1),p.control(1)})out<<' '<<q.x<<' '<<q.y;
        for(const auto* list:{&layers.whiteBack,&layers.whiteFront,&layers.whiteOnKeys})for(const auto& layer:*list) {
            assert(layer.color==0xFFFFFF&&layer.stroke>0);
            const auto m=layer.transform;
            for(float v:{m.a,m.b,m.c,m.d,m.tx,m.ty,layer.stroke,layer.path.front().v[0],layer.path.front().v[1]})out<<' '<<v;
        }
        for(const auto& layer:layers.whiteFront)
            assert(std::abs(layer.stroke*std::hypot(layer.transform.a,layer.transform.b)-2*kurorig::MimikyuOutlineWidth)<.0001f);
        out<<'\n';++count;
    }
    State s;s.rightReach=1;const Pose p(s);const auto hand=p.body.map(p.right);
    assert(std::hypot(hand.x-204,hand.y-235)<.0001f);
    int typingCount=0;
    for(float tilt:{-.12f,0.f,.12f})for(float side:{-1.f,1.f})for(float reach:{0.f,.25f,.5f,.75f,1.f})
    for(float x:{110.f,164.f,204.f,240.f,280.f})for(float y:{238.f,252.f,268.f,290.f}) {
        State keyed;keyed.bodyTilt=tilt;
        if(side<0){keyed.leftTyping=true;keyed.leftReach=ease(reach);keyed.left={x,y};}
        else{keyed.rightTyping=true;keyed.rightReach=ease(reach);keyed.right={x,y};}
        const Pose keyPose(keyed);checkStraight(keyPose,side);++typingCount;
    }
    using namespace kurorig;
    assert(MimikyuBellyGazeX>=4.f&&MimikyuBellyGazeY>=3.f&&MimikyuBellyGazeDownY>=8.f
           &&"Eye travel is too subtle to read");
    int gazeCases=0;
    for(float gx:{-1.f,0.f,1.f})for(float gy:{-1.f,0.f,1.f}) {
        State s;s.gaze={gx,gy};const Pose p(s);
        const auto living=p.torsoWorld.inverse()*p.bellyEyes;
        const float wantY=gy*(gy>=0.f?MimikyuBellyGazeDownY:MimikyuBellyGazeY);
        assert(std::abs(living.tx-gx*MimikyuBellyGazeX)<.00001f);
        assert(std::abs(living.ty-wantY)<.00001f);
        State still=s;still.gaze={0,0};const Pose neutral(still);
        assert(p.face.a==neutral.face.a&&p.face.b==neutral.face.b&&p.face.c==neutral.face.c
               &&p.face.d==neutral.face.d&&p.face.tx==neutral.face.tx&&p.face.ty==neutral.face.ty
               &&"Painted eyes must not follow the gaze");
        for(const auto* eye:{&art::leftEye,&art::rightEye})for(const auto& cmd:*eye)if(cmd.op!='Z')
            assert(kurogengar::contains(art::head,{cmd.v[0],cmd.v[1]})&&"Painted eyes leave the disguise");
        for(const auto& cmd:art::bellyEyes)if(cmd.op!='Z')
            assert(kurogengar::contains(art::body,living.map({cmd.v[0],cmd.v[1]}))&&"Living eyes leave the cloth");
        ++gazeCases;
    }
    State typing;typing.gaze={0,.78f};const Pose typed(typing);
    const auto typingEyes=typed.torsoWorld.inverse()*typed.bellyEyes;
    assert(typingEyes.ty>=6.5f&&"Typing still looks too slightly downward");
    std::cout<<"PASS: "<<gazeCases<<" gaze directions and keyboard typing keep the living eyes on the cloth with the painted eyes fixed\n";
    std::cout<<"PASS: Mimikyu C++ scene "<<count<<" poses, bottom roots, fixed-width hands, hit tests, scruff pin and rest-position key\n";
    std::cout<<"PASS: "<<typingCount<<" keyboard reaches retain a straight shaft and aligned hand\n";
}
