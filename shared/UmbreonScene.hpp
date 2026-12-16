#pragma once
#include "UmbreonArt.hpp"
#include "CharacterHeadTurn.hpp"
#include "Rig.hpp"
#include <algorithm>
#include <cmath>
#include <iterator>
#include <vector>

namespace kuroumbreon {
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
    float yaw = 0, pitch = 0, tilt = 0, time = 0, closure = 0, sleep = 0, earFold = 0;
    Point left{164,235}, right{204,235}, gaze{};
    Point leftTarget{164,235}, rightTarget{204,235};
    bool leftTyping = false, rightTyping = false, leftHoldingPen = false;
    float leftReach = 0, rightReach = 0;
    template<class Physics> static State from(const Physics& p) {
        State s;
        s.lift = ease(p.scruffDrag.value);
        s.swing = std::clamp(p.scruffSwing.value, -1.0f, 1.0f);
        s.vertical = std::clamp(p.scruffSwingY.value, -1.0f, 1.0f);
        s.bodyShift = p.bodyShiftX.value;
        s.bodyTilt = p.bodyTilt.value;
        s.dizzy = p.dizzyIntensity.value;
        s.yaw = p.headYaw.value; s.pitch = p.headPitch.value; s.tilt = p.headTilt.value; s.time = p.time;
        s.closure = std::clamp(p.effectiveEyeClosure(), 0.0f, 1.0f);
        s.sleep = ease(p.lieIntensity.value);
        s.earFold = std::clamp(p.earFold.value, 0.0f, 1.0f);
        const auto l = p.leftPaw.point(), r = p.rightPaw.point(), g = p.eyeGaze.point();
        s.left = {l.x, l.y}; s.right = {r.x, r.y}; s.gaze = {g.x, g.y};
        s.leftTarget = {p.leftPaw.x.target, p.leftPaw.y.target};
        s.rightTarget = {p.rightPaw.x.target, p.rightPaw.y.target};
        s.leftTyping = p.leftPawTyping; s.rightTyping = p.rightPawTyping;
        s.leftHoldingPen = p.leftPawOnMouse && p.isTabletActive;
        s.leftReach = std::clamp(p.leftPawReach.value, 0.0f, 1.0f);
        s.rightReach = std::clamp(p.rightPawReach.value, 0.0f, 1.0f);
        return s;
    }
};

inline Point armRoot(float side) {
    return {side < 0 ? kurorig::UmbreonArmLeftRootX : kurorig::UmbreonArmRightRootX, kurorig::UmbreonArmRootY};
}
inline Point armWristRest(float side) {
    return {side < 0 ? kurorig::UmbreonArmLeftWristX : kurorig::UmbreonArmRightWristX, kurorig::UmbreonArmWristY};
}
inline Point armPawRest(float side) {
    return {side < 0 ? kurorig::UmbreonArmLeftPawX : kurorig::UmbreonArmRightPawX,
            side < 0 ? kurorig::UmbreonArmLeftPawY : kurorig::UmbreonArmRightPawY};
}

