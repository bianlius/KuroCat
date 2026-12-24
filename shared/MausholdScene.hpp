#pragma once
#include "MausholdArt.hpp"
#include "CharacterHeadTurn.hpp"
#include "Rig.hpp"
#include <algorithm>
#include <cmath>
#include <iterator>
#include <vector>

namespace kuroumaushold {
using kurogengar::Point;
using kurogengar::Matrix;
using kurogengar::Path;
using kurogengar::Command;
using kurogengar::Layer;
using kurogengar::mix;
using kurogengar::ease;
using kurogengar::translated;
using kurogengar::transformed;

struct Scene {
    std::vector<Layer> back, front, whiteBack, whiteOnKeys;
};

struct State {
    float lift = 0, swing = 0, vertical = 0, bodyShift = 0, bodyTilt = 0, dizzy = 0;
    float yaw = 0, pitch = 0, tilt = 0, time = 0, closure = 0, sleep = 0, headAngle = 0;
    Point targets[5]{}, gaze{}, lookDelta[3]{};
    float reaches[5]{};
    bool mouse = true;
    float press = 0;
    template<class Physics> static State from(const Physics& p) {
        State s;
        s.lift = ease(p.scruffDrag.value);
        s.swing = std::clamp(p.scruffSwing.value, -1.0f, 1.0f);
        s.vertical = std::clamp(p.scruffSwingY.value, -1.0f, 1.0f);
        s.bodyShift = p.bodyShiftX.value;
        s.bodyTilt = p.bodyTilt.value;
        s.dizzy = p.dizzyIntensity.value;
        s.yaw = p.headYaw.value; s.pitch = p.headPitch.value; s.tilt = p.headTilt.value; s.time = p.time;
        s.headAngle = s.tilt * kurorig::MausholdHeadTiltGain;
        s.closure = std::clamp(p.effectiveEyeClosure(), 0.0f, 1.0f);
        s.sleep = ease(p.lieIntensity.value);
        const auto g = p.eyeGaze.point(), mo = p.mouseOffset.point();
        s.gaze = {g.x, g.y};
        for (int i = 0; i < 3; ++i) {
            const auto d = p.mausholdLookDelta[i].point();
            s.lookDelta[i] = {d.x, d.y};
        }
        s.mouse = !p.isTabletActive;
        s.press = std::max({p.mousePressLeft.value, p.mousePressRight.value, p.mousePressMiddle.value});
        s.targets[0] = p.isTabletActive ? Point{p.leftPaw.x.target, p.leftPaw.y.target}
            : Point{kurorig::MausholdPupMouseBaseX + mo.x, kurorig::MausholdPupMouseBaseY + mo.y};
        s.reaches[0] = p.leftPawReach.value;
        for (int i = 1; i < 5; ++i) {
            const auto& zone = p.mausholdKeys[i-1];
            s.targets[i] = {zone.point.x, zone.point.y};
            s.reaches[i] = zone.reach.value;
        }
        return s;
    }
};

struct Arm { Path outline; Matrix paw; };

struct Pose {
    State state;
    Matrix body, torso, head;
    Point paws[5], nearPaw;
    float pupSide = 0;
    Matrix pupMount;
    Point lean[3]{};
    static Point headCenter(int i) {
        using namespace kurorig;
        static const Point centers[] = {{MausholdMouse0X, MausholdPupEyeY}, {MausholdMouse1X, MausholdAdultEyeY},
                                        {MausholdMouse2X, MausholdAdultEyeY}};
        return centers[i];
    }
    static Point joint(int i, bool paw) {
        using namespace kurorig;
        const bool adult = i == 1 || i == 2;
        const float dx = adult ? (paw ? MausholdAdultPawOffset : MausholdAdultRootOffset)
                               : (paw ? MausholdPupPawOffset : MausholdPupRootOffset);
        const float y = adult ? (paw ? MausholdAdultPawY : MausholdAdultRootY)
                              : (paw ? MausholdPupPawY : MausholdPupRootY);
        return {headCenter(i).x + (i == 1 ? -dx : dx), y};
    }
    Arm arm(int i, bool primary) const;
    static Point spread(int i) {
        static const Point v[3] = {
            {kurorig::MausholdMouse0SpreadX, kurorig::MausholdMouse0SpreadY},
            {kurorig::MausholdMouse1SpreadX, kurorig::MausholdMouse1SpreadY},
            {kurorig::MausholdMouse2SpreadX, kurorig::MausholdMouse2SpreadY},
        };
        return v[i];
    }
    // matrix(art -> canvas): spread and this mouse's own idle bob/sway are
    // applied in art space, then the body. Each mouse uses a different phase
    // and amplitude so the family no longer rocks as one rigid block.
    Matrix mouseTransform(int i) const {
        return i == 0 ? pupMount : baseTransform(i) * Matrix::translate(lean[i].x, lean[i].y);
    }
    Matrix baseTransform(int i) const {
        static const float phase[3] = {0.0f, 1.9f, 3.4f};
        static const float amp[3] = {0.9f, 0.7f, 0.75f};
        const float calm = (1 - state.lift) * (1 - state.sleep);
        const float bob = std::sin(state.time * kurorig::MausholdIdleBobSpeed + phase[i])
                        * kurorig::MausholdIdleBobGain * amp[i] * calm;
        const float sway = std::sin(state.time * kurorig::MausholdIdleSwaySpeed + phase[i] * 1.3f)
                         * kurorig::MausholdIdleSwayGain * amp[i] * calm;
        const Point c = headCenter(i);
        const Matrix idle = Matrix::translate(0, bob)
                          * Matrix::translate(c.x, c.y) * Matrix::rotate(sway)
                          * Matrix::translate(-c.x, -c.y);
        return (body * torso) * idle * Matrix::translate(spread(i).x, spread(i).y);
    }
    const Path& pupPath(const Path& front, const Path& side, Path& transition) const {
        if (pupSide <= 0) return front;
        if (pupSide >= 1) return side;
        transition = front;
        for (size_t i = 0; i < front.size(); ++i) {
            auto& v = transition[i].v;
            for (size_t j = 0; j < v.size(); ++j)
                v[j] += (side[i].v[j]-v[j])*pupSide;
        }
        return transition;
    }
    static float reachLimit() {
        using namespace kurorig;
        return MausholdTypingReachRatio * (std::hypot(MausholdAdultPawOffset - MausholdAdultNeckOffset,
            MausholdAdultPawY - MausholdAdultNeckY) + MausholdAdultArmRadius);
    }
    Point typingLean(int i) const {
        using namespace kurorig;
        const Matrix inverse = baseTransform(i).inverse();
        const float activity = (1-state.lift)*(1-state.sleep);
        const auto demand = [&](float side, float shift) {
            const int slot = i + ((i == 1) == (side < 0) ? 0 : 2);
            const float reach = std::clamp(state.reaches[slot], 0.f, 1.f)*activity;
            const Point target = inverse.map(state.targets[slot]);
            const float dx = target.x-headCenter(i).x-side*MausholdAdultNeckOffset-shift;
            const float span = std::sqrt(std::max(0.f, reachLimit()*reachLimit()-dx*dx));
            return Point{dx, std::max(0.f, target.y-MausholdAdultNeckY-span)*reach};
        };
        float lateral = 0, weight = 0, drop = 0;
        for (float side : {-1.f, 1.f}) {
            const Point d = demand(side, 0);
            lateral += d.x*d.y;
            weight += d.y;
        }
        const float limit = MausholdTypingSideLimit*activity;
        const float x = std::clamp(lateral/std::max(weight, MausholdTypingDropLimit), -limit, limit);
        for (float side : {-1.f, 1.f}) drop = std::max(drop, demand(side, x).y);
        return {x, std::min(drop, MausholdTypingDropLimit*activity)};
    }
    Matrix skullTransform(int i) const {
        using namespace kurorig;
        const float k = i == 0 ? MausholdPupGazeScale : 1;
        const float cx = headCenter(i).x, neck = i == 0 ? MausholdPupNeckY : MausholdAdultNeckY;
        const float x = std::clamp(state.yaw + state.lookDelta[i].x, -1.f, 1.f);
        const float y = std::clamp(state.pitch + state.lookDelta[i].y, -1.f, 1.f);
        const float bow = lean[i].y / MausholdTypingDropLimit * MausholdTypingPitch;
        return Matrix::translate(cx + x*MausholdHeadYawTravel*k, neck + y*MausholdHeadPitchTravel*k)
             * Matrix::rotate(state.headAngle + x*MausholdHeadRoll)
             * Matrix::scale(1 - MausholdHeadYawForeshorten*x*x, std::cos(bow) - MausholdHeadPitchForeshorten*y*y)
             * Matrix::translate(-cx, -neck);
    }
    Path turned(Path path, int i) const {
        using namespace kurorig;
        const Matrix skull = skullTransform(i);
        const float neck = i == 0 ? MausholdPupNeckY : MausholdAdultNeckY;
        const float span = (neck - headCenter(i).y) * MausholdNeckBlendRatio;
        for (auto& cmd : path) {
            const int count = cmd.op == 'C' ? 6 : cmd.op == 'Q' ? 4 : cmd.op == 'Z' ? 0 : 2;
            for (int j = 0; j < count; j += 2) {
                const Point q{cmd.v[j], cmd.v[j+1]};
                if (i != 0 && q.y > neck) {
                    const float t = std::min(1.f, (q.y-neck)/(MausholdTypingFootY-neck));
                    cmd.v[j] -= t*lean[i].x;
                    cmd.v[j+1] -= t*std::min(lean[i].y, MausholdTypingCrouch);
                    continue;
                }
                const Point r = mix(q, skull.map(q), ease((neck - q.y) / span));
                cmd.v[j] = r.x;
                cmd.v[j+1] = r.y;
            }
        }
        return path;
    }
    Matrix headTransform(int i) const {
        const float k = i == 0 ? kurorig::MausholdPupGazeScale : 1;
        const Point d = state.lookDelta[i];
        const float x = std::clamp(state.yaw + d.x, -1.f, 1.f) * kurorig::MausholdYawShiftGain * k;
        const float y = std::clamp(state.pitch + d.y, -1.f, 1.f) * kurorig::MausholdPitchShiftGain * k;
        return skullTransform(i) * Matrix::translate(x, y);
    }
    Matrix eyeTransform(int i) const {
        using namespace kurorig;
        const float k = i == 0 ? MausholdPupGazeScale : 1;
        const Point d = state.lookDelta[i];
        const float x = std::clamp(state.gaze.x + d.x * .88f, -1.f, 1.f);
        const float y = std::clamp(state.gaze.y + d.y * .85f, -1.f, 1.f);
        const float travel = y > 0 ? MausholdPupilTravelDownY : MausholdPupilTravelY;
        return headTransform(i) * Matrix::translate(x * MausholdPupilTravelX * k, y * travel * k);
    }
    explicit Pose(State s) : state(s) {
        using namespace kurorig;
        // Keep the head angle derived from the pose inputs so scene tests that
        // build State by hand match State::from exactly.
        state.headAngle = s.tilt * MausholdHeadTiltGain;
        const auto seated = Matrix::translate(SeatX + s.bodyShift + MausholdSeatOffsetX, SeatY + MausholdSeatOffsetY)
            * Matrix::rotate((s.bodyTilt * MausholdBodyTiltGain - s.dizzy * 0.15f) * (1 - s.lift))
            * Matrix::scale(MausholdScale, MausholdScale)
            * Matrix::translate(-MausholdArtCenterX, -MausholdArtSeatY);
        const Point grip = seated.map({MausholdArtGripX, MausholdArtGripY});
        const Point pin = mix(grip, {SeatX + MausholdSeatOffsetX, MausholdCanvasGripY}, s.lift);
        // Idle motion is per-mouse (see mouseTransform); the body itself only
        // follows the user's drag/swing so the family no longer rocks together.
        body = Matrix::translate(pin.x, pin.y)
             * Matrix::rotate(s.swing * s.lift * MausholdSwingGain)
             * Matrix::translate(-grip.x, -grip.y) * seated;
        torso = Matrix::translate(0, std::sin(s.time * 2.1f) * MausholdBreathBob + s.sleep * MausholdSleepBodyDrop);
        head = Matrix::translate(MausholdHeadCenterX, MausholdHeadCenterY)
             * Matrix::rotate(s.tilt * MausholdHeadTiltGain)
             * Matrix::translate(-MausholdHeadCenterX, -MausholdHeadCenterY);
        pupSide = s.mouse ? 1-s.lift : 0;
        const float push = std::clamp(s.reaches[0], 0.f, 1.f) * (1-s.sleep);
        const Point c = headCenter(0);
        const auto base = baseTransform(0);
        const Point pivot = base.map(c);
        const Point standing = {MausholdPupMouseBaseX+MausholdPupSideX, MausholdPupMouseBaseY+MausholdPupSideY};
        pupMount = Matrix::translate((standing.x-pivot.x)*pupSide, (standing.y-pivot.y)*pupSide) * base;
        // Slide across the mouse shell to absorb part of the travel, keeping the click stroke.
        const auto gripSlide = [](float delta) {
            return std::clamp(delta*MausholdPupGripSlide, -MausholdPupGripSlideLimit, MausholdPupGripSlideLimit);
        };
        const Point gripCenter = {
            s.targets[0].x-gripSlide(s.targets[0].x-MausholdPupMouseBaseX),
            s.targets[0].y-gripSlide(s.targets[0].y-MausholdPupMouseBaseY)+s.press*MausholdPupPressDrop};
        const Point edge = {gripCenter.x+MausholdPupEdgeGripX, gripCenter.y+MausholdPupEdgeGripY};
        const Point rest = {c.x-MausholdPupPawOffset+pupSide*(MausholdPupPawOffset+MausholdPupNearRestX), MausholdPupPawY};
        nearPaw = mix(rest, pupMount.inverse().map(edge), pupSide*push);
        for (int i : {1, 2}) lean[i] = typingLean(i);
        for (int slot = 0; slot < 5; ++slot) {
            const int i = slot > 2 ? slot-2 : slot;
            const float reach = std::clamp(s.reaches[slot], 0.f, 1.f) * (1 - s.sleep);
            Point idle = joint(i, true);
            if (slot > 2) idle.x = 2*headCenter(i).x-idle.x;
            Point target = s.targets[slot];
            if (i == 0 && s.mouse) {
                target.x = gripCenter.x + MausholdPupTopGripX;
                target.y = gripCenter.y + MausholdPupTopGripY;
            }
            Point seat = mix(idle, mouseTransform(i).inverse().map(target), reach);
            const float radius = i == 0 ? MausholdPupArmRadius : MausholdAdultArmRadius;
            const float arc = i == 0 && s.mouse ? 0 : radius * MausholdArmArc * 4 * reach * (1-reach);
            seat.x += idle.x < headCenter(i).x ? -arc : arc;
            seat.y -= arc;
            if (i != 0) {
                const Point shoulder{headCenter(i).x + (idle.x < headCenter(i).x ? -1 : 1)*MausholdAdultNeckOffset,
                                     MausholdAdultNeckY};
                const float distance = std::hypot(seat.x-shoulder.x, seat.y-shoulder.y);
                if (distance > reachLimit()) seat = mix(shoulder, seat, reachLimit()/distance);
            }
            Point hanging = idle;
            if (slot == 0 || slot == 2) {
                hanging.x += (i == 0 ? -1 : 1) * MausholdHangingSpread - s.swing * MausholdHangingSwing;
                hanging.y += (i == 0 ? MausholdHangingDrop : MausholdAdultHangingDrop) + s.vertical * MausholdHangingVertical;
            }
            paws[slot] = mix(seat, hanging, s.lift);
        }
    }

