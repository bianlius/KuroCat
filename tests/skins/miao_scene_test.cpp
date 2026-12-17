#include "../../shared/MiaoScene.hpp"
#include <cassert>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>

int main(int argc, char** argv) {
    assert(argc == 2);
    using namespace kuroumiao;
    std::ofstream out(argv[1]);
    assert(out);
    out << std::setprecision(9);
    // Test the joint without the sticker stroke, across the fold and swing.
    for (int frame = 0; frame <= 20; ++frame) {
        for (float swing : {-1.f, 0.f, 1.f}) {
            State s;
            s.earFold = frame / 20.f;
            s.swing = swing;
            s.lift = std::abs(swing);
            s.tilt = -swing * .25f;
            const Pose pose(s);
            const auto head = pose.body * pose.torso * pose.head;
            for (float x : {60.f, 66.f, 72.f, 78.f, 122.f, 128.f, 134.f, 140.f}) {
                for (float y = 39; y <= 57; y += 1) {
                    assert(hitZone(head.map({x, y}), pose) == 1);
                }
            }
        }
    }
    // No stationary cheek fragments outside the neck. The jaw crease is
    // carried by the head and the collar must overlap it at every angle.
    for (float yaw : {-1.f, 0.f, 1.f})
    for (float pitch : {-1.f, 0.f, 1.f})
    for (float tilt : {-.25f, 0.f, .25f}) {
        State s;
        s.yaw = yaw; s.pitch = pitch; s.tilt = tilt;
        const Pose pose(s);
        const auto world = pose.body * pose.torso;
        for (float y = 107; y < 117; y += .5f) {
            for (float x = 54; x < 70; x += .5f) {
                assert(!containsPath(art::bodySilhouette, {x, y}));
                assert(!containsPath(art::bodySilhouette, {200-x, y}));
            }
        }
        for (float x = 80; x <= 120; x += 2) {
            assert(hitZone((world * pose.head).map({x, 120}), pose) == 1);
            for (float y = 110; y <= 129; y += 1) {
                assert(hitZone(world.map({x, y}), pose) != 0);
            }
        }
    }
    // The haunch owns the entire area below the tail, including the old
    // horizontal cut. It must remain solid even with the tail removed.
    for (float y = 154; y <= 160; y += .5f) {
        for (float x = 55; x <= 62; x += .5f) {
            assert(containsPath(art::bodySilhouette, {x, y}));
        }
    }
    int count = 0;
    for (float raw : {0.f, .25f, .5f, .75f, 1.f})
    for (float swing : {-1.f, 0.f, 1.f})
    for (float sleep : {0.f, .5f, 1.f})
    for (int action : {0, 1, 2}) {
        State s;
        s.lift = kurogengar::ease(raw);
        s.swing = swing;
        s.sleep = kurogengar::ease(sleep);
        s.closure = sleep * .92f;
        s.yaw = swing * .5f;
        s.pitch = sleep * .3f;
        s.tilt = .25f;
        s.earFold = .4f;
        if (action) { s.left = {132, 262}; s.right = {236, 258}; }
        if (action == 2) { s.left = {66, 251}; s.right = {257, 265}; }
        const Pose pose(s);
        const auto scene = kuroumiao::scene(pose);
        const auto world = pose.body * pose.torso;
        const auto headT = world * pose.head;
        const auto tailT = world * pose.tail;
        const auto leftEarT = headT * pose.leftEar;
        const auto rightEarT = headT * pose.rightEar;
        const auto pointer = pose.pointerTransform({72, 250});
        const auto keyboard = pose.keyboardTransform({216, 260});
        const auto leftArm = pose.arm(-1);
        const auto rightArm = pose.arm(1);

        // Rigid whole-body transform (the seated artwork itself never stretches).
        assert(std::abs(std::hypot(pose.body.a, pose.body.b) - kurorig::MiaoScale) < .001f);
        assert(std::abs(std::hypot(pose.body.c, pose.body.d) - kurorig::MiaoScale) < .001f);
        assert(std::abs(pose.body.a * pose.body.c + pose.body.b * pose.body.d) < .001f);
        for (auto m : {pointer, keyboard}) {
            assert(std::abs(std::hypot(m.a, m.b) - 1) < .001f);
            assert(std::abs(std::hypot(m.c, m.d) - 1) < .001f);
        }

        // Articulated layer counts: tail 6, torso 7 (with chest fluff), ears 12,
        // head 15, eyes (5 each open / 1 closed), forelimbs 8 each.
        assert(scene.back.size() == (s.closure >= kurorig::MiaoEyeClosedAt ? 41u : 50u));
        assert(scene.front.size() == 16u);
        // Sticker rim: tail, torso, two ears, head rim, both split forelimbs.
        assert(scene.whiteBack.size() == 9u);
        assert(scene.whiteOnKeys.size() == 4u);
        for (const auto& layer : scene.whiteBack) {
            assert(layer.stroke == 2 * kurorig::MiaoOutlineWidth);
            assert(layer.color == 0xFFFFFFu);
        }
        for (const auto& layer : scene.whiteOnKeys) {
            assert(layer.stroke == 2 * kurorig::MiaoOutlineWidth);
            assert(layer.color == 0xFFFFFFu);
        }
        const auto tinted = kuroumiao::scene(pose, 0x1F2328u);
        assert(!tinted.whiteBack.empty() && tinted.whiteBack[0].color == 0x1F2328u);

        // Forelimbs: the shoulder follows the chest while the shaft stretches
        // along the arm axis (width stays constant); the paw stays rigid and stays
        // attached to the shaft end.
        for (int i = 0; i < 2; ++i) {
            const float side = i == 0 ? -1.0f : 1.0f;
            const auto arm = i == 0 ? leftArm : rightArm;
            const auto root = kuroumiao::armRoot(side);
            const auto w0 = kuroumiao::armWristRest(side);
            const auto p0 = kuroumiao::armPawRest(side);
            const float dx = w0.x - root.x, dy = w0.y - root.y;
            const float len = std::hypot(dx, dy);
            const float ux = dx / len, uy = dy / len;
            const auto v0 = kuroumiao::Point{-uy, ux};
            assert(std::hypot(arm.axis.x - ux, arm.axis.y - uy) < .001f);
            assert(std::hypot(arm.lateral.x - v0.x, arm.lateral.y - v0.y) < .001f);
            assert(std::abs(arm.restLen - len) < .001f);
            // The shoulder stays on the resting contour. Sample both edges
            // through the bend, including the transition to the straight shaft.
            const auto section = [&](float along, float across) {
                return kuroumiao::Point{root.x + ux * along - uy * across,
                                        root.y + uy * along + ux * across};
            };
            for (float n : {-10.f, 10.f}) {
                const auto pin = section(-kurorig::MiaoArmBendLimit, n);
                const auto q = arm.map(pin);
                assert(std::hypot(q.x - pin.x, q.y - pin.y) < .001f);
            }
            for (int step = 0; step <= 12; ++step) {
                const float along = -arm.bend + (2 * arm.bend) * step / 12;
                const auto a = arm.map(section(along, -9)), b = arm.map(section(along, 9));
                assert(std::abs(std::hypot(b.x - a.x, b.y - a.y) - 18) < .002f);
                for (float n : {-9.f, 9.f}) {
                    const auto point = section(along, n);
                    const auto back = arm.inverseMap(arm.map(point));
                    assert(std::hypot(back.x - point.x, back.y - point.y) < .003f);
                }
            }
            // Shaft keeps constant width: lateral offsets are preserved by the warp.
            const float sProbe = arm.shoulderZone + arm.shoulderBlend + 8;
            const auto center = arm.map({root.x + ux * sProbe, root.y + uy * sProbe});
            const auto sidePoint = arm.map({root.x + ux * sProbe + v0.x, root.y + uy * sProbe + v0.y});
            const float width = std::hypot(sidePoint.x - center.x, sidePoint.y - center.y);
            assert(std::abs(width - 1.0f) < .001f);
            // Axial stretch is bounded and never shrinks the limb below its rest length.
            const float stretch = arm.shaftLen / arm.restLen;
            assert(stretch >= kurorig::MiaoArmMinStretch - .001f);
            assert(stretch <= kurorig::MiaoArmMaxStretch + .001f);
            const auto warpedWrist = arm.map(w0);
            const float wristAngle = std::atan2(uy, ux) + arm.angle;
            assert(std::hypot(warpedWrist.x - (root.x + arm.shaftLen * std::cos(wristAngle)),
                              warpedWrist.y - (root.y + arm.shaftLen * std::sin(wristAngle))) < .002f);
            // Paw is rigid (no stretch).
            assert(std::abs(std::hypot(arm.lower.a, arm.lower.b) - 1) < .001f);
            assert(std::abs(std::hypot(arm.lower.c, arm.lower.d) - 1) < .001f);
            assert(std::abs(arm.lower.a * arm.lower.c + arm.lower.b * arm.lower.d) < .001f);
            // Shaft end and paw cut share the same wrist point, so no seam opens.
            const auto pawCut = arm.lower.map(w0);
            assert(std::hypot(warpedWrist.x - pawCut.x, warpedWrist.y - pawCut.y) < .002f);
            for (float offset : {-7.f, 7.f}) {
                const kuroumiao::Point edge{w0.x + offset, w0.y};
                const auto upper = arm.map(edge), lower = arm.lower.map(edge);
                assert(std::hypot(upper.x - lower.x, upper.y - lower.y) < .002f);
            }
            // Rest pose is the exact traced artwork.
            if (!action && raw == 0.f) {
                assert(std::hypot(warpedWrist.x - w0.x, warpedWrist.y - w0.y) < .001f);
                const auto pawAt = arm.lower.map(p0);
                assert(std::hypot(pawAt.x - p0.x, pawAt.y - p0.y) < .001f);
                for (const auto& cmd : kuroumiao::art::leftArmUpperSilhouette) {
                    if (cmd.op != 'M' && cmd.op != 'L') continue;
                    const auto p = arm.map({cmd.v[0], cmd.v[1]});
                    assert(std::hypot(p.x - cmd.v[0], p.y - cmd.v[1]) < .002f);
                }
                const auto back = arm.inverseMap(arm.map(p0));
                assert(std::hypot(back.x - p0.x, back.y - p0.y) < .002f);
            }
            // Reaching clamps the target so the arm never stretches past its limit.
            const float offX = p0.x - w0.x, offY = p0.y - w0.y;
            const float pawOffset = std::hypot(offX, offY);
            const float beta = std::atan2(offY, offX) - std::atan2(dy, dx);
            const float maxLen = len * kurorig::MiaoArmMaxStretch;
            const float maxReach = std::sqrt(maxLen * maxLen + pawOffset * pawOffset
                                             + 2 * maxLen * pawOffset * std::cos(beta));
            const auto pawAt = arm.lower.map(p0);
            const float reachLen = std::hypot(pawAt.x - root.x, pawAt.y - root.y);
            assert(reachLen <= maxReach + .02f);
            if (action && raw == 0.f && sleep == 0.f) {
                assert(reachLen > len * 1.4f);
                const auto target = side < 0 ? pose.left : pose.right;
                const float targetDist = std::hypot(target.x - root.x, target.y - root.y);
                assert(std::abs(reachLen - std::min(targetDist, maxReach)) < .05f);
            }
            // The inverse warp round-trips the paw centre in every pose.
            const auto roundTrip = arm.inverseMap(arm.map(p0));
            assert(std::hypot(roundTrip.x - p0.x, roundTrip.y - p0.y) < .02f);
        }

        // Eyes: open iris layers or visible closed lids depending on closure.
        bool closedLids = false;
        int openIris = 0;
        for (const auto& layer : scene.back) {
            if (layer.stroke == 1.8f && layer.path.size() == kuroumiao::art::closedEyes.size() &&
                layer.color == kuroumiao::art::inkColor) closedLids = true;
            if (layer.stroke == 0 && layer.color == kuroumiao::art::irisColor) openIris += 1;
        }
        if (s.closure >= kurorig::MiaoEyeClosedAt) {
            assert(closedLids && openIris == 0);
        } else {
            assert(openIris == 2 && !closedLids);
        }

        // Hit zones follow the articulated head, ears, torso, tail and limbs.
        assert(kuroumiao::hitZone(headT.map({100, 80}), pose) == 1);
        assert(kuroumiao::hitZone(headT.map({100, 110}), pose) == 1);
        assert(kuroumiao::hitZone(leftEarT.map({50, 25}), pose) == 1);
        assert(kuroumiao::hitZone(world.map({100, 170}), pose) == 2);
        assert(kuroumiao::hitZone(tailT.map({30, 100}), pose) == 2);
        assert(kuroumiao::hitZone(world.map({250, 10}), pose) == 0);
        const auto leftPawAt = world.map(leftArm.lower.map(kuroumiao::armPawRest(-1)));
        assert(kuroumiao::hitZone(leftPawAt, pose) == 2);

        // Every part stays inside the canvas in every pose.
        const auto checkBounds = [&](const kuroumiao::Path& path, const kuroumiao::Matrix& m) {
            for (const auto& cmd : path) {
                const int n = cmd.op == 'C' ? 6 : cmd.op == 'Q' ? 4 : (cmd.op == 'M' || cmd.op == 'L') ? 2 : 0;
                for (int i = 0; i < n; i += 2) {
                    const auto p = m.map({cmd.v[i], cmd.v[i + 1]});
                    assert(p.x > 0 && p.x < kurorig::CanvasWidth);
                    assert(p.y > 0 && p.y < kurorig::CanvasHeight);
                }
            }
        };
        const auto checkArmBounds = [&](const kuroumiao::Path& path, const kuroumiao::ArmTransform& arm) {
            for (const auto& cmd : path) {
                const int n = cmd.op == 'C' ? 6 : cmd.op == 'Q' ? 4 : (cmd.op == 'M' || cmd.op == 'L') ? 2 : 0;
                for (int i = 0; i < n; i += 2) {
                    const auto p = world.map(arm.map({cmd.v[i], cmd.v[i + 1]}));
                    assert(p.x > 0 && p.x < kurorig::CanvasWidth);
                    assert(p.y > 0 && p.y < kurorig::CanvasHeight);
                }
            }
        };
        checkBounds(kuroumiao::art::headSilhouette, headT);
        checkBounds(kuroumiao::art::headRim, headT);
        checkBounds(kuroumiao::art::bodySilhouette, world);
        checkBounds(kuroumiao::art::tailSilhouette, tailT);
        checkBounds(kuroumiao::art::leftEarSilhouette, leftEarT);
        checkBounds(kuroumiao::art::rightEarSilhouette, rightEarT);
        checkArmBounds(kuroumiao::art::leftArmUpperSilhouette, leftArm);
        checkBounds(kuroumiao::art::leftArmLowerSilhouette, world * leftArm.lower);
        checkArmBounds(kuroumiao::art::rightArmUpperSilhouette, rightArm);
        checkBounds(kuroumiao::art::rightArmLowerSilhouette, world * rightArm.lower);

        if (raw == 1) {
            const auto grip = pose.body.map({kurorig::MiaoArtGripX, kurorig::MiaoArtGripY});
            assert(std::hypot(grip.x - kurorig::SeatX, grip.y - kurorig::MiaoCanvasGripY) < .001f);
        }
        out << raw << ' ' << swing << ' ' << sleep << ' ' << action;
        for (auto m : {pose.body, pose.torso, pose.head, pose.tail, pose.leftEar, pose.rightEar, pointer, keyboard,
                       leftArm.lower, rightArm.lower})
            for (float v : {m.a, m.b, m.c, m.d, m.tx, m.ty}) out << ' ' << v;
        for (const auto& arm : {leftArm, rightArm}) {
            const auto shoulder = arm.map(arm.root);
            for (float v : {arm.root.x, arm.root.y, arm.axis.x, arm.axis.y, arm.lateral.x, arm.lateral.y,
                            arm.shoulderZone, arm.shoulderBlend, arm.restLen, arm.shaftLen, arm.angle, arm.shaftScale, arm.bend, shoulder.x, shoulder.y})
                out << ' ' << v;
        }
        out << ' ' << pose.left.x << ' ' << pose.left.y << ' ' << pose.right.x << ' ' << pose.right.y;
        out << '\n';
        ++count;
    }
    std::cout << "PASS: " << count << " traced seated Miao poses, split limbs, closed lids, hit zones, canvas bounds and device sizes\n";
}
