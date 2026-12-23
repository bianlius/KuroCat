#pragma once
#include "../../shared/MausholdScene.hpp"
#include "GengarPainter.hpp"

struct MausholdPainter {
    static Gdiplus::Matrix matrix(kurogengar::Matrix m) { return {m.a, m.b, m.c, m.d, m.tx, m.ty}; }
    static void draw(Gdiplus::Graphics& g, const std::vector<kurogengar::Layer>& layers) {
        GengarPainter::draw(g, layers);
    }
};
