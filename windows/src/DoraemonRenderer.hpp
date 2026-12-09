#pragma once

#include "CatPhysics.hpp"
#include "CharacterDragPose.hpp"
#include "../../shared/CharacterHeadTurn.hpp"
#include "ResourceIds.h"
#include <objidl.h>
#include <gdiplus.h>
#include <array>
#include <memory>
#include <functional>

class DoraemonRenderer {
public:
    static constexpr Pt ScruffGrip{kurorig::SeatX, kurorig::DoraemonCanvasGripY};

    static std::unique_ptr<DoraemonRenderer> load() {
        auto skin = std::make_unique<DoraemonRenderer>();
        Sprite mask;
        if (!skin->head.load(IDR_DORAEMON_HEAD) ||
            !skin->body.load(IDR_DORAEMON_BODY) ||
            !skin->collar.load(IDR_DORAEMON_COLLAR) ||
            !skin->bell.load(IDR_DORAEMON_BELL) ||
            !skin->hand.load(IDR_DORAEMON_HAND) ||
            !skin->rightFoot.load(IDR_DORAEMON_RIGHT_FOOT) ||
            !mask.load(IDR_DORAEMON_SHOULDER_MASK) ||
            !skin->buildShoulderMasks(*mask.image)) {
            return nullptr;
        }
        return skin;
    }

    static CatHitZone hitTest(Pt point, const CatPhysics& physics) {
        Pose pose(physics);
        pose.body.Invert();
        pose.figure.Invert();
        pose.head.Invert();
        Gdiplus::PointF bodyPoint(point.x, point.y);
        pose.body.TransformPoints(&bodyPoint, 1);
        Gdiplus::PointF facePoint = bodyPoint;
        pose.figure.TransformPoints(&facePoint, 1);
        pose.head.TransformPoints(&facePoint, 1);

        float headX = (facePoint.X - 64.0f) / 39.0f;
        float headY = (facePoint.Y - 46.0f) / 34.0f;
        if (headX * headX + headY * headY <= 1.0f) return CatHitZone::Head;

        pose.torso.Invert();
        pose.torso.TransformPoints(&bodyPoint, 1);
        pose.figure.TransformPoints(&bodyPoint, 1);
        float bodyX = (bodyPoint.X - 64.0f) / 44.0f;
        float bodyY = (bodyPoint.Y - 105.0f) / 24.0f;
        if (bodyX * bodyX + bodyY * bodyY <= 1.0f) return CatHitZone::Body;
        return CatHitZone::None;
    }

    static CharacterDragPose::Hands dragHands(const CatPhysics& physics) {
        Pose pose(physics);
        const auto wrists = pose.wrists(physics);
        return {CharacterDragPose::map({wrists.left.point.X, wrists.left.point.Y}, pose.body),
                CharacterDragPose::map({wrists.right.point.X, wrists.right.point.Y}, pose.body)};
    }

