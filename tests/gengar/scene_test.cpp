#include "../../shared/GengarScene.hpp"
#include <cassert>
#include <fstream>
#include <iomanip>
#include <iostream>
int main(int argc,char** argv) {
    assert(argc==2);std::ofstream out(argv[1]);out<<std::setprecision(9);int count=0;
    for(float raw:{0.0f,0.25f,0.5f,0.75f,1.0f}) for(float swing:{-1.0f,0.0f,1.0f})
    for(float vertical:{-1.0f,0.0f,1.0f}) for(int action:{0,1}) {
        kurogengar::State s;s.lift=kurogengar::ease(raw);s.swing=swing;s.vertical=vertical;
        s.yaw=swing*0.5f;s.pitch=vertical*0.3f;s.tilt=0.25f;s.time=1.2f;
        if(action){s.left={78,252};s.right={240,268};}
        kurogengar::Pose pose(s);auto scene=kurogengar::scene(pose);
        for(const auto* layers:{&scene.back,&scene.front}) {
            for(auto color:{kurogengar::art::highlightColor,kurogengar::art::shadowColor}) {
                assert(std::any_of(layers->begin(),layers->end(),[color](const auto& layer){return layer.color==color;}));
            }
        }
        const auto left=pose.body.map(pose.left),right=pose.body.map(pose.right);
        for (float side : {-1.0f, 1.0f}) {
            const auto arm = pose.arm(side);
            const auto outline = arm.outline();
            const auto halfWidth = kurorig::GengarArmHalfWidth;
            for (int step = 3; step <= kurogengar::Arm::Steps - 3; ++step) {
                const auto& section = arm.sections[step];
                for (float edge : {-1.0f, 1.0f}) {
                    assert(kurogengar::contains(outline, section.at(edge * (halfWidth - 0.5f))));
                    assert(!kurogengar::contains(outline, section.at(edge * (halfWidth + 0.5f))));
                }
            }
        }
        assert(kurogengar::hitZone(left,pose)==2&&kurogengar::hitZone(right,pose)==2);
        if(raw==1){auto p=pose.body.map({100,kurorig::GengarArtGripY});assert(std::hypot(p.x-kurorig::SeatX,p.y-kurorig::GengarCanvasGripY)<0.001f);}
        for(const auto& layers:{scene.back,scene.front})for(const auto& layer:layers)for(const auto& c:layer.path)for(float v:c.v)assert(std::isfinite(v));
        auto head=pose.body.map({100,95});assert(kurogengar::hitZone(head,pose)==1);
        const auto leftFoot=pose.body*pose.torso*pose.foot(-1),rightFoot=pose.body*pose.torso*pose.foot(1);
        for(auto foot:{leftFoot,rightFoot})assert(kurogengar::hitZone(foot.map({3,10}),pose)==2);
        assert(kurogengar::hitZone({10,10},pose)==0);
        auto device=pose.device({216,260},right,0.26f);
        assert(std::abs(std::hypot(device.a,device.b)-1)<0.0001f);
        auto target=device.map({216,260});auto expected=kurogengar::mix({216,260},right,s.lift);
        assert(std::hypot(target.x-expected.x,target.y-expected.y)<0.001f);
        out<<raw<<' '<<swing<<' '<<vertical<<' '<<action;
        for(auto m:{pose.body,pose.face,leftFoot,rightFoot})for(float v:{m.a,m.b,m.c,m.d,m.tx,m.ty})out<<' '<<v;
        out<<' '<<left.x<<' '<<left.y<<' '<<right.x<<' '<<right.y<<'\n';++count;
    }
    for (float tilt : {-0.12f, 0.12f}) {
        for (float x : {110.0f, 170.0f, 230.0f, 280.0f}) {
            for (float y : {243.0f, 265.0f, 285.0f}) {
                kurogengar::State state;
                state.left = state.right = {x, y};
                state.bodyTilt = tilt;
                const kurogengar::Pose pose(state);
                for (float side : {-1.0f, 1.0f}) {
                    const auto arm = pose.arm(side);
                    const auto hand = arm.sections.back();
                    const auto a = pose.body.map(hand.at(-kurorig::GengarArmHalfWidth));
                    const auto b = pose.body.map(hand.at(kurorig::GengarArmHalfWidth));
                    assert(std::abs(a.y - b.y) < 0.001f);
                    assert(std::abs(std::abs(b.x - a.x) - 2 * kurorig::GengarArmHalfWidth * kurorig::GengarScale) < 0.001f);
                    const float targetX = pose.body.map(side < 0 ? pose.left : pose.right).x;
                    for (int step = kurogengar::Arm::Steps - 8; step <= kurogengar::Arm::Steps; ++step) {
                        const auto& section = arm.sections[step];
                        assert(std::abs(pose.body.map(section.center).x - targetX) < 0.001f);
                    }
                    float distance = std::abs(pose.body.map(arm.sections.front().center).x - targetX);
                    for (const auto& section : arm.sections) {
                        const float next = std::abs(pose.body.map(section.center).x - targetX);
                        assert(next <= distance + 0.001f);
                        distance = next;
                    }
                    assert(distance < 0.001f);
                }
            }
        }
    }
    kurogengar::State approach;
    approach.left = {167.4f, 236.2f};
    approach.leftTarget = {197.97f, 264.5f};
    const kurogengar::Pose approachPose(approach);
    const auto earlyArm = approachPose.arm(-1);
    assert(std::abs(earlyArm.sections.back().center.x - earlyArm.sections[kurogengar::Arm::Steps - 8].center.x) < 0.001f);
    std::cout<<"PASS: "<<count<<" shared Gengar poses, hits, finite artwork and unchanged device sizes\n";
    std::cout<<"PASS: Both hands stay straight for inner and outer keys with body tilt\n";
}
