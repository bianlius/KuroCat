#include "../../shared/UmbreonScene.hpp"
#include <cassert>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>

// Check the rendered outside edge itself. A smooth centerline alone does
// not remove the corner inherited from the seated shoulder silhouette.
static void checkMouseShoulder() {
    using namespace kuroumbreon;
    for (Point mouse : {Point{66, 251}, Point{80, 255}, Point{94, 259}}) {
        State state;
        state.left = mouse;
        const Pose pose(state);
        const auto arm = pose.arm(-1);
        const auto layers = scene(pose);
        const auto& path = layers.front.front().path;
        const auto ring = arm.map({78.5f, 157.83f});
        Point prev{};
        float lastAngle = 0;
        int segments = 0;
        // Left exterior runs from the chest towards the marking in reverse.
        for (auto it = path.rbegin(); it != path.rend(); ++it) {
            if (it->op == 'Z') continue;
            const Point q{it->v[0], it->v[1]};
            if (q.y >= ring.y) break;
            if (prev.y != 0) {
                const float heading = std::atan2(prev.x - q.x, q.y - prev.y);
                if (segments > 0) assert(std::abs(heading - lastAngle) < 0.10f);
                lastAngle = heading;
                ++segments;
            }
            prev = q;
        }
        assert(segments >= 12);
    }
}

