#pragma once
#include "../../shared/MausholdScene.hpp"
#include "GengarPainter.hpp"

struct MausholdPainter {
    static void transform(cairo_t* cr, kurogengar::Matrix m) { GengarPainter::transform(cr, m); }
    static void draw(cairo_t* cr, const std::vector<kurogengar::Layer>& layers) {
        GengarPainter::draw(cr, layers);
    }
};