// Split forelimb: the paw only rotates and translates (fixed shape); the upper
// limb follows the seated shoulder tangent and only the shaft below the
// shoulder zone stretches along the arm axis (width stays constant). At rest
// the warp is the exact traced artwork.
struct ArmTransform {
    Matrix lower;
    Point root, axis, lateral;
    float shoulderZone = 0, shoulderBlend = 1, restLen = 1, shaftLen = 1, angle = 0, shaftScale = 1;
    // Tangency points lie bend units either side of the virtual pivot.
    static constexpr float bend = kurorig::UmbreonArmBendLimit;
    float warp(float s) const {
        const float a = shoulderZone, b = shoulderZone + shoulderBlend;
        if (s >= restLen - kurorig::UmbreonArmWristZone) return shaftLen + (s - restLen);
        if (s <= a) return s;
        if (s < b) return s + (shaftScale - 1) * (s - a) * (s - a) / (2 * std::max(0.001f, shoulderBlend));
        return s + (shaftScale - 1) * (shoulderBlend * 0.5f + (s - b));
    }
    float unwarp(float sw) const {
        const float a = shoulderZone, b = shoulderZone + shoulderBlend;
        if (sw >= shaftLen - kurorig::UmbreonArmWristZone) return restLen + (sw - shaftLen);
        if (sw <= a) return sw;
        const float wb = warp(b);
        if (sw >= wb) return b + (sw - wb) / shaftScale;
        const float c = (shaftScale - 1) / (2 * std::max(0.001f, shoulderBlend));
        if (std::abs(c) < 1e-6f) return sw;
        return a + (-1 + std::sqrt(std::max(0.0f, 1 + 4 * c * (sw - a)))) / (2 * c);
    }
    // Replace the seated corner with a cubic matching the chest and shaft.
    // Translate the entire cross-section to keep both edges equally spaced.
    float shoulderShift(float s, float radius) const {
        const bool left = root.x < kurorig::UmbreonArtCenterX;
        const float outward = left ? angle : -angle;
        if (outward <= 0) return 0;
        const auto* edge = left ? art::leftShoulderProfile : art::rightShoulderProfile;
        const auto count = left ? std::size(art::leftShoulderProfile) : std::size(art::rightShoulderProfile);
        const auto sample = [&](float x) -> std::pair<float, float> {
            for (size_t i = 1; i < count; ++i) {
                if (x > edge[i].x) continue;
                const auto a = edge[i - 1], b = edge[i];
                const float slope = (b.y - a.y) / (b.x - a.x);
                return {a.y + (x - a.x) * slope, slope};
            }
            return {edge[count - 1].y, 0};
        };
        const auto [a, da] = sample(-bend);
        const auto [b, db] = sample(bend);
        const float t = (s + bend) / (2 * bend), u = 1 - t;
        const float slope = u * da * (radius - a) - t * db * (radius - b);
        const float target = a + (b - a) * t * t * (3 - 2 * t) + angle * t * u * slope;
        return (target - sample(s).first) * ease(outward / kurorig::UmbreonArmSmoothAngle);
    }
    // Join the seated tangent to the reaching shaft with a circular arc.
    // Offset each cross-section along the normal, preserving its width.
    Point map(Point p) const {
        const float dx = p.x - root.x, dy = p.y - root.y;
        const float s = dx * axis.x + dy * axis.y;
        const float n = dx * lateral.x + dy * lateral.y;
        if (s <= -bend) return p;
        if (s < bend) {
            if (std::abs(angle) < 1e-6f) return p;
            const float phi = angle * (s + bend) / (2 * bend);
            const float radius = bend / std::tan(angle * 0.5f);
            const float shifted = n + shoulderShift(s, radius);
            const float along = (radius - shifted) * std::sin(phi) - bend;
            const float halfSin = std::sin(phi * 0.5f);
            const float across = shifted + (radius - shifted) * 2 * halfSin * halfSin;
            return {root.x + axis.x * along + lateral.x * across,
                    root.y + axis.y * along + lateral.y * across};
        }
        const float sw = warp(s);
        const float c = std::cos(angle), sn = std::sin(angle);
        const float ax = axis.x * sw + lateral.x * n;
        const float ay = axis.y * sw + lateral.y * n;
        return {root.x + c * ax - sn * ay, root.y + sn * ax + c * ay};
    }
    Point inverseMap(Point p) const {
        const float dx = p.x - root.x, dy = p.y - root.y;
        const float x = dx * axis.x + dy * axis.y, y = dx * lateral.x + dy * lateral.y;
        if (x <= -bend) return p;
        const float c = std::cos(angle), sn = std::sin(angle);
        const float sw = c * x + sn * y;
        float s, n;
        if (sw < bend) {
            if (std::abs(angle) < 1e-6f) return p;
            const float k = std::tan(angle * 0.5f) / bend;
            const float phi = std::atan2((x + bend) * k, 1 - y * k);
            s = (2 * bend) * phi / angle - bend;
            n = y - (x + bend) * std::tan(phi * 0.5f) - shoulderShift(s, 1 / k);
        } else {
            s = unwarp(sw);
            n = -sn * x + c * y;
        }
        return {root.x + axis.x * s + lateral.x * n, root.y + axis.y * s + lateral.y * n};
    }
    // Long straight edges are subdivided before mapping: the shoulder blend is
    // non-linear, so a chord between two mapped endpoints would peel away from
    // the curved ink lines and leave a transparent slit through the arm.
    Path mapPath(Path path) const {
        constexpr float step = 2.0f;
        Path out;
        out.reserve(path.size() * 2);
        Point current{0, 0};
        for (const auto& command : path) {
            if (command.op == 'M') {
                current = {command.v[0], command.v[1]};
                const Point q = map(current);
                Command c{'M', {q.x, q.y, 0, 0, 0, 0}};
                out.push_back(c);
            } else if (command.op == 'L') {
                const Point target{command.v[0], command.v[1]};
                const float dx = target.x - current.x, dy = target.y - current.y;
                const float dist = std::hypot(dx, dy);
                if (dist > step) {
                    const int n = static_cast<int>(std::ceil(dist / step));
                    for (int i = 1; i < n; ++i) {
                        const float t = static_cast<float>(i) / static_cast<float>(n);
                        const Point q = map({current.x + dx * t, current.y + dy * t});
                        Command c{'L', {q.x, q.y, 0, 0, 0, 0}};
                        out.push_back(c);
                    }
                }
                const Point q = map(target);
                Command c{'L', {q.x, q.y, 0, 0, 0, 0}};
                out.push_back(c);
                current = target;
            } else {
                Command c = command;
                const int count = command.op == 'C' ? 6 : command.op == 'Q' ? 4 : 0;
                for (int i = 0; i < count; i += 2) {
                    const auto q = map({command.v[i], command.v[i + 1]});
                    c.v[i] = q.x;
                    c.v[i + 1] = q.y;
                }
                out.push_back(c);
            }
        }
        return out;
    }
};