    void draw(Gdiplus::Graphics& g, const CatPhysics& physics, Gdiplus::Color eyeColor, bool alwaysHunt,
              const Gdiplus::GraphicsPath& keyboardDeck,
              const std::function<void()>& drawHeldPointer = {}) const {
        using namespace Gdiplus;
        Pose pose(physics);
        GraphicsState scene = g.Save();
        GraphicsState behindKeyboard = g.Save();
        g.SetInterpolationMode(InterpolationModeHighQualityBicubic);
        g.SetClip(&keyboardDeck, CombineModeExclude);
        g.MultiplyTransform(&pose.body);
        g.MultiplyTransform(&pose.torso);
        g.MultiplyTransform(&pose.figure);
        body.draw(g);
        rightFoot.draw(g);
        g.Restore(behindKeyboard);

        // Keep carried peripherals above the feet, with the gripping hands in front.
        if (drawHeldPointer) drawHeldPointer();
        g.SetInterpolationMode(InterpolationModeHighQualityBicubic);
        g.MultiplyTransform(&pose.body);
        const auto [left, right] = pose.wrists(physics);
        drawSleeve(g, pose.figure, left, pose.drag.lift, true);
        drawSleeve(g, pose.figure, right, pose.drag.lift, false);
        hand.draw(g, left.point.X - 99.0f, left.point.Y - 107.2f);
        hand.draw(g, right.point.X - 99.0f, right.point.Y - 107.2f);

        // Cover the sleeve roots with the band, then draw the chin over it.
        const auto collarState = g.Save();
        g.MultiplyTransform(&pose.torso);
        g.MultiplyTransform(&pose.figure);
        collar.draw(g);
        g.Restore(collarState);

        g.MultiplyTransform(&pose.figure);
        g.MultiplyTransform(&pose.head);
        head.draw(g);
        drawFace(g, pose.face, physics, eyeColor, alwaysHunt);
        g.Restore(scene);

        const auto bellState = g.Save();
        g.SetInterpolationMode(InterpolationModeHighQualityBicubic);
        g.SetClip(&keyboardDeck, CombineModeExclude);
        g.MultiplyTransform(&pose.body);
        g.MultiplyTransform(&pose.torso);
        g.MultiplyTransform(&pose.figure);
        bell.draw(g);
        g.Restore(bellState);
    }

private:
    static constexpr float SpriteSize = 128.0f;
    static constexpr float RadToDeg = 57.2957795f;
    static constexpr float BodyScale = 1.6f;
    static constexpr float ArtworkScale = 1.12f;
    static Gdiplus::Color ink(BYTE alpha = 255) { return Gdiplus::Color(alpha, 11, 17, 22); }

    struct Sprite {
        struct ReleaseStream {
            void operator()(IStream* stream) const { stream->Release(); }
        };
        // GDI+ decodes stream-backed images lazily. Destroy the bitmap before releasing the stream.
        std::unique_ptr<IStream, ReleaseStream> stream;
        std::unique_ptr<Gdiplus::Bitmap> image;

        bool load(int id) {
            HMODULE module = GetModuleHandleW(nullptr);
            HRSRC resource = FindResourceW(module, MAKEINTRESOURCEW(id), RT_RCDATA);
            if (!resource) return false;
            const void* bytes = LockResource(LoadResource(module, resource));
            const DWORD size = SizeofResource(module, resource);
            if (!bytes || !size) return false;

            IStream* backing = nullptr;
            if (FAILED(CreateStreamOnHGlobal(nullptr, TRUE, &backing))) return false;
            stream.reset(backing);
            ULONG written = 0;
            LARGE_INTEGER beginning{};
            if (FAILED(stream->Write(bytes, size, &written)) || written != size ||
                FAILED(stream->Seek(beginning, STREAM_SEEK_SET, nullptr))) return false;
            image.reset(Gdiplus::Bitmap::FromStream(stream.get()));
            return image && image->GetLastStatus() == Gdiplus::Ok;
        }

        void draw(Gdiplus::Graphics& g, float x = 0, float y = 0) const {
            g.DrawImage(image.get(), Gdiplus::RectF(x, y, SpriteSize, SpriteSize));
        }
    };

    struct Wrist {
        Gdiplus::PointF point;
        float reach;
    };

    struct Wrists { Wrist left, right; };

    struct FaceSurface {
        float downward;
        CharacterHeadTurn turn;
        float squeeze;

        FaceSurface(float yaw, float pitch, float lift)
            : downward(std::clamp(pitch, 0.0f, 1.0f)),
              turn(yaw * kurorig::DoraemonFaceYawGain,
                   pitch * (kurorig::DoraemonFacePitchGain +
                            downward * (kurorig::DoraemonFaceDownPitchGain - kurorig::DoraemonFacePitchGain)), lift),
              squeeze(kurorig::DoraemonFaceYawSqueeze * std::min(1.0f, std::abs(yaw)) * (1 - lift)) {}

