#include "../../shared/MausholdScene.hpp"
#include <cassert>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>

int main(int argc, char** argv) {
    assert(argc == 2);
    using namespace kuroumaushold;
    std::ofstream out(argv[1]);
    assert(out);
    out << std::setprecision(9);
    // Check both wrists at the corners of the actual mouse travel, including clicks.
    for (float dx : {-5.5f, 5.5f}) for (float dy : {-4.5f, 4.5f})
    for (float reach : {.5f, 1.f}) for (float press : {0.f, 1.f}) {
        State s;
        s.targets[0] = {kurorig::MausholdPupMouseBaseX + dx, kurorig::MausholdPupMouseBaseY + dy};
        s.reaches[0] = reach;
        s.press = press;
        const Pose pose(s);
        for (bool far : {true, false}) {
            const auto arm = pose.arm(0, far);
            const auto& a = arm.outline[1].v;
            const auto& b = arm.outline.back().v;
            const float span = std::hypot(arm.paw.tx - (a[4]+b[0])*.5f, arm.paw.ty - (a[5]+b[1])*.5f);
            assert(span * kurorig::MausholdScale < (far ? 17.f : 22.f));
            if (reach == 1) {
                const auto wrist = pose.mouseTransform(0).map({arm.paw.tx, arm.paw.ty});
                assert(std::hypot(wrist.x-s.targets[0].x, wrist.y-s.targets[0].y) < 16.f);
            }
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
        s.vertical = swing * .3f;
        s.sleep = kurogengar::ease(sleep);
        s.closure = sleep * .92f;
        s.yaw = swing * .5f;
        s.pitch = sleep * .3f;
        s.tilt = .25f;
        s.gaze = {swing * .88f, sleep - .5f};
        s.lookDelta[0] = {.2f, -.1f};
        s.targets[0] = {kurorig::MausholdPupMouseBaseX, kurorig::MausholdPupMouseBaseY};
        if (action) {
            s.targets[0] = action == 1 ? Point{78,258} : Point{90,266};
            s.targets[1] = {110,280};
            s.targets[2] = {282,288};
            s.targets[3] = {188,263};
            s.targets[4] = {199,263};
            for (auto& r : s.reaches) r = action == 1 ? .5f : 1.f;
        }
        const Pose pose(s);
        const auto scene = kuroumaushold::scene(pose);
        const auto world = pose.body * pose.torso;
        const auto pointer = pose.pointerTransform({72, 250});
        const auto keyboard = pose.keyboardTransform({216, 260});
        for (int i = 0; i < 3; ++i) {
            const auto working = pose.arm(i, true), resting = pose.arm(i, false);
            const float radius = i ? kurorig::MausholdAdultArmRadius : kurorig::MausholdPupArmRadius;
            for (const auto* arm : {&working, &resting}) {
                const auto& path = arm->outline;
                assert(path.size() == 29 && path.front().op == 'M' && path.back().op == 'L');
                for (int j = 0; j <= 12; ++j) {
                    const auto a = path[j+1].v, b = path[path.size()-1-j].v;
                    const int k = j == 0 ? 4 : 0;
                    const int l = j == 12 ? 4 : 0;
                    assert(std::abs(std::hypot(a[k]-b[l], a[k+1]-b[l+1]) - 2*radius) < .002f);
                    if (i == 0 && raw == 0 && j == 0 && action && sleep == 0) {
                        const float dx = arm->paw.tx - (a[k]+b[l])*.5f;
                        const float dy = arm->paw.ty - (a[k+1]+b[l+1])*.5f;
                        assert(std::hypot(dx,dy) > 3*radius);
                    }
                }
            }
            if (i > 0 && !action && raw == 0) {
                for (size_t j = 0; j < working.outline.size(); ++j) {
                    const auto a = working.outline[j], b = resting.outline[j];
                    for (int k = 0; k < (a.op == 'C' ? 6 : 2); k += 2) {
                        assert(std::abs(a.v[k]+b.v[k]-2*Pose::headCenter(i).x) < .002f);
                        assert(std::abs(a.v[k+1]-b.v[k+1]) < .002f);
                    }
                }
            }
            if (i > 0 && action == 2 && raw == 0 && sleep == 0) {
                const auto inner = pose.mouseTransform(i).map(pose.paws[i+2]);
                assert(std::hypot(inner.x-s.targets[i+2].x, inner.y-s.targets[i+2].y) < .002f);
            }
            const auto paw = pose.mouseTransform(i).map(pose.paws[i]);
            assert(hitZone(paw, pose) != 0);
            if (i == 0 && action == 2 && raw == 0 && sleep == 0) {
                const auto edge = pose.mouseTransform(0).map(pose.nearPaw);
                // The exaggerated (+12,+8) excursion saturates the slide on both axes.
                const float slide = kurorig::MausholdPupGripSlideLimit;
                assert(std::hypot(paw.x-s.targets[0].x+slide-kurorig::MausholdPupTopGripX,
                                  paw.y-s.targets[0].y+slide-kurorig::MausholdPupTopGripY) < .002f);
                assert(std::hypot(edge.x-s.targets[0].x+slide-kurorig::MausholdPupEdgeGripX,
                                  edge.y-s.targets[0].y+slide-kurorig::MausholdPupEdgeGripY) < .002f);
            }
            if (i > 0 && action == 2 && raw == 0 && sleep == 0)
                assert(std::hypot(paw.x - s.targets[i].x, paw.y - s.targets[i].y) < .002f);
        }

        // The three-mouse cluster is rigid: no stretch on the body transform.
        assert(std::abs(std::hypot(pose.body.a, pose.body.b) - kurorig::MausholdScale) < .001f);
        assert(std::abs(std::hypot(pose.body.c, pose.body.d) - kurorig::MausholdScale) < .001f);
        assert(std::abs(pose.body.a * pose.body.c + pose.body.b * pose.body.d) < .001f);
        for (auto m : {pointer, keyboard}) {
            assert(std::abs(std::hypot(m.a, m.b) - 1) < .001f);
            assert(std::abs(std::hypot(m.c, m.d) - 1) < .001f);
        }

        // Two eyes per mouse, including the upright pup.
        const size_t eyeLayers = 6u * (s.closure >= kurorig::MausholdEyeClosedAt ? 1u : 2u);
        const size_t rearArmLayers = raw == 0 ? 4u : 0u;
        assert(scene.back.size() == 3 * 11 + 2 + eyeLayers + rearArmLayers);
        assert(scene.front.size() == 24u - rearArmLayers);
        assert(scene.whiteBack.size() == 9u);
        assert(scene.whiteOnKeys.size() == 6u);
        for (const auto& layer : scene.whiteBack) {
            assert(layer.stroke == 2 * kurorig::MausholdOutlineWidth);
            assert(layer.color == 0xFFFFFFu);
        }
        for (const auto& layer : scene.whiteOnKeys) {
            assert(layer.stroke == 2 * kurorig::MausholdOutlineWidth);
            assert(layer.color == 0xFFFFFFu);
        }
        const auto tinted = kuroumaushold::scene(pose, 0x1F2328u);
        assert(!tinted.whiteBack.empty() && tinted.whiteBack[0].color == 0x1F2328u);

        // Hit testing: each mouse centre is on the body, far outside is empty.
        for (int i = 0; i < 3; ++i) {
            const auto centre = pose.mouseTransform(i).map(Pose::headCenter(i));
            assert(hitZone(centre, pose) != 0);
        }
        assert(hitZone({-500, -500}, pose) == 0);

        // Device grip matches the pin anchor at full lift.
        if (raw == 1) {
            const auto grip = pose.body.map({kurorig::MausholdArtGripX, kurorig::MausholdArtGripY});
            assert(std::hypot(grip.x - (kurorig::SeatX + kurorig::MausholdSeatOffsetX),
                              grip.y - kurorig::MausholdCanvasGripY) < .001f);
        }

        // Canvas bounds: nothing flies far off the 360x320 canvas.
        const auto checkBounds = [&](const Path& path, const Matrix& m) {
            for (const auto& cmd : path) {
                const int count = cmd.op == 'C' ? 6 : cmd.op == 'Q' ? 4 : cmd.op == 'Z' ? 0 : 2;
                for (int j = 0; j < count; j += 2) {
                    const auto p = m.map({cmd.v[j], cmd.v[j + 1]});
                    assert(p.x > -120 && p.x < 480 && p.y > -120 && p.y < 440);
                }
            }
        };
        Path transition;
        const auto& pup = pose.pupPath(art::mouse0Silhouette, art::sideSilhouette, transition);
        if (raw == 0) {
            State idle = s;
            idle.reaches[0] = 0;
            idle.targets[0] = {kurorig::MausholdPupMouseBaseX, kurorig::MausholdPupMouseBaseY};
            const Pose standing(idle);
            assert(&pup == &art::sideSilhouette);
            for (const auto point : {Pose::headCenter(0), Pose::joint(0,false)}) {
                const auto actual = pose.mouseTransform(0).map(point);
                const auto expected = standing.mouseTransform(0).map(point);
                assert(std::hypot(actual.x-expected.x, actual.y-expected.y) < .002f);
            }
        }
        const Path* mouseSil[3] = {&pup, &art::mouse1Silhouette,
                                   &art::mouse2Silhouette};
        for (int i = 0; i < 3; ++i) {
            const auto mt = pose.mouseTransform(i);
            const auto turned = pose.turned(*mouseSil[i], i);
            checkBounds(turned, mt);
            const auto& top = mouseSil[i]->front().v;
            const auto expected = pose.skullTransform(i).map({top[0], top[1]});
            assert(std::hypot(turned.front().v[0]-expected.x, turned.front().v[1]-expected.y) < .002f);
            const auto& foot = (*mouseSil[i])[7].v;
            const auto planted = pose.baseTransform(i).map({foot[2], foot[3]});
            const auto actual = mt.map({turned[7].v[2], turned[7].v[3]});
            if (!i) assert(turned[7].v == foot);
            else {
                const float excess = std::max(0.f, pose.lean[i].y-kurorig::MausholdTypingCrouch);
                assert(std::abs(std::hypot(actual.x-planted.x, actual.y-planted.y)-excess*kurorig::MausholdScale) < .002f);
                if (raw == 0) for (int slot : {i, i+2}) {
                    const float side = ((i == 1) == (slot == i)) ? -1.f : 1.f;
                    const auto paw = pose.paws[slot];
                    assert(std::hypot(paw.x-Pose::headCenter(i).x-side*kurorig::MausholdAdultNeckOffset,
                                      paw.y-kurorig::MausholdAdultNeckY) <= Pose::reachLimit()+.002f);
                }
            }
        }
        for (int i = 0; i < 3; ++i) checkBounds(pose.arm(i, true).outline, pose.mouseTransform(i));

        out << raw << ' ' << swing << ' ' << sleep << ' ' << action;
        for (auto m : {pose.body, pose.torso, pose.head, pointer, keyboard, pose.eyeTransform(0), pose.eyeTransform(1), pose.eyeTransform(2), pose.skullTransform(0), pose.skullTransform(1), pose.skullTransform(2), pose.mouseTransform(0), pose.mouseTransform(1), pose.mouseTransform(2), pose.arm(0,false).paw})
            for (float v : {m.a, m.b, m.c, m.d, m.tx, m.ty}) out << ' ' << v;
        for (auto paw : pose.paws) out << ' ' << paw.x << ' ' << paw.y;
        out << '\n';
        ++count;
    }
    std::cout << "PASS: " << count << " Family-of-Three Maushold poses (three complete mice, layered eyes, reaching arms, hit zones, canvas bounds)\n";
}
