#include "../../shared/GengarScene.hpp"
#include <cassert>
#include <fstream>
#include <iomanip>
#include <iostream>

static void checkStraightArm(const kurogengar::Arm& arm, kurogengar::Point wrist) {
    const auto start = arm.sections.front().center;
    assert(start.x == kurorig::GengarArtCenterX + arm.side * kurorig::GengarShoulderSpread);
    assert(start.y == kurorig::GengarShoulderY);
    const float length = std::hypot(wrist.x - start.x, wrist.y - start.y);
    const float dx = (wrist.x - start.x) / length, dy = (wrist.y - start.y) / length;
    const float halfWidth = kurorig::GengarArmHalfWidth;
    for (const auto& section : arm.sections) {
        const float x = section.center.x - start.x, y = section.center.y - start.y;
        assert(std::abs(x * dy - y * dx) < 0.001f);
        assert(std::abs(section.normal.x * dx + section.normal.y * dy) < 0.001f);
        const auto a = section.at(-halfWidth), b = section.at(halfWidth);
        assert(std::abs(std::hypot(b.x - a.x, b.y - a.y) - 2 * halfWidth) < 0.001f);
    }
    const auto& join = arm.sections.back();
    const float offset = kurorig::GengarArmClawJoinY;
    assert(std::hypot(join.center.x - wrist.x - dx * offset, join.center.y - wrist.y - dy * offset) < 0.001f);
}

static void checkRelaxedArm(const kurogengar::Arm& arm, kurogengar::Point wrist) {
    assert(arm.typing == 0);
    const kurogengar::Arm relaxed(wrist, arm.side);
    for (int step = 0; step <= kurogengar::Arm::Steps; ++step) {
        const auto& a = arm.sections[step];
        const auto& b = relaxed.sections[step];
        assert(a.center.x == b.center.x && a.center.y == b.center.y);
        assert(a.normal.x == b.normal.x && a.normal.y == b.normal.y);
    }
}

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
        out<<' '<<left.x<<' '<<left.y<<' '<<right.x<<' '<<right.y;
        const kurogengar::Point gaze{swing * 0.7f, vertical * 0.7f};
        for (float x : {kurorig::GengarLeftEyeX, kurorig::GengarRightEyeX}) {
            const auto pupil = kurogengar::pupilCenter(x, gaze);
            const auto& eye = x == kurorig::GengarLeftEyeX ? kurogengar::art::leftEye : kurogengar::art::rightEye;
            assert(kurogengar::contains(eye, {pupil.x, pupil.y + 4.5f}));
            out << ' ' << pupil.x << ' ' << pupil.y;
        }
        out << '\n';
        ++count;
    }
    for (float tilt : {-0.12f, 0.12f}) {
        for (float x : {110.0f, 170.0f, 230.0f, 280.0f}) {
            for (float y : {243.0f, 265.0f, 285.0f}) {
                for (bool left : {true, false}) {
                    kurogengar::State state;
                    (left ? state.left : state.right) = {x, y};
                    state.bodyTilt = tilt;
                    const kurogengar::Pose pose(state);
                    checkStraightArm(pose.arm(left ? -1 : 1), left ? pose.left : pose.right);
                    checkRelaxedArm(pose.arm(left ? 1 : -1), left ? pose.right : pose.left);
                }
            }
        }
    }
    kurogengar::State look;
    look.yaw = 1;
    look.pitch = -0.5f;
    const kurogengar::Pose lookPose(look);
    assert(lookPose.face.tx > 8 && lookPose.face.ty < -2);
    assert(lookPose.face.a == 1 && lookPose.face.d == 1);
    const auto turned = kurogengar::scene(lookPose).back.front().path;
    const auto front = kurogengar::scene(kurogengar::Pose(kurogengar::State{})).back.front().path;
    assert(turned.size() == front.size());
    for (size_t i = 0; i < front.size(); ++i) {
        assert(turned[i].op == front[i].op && turned[i].v == front[i].v);
    }
    look.lift = 1;
    assert(kurogengar::Pose(look).face.tx == 4);

    kurogengar::State approach;
    approach.left = {167.4f, 236.2f};
    approach.leftTarget = {197.97f, 264.5f};
    const kurogengar::Pose approachPose(approach);
    checkStraightArm(approachPose.arm(-1), approachPose.left);
    checkRelaxedArm(approachPose.arm(1), approachPose.right);
    kurogengar::State mixed;
    mixed.left = {78, 252};
    mixed.right = {222, 265};
    const kurogengar::Pose mixedPose(mixed);
    checkRelaxedArm(mixedPose.arm(-1), mixedPose.left);
    checkStraightArm(mixedPose.arm(1), mixedPose.right);
    const auto halfClosedGrin = kurogengar::art::posedGrin(0.5f);
    assert(kurogengar::contains(halfClosedGrin, {95, 100}));
    assert(!kurogengar::contains(halfClosedGrin, {95, 105}));
    for (float closure : {0.0f, kurorig::GengarEyeClosedAt / 2, kurorig::GengarEyeClosedAt, 1.0f}) {
        kurogengar::State expression;
        expression.closure = closure;
        const auto layers = kurogengar::scene(kurogengar::Pose(expression)).front;
        const bool hasTeeth = std::any_of(layers.begin(), layers.end(), [](const auto& layer) {
            return layer.color == kurogengar::art::toothLineColor && layer.stroke > 0;
        });
        assert(hasTeeth == (closure < kurorig::GengarEyeClosedAt));
        assert(layers.back().path.front().v == kurogengar::art::smile.front().v);
    }
    std::cout<<"PASS: "<<count<<" shared Gengar poses, hits, finite artwork and unchanged device sizes\n";
    std::cout<<"PASS: Pressing arms stay straight while idle and mouse arms keep their own poses\n";
    std::cout<<"PASS: The Gengar mouth narrows and hides teeth at the same closure as its eyes\n";
}
