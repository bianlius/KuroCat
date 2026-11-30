#pragma once

#include "Rig.hpp"
#include <algorithm>
#include <cmath>

class CharacterHeadTurn {
public:
    struct Offset { float x, y; };

    CharacterHeadTurn(float yaw, float pitch, float lift) {
        const float yawAngle = std::clamp(yaw, -1.0f, 1.0f) * kurorig::YawPerUnit * (1 - lift);
        const float pitchAngle = std::clamp(pitch, -1.0f, 1.0f) * kurorig::PitchPerUnit * (1 - lift);
        sinYaw = std::sin(yawAngle);
        cosYaw = std::cos(yawAngle);
        sinPitch = std::sin(pitchAngle);
        cosPitch = std::cos(pitchAngle);
    }

    Offset offset(float depthX, float depthY) const {
        return {sinYaw * depthX, sinPitch * cosYaw * depthY};
    }

    // Rotate the attachment point in 3D, then find its displacement on the canvas.
    Offset anchorOffset(float x, float y, float depth) const {
        const float newDepth = cosYaw * depth - sinYaw * x;
        return {(cosYaw - 1) * x + sinYaw * depth, (cosPitch - 1) * y + sinPitch * newDepth};
    }

private:
    float sinYaw, cosYaw, sinPitch, cosPitch;
};