struct Pose {
    State state;
    Matrix body, torso, head, tail, leftEar, rightEar;
    Point left, right;
    float leftKeyReach = 0, rightKeyReach = 0;
    explicit Pose(State s) : state(s) {
        using namespace kurorig;
        const auto overKeys = [](Point point) {
            return ease((point.x - UmbreonKeyboardApproachX) / UmbreonKeyboardApproachWidth)
                 * ease((point.y - UmbreonKeyboardApproachY) / UmbreonKeyboardApproachDepth);
        };
        leftKeyReach = s.leftHoldingPen ? 0 : std::max(overKeys(s.leftTarget), overKeys(s.left));
        rightKeyReach = std::max(overKeys(s.rightTarget), overKeys(s.right));
        const auto seated = Matrix::translate(SeatX + s.bodyShift, SeatY + UmbreonSeatOffsetY)
            * Matrix::rotate(s.bodyTilt * UmbreonBodyTiltGain * (1 - s.lift))
            * Matrix::scale(UmbreonScale, UmbreonScale)
            * Matrix::translate(-UmbreonArtCenterX, -UmbreonArtSeatY);
        const Point grip = seated.map({UmbreonArtGripX, UmbreonArtGripY});
        const Point pin = mix(grip, {SeatX, UmbreonCanvasGripY}, s.lift);
        body = Matrix::translate(pin.x, pin.y) * Matrix::rotate(s.swing * s.lift * UmbreonSwingGain)
             * Matrix::translate(-grip.x, -grip.y) * seated;
        torso = Matrix::translate(0, std::sin(s.time * 2.1f) * UmbreonBreathBob + s.sleep * UmbreonSleepBodyDrop);
        const auto offset = CharacterHeadTurn(s.yaw, s.pitch, s.lift).offset(UmbreonHeadDepth, UmbreonHeadDepth);
        head = Matrix::translate(UmbreonHeadCenterX + offset.x + s.yaw * 1.5f,
                                 UmbreonHeadCenterY + offset.y + s.sleep * UmbreonSleepHeadDrop)
             * Matrix::rotate(s.tilt * UmbreonHeadTiltGain + s.yaw * 0.04f)
             * Matrix::translate(-UmbreonHeadCenterX, -UmbreonHeadCenterY);
        const float fold = std::clamp(s.earFold, 0.0f, 1.0f);
        const float sway = std::sin(s.time * 1.8f) * UmbreonSwayAngle + s.swing * s.lift * 0.06f - s.tilt * 0.05f;
        leftEar = Matrix::translate(UmbreonEarLeftPivotX, UmbreonEarLeftPivotY)
                * Matrix::rotate(-fold * UmbreonEarFoldGain + sway)
                * Matrix::translate(-UmbreonEarLeftPivotX, -UmbreonEarLeftPivotY);
        rightEar = Matrix::translate(UmbreonEarRightPivotX, UmbreonEarRightPivotY)
                 * Matrix::rotate(fold * UmbreonEarFoldGain + sway)
                 * Matrix::translate(-UmbreonEarRightPivotX, -UmbreonEarRightPivotY);
        tail = Matrix::translate(UmbreonTailPivotX, UmbreonTailPivotY)
             * Matrix::rotate(std::sin(s.time * 1.7f) * UmbreonTailWagGain * (1 - s.sleep)
                              + s.sleep * UmbreonTailSleepAngle + s.swing * s.lift * UmbreonLiftSwingTail)
             * Matrix::translate(-UmbreonTailPivotX, -UmbreonTailPivotY);
        const Matrix w = body * torso;
        const auto reachAmount = [&](Point paw, Point rest, float spring) {
            return std::max(ease(spring),
                ease(std::hypot(paw.x - rest.x, paw.y - rest.y) / UmbreonReachDistance)) * (1 - s.sleep);
        };
        const auto pawTarget = [&](Point paw, Point rest, float spring, float side) {
            const float reach = reachAmount(paw, rest, spring);
            const Point idle = armPawRest(side);
            const Point seat = mix(idle, w.inverse().map(paw), reach);
            const Point hanging{idle.x + side * UmbreonHangingSpread - s.swing * UmbreonHangingSwing,
                                idle.y + UmbreonHangingDrop + s.vertical * UmbreonHangingVertical};
            return mix(seat, hanging, s.lift);
        };
        left = pawTarget(s.left, {164, 235}, s.leftReach, -1);
        right = pawTarget(s.right, {204, 235}, s.rightReach, 1);
    }