        Gdiplus::PointF project(Gdiplus::PointF point) const {
            using namespace kurorig;
            // Depth from the un-narrowed sphere position so the centre stays the closest
            // point; narrowing first would lift the rim depth and flatten the bulge.
            const float rawX = point.X - DoraemonFaceCenterX;
            const float y = point.Y - DoraemonFaceCenterY;
            const float u = rawX / DoraemonFaceRadiusX, v = y / DoraemonFaceRadiusY;
            const float depth = DoraemonFaceDepth * std::sqrt(std::max(0.0f, 1 - u * u - v * v));
            // Narrow only the horizontal position; depth is untouched.
            const float x = rawX * (1 - squeeze);
            const auto shift = turn.anchorOffset(x, y, depth - downward * DoraemonFaceDownPivotDepth);
            return {point.X + shift.x, point.Y + shift.y};
        }

        template<size_t N>
        void path(Gdiplus::GraphicsPath& result, const kurorig::DoraemonFaceNode (&nodes)[N]) const {
            Gdiplus::PointF current;
            for (const auto& node : nodes) {
                const auto& p = node.points;
                if (node.op == 'M') {
                    result.StartFigure();
                    current = {p[0], p[1]};
                    continue;
                }
                if (node.op == 'Z') {
                    result.CloseFigure();
                    continue;
                }
                const int last = node.op == 'C' ? 4 : (node.op == 'Q' ? 2 : 0);
                const Gdiplus::PointF end(p[last], p[last + 1]);
                const int steps = node.op == 'L' ? 8 : 16;
                std::array<Gdiplus::PointF, 17> samples;
                samples[0] = project(current);
                for (int step = 1; step <= steps; ++step) {
                    const float t = float(step) / steps, u = 1 - t;
                    const auto sample = [&](float start, float first, float second, float finish) {
                        if (node.op == 'L') return start + (finish - start) * t;
                        if (node.op == 'Q') return u * u * start + 2 * u * t * first + t * t * finish;
                        return u * u * u * start + 3 * u * u * t * first + 3 * u * t * t * second + t * t * t * finish;
                    };
                    samples[step] = project({sample(current.X, p[0], p[2], end.X),
                                             sample(current.Y, p[1], p[3], end.Y)});
                }
                result.AddLines(samples.data(), steps + 1);
                current = end;
            }
        }

        void ellipse(Gdiplus::GraphicsPath& path, const Gdiplus::RectF& rect) const {
            std::array<Gdiplus::PointF, 32> samples;
            const float rx = rect.Width / 2, ry = rect.Height / 2;
            const float cx = rect.X + rx, cy = rect.Y + ry;
            for (size_t step = 0; step < samples.size(); ++step) {
                const float angle = float(step) * (3.14159265358979f / 16);
                samples[step] = project({cx + rx * std::cos(angle), cy + ry * std::sin(angle)});
            }
            path.AddPolygon(samples.data(), static_cast<INT>(samples.size()));
        }
    };

    struct Pose {
        Gdiplus::Matrix body;
        Gdiplus::Matrix figure{ArtworkScale, 0, 0, ArtworkScale,
                               64.0f * (1 - ArtworkScale), 128.0f * (1 - ArtworkScale)};
        Gdiplus::Matrix head;
        CharacterDragPose drag;
        Gdiplus::Matrix torso;
        FaceSurface face;

