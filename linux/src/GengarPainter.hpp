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
    static void draw(cairo_t* cr,const std::vector<kurogengar::Layer>& layers) {
        for(const auto& layer:layers) {
            cairo_save(cr);transform(cr,layer.transform);cairo_set_line_cap(cr,CAIRO_LINE_CAP_ROUND);cairo_set_line_join(cr,CAIRO_LINE_JOIN_ROUND);
            if(!layer.clip.empty()) { path(cr,layer.clip);cairo_clip(cr); }
            color(cr,layer.color);path(cr,layer.path);
            if(layer.stroke>0) { cairo_set_line_width(cr,layer.stroke);cairo_stroke(cr); }
            else if(layer.outline>0) cairo_fill_preserve(cr);else cairo_fill(cr);
            if(layer.outline>0) { color(cr,kurogengar::art::inkColor);cairo_set_line_width(cr,layer.outline);cairo_stroke(cr); }
            cairo_restore(cr);
        }
    }
};