    Matrix device(Point desk, Point hand, float angle, float swingGain) const {
        const Point target = mix(desk, hand, state.lift);
        return Matrix::translate(target.x, target.y) * Matrix::rotate((angle + state.swing * swingGain) * state.lift)
             * Matrix::translate(-desk.x, -desk.y);
    }
    Matrix keyboardTransform(Point grip) const {
        return device(grip, mouseTransform(2).map(paws[2]), kurorig::MausholdKeyboardCarryAngle, kurorig::MausholdKeyboardSwingGain);
    }
    Matrix pointerTransform(Point desk) const {
        return device(desk, mouseTransform(0).map(paws[0]), kurorig::MausholdPointerCarryAngle, kurorig::MausholdDeviceSwingGain);
    }
};

inline bool containsPath(const Path& path, Point p) {
    bool inside = false;
    std::vector<Point> poly;
    Point current{}, start{};
    const auto test = [&](const std::vector<Point>& pts) {
        if (pts.size() < 3) return;
        bool hit = false;
        for (size_t i = 0, j = pts.size() - 1; i < pts.size(); j = i++) {
            const Point a = pts[i], b = pts[j];
            if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) hit = !hit;
        }
        // Complete characters are unions of overlapping head/ear/body/foot
        // subpaths, so use nonzero-union semantics instead of XOR.
        if (hit) inside = true;
    };
    for (const auto& command : path) {
        auto v = command.v;
        if (command.op == 'M') {
            test(poly); poly.clear();
            current = start = {v[0], v[1]}; poly.push_back(current);
        } else if (command.op == 'L') {
            current = {v[0], v[1]}; poly.push_back(current);
        } else if (command.op == 'C' || command.op == 'Q') {
            const bool cubic = command.op == 'C';
            const Point end = cubic ? Point{v[4], v[5]} : Point{v[2], v[3]};
            for (int step = 1; step <= 16; ++step) {
                const float t = step / 16.0f, u = 1 - t;
                poly.push_back(cubic
                    ? Point{u*u*u*current.x + 3*u*u*t*v[0] + 3*u*t*t*v[2] + t*t*t*end.x,
                            u*u*u*current.y + 3*u*u*t*v[1] + 3*u*t*t*v[3] + t*t*t*end.y}
                    : Point{u*u*current.x + 2*u*t*v[0] + t*t*end.x,
                            u*u*current.y + 2*u*t*v[1] + t*t*end.y});
            }
            current = end;
        } else if (command.op == 'Z') {
            test(poly); poly.clear(); current = start;
        }
    }
    test(poly);
    return inside;
}