        explicit Pose(const CatPhysics& physics)
            : drag(physics), torso(drag.torso(kurorig::DoraemonTorsoPivotY)),
              face(physics.headYaw.value, physics.headPitch.value, drag.lift) {
            body.Translate(CatPhysics::SeatAnchor.x + physics.bodyShiftX.value, CatPhysics::SeatAnchor.y + 24.0f);
            body.Rotate(physics.bodyTilt.value * 0.65f * (1 - drag.lift) * RadToDeg);
            body.Scale(BodyScale, BodyScale);
            body.Translate(-64.0f, -128.0f);

            const float yaw = physics.headYaw.value, pitch = physics.headPitch.value;
            const float pivotY = kurorig::DoraemonHeadPivotY;
            const float breath = std::sin(physics.time * 2.1f) * 0.55f;
            const CharacterHeadTurn turn(yaw, pitch, drag.lift);
            const float downward = std::clamp(pitch, 0.0f, 1.0f);
            const float pitchDepth = kurorig::DoraemonHeadPitchDepth +
                downward * (kurorig::DoraemonHeadDownPitchDepth - kurorig::DoraemonHeadPitchDepth);
            const auto shell = turn.offset(kurorig::DoraemonHeadYawDepth, pitchDepth);
            const float collarY = kurorig::DoraemonCollarCenterY;
            const Pt collarPoint = CharacterDragPose::map({64, collarY}, figure);
            const float stretchedCollarY = collarY + (CharacterDragPose::map(collarPoint, torso).y - collarPoint.y) / ArtworkScale;
            const float tilt = physics.headTilt.value * 0.45f;
            const float chinDrop = (kurorig::DoraemonChinCenterY - pivotY) * std::cos(tilt);
            const float contactWidth = kurorig::DoraemonNeckContactHalfWidth + std::abs(shell.x);
            // Hold the chin against the collar across the contact band, including during a roll.
            const float minHeadY = stretchedCollarY + kurorig::DoraemonNeckMinOverlap
                + std::abs(std::sin(tilt)) * contactWidth - chinDrop;
            const float desiredY = pivotY + pitch * 0.85f + breath + shell.y;
            const float riseRoom = pivotY - minHeadY;
            const float headY = desiredY < pivotY && riseRoom > 0
                ? pivotY + riseRoom * std::tanh((desiredY - pivotY) / riseRoom)
                : std::max(desiredY, minHeadY);
            const float seatRoom = stretchedCollarY + kurorig::DoraemonNeckMaxSeatOverlap - (headY + chinDrop);
            const float maxSeat = kurorig::DoraemonHeadSeatOffset;
            const float clearance = std::clamp(seatRoom / (2 * maxSeat), 0.0f, 1.0f);
            const float headSeat = maxSeat * std::max(0.0f, 1 - pitch * pitch)
                * clearance * clearance * (3 - 2 * clearance);
            head.Translate(64.0f + shell.x, headY + headSeat);
            head.Rotate(tilt * RadToDeg);
            head.Translate(-64.0f, -pivotY);
            const Pt grip = CharacterDragPose::map({64, kurorig::DoraemonArtGripY}, head);
            drag.suspend(body, CharacterDragPose::map(grip, figure), ScruffGrip);
        }

        Wrists wrists(const CatPhysics& physics) const {
            Gdiplus::Matrix inverse;
            inverse.Multiply(&body);
            inverse.Invert();
            const Wrist left = wristPose(physics.leftPaw.point(), CatPhysics::LeftPawRest, {27.5f, 98.1f}, inverse);
            const Wrist right = wristPose(physics.rightPaw.point(), CatPhysics::RightPawRest, {100.5f, 98.1f}, inverse);
            const auto suspend = [&](Wrist wrist, float side, float y) -> Wrist {
                const Pt hanging{64 + side * kurorig::DoraemonWristSpread, y};
                const Pt point = drag.wrist({wrist.point.X, wrist.point.Y}, hanging);
                return {{point.x, point.y}, wrist.reach * (1 - drag.lift)};
            };
            return {suspend(left, -1, kurorig::DoraemonWristY),
                    suspend(right, 1, kurorig::DoraemonKeyboardWristY)};
        }
    };

    Sprite head;
    Sprite body;
    Sprite collar;
    Sprite bell;
    Sprite hand;
    Sprite rightFoot;
    Gdiplus::GraphicsPath leftShoulderMask;
    Gdiplus::GraphicsPath rightShoulderMask;

