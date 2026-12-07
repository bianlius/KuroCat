#pragma once
#include "../../shared/GengarScene.hpp"
#include <gdiplus.h>

struct GengarPainter {
    static void path(Gdiplus::GraphicsPath& out,const kurogengar::Path& source) {
        using Gdiplus::PointF;PointF current{},start{};
        for(const auto& cmd:source) {
            auto v=cmd.v;
            switch(cmd.op) {
                case 'M':out.StartFigure();current=start={v[0],v[1]};break;
                case 'L':out.AddLine(current,PointF(v[0],v[1]));current={v[0],v[1]};break;
                case 'C':out.AddBezier(current,PointF(v[0],v[1]),PointF(v[2],v[3]),PointF(v[4],v[5]));current={v[4],v[5]};break;
                case 'Q': { PointF end(v[2],v[3]);out.AddBezier(current,PointF(current.X+(v[0]-current.X)*2/3,current.Y+(v[1]-current.Y)*2/3),PointF(end.X+(v[0]-end.X)*2/3,end.Y+(v[1]-end.Y)*2/3),end);current=end;break; }
                case 'Z':out.CloseFigure();current=start;break;
            }
        }
    }
    static Gdiplus::Matrix matrix(kurogengar::Matrix m) { return {m.a,m.b,m.c,m.d,m.tx,m.ty}; }
    static Gdiplus::Color color(uint32_t rgb,float alpha=1) { return {static_cast<BYTE>(alpha*255),static_cast<BYTE>(rgb>>16),static_cast<BYTE>(rgb>>8),static_cast<BYTE>(rgb)}; }
    static void fillFade(Gdiplus::Graphics& g, Gdiplus::GraphicsPath& shape, uint32_t rgb,
                         const kurogengar::FillFade& fade) {
        using namespace Gdiplus;
        if (!fade.overlap.empty()) {
            GraphicsPath torso;
            path(torso, fade.overlap);
            const auto state = g.Save();
            g.SetClip(&torso, CombineModeExclude);
            SolidBrush opaque(color(rgb));
            g.FillPath(&opaque, &shape);
            g.Restore(state);
            g.SetClip(&torso, CombineModeIntersect);
        }
        RectF bounds;
        shape.GetBounds(&bounds);
        const float top = std::min(bounds.Y, fade.startY) - 1;
        const float bottom = std::max(bounds.GetBottom(), fade.endY) + 1;
        const auto start = color(rgb, fade.startOpacity), end = color(rgb);
        Color colors[] = {start, start, end, end};
        REAL stops[] = {0, (fade.startY - top) / (bottom - top), (fade.endY - top) / (bottom - top), 1};
        LinearGradientBrush brush(PointF(0, top), PointF(0, bottom), start, end);
        brush.SetInterpolationColors(colors, stops, 4);
        g.FillPath(&brush, &shape);
    }
    static void fillGradient(Gdiplus::Graphics& g, Gdiplus::GraphicsPath& shape,
                             const kurogengar::FillGradient& grad) {
        using namespace Gdiplus;
        // Pad both ends so a shape edge past either stop cannot show a seam.
        LinearGradientBrush brush(PointF(grad.p0.x, grad.p0.y), PointF(grad.p1.x, grad.p1.y),
                                  color(grad.color0), color(grad.color1));
        brush.SetWrapMode(WrapModeTileFlipXY);
        g.FillPath(&brush, &shape);
    }
    static void draw(Gdiplus::Graphics& g,const std::vector<kurogengar::Layer>& layers) {
        using namespace Gdiplus;
        for(const auto& layer:layers) {
            auto state=g.Save();const auto m=matrix(layer.transform);g.MultiplyTransform(&m);
            GraphicsPath shape;path(shape,layer.path);
            // Match CoreGraphics/Cairo when a shoulder and torso overlap in one clip.
            if(!layer.clip.empty()) { GraphicsPath clip(FillModeWinding);path(clip,layer.clip);g.SetClip(&clip,CombineModeIntersect); }
            SolidBrush brush(color(layer.color));
            if(layer.stroke>0) {
                Pen pen(&brush,layer.stroke);pen.SetStartCap(LineCapRound);pen.SetEndCap(LineCapRound);pen.SetLineJoin(LineJoinRound);g.DrawPath(&pen,&shape);
            } else if (layer.fade) fillFade(g, shape, layer.color, *layer.fade);
            else if (layer.gradient) fillGradient(g, shape, *layer.gradient);
            else g.FillPath(&brush,&shape);
            if(layer.outline>0) { Pen edge(color(kurogengar::art::inkColor),layer.outline);edge.SetLineJoin(LineJoinRound);g.DrawPath(&edge,&shape); }
            g.Restore(state);
        }
    }
};