    ArmTransform arm(float side) const {
        using namespace kurorig;
        const Point target = side < 0 ? left : right;
        const Point s = armRoot(side), w0 = armWristRest(side), p0 = armPawRest(side);
        const float d0x = w0.x - s.x, d0y = w0.y - s.y;
        const float restLen = std::max(0.001f, std::hypot(d0x, d0y));
        const float phi0 = std::atan2(d0y, d0x);
        const float offX = p0.x - w0.x, offY = p0.y - w0.y;
        const float r = std::max(0.0001f, std::hypot(offX, offY));
        const float beta = std::atan2(offY, offX) - phi0;
        const float cb = std::cos(beta), sb = std::sin(beta);
        const float minLen = restLen * UmbreonArmMinStretch;
        const float maxLen = restLen * UmbreonArmMaxStretch;
        const auto reachM = [&](float l) { return std::sqrt(l * l + r * r + 2 * l * r * cb); };
        const float mMin = reachM(minLen), mMax = reachM(maxLen);
        float dx = target.x - s.x, dy = target.y - s.y;
        float m = std::hypot(dx, dy);
        if (m < 0.0001f) { dx = d0x; dy = d0y; m = restLen; }
        const float mc = std::clamp(m, mMin, mMax);
        if (mc != m) { dx *= mc / m; dy *= mc / m; m = mc; }
        // Closed-form two-point solve: shoulder S, wrist cut W and paw centre P0
        // keep |W - P0| fixed while W slides along the arm axis.
        const float disc = std::max(0.0f, m * m - r * r * sb * sb);
        const float l = std::max(0.001f, -r * cb + std::sqrt(disc));
        const float psi = std::atan2(dy, dx) - std::atan2(r * sb, l + r * cb);
        const float theta = psi - phi0;
        const Point wt{s.x + l * std::cos(psi), s.y + l * std::sin(psi)};
        const float c = std::cos(theta), sn = std::sin(theta);
        const float ux = d0x / restLen, uy = d0y / restLen;
        // Keep the full gold marking above the stretch transition.
        const float zone = UmbreonArmShoulderZone;
        const float blend = UmbreonArmShoulderBlend;
        const float flexible = restLen - UmbreonArmWristZone - zone - blend * 0.5f;
        const float shaftScale = 1 + (l - restLen) / flexible;
        ArmTransform out;
        out.lower = {c, sn, -sn, c, wt.x - (c * w0.x - sn * w0.y), wt.y - (sn * w0.x + c * w0.y)};
        out.root = s;
        out.axis = {ux, uy};
        out.lateral = {-uy, ux};
        out.shoulderZone = zone;
        out.shoulderBlend = blend;
        out.restLen = restLen;
        out.shaftLen = l;
        out.angle = theta;
        out.shaftScale = shaftScale;
        return out;
    }