    bool buildShoulderMasks(Gdiplus::Bitmap& mask) {
        using namespace Gdiplus;
        // GDI+ clips to paths. Convert the dark part of the shared grayscale mask
        // to a path, then mirror it to preserve the stroke on a cross-body reach.
        const Rect pixels(0, 0, static_cast<INT>(mask.GetWidth()), static_cast<INT>(mask.GetHeight()));
        if (pixels.Width == 0 || pixels.Height == 0) return false;
        BitmapData data{};
        if (mask.LockBits(&pixels, ImageLockModeRead, PixelFormat32bppARGB, &data) != Ok) return false;

        constexpr int maskSize = 256;
        constexpr float maskOrigin = -64.0f;
        for (int y = 0; y < maskSize; ++y) {
            const auto* row = static_cast<const BYTE*>(data.Scan0) + data.Stride * (y * pixels.Height / maskSize);
            int start = -1;
            for (int x = 0; x <= maskSize; ++x) {
                const bool covered = x < maskSize && row[(x * pixels.Width / maskSize) * 4] < 128;
                if (covered && start < 0) {
                    start = x;
                } else if (!covered && start >= 0) {
                    leftShoulderMask.AddRectangle(RectF(
                        64.0f + (start + maskOrigin - 64.0f) * ArtworkScale,
                        128.0f + (y + maskOrigin - 128.0f) * ArtworkScale,
                        (x - start) * ArtworkScale, ArtworkScale));
                    start = -1;
                }
            }
        }
        mask.UnlockBits(&data);
        Matrix mirror(-1.0f, 0, 0, 1.0f, SpriteSize, 0);
        return leftShoulderMask.GetPointCount() > 0 &&
               rightShoulderMask.AddPath(&leftShoulderMask, FALSE) == Ok &&
               rightShoulderMask.Transform(&mirror) == Ok;
    }

    static Wrist wristPose(Pt paw, Pt rest, Gdiplus::PointF idle, const Gdiplus::Matrix& toBody) {
        const float progress = std::min(1.0f, std::hypot(paw.x - rest.x, paw.y - rest.y) / 10.0f);
        const float reach = progress * progress * (3.0f - 2.0f * progress);
        Gdiplus::PointF target(paw.x, paw.y);
        toBody.TransformPoints(&target, 1);
        return {{idle.X + (target.X - idle.X) * reach, idle.Y + (target.Y - idle.Y) * reach}, reach};
    }

    static Gdiplus::PointF scaled(Gdiplus::PointF point, float scale) {
        return {point.X * scale, point.Y * scale};
    }

    static void addCurve(Gdiplus::GraphicsPath& path, Gdiplus::PointF start,
                         Gdiplus::PointF control, Gdiplus::PointF end) {
        const auto first = start + scaled(control - start, 2.0f / 3.0f);
        const auto second = end + scaled(control - end, 2.0f / 3.0f);
        path.AddBezier(start, first, second, end);
    }

