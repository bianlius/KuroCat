#pragma once
#include "../../shared/MiaoScene.hpp"
#include "GengarPainter.hpp"

struct MiaoPainter {
    static Gdiplus::Matrix matrix(kurogengar::Matrix m) { return {m.a, m.b, m.c, m.d, m.tx, m.ty}; }
    static void draw(Gdiplus::Graphics& g, const std::vector<kurogengar::Layer>& layers) {
        GengarPainter::draw(g, layers);
    }
};