int main(int argc, char** argv) {
    assert(argc == 2);
    checkMouseShoulder();
    std::ofstream out(argv[1]);
    assert(out);
    out << std::setprecision(9);
    int count = 0;
    for (float raw : {0.f, .25f, .5f, .75f, 1.f})
    for (float swing : {-1.f, 0.f, 1.f})
    for (float sleep : {0.f, .5f, 1.f})
    for (int action : {0, 1, 2}) {
        kuroumbreon::State s;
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
        const kuroumbreon::Pose pose(s);
        const auto scene = kuroumbreon::scene(pose);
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
        assert(std::abs(std::hypot(pose.body.a, pose.body.b) - kurorig::UmbreonScale) < .001f);
        assert(std::abs(std::hypot(pose.body.c, pose.body.d) - kurorig::UmbreonScale) < .001f);
        assert(std::abs(pose.body.a * pose.body.c + pose.body.b * pose.body.d) < .001f);
        for (auto m : {pointer, keyboard}) {
            assert(std::abs(std::hypot(m.a, m.b) - 1) < .001f);
            assert(std::abs(std::hypot(m.c, m.d) - 1) < .001f);
        }

        // Articulated layer counts: tail 6, torso 6, hind paws 10 (each with 2 rings),
        // ears 8, head 5, eyes (4 each open / 1 closed), forelimbs 12 + 4 inner rings.
        assert(scene.back.size() == (s.closure >= kurorig::UmbreonEyeClosedAt ? 38u : 45u));
        assert(scene.front.size() == 16u);
        // Sticker rim: tail, two hind paws, torso, two ears, head, both split forelimbs.
        assert(scene.whiteBack.size() == 11u);
        assert(scene.whiteOnKeys.size() == 4u);
        for (const auto& layer : scene.whiteBack) {
            assert(layer.stroke == 2 * kurorig::UmbreonOutlineWidth);
            assert(layer.color == 0xFFFFFFu);
        }
        for (const auto& layer : scene.whiteOnKeys) {
            assert(layer.stroke == 2 * kurorig::UmbreonOutlineWidth);
            assert(layer.color == 0xFFFFFFu);
        }
        const auto tinted = kuroumbreon::scene(pose, 0x1F2328u);
        assert(!tinted.whiteBack.empty() && tinted.whiteBack[0].color == 0x1F2328u);

        // Forelimbs: the shoulder follows the chest while the shaft stretches
        // along the arm axis (width stays constant); the paw stays rigid and stays
        // attached to the shaft end.
        for (int i = 0; i < 2; ++i) {
            const float side = i == 0 ? -1.0f : 1.0f;
            const auto arm = i == 0 ? leftArm : rightArm;
            const auto root = kuroumbreon::armRoot(side);
            const auto w0 = kuroumbreon::armWristRest(side);
            const auto p0 = kuroumbreon::armPawRest(side);
            const float dx = w0.x - root.x, dy = w0.y - root.y;
            const float len = std::hypot(dx, dy);
            const float ux = dx / len, uy = dy / len;
            const auto v0 = kuroumbreon::Point{-uy, ux};
            assert(std::hypot(arm.axis.x - ux, arm.axis.y - uy) < .001f);
            assert(std::hypot(arm.lateral.x - v0.x, arm.lateral.y - v0.y) < .001f);
            assert(std::abs(arm.restLen - len) < .001f);
            // The entire outside corner must travel with the arm. A second
            // copy in the stationary torso leaves a ledge on lateral reaches.
            const kuroumbreon::Point corner{side < 0 ? 76.f : 122.5f, 141.f};
            const auto& upper = i == 0 ? kuroumbreon::art::leftArmUpperSilhouette
                                       : kuroumbreon::art::rightArmUpperSilhouette;
            assert(kuroumbreon::containsPath(upper, corner));
            assert(!kuroumbreon::containsPath(kuroumbreon::art::bodySilhouette, corner));
            if (action == 2 && raw == 0.f && sleep == 0.f) {
                const auto moved = arm.map(corner);
                assert((moved.x - corner.x) * side > 0.5f);
                assert(kuroumbreon::containsPath(scene.front[i * 8].path, moved));
            }
            // The shoulder stays on the resting contour. Sample both edges
            // through the bend, including the transition to the straight shaft.
            const auto section = [&](float along, float across) {
                return kuroumbreon::Point{root.x + ux * along - uy * across,
                                          root.y + uy * along + ux * across};
            };
            for (float n : {-10.f, 10.f}) {
                const auto pin = section(-kurorig::UmbreonArmBendLimit, n);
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
            // The gold marking rides the straight section as one rigid piece.
            const auto& ring = i == 0 ? kuroumbreon::art::leftArmRing : kuroumbreon::art::rightArmRing;
            const auto& painted = scene.front[i * 8 + 6];
            assert(!ring.empty() && !painted.path.empty());
            const auto start = painted.transform.map({painted.path[0].v[0], painted.path[0].v[1]});
            const auto expected = world.map(arm.map({ring[0].v[0], ring[0].v[1]}));
            assert(std::hypot(start.x - expected.x, start.y - expected.y) < .002f);
            for (const auto& cmd : ring) {
                if (cmd.op == 'Z') continue;
                const auto q = arm.map({cmd.v[0], cmd.v[1]});
                const float x = cmd.v[0] - root.x;
                const float y = cmd.v[1] - root.y;
                assert(std::abs(q.x - root.x - x * std::cos(arm.angle) + y * std::sin(arm.angle)) < .002f);
                assert(std::abs(q.y - root.y - x * std::sin(arm.angle) - y * std::cos(arm.angle)) < .002f);
            }
            // Shaft keeps constant width: lateral offsets are preserved by the warp.
            const float sProbe = arm.shoulderZone + arm.shoulderBlend + 8;
            const auto center = arm.map({root.x + ux * sProbe, root.y + uy * sProbe});
            const auto sidePoint = arm.map({root.x + ux * sProbe + v0.x, root.y + uy * sProbe + v0.y});
            const float width = std::hypot(sidePoint.x - center.x, sidePoint.y - center.y);
            assert(std::abs(width - 1.0f) < .001f);
            // Axial stretch is bounded and never shrinks the limb below its rest length.
            const float stretch = arm.shaftLen / arm.restLen;
            assert(stretch >= kurorig::UmbreonArmMinStretch - .001f);
            assert(stretch <= kurorig::UmbreonArmMaxStretch + .001f);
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
                const kuroumbreon::Point edge{w0.x + offset, w0.y};
                const auto upper = arm.map(edge), lower = arm.lower.map(edge);
                assert(std::hypot(upper.x - lower.x, upper.y - lower.y) < .002f);
            }
            // Rest pose is the exact traced artwork.
            if (!action && raw == 0.f) {
                assert(std::hypot(warpedWrist.x - w0.x, warpedWrist.y - w0.y) < .001f);
                const auto pawAt = arm.lower.map(p0);
                assert(std::hypot(pawAt.x - p0.x, pawAt.y - p0.y) < .001f);
                for (const auto& cmd : kuroumbreon::art::leftArmUpperSilhouette) {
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
            const float maxLen = len * kurorig::UmbreonArmMaxStretch;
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

        // Hind paws stay visible in every pose (never tucked away).
        assert(kuroumbreon::hitZone(world.map({70, 200}), pose) == 2);

        // Eyes: open irises or visible closed lids depending on closure.
        bool closedLids = false;
        int openEyes = 0;
        for (const auto& layer : scene.back) {
            if (layer.stroke == 1.7f && layer.path.size() == kuroumbreon::art::closedEyes.size() &&
                layer.color == kuroumbreon::art::inkColor) closedLids = true;
            if (layer.stroke == 0 && layer.color == kuroumbreon::art::eyeColor) openEyes += 1;
        }
        if (s.closure >= kurorig::UmbreonEyeClosedAt) {
            assert(closedLids && openEyes == 0);
        } else {
            assert(openEyes == 2 && !closedLids);
        }

        // Hit zones follow the articulated head, ears, torso, tail and limbs.
        assert(kuroumbreon::hitZone(headT.map({100, 80}), pose) == 1);
        assert(kuroumbreon::hitZone(headT.map({99, 108}), pose) == 1);
        assert(kuroumbreon::hitZone(leftEarT.map({50, 25}), pose) == 1);
        assert(kuroumbreon::hitZone(world.map({100, 165}), pose) == 2);
        assert(kuroumbreon::hitZone(tailT.map({150, 135}), pose) == 2);
        assert(kuroumbreon::hitZone(world.map({250, 10}), pose) == 0);
        const auto leftPawAt = world.map(leftArm.lower.map(kuroumbreon::armPawRest(-1)));
        assert(kuroumbreon::hitZone(leftPawAt, pose) == 2);

        // Every part stays inside the canvas in every pose.
        const auto checkBounds = [&](const kuroumbreon::Path& path, const kuroumbreon::Matrix& m) {
            for (const auto& cmd : path) {
                const int n = cmd.op == 'C' ? 6 : cmd.op == 'Q' ? 4 : (cmd.op == 'M' || cmd.op == 'L') ? 2 : 0;
                for (int i = 0; i < n; i += 2) {
                    const auto p = m.map({cmd.v[i], cmd.v[i + 1]});
                    assert(p.x > 0 && p.x < kurorig::CanvasWidth);
                    assert(p.y > 0 && p.y < kurorig::CanvasHeight);
                }
            }
        };
        const auto checkArmBounds = [&](const kuroumbreon::Path& path, const kuroumbreon::ArmTransform& arm) {
            for (const auto& cmd : path) {
                const int n = cmd.op == 'C' ? 6 : cmd.op == 'Q' ? 4 : (cmd.op == 'M' || cmd.op == 'L') ? 2 : 0;
                for (int i = 0; i < n; i += 2) {
                    const auto p = world.map(arm.map({cmd.v[i], cmd.v[i + 1]}));
                    assert(p.x > 0 && p.x < kurorig::CanvasWidth);
                    assert(p.y > 0 && p.y < kurorig::CanvasHeight);
                }
            }
        };
        checkBounds(kuroumbreon::art::headSilhouette, headT);
        checkBounds(kuroumbreon::art::bodySilhouette, world);
        checkBounds(kuroumbreon::art::leftHindPawSilhouette, world);
        checkBounds(kuroumbreon::art::rightHindPawSilhouette, world);
        checkBounds(kuroumbreon::art::tailSilhouette, tailT);
        checkBounds(kuroumbreon::art::leftEarSilhouette, leftEarT);
        checkBounds(kuroumbreon::art::rightEarSilhouette, rightEarT);
        checkArmBounds(kuroumbreon::art::leftArmUpperSilhouette, leftArm);
        checkBounds(kuroumbreon::art::leftArmLowerSilhouette, world * leftArm.lower);
        checkArmBounds(kuroumbreon::art::rightArmUpperSilhouette, rightArm);
        checkBounds(kuroumbreon::art::rightArmLowerSilhouette, world * rightArm.lower);

        if (raw == 1) {
            const auto grip = pose.body.map({kurorig::UmbreonArtGripX, kurorig::UmbreonArtGripY});
            assert(std::hypot(grip.x - kurorig::SeatX, grip.y - kurorig::UmbreonCanvasGripY) < .001f);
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
    std::cout << "PASS: " << count << " traced seated Umbreon poses, split limbs, closed lids, hit zones, canvas bounds and device sizes\n";
}