    void drawSleeve(Gdiplus::Graphics& g, const Gdiplus::Matrix& figure, const Wrist& wrist,
                    float lift, bool isLeft) const {
        using namespace Gdiplus;
        const float side = isLeft ? -1.0f : 1.0f;
        const float relaxed = 1.0f - wrist.reach;
        PointF shoulder(64.0f + side * (20.0f + 0.5f * relaxed), 86.0f);
        figure.TransformPoints(&shoulder, 1);
        const PointF delta = wrist.point - shoulder;
        // In the resting pose the upper arm angles out toward the hand from the collar.
        const float shoulderOutward = side * (0.38f + 0.30f * relaxed);
        const float shoulderDown = 0.925f - 0.192f * relaxed;
        const float shoulderCurveLength = std::min(std::hypot(delta.X, delta.Y) * 0.35f, 10.0f);
        const PointF shoulderControl = shoulder + scaled({shoulderOutward, shoulderDown}, shoulderCurveLength);
        const PointF wristControl = wrist.point - scaled(delta, 0.33f);

        const float tangentLength = std::hypot(shoulderOutward, shoulderDown);
        const float rootOverlap = kurorig::DoraemonSleeveRootOverlap * lift;
        const PointF root = shoulder - scaled({shoulderOutward, shoulderDown}, rootOverlap / tangentLength);
        GraphicsPath sleeve;
        if (rootOverlap > 0.0f) sleeve.AddLine(root, shoulder);
        sleeve.AddBezier(shoulder, shoulderControl, wristControl, wrist.point);
        constexpr float sleeveWidth = 10.9f;
        constexpr float outlineWidth = 1.45f;

        // Hanging arms need their full outline outside the seated shoulder mask.
        // Fade it in before the blue sleeve so lifting and lowering stay continuous.
        if (lift > 0.0f) {
            Pen hangingEdge(ink(static_cast<BYTE>(lift * 255.0f)), sleeveWidth + outlineWidth);
            g.DrawPath(&hangingEdge, &sleeve);
        }

        // Keep the short inner edge visible just above the hand in the resting pose.
        if (relaxed > 0.0f) {
            const RectF bounds(wrist.point.X - side * 8.0f - 7.0f, wrist.point.Y - 11.0f, 14.0f, 16.0f);
            const Color restInk = ink(static_cast<BYTE>(relaxed * 255.0f));
            const Color transparentInk = ink(0);
            const Color colors[] = {transparentInk, transparentInk, restInk, restInk};
            const REAL stops[] = {0.0f, 2.0f / 16.0f, 7.0f / 16.0f, 1.0f};
            LinearGradientBrush fade(bounds, transparentInk, restInk, LinearGradientModeVertical);
            fade.SetInterpolationColors(colors, stops, 4);
            Pen innerEdge(&fade, sleeveWidth + outlineWidth);
            GraphicsPath nearHand;
            nearHand.AddEllipse(bounds);
            GraphicsState innerOutline = g.Save();
            g.SetClip(&nearHand, CombineModeIntersect);
            g.DrawPath(&innerEdge, &sleeve);
            g.Restore(innerOutline);
        }

        GraphicsState outline = g.Save();
        g.SetClip(isLeft ? &leftShoulderMask : &rightShoulderMask, CombineModeExclude);
        Pen edge(ink(), sleeveWidth + outlineWidth);
        g.DrawPath(&edge, &sleeve);
        g.Restore(outline);

        Pen blue(Color(255, 0, 159, 222), sleeveWidth - outlineWidth);
        // Extend only the blue fill past the shared butt cap to cover the dark
        // antialias fringe, keeping the outlined arm and its shoulder anchor intact.
        const float overlap = outlineWidth * 0.5f * lift;
        const PointF fillStart = root - scaled({shoulderOutward, shoulderDown}, overlap / tangentLength);
        GraphicsPath blueSleeve;
        if (overlap > 0.0f) blueSleeve.AddLine(fillStart, root);
        if (rootOverlap > 0.0f) blueSleeve.AddLine(root, shoulder);
        blueSleeve.AddBezier(shoulder, shoulderControl, wristControl, wrist.point);
        g.DrawPath(&blue, &blueSleeve);
    }