    Matrix device(Point desk, Point hand, float angle, float swingGain) const {
        const Point target = mix(desk, hand, state.lift);
        return Matrix::translate(target.x, target.y) * Matrix::rotate((angle + state.swing * swingGain) * state.lift)
             * Matrix::translate(-desk.x, -desk.y);
    }
    Matrix keyboardTransform(Point grip) const {
        return device(grip, (body * torso).map(right), kurorig::UmbreonKeyboardCarryAngle, kurorig::UmbreonKeyboardSwingGain);
    }
    Matrix pointerTransform(Point desk) const {
        return device(desk, (body * torso).map(left), kurorig::UmbreonPointerCarryAngle, kurorig::UmbreonDeviceSwingGain);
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
        if (hit) inside = !inside;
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

inline Scene scene(const Pose& p, uint32_t rimColor = 0xFFFFFF) {
    using namespace kurorig;
    Scene out;
    const auto& s = p.state;
    const auto add = [](std::vector<Layer>& layers, const Path& path, Matrix m, uint32_t color,
                        float stroke = 0, const Path* clip = nullptr) {
        layers.push_back({path, m, color, 0, stroke, clip ? *clip : Path{}, std::nullopt});
    };
    // Sticker rim: pre-transform the silhouette so the stroke keeps one width
    // under the arm stretch, then paint all rims behind every part.
    const float rim = 2 * UmbreonOutlineWidth;
    const auto addRim = [&](std::vector<Layer>& layers, const Path& path, Matrix m) {
        add(layers, transformed(path, m), Matrix{}, rimColor, rim);
    };
    const Matrix world = p.body * p.torso;
    const Matrix headT = world * p.head;
    const Matrix tailT = world * p.tail;
    const Matrix leftEarT = headT * p.leftEar;
    const Matrix rightEarT = headT * p.rightEar;
    const Matrix leftPawT = world;
    const Matrix rightPawT = world;
    addRim(out.whiteBack, art::tailSilhouette, tailT);
    addRim(out.whiteBack, art::leftHindPawSilhouette, leftPawT);
    addRim(out.whiteBack, art::rightHindPawSilhouette, rightPawT);
    addRim(out.whiteBack, art::bodySilhouette, world);
    addRim(out.whiteBack, art::leftEarSilhouette, leftEarT);
    addRim(out.whiteBack, art::rightEarSilhouette, rightEarT);
    addRim(out.whiteBack, art::headSilhouette, headT);

    // 1. Tail behind the seated torso.
    add(out.back, art::tailPatch, tailT, art::bodyColor);
    add(out.back, art::tailSilhouette, tailT, art::inkColor);
    add(out.back, art::tailFill, tailT, art::bodyColor);
    add(out.back, art::tailShadow, tailT, art::shadowColor);
    add(out.back, art::tailRing, tailT, art::ringColor);
    add(out.back, art::tailRing2, tailT, art::ring2Color);

    // 2. Torso extends behind the moving jaw and forelimbs.
    add(out.back, art::bodySilhouette, world, art::inkColor);
    add(out.back, art::bodyFill, world, art::bodyColor);
    add(out.back, art::torsoPatch, world, art::bodyColor);
    add(out.back, art::bodyShadow, world, art::shadowColor);
    add(out.back, art::bodyRing, world, art::ringColor);
    add(out.back, art::bodyRing2, world, art::ring2Color);

    // 2b. Hind paws and their gold rings sit in front of the haunches and stay
    // visible in every pose. Inner leg rings ride with the forelimbs below.
    const Path* pawSil[2] = {&art::leftHindPawSilhouette, &art::rightHindPawSilhouette};
    const Path* pawShadow[2] = {&art::leftHindPawShadow, &art::rightHindPawShadow};
    const Path* pawInk[2] = {&art::leftHindPawInk, &art::rightHindPawInk};
    const Path* pawRing[2] = {&art::leftHindPawRing, &art::rightHindPawRing};
    const Path* pawRing2[2] = {&art::leftHindPawRing2, &art::rightHindPawRing2};
    const Matrix pawM[2] = {leftPawT, rightPawT};
    for (int i = 0; i < 2; ++i) {
        add(out.back, *pawSil[i], pawM[i], art::bodyColor);
        add(out.back, *pawShadow[i], pawM[i], art::shadowColor);
        add(out.back, *pawRing[i], pawM[i], art::ringColor);
        add(out.back, *pawRing2[i], pawM[i], art::ring2Color);
        add(out.back, *pawInk[i], pawM[i], art::inkColor);
    }

    // 3. Ear-base patches stay in head space; ears rotate behind the head.
    add(out.back, art::leftEarPatch, headT, art::bodyColor);
    add(out.back, art::rightEarPatch, headT, art::bodyColor);
    const Path* earSil[2] = {&art::leftEarSilhouette, &art::rightEarSilhouette};
    const Path* earFill[2] = {&art::leftEarFill, &art::rightEarFill};
    const Path* earRing[2] = {&art::leftEarRing, &art::rightEarRing};
    const Path* earRing2[2] = {&art::leftEarRing2, &art::rightEarRing2};
    const Matrix earM[2] = {leftEarT, rightEarT};
    for (int i = 0; i < 2; ++i) {
        add(out.back, *earSil[i], earM[i], art::inkColor);
        add(out.back, *earFill[i], earM[i], art::bodyColor);
        add(out.back, *earRing[i], earM[i], art::ringColor);
        add(out.back, *earRing2[i], earM[i], art::ring2Color);
    }

    // 4. Head and face details move independently of the torso.
    add(out.back, art::headSilhouette, headT, art::inkColor);
    add(out.back, art::headFill, headT, art::bodyColor);
    add(out.back, art::headRing, headT, art::ringColor);
    add(out.back, art::headRing2, headT, art::ring2Color);
    add(out.back, art::headNose, headT, art::noseColor);

    // 5. Narrow the eye opening on blink, keeping the moving pupil and glint rigid.
    if (s.closure >= UmbreonEyeClosedAt) {
        add(out.back, art::closedEyes, headT, art::inkColor, 1.7f);
    } else {
        const float sy = std::max(0.12f, 1 - s.closure);
        const float gx = s.gaze.x * UmbreonPupilTravelX;
        const float gy = s.gaze.y * UmbreonPupilTravelY;
        const Path* sil[2] = {&art::leftEyeSilhouette, &art::rightEyeSilhouette};
        const Path* red[2] = {&art::leftEyeRed, &art::rightEyeRed};
        const Path* pupil[2] = {&art::leftPupil, &art::rightPupil};
        const Path* glint[2] = {&art::leftGlint, &art::rightGlint};
        const float eyeX[2] = {UmbreonLeftEyeX, UmbreonRightEyeX};
        for (int i = 0; i < 2; ++i) {
            const Matrix blink = Matrix::translate(eyeX[i], UmbreonEyeY) * Matrix::scale(1, sy)
                               * Matrix::translate(-eyeX[i], -UmbreonEyeY);
            const Matrix eyesT = headT * blink;
            add(out.back, *sil[i], eyesT, art::inkColor);
            add(out.back, *red[i], eyesT, art::eyeColor);
            const Path aperture = transformed(*sil[i], blink);
            const Path reflection = transformed(*red[i], blink);
            add(out.back, translated(*pupil[i], gx, gy), headT, art::inkColor, 0, &aperture);
            add(out.back, translated(*glint[i], gx * UmbreonGlintTravelGain, gy * UmbreonGlintTravelGain),
                headT, art::glintColor, 0, &reflection);
        }
    }

    // 6. Split forelimbs in front: warped upper limb + rigid paw.
    for (float side : {-1.0f, 1.0f}) {
        const ArmTransform arm = p.arm(side);
        const Matrix upperT = world;
        const Matrix lowerT = world * arm.lower;
        const Path* upSil = side < 0 ? &art::leftArmUpperSilhouette : &art::rightArmUpperSilhouette;
        const Path* upShadow = side < 0 ? &art::leftArmUpperShadow : &art::rightArmUpperShadow;
        const Path* upInk = side < 0 ? &art::leftArmUpperInk : &art::rightArmUpperInk;
        const Path* loSil = side < 0 ? &art::leftArmLowerSilhouette : &art::rightArmLowerSilhouette;
        const Path* loShadow = side < 0 ? &art::leftArmLowerShadow : &art::rightArmLowerShadow;
        const Path* loInk = side < 0 ? &art::leftArmLowerInk : &art::rightArmLowerInk;
        const Path upSilPath = arm.mapPath(*upSil);
        const Path upShadowPath = arm.mapPath(*upShadow);
        const Path upInkPath = arm.mapPath(*upInk);
        addRim(out.whiteBack, upSilPath, upperT);
        addRim(out.whiteBack, *loSil, lowerT);
        addRim(out.whiteOnKeys, upSilPath, upperT);
        addRim(out.whiteOnKeys, *loSil, lowerT);
        add(out.front, upSilPath, upperT, art::bodyColor);
        add(out.front, upShadowPath, upperT, art::shadowColor);
        add(out.front, upInkPath, upperT, art::inkColor);
        add(out.front, *loSil, lowerT, art::bodyColor);
        add(out.front, *loShadow, lowerT, art::shadowColor);
        add(out.front, *loInk, lowerT, art::inkColor);
        const Path* armRing = side < 0 ? &art::leftArmRing : &art::rightArmRing;
        const Path* armRing2 = side < 0 ? &art::leftArmRing2 : &art::rightArmRing2;
        add(out.front, arm.mapPath(*armRing), upperT, art::ringColor);
        add(out.front, arm.mapPath(*armRing2), upperT, art::ring2Color);
    }
    return out;
}

inline int hitZone(Point canvas, const Pose& pose) {
    const Matrix world = pose.body * pose.torso;
    const Point q = world.inverse().map(canvas);
    const Point headLocal = pose.head.inverse().map(q);
    if (containsPath(art::headSilhouette, headLocal)) return 1;
    if (containsPath(art::leftEarSilhouette, pose.leftEar.inverse().map(headLocal)) ||
        containsPath(art::rightEarSilhouette, pose.rightEar.inverse().map(headLocal))) return 1;
    if (containsPath(art::bodySilhouette, q)) return 2;
    if (containsPath(art::leftHindPawSilhouette, q) ||
        containsPath(art::rightHindPawSilhouette, q)) return 2;
    if (containsPath(art::tailSilhouette, pose.tail.inverse().map(q))) return 2;
    for (float side : {-1.0f, 1.0f}) {
        const ArmTransform arm = pose.arm(side);
        const Path* upSil = side < 0 ? &art::leftArmUpperSilhouette : &art::rightArmUpperSilhouette;
        const Path* loSil = side < 0 ? &art::leftArmLowerSilhouette : &art::rightArmLowerSilhouette;
        if (containsPath(*upSil, arm.inverseMap(q)) ||
            containsPath(*loSil, arm.lower.inverse().map(q))) return 2;
    }
    return 0;
}
} // namespace kuroumbreon