// Build both arms in outward-facing coordinates. Each adult paw has its own target.
inline Arm Pose::arm(int i, bool primary) const {
    using namespace kurorig;
    const float center = headCenter(i).x;
    const float side = (i == 1) == primary ? -1.f : 1.f;
    const float nearSide = i == 0 && !primary ? pupSide : 0;
    const Point root = joint(i, false), end = primary ? paws[i] : (i == 0 ? nearPaw : paws[i+2]);
    const float r = i == 0 ? MausholdPupArmRadius : MausholdAdultArmRadius;
    const float neckX = i == 0 ? MausholdPupNeckOffset : MausholdAdultNeckOffset;
    const float neckY = i == 0 ? MausholdPupNeckY : MausholdAdultNeckY;
    const float y = i == 0 ? root.y : std::min(root.y, std::max(neckY, end.y-1.5f*r));
    const float dy = end.y-y;
    const float tuck = i == 0 ? 0 : ease((root.y+2*r-end.y)/(2*r));
    const float extensionY = std::max(0.f, end.y-joint(i,true).y);
    const float turn = i == 0 ? pupSide : 0;
    const float shoulderOffset = primary ? MausholdPupFarShoulder : MausholdPupNearShoulder;
    const float rootX = std::abs(root.x-center)*(1-turn) + shoulderOffset*turn;
    const float x = rootX - r*MausholdArmShoulderInset*ease(extensionY/(r*5));
    const float dx = side*(end.x-center) - x;
    const float start = (1-tuck)*std::min(dy*MausholdArmShoulderSlope, r*MausholdArmElbowLimit) + tuck*dx;
    const float bend = primary ? -MausholdPupFarElbowBend : MausholdPupElbowBend;
    const float finish = (1-tuck)*(dx*MausholdArmWristSlope - std::min(dy*.32f, r*MausholdArmWristLimit)) + tuck*dx;
    const float c = 3*dx - 2*start - finish, d = start + finish - 2*dx;
    const auto point = [&](float u, float v) { return Point{center+side*u, v}; };
    Path path;
    path.reserve(29);
    Point inner[13];
    float nx = 0, ny = 0;
    // Offset the cubic centerline by the same radius at every section.
    for (int j = 0; j <= 12; ++j) {
        const float t = j/12.f;
        const float arc = bend*t*(1-t), slope = bend*(1-2*t);
        const float u = x+(1-turn)*t*(start+t*(c+t*d))+turn*(t*dx+arc*dy);
        const float v = y+t*dy-turn*arc*dx;
        nx = dy-turn*slope*dx;
        ny = -((1-turn)*(start+t*(2*c+3*t*d))+turn*(dx+slope*dy));
        const float scale = r/std::max(.001f, std::hypot(nx,ny));
        nx *= scale;
        ny *= scale;
        const Point outer = point(u+nx,v+ny);
        if (j == 0) {
            // End the shoulder on the arm tangent, including inward reaches.
            const Point shoulder = mix(point(neckX,neckY), point(u+ny,v-nx), nearSide);
            path.push_back({'M', {shoulder.x, shoulder.y}});
            const Point c1 = mix(point(neckX+r*.55f, neckY+r*.28f), point(u+ny+nx*.55f,v-nx+ny*.55f),nearSide);
            const Point c2 = point(u+nx+ny*.7f, v+ny-nx*.7f);
            path.push_back({'C', {c1.x, c1.y, c2.x, c2.y, outer.x, outer.y}});
        } else path.push_back({'L', {outer.x, outer.y}});
        inner[j] = point(u-nx,v-ny);
    }
    const Point tip = point(x+dx,end.y);
    const Matrix paw{side*nx, ny, -side*ny, nx, tip.x, tip.y};
    // Continue the same open outline through the fingers, without a wrist seam.
    const Path cap = transformed(art::pawTip, paw);
    path.insert(path.end(), cap.begin()+1, cap.end());
    for (int j = 11; j >= 0; --j) path.push_back({'L', {inner[j].x, inner[j].y}});
    return {std::move(path), paw};
}