    static void drawFace(Gdiplus::Graphics& g, const FaceSurface& surface,
                         const CatPhysics& physics, Gdiplus::Color tint, bool alwaysHunt) {
        using namespace Gdiplus;
        static const auto headClip = [] {
            auto path = std::make_unique<GraphicsPath>();
            FaceSurface(0, 0, 0).path(*path, kurorig::DoraemonFaceShell);
            return path;
        }();
        static const auto headOutline = [] {
            std::unique_ptr<GraphicsPath> path(headClip->Clone());
            Pen line(ink(), 2 * kurorig::DoraemonFaceClipInset);
            line.SetLineJoin(LineJoinRound);
            path->Widen(&line);
            return path;
        }();
        const auto faceState = g.Save();
        // Keep the head outline as the lower edge of the white face.
        g.SetClip(headClip.get(), CombineModeIntersect);
        g.SetClip(headOutline.get(), CombineModeExclude);
        const auto stroke = [&](const GraphicsPath& path, float width) {
            Pen line(ink(), width);
            line.SetStartCap(LineCapRound);
            line.SetEndCap(LineCapRound);
            line.SetLineJoin(LineJoinRound);
            g.DrawPath(&line, &path);
        };
        const auto fillOval = [&](const RectF& rect, const SolidBrush& fill, float width = 0) {
            GraphicsPath oval;
            surface.ellipse(oval, rect);
            g.FillPath(&fill, &oval);
            if (width > 0) stroke(oval, width);
        };
        const SolidBrush white(Color(255, 255, 255));
        const SolidBrush nose(Color(224, 28, 38));
        GraphicsPath mask;
        surface.path(mask, kurorig::DoraemonFaceMask);
        PathGradientBrush light(&mask);
        light.SetCenterPoint(surface.project({59, 48}));
        light.SetCenterColor(Color(255, 255, 255));
        Color edge(255, 255, 255);
        INT count = 1;
        light.SetSurroundColors(&edge, &count);
        light.SetFocusScales(0.37f, 0.37f);
        g.FillPath(&light, &mask);
        stroke(mask, 1.2f);
        for (float x : {47.8f, 64.0f}) fillOval(RectF(x, 23.4f, 16.2f, 21), white, 1.1f);
        GraphicsPath features;
        surface.path(features, kurorig::DoraemonFaceFeatures);
        stroke(features, 1.35f);
        fillOval(RectF(58.4f, 39.3f, 11.2f, 10.7f), nose, 1.25f);
        fillOval(RectF(60.7f, 41, 2.8f, 2.5f), white);

        const float closure = physics.effectiveEyeClosure();
        const float hunt = alwaysHunt ? std::clamp(physics.huntIntensity.value, 0.0f, 1.0f) : 0.0f;
        const Pt gaze = physics.eyeGaze.point();
        const SolidBrush pupil(ink());
        const SolidBrush glow(Color(static_cast<BYTE>(hunt * 0.85f * 255), tint.GetR(), tint.GetG(), tint.GetB()));
        for (const float side : {-1.0f, 1.0f}) {
            const PointF center(64.0f + side * 8.1f, 34.4f);
            if (closure >= 0.62f) {
                const kurorig::DoraemonFaceNode lidNodes[]{
                    {'M', {center.X - 4, center.Y + 2}},
                    {'Q', {center.X, center.Y - (physics.isHappyClosedEyes() ? 3 : 0), center.X + 4, center.Y + 2}}
                };
                GraphicsPath lid;
                surface.path(lid, lidNodes);
                stroke(lid, 1.6f);
                continue;
            }
            const float x = center.X - side + gaze.x * 2.4f;
            const float y = center.Y + 1.4f + gaze.y * 2.4f;
            const float w = (2.1f + hunt * 1.8f) * physics.pupilScale.value;
            const float h = (3.1f + hunt * 0.8f) * (1.0f - closure);
            const auto eye = g.Save();
            GraphicsPath eyeShape;
            surface.ellipse(eyeShape, RectF(center.X - 7.3f, center.Y - 8.7f, 14.6f, 16.5f));
            g.SetClip(&eyeShape, CombineModeIntersect);
            if (hunt > 0.01f) fillOval(RectF(x - w - 1.1f, y - h - 1.1f, 2 * w + 2.2f, 2 * h + 2.2f), glow);
            fillOval(RectF(x - w, y - h, 2 * w, 2 * h), pupil);
            g.Restore(eye);
        }
        g.Restore(faceState);
    }
};
