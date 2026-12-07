#pragma once
#include "../../shared/GengarScene.hpp"
#include <cairo.h>

struct GengarPainter {
    static void path(cairo_t* cr,const kurogengar::Path& source) {
        float x=0,y=0;
        cairo_new_path(cr);
        for(const auto& cmd:source) {
            auto v=cmd.v;
            switch(cmd.op) {
                case 'M':cairo_move_to(cr,v[0],v[1]);x=v[0];y=v[1];break;
                case 'L':cairo_line_to(cr,v[0],v[1]);x=v[0];y=v[1];break;
                case 'C':cairo_curve_to(cr,v[0],v[1],v[2],v[3],v[4],v[5]);x=v[4];y=v[5];break;
                case 'Q':cairo_curve_to(cr,x+(v[0]-x)*2/3,y+(v[1]-y)*2/3,v[2]+(v[0]-v[2])*2/3,v[3]+(v[1]-v[3])*2/3,v[2],v[3]);x=v[2];y=v[3];break;
                case 'Z':cairo_close_path(cr);break;
            }
        }
    }
    static void transform(cairo_t* cr,kurogengar::Matrix m) { cairo_matrix_t t{m.a,m.b,m.c,m.d,m.tx,m.ty};cairo_transform(cr,&t); }
    static void color(cairo_t* cr,uint32_t rgb) { cairo_set_source_rgb(cr,((rgb>>16)&255)/255.0,((rgb>>8)&255)/255.0,(rgb&255)/255.0); }
    static void fillFade(cairo_t* cr, const kurogengar::Layer& layer, const kurogengar::FillFade& fade) {
        if (!fade.overlap.empty()) {
            double left, top, right, bottom;
            const auto antialias = cairo_get_antialias(cr);
            cairo_path_extents(cr, &left, &top, &right, &bottom);
            cairo_save(cr);
            path(cr, fade.overlap);
            cairo_rectangle(cr, left - 1, top - 1, right - left + 2, bottom - top + 2);
            cairo_set_fill_rule(cr, CAIRO_FILL_RULE_EVEN_ODD);
            cairo_set_antialias(cr, CAIRO_ANTIALIAS_NONE);
            cairo_clip(cr);
            cairo_set_antialias(cr, antialias);
            path(cr, layer.path);
            cairo_fill(cr);
            cairo_restore(cr);
            path(cr, fade.overlap);
            cairo_set_antialias(cr, CAIRO_ANTIALIAS_NONE);
            cairo_clip(cr);
            cairo_set_antialias(cr, antialias);
            path(cr, layer.path);
        }
        const double r = ((layer.color >> 16) & 255) / 255.0;
        const double g = ((layer.color >> 8) & 255) / 255.0;
        const double b = (layer.color & 255) / 255.0;
        auto* gradient = cairo_pattern_create_linear(0, fade.startY, 0, fade.endY);
        cairo_pattern_add_color_stop_rgba(gradient, 0, r, g, b, fade.startOpacity);
        cairo_pattern_add_color_stop_rgba(gradient, 1, r, g, b, 1);
        cairo_pattern_set_extend(gradient, CAIRO_EXTEND_PAD);
        cairo_set_source(cr, gradient);
        cairo_pattern_destroy(gradient);
        cairo_fill(cr);
    }
    static void fillGradient(cairo_t* cr, const kurogengar::FillGradient& grad) {
        auto* pattern = cairo_pattern_create_linear(grad.p0.x, grad.p0.y, grad.p1.x, grad.p1.y);
        cairo_pattern_add_color_stop_rgb(pattern, 0,
            ((grad.color0 >> 16) & 255) / 255.0, ((grad.color0 >> 8) & 255) / 255.0, (grad.color0 & 255) / 255.0);
        cairo_pattern_add_color_stop_rgb(pattern, 1,
            ((grad.color1 >> 16) & 255) / 255.0, ((grad.color1 >> 8) & 255) / 255.0, (grad.color1 & 255) / 255.0);
        // Pad both ends so a shape edge past either stop cannot show a seam.
        cairo_pattern_set_extend(pattern, CAIRO_EXTEND_PAD);
        cairo_set_source(cr, pattern);
        cairo_pattern_destroy(pattern);
        cairo_fill(cr);
    }
    static void draw(cairo_t* cr,const std::vector<kurogengar::Layer>& layers) {
        for(const auto& layer:layers) {
            cairo_save(cr);transform(cr,layer.transform);cairo_set_line_cap(cr,CAIRO_LINE_CAP_ROUND);cairo_set_line_join(cr,CAIRO_LINE_JOIN_ROUND);
            if(!layer.clip.empty()) { path(cr,layer.clip);cairo_clip(cr); }
            color(cr,layer.color);path(cr,layer.path);
            if(layer.stroke>0) { cairo_set_line_width(cr,layer.stroke);cairo_stroke(cr); }
            else if (layer.fade) fillFade(cr, layer, *layer.fade);
            else if (layer.gradient) fillGradient(cr, *layer.gradient);
            else if(layer.outline>0) cairo_fill_preserve(cr);else cairo_fill(cr);
            if(layer.outline>0) { color(cr,kurogengar::art::inkColor);cairo_set_line_width(cr,layer.outline);cairo_stroke(cr); }
            cairo_restore(cr);
        }
    }
};