inline Scene scene(const Pose& p, uint32_t rimColor = 0xFFFFFF) {
    using namespace kurorig;
    Scene out;
    const auto& s = p.state;
    const auto add = [](std::vector<Layer>& layers, const Path& path, Matrix m, uint32_t color,
                        float stroke = 0, const Path* clip = nullptr) {
        layers.push_back({path, m, color, 0, stroke, clip ? *clip : Path{}, std::nullopt});
    };
    const float rim = 2 * MausholdOutlineWidth;
    const auto addRim = [&](std::vector<Layer>& layers, const Path& path, Matrix m) {
        add(layers, transformed(path, m), Matrix{}, rimColor, rim);
    };
    // The pup keeps both eyes visible even when its torso turns.
    float eyeX[6], eyeY[6];
    for (int idx = 0; idx < 6; ++idx) {
        const Point c = Pose::headCenter(idx/2);
        const float dx = idx >= 2 && idx <= 5 ? MausholdAdultEyeOffset : MausholdPupEyeOffset;
        eyeX[idx] = c.x + (idx % 2 ? dx : -dx);
        eyeY[idx] = c.y;
    }
    const Path* eyeSil[6] = {&art::eye0Silhouette, &art::eye1Silhouette, &art::eye2Silhouette, &art::eye3Silhouette,
                             &art::eye4Silhouette, &art::eye5Silhouette};
    Path transitions[4];
    const Path* sil[3] = {&p.pupPath(art::mouse0Silhouette, art::sideSilhouette, transitions[0]), &art::mouse1Silhouette,
                          &art::mouse2Silhouette};
    const Path* linePaths[3] = {&p.pupPath(art::mouse0Line, art::sideLine, transitions[3]), &art::mouse1Line, &art::mouse2Line};
    const Path* detailPaths[3] = {&art::mouse0Detail, &art::mouse1Detail, &art::mouse2Detail};
    const Path* facePaths[3] = {&art::mouse0Face, &art::mouse1Face, &art::mouse2Face};
    const Path* tailPaths[3] = {&p.pupPath(art::mouse0Tail, art::sideTail, transitions[1]), &art::mouse1Tail, &art::mouse2Tail};
    const Path* shadePaths[3] = {&p.pupPath(art::mouse0Shade, art::sideShade, transitions[2]), &art::mouse1Shade, &art::mouse2Shade};
    const Path* earPaths[3] = {&art::mouse0Ear, &art::mouse1Ear, &art::mouse2Ear};
    const Path* clothPaths[3] = {&art::mouse0Cloth, &art::mouse1Cloth, &art::mouse2Cloth};
    const Path* clothShadePaths[3] = {&art::mouse0ClothShade, &art::mouse1ClothShade, &art::mouse2ClothShade};
    const Path* glint[6] = {&art::eye0Glint, &art::eye1Glint, &art::eye2Glint, &art::eye3Glint,
                            &art::eye4Glint, &art::eye5Glint};

    const float width = MausholdLineWidth;
    const auto drawArm = [&](int i, bool primary, std::vector<Layer>& layers) {
        const Matrix mount = p.mouseTransform(i);
        const Arm arm = p.arm(i, primary);
        const auto& path = arm.outline;
        addRim(out.whiteBack, path, mount);
        addRim(out.whiteOnKeys, path, mount);
        add(layers, path, mount, art::bodyColor);
        add(layers, transformed(art::pawShade, arm.paw), mount, art::earColor, 0, &path);
        add(layers, transformed(art::pawCrease, arm.paw), mount, art::lineColor, width*.8f);
        add(layers, path, mount, art::lineColor, width);
    };
    const bool farBehind = p.pupSide == 1;
    for (int i : {1, 2, 0}) {
        const Matrix mt = p.mouseTransform(i);
        const Matrix headT = mt * p.headTransform(i);
        const Path outline = p.turned(*sil[i], i);
        addRim(out.whiteBack, outline, mt);
        if (i == 1 || i == 2) {
            const Path tail = p.turned(*tailPaths[i], i);
            add(out.back, tail, mt, art::bodyColor);
            add(out.back, tail, mt, art::lineColor, width);
        } else {
            add(out.back, *tailPaths[i], mt, art::lineColor, width * 2.6f);
            add(out.back, *tailPaths[i], mt, art::bodyColor, width);
        }
        if (i == 0 && farBehind) drawArm(0, true, out.back);
        add(out.back, outline, mt, art::bodyColor);
        add(out.back, p.turned(*earPaths[i], i), mt, art::earColor, 0, &outline);
        add(out.back, p.turned(*shadePaths[i], i), mt, art::earColor, 0, &outline);
        add(out.back, p.turned(*clothPaths[i], i), mt, art::clothColor, 0, &outline);
        add(out.back, p.turned(*clothShadePaths[i], i), mt, art::clothShadeColor, 0, &outline);
        add(out.back, outline, mt, art::lineColor, width);
        add(out.back, p.turned(*linePaths[i], i), mt, art::lineColor, width);
        add(out.back, p.turned(*detailPaths[i], i), mt, art::earShadeColor, width * 0.85f);
        if (i == 1 || i == 2) {
            add(out.back, *facePaths[i], headT, art::earShadeColor, width * 0.85f);
            add(out.back, i == 1 ? art::mouse1Nose : art::mouse2Nose, headT, art::inkColor);
        } else {
            add(out.back, *facePaths[i], headT, art::inkColor, width);
        }

        const Matrix eyesMount = mt * p.eyeTransform(i);
        if (s.closure >= MausholdEyeClosedAt) {
            for (int e = 0; e < 2; ++e) {
                const int idx = i * 2 + e;
                Path arc;
                const bool adult = (i == 1 || i == 2);
                const float w = adult ? 2.0f : 1.3f;
                arc.push_back({'M', {eyeX[idx] - w, eyeY[idx], 0, 0, 0, 0}});
                arc.push_back({'Q', {eyeX[idx], eyeY[idx] + 1.0f, eyeX[idx] + w, eyeY[idx], 0, 0}});
                add(out.back, arc, eyesMount, art::inkColor, 1.1f);
            }
        } else {
            const float sy = std::max(0.16f, 1 - s.closure);
            for (int e = 0; e < 2; ++e) {
                const int idx = i * 2 + e;
                const Matrix blink = Matrix::translate(eyeX[idx], eyeY[idx]) * Matrix::scale(1, sy)
                                   * Matrix::translate(-eyeX[idx], -eyeY[idx]);
                const Matrix eyesT = eyesMount * blink;
                add(out.back, *eyeSil[idx], eyesT, art::inkColor);
                add(out.back, *glint[idx], eyesT, art::bodyColor, 0, eyeSil[idx]);
            }
        }
    }

    if (!farBehind) drawArm(0, true, out.front);
    drawArm(0, false, out.front);
    for (int i : {1, 2}) {
        drawArm(i, false, out.front);
        drawArm(i, true, out.front);
    }
    return out;
}

inline int hitZone(Point canvas, const Pose& pose) {
    Path transition;
    const Path* sil[3] = {&pose.pupPath(art::mouse0Silhouette, art::sideSilhouette, transition), &art::mouse1Silhouette,
                          &art::mouse2Silhouette};
    for (int i = 0; i < 3; ++i) {
        const Matrix mt = pose.mouseTransform(i);
        const Point q = mt.inverse().map(canvas);
        if (containsPath(pose.turned(*sil[i], i), q)) return q.y < Pose::joint(i, false).y ? 1 : 2;
        if (containsPath(pose.arm(i, true).outline, q) || containsPath(pose.arm(i, false).outline, q)) return 2;
    }
    return 0;
}

} // namespace kuroumaushold
