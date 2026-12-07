#!/usr/bin/env python3
"""Reference implementation of the part-space -> canvas mapping, straight from shared/rig.json.

Every port (shared/Rig.hpp for Windows + Linux, Sources/CatRenderer.swift, homepage/pet/renderer.js and the
KuroCat-Workshop renderer.js) is checked against the golden table this script writes:

  python3 tests/rig/reference.py --write   regenerate tests/rig/golden.tsv after changing rig.json
  python3 tests/rig/reference.py --check   exit 1 if golden.tsv is stale

golden.tsv, one case per line, tab-separated:
  head  x y skull dome headScale headYaw headPitch headTilt headX headY  ex ey
  body  x y bodyWidth bodySquash lieIntensity bodyTilt seatX seatY      ex ey
  neck  cheekX cheekY upperX upperY legacyX legacyY neckWidth          ex ey
  jaw   turnedX turnedY flatX flatY neckWidth                         ex ey
"""
import itertools
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
RIG = json.loads((HERE.parent.parent / 'shared/rig.json').read_text(encoding='utf-8'))
HT, HS, BD = RIG['headTurn'], RIG['headSurface'], RIG['bodyDeform']
GOLDEN = HERE / 'golden.tsv'


def head_depth(x, y, dome):
    if not dome:
        return HS['planeDepth']
    radius = max(0.0, 1 - x * x / HS['domeRadiusX'] ** 2 - y * y / HS['domeRadiusY'] ** 2)
    return HS['domeDepth'] * math.sqrt(radius)


def head_point(x, y, skull, dome, head_scale, yaw, pitch, tilt, hx, hy):
    if skull:
        qx, qy = x, y
    else:
        z = head_depth(x, y, dome)
        ya, pa = yaw * HT['yawPerUnit'], pitch * HT['pitchPerUnit']
        qx = x * math.cos(ya) + z * math.sin(ya)
        z1 = -x * math.sin(ya) + z * math.cos(ya)
        qy = y * math.cos(pa) + z1 * math.sin(pa)
    qx, qy = qx * head_scale, qy * head_scale
    c, s = math.cos(tilt), math.sin(tilt)
    return hx + qx * c - qy * s, hy + qx * s + qy * c


def body_point(x, y, body_width, squash, lie, tilt, sx0, sy0):
    lie = min(1.0, max(0.0, lie))
    lie_s = lie * lie * (3 - 2 * lie)
    sy = squash * (1 - lie_s * BD['lieSquash'])
    sx = (1 + (1 - squash) * BD['squashWiden']) * (1 + lie_s * BD['lieWiden'])
    c, s = math.cos(tilt), math.sin(tilt)
    return sx0 + x * body_width * sx * c - y * sy * s, sy0 + x * body_width * sx * s + y * sy * c


def fmt(v):
    return repr(float(v))


def neck_handle(cheek, upper, legacy, width):
    if width >= 1:
        return legacy
    angle = math.atan2(cheek[1] - upper[1], cheek[0] - upper[0])
    direction = math.cos(angle), math.sin(angle)
    reach = sum((legacy[i] - cheek[i]) * direction[i] for i in (0, 1))
    blend = min(1, (1 - width) / (1 - RIG['neckContour']['minimumWidth']))
    return tuple(legacy[i] + (cheek[i] + direction[i] * reach - legacy[i]) * blend for i in (0, 1))


def cases():
    rows = []
    head_pts = [(0, 0), (17.2, -2), (-30, -25), (40, 10), (0, -38), (45, -5), (60, -30), (-80, 12), (20, 33)]
    poses = [(0, 0, 0), (1, 0, 0), (-1, 0, 0), (0.6, -0.65, -0.13), (-1, 0.65, 0.13), (0.3, 1, 0.2)]
    for (x, y), skull, dome, hs, (yaw, pitch, tilt) in itertools.product(head_pts, (0, 1), (1, 0), (1.0, 1.18), poses):
        hx, hy = 184 + yaw * HT['headShiftPerYaw'], 126.0
        ex, ey = head_point(x, y, skull, dome, hs, yaw, pitch, tilt, hx, hy)
        rows.append(['head', x, y, skull, dome, hs, yaw, pitch, tilt, hx, hy, ex, ey])
    body_pts = [(0, 0), (-52, -14), (40, -90), (30, 12), (-70, 20)]
    for (x, y), bw, (squash, lie), tilt in itertools.product(body_pts, (1.0, 1.3), [(1, 0), (0.85, 0), (1.12, 0), (1, 0.5), (0.9, 1)], (0, 0.08, -0.12)):
        sx0, sy0 = RIG['seatAnchor']['x'], RIG['seatAnchor']['y']
        ex, ey = body_point(x, y, bw, squash, lie, tilt, sx0, sy0)
        rows.append(['body', x, y, bw, squash, lie, tilt, sx0, sy0, ex, ey])
    # Seated and carried cheek joins, including both builds, sides and head tilts.
    for (cheek_y, upper_y, neck_y, pinch), side, scale, tilt, width in itertools.product(
            [(5, -14, 24, 2.5), (6.5, -13, 27.5, 6.5)], (-1, 1), (.9, 1.15), (-.25, 0, .25), (.65, .8, 1, 1.4)):
        cheek_x = 42.5 * .9
        local = [(side * cheek_x, cheek_y),
                 (side * (cheek_x + RIG['neckContour']['cheekHandleX']), upper_y),
                 (side * (cheek_x - pinch) * width, neck_y)]
        points = [(184 + scale * (x * math.cos(tilt) - y * math.sin(tilt)),
                   126 + scale * (x * math.sin(tilt) + y * math.cos(tilt))) for x, y in local]
        expected = neck_handle(*points, width)
        rows.append(['neck', *points[0], *points[1], *points[2], width, *expected])
        turned = head_point(44 * .9, 8, False, True, scale, side, .65, tilt, 184, 126)
        flat = head_point(44 * .9, 8, True, True, scale, side, .65, tilt, 184, 126)
        blend = max(0, min(1, (1 - width) / (1 - RIG['neckContour']['minimumWidth'])))
        expected = tuple(turned[i] + (flat[i] - turned[i]) * blend for i in (0, 1))
        rows.append(['jaw', *turned, *flat, width, *expected])
    profile = RIG['shapeProfile']
    for amount, t in itertools.product((0, .5, 1), (0, .1, .25, .5, .75, .9, .98, 1)):
        gain = 1 - amount + amount * profile['tailRootGain'] * 4 * t * (1 - t)
        rows.append(['taper', t, amount, gain, 5.5 * gain])
    for t, side in itertools.product((0,.1,.25,.5,.75,.9,1),(-1,1)):
        u=1-t
        uv=(side*(3*u*u*t*profile['earBladeControl1X']+3*u*t*t*profile['earBladeControl2X']),3*u*u*t*profile['earBladeControl1Y']+3*u*t*t*profile['earBladeControl2Y']-100*t*t*t)
        rows.append(['lanceEar',t,side,*uv])
    for t, length, wag in itertools.product((0,1/3,2/3,1),(.7,1,1.3),(-8,0,8)):
        rows.append(['lanceTail',225,212,t,length,wag,6,225+t*length*(profile['tailLanceReachX']+6*profile['tailLanceWagGain']),212+t*length*(profile['tailLanceReachY']+wag*profile['tailLanceWagGain'])])
    # The sleep turn keeps the root attached and controls ordered even as the tip reverses x direction.
    root = (226, 220)
    for dx, dy in ((85, -76), (49, -21)):
        tip = (root[0] + dx, root[1] + dy)
        for progress in (0, .1, .3, .42, .55, .67, .8, 1):
            span = math.hypot(dx, dy)
            sleep_span = span * profile['tailSleepLengthScale']
            end_x = sleep_span * math.cos(profile['tailSleepAngle'])
            end_y = sleep_span * math.sin(profile['tailSleepAngle']) * profile['tailSleepVerticalScale']
            vector = (dx * (1-progress) + end_x * progress,
                      dy * (1-progress) + end_y * progress + 4 * progress * (1-progress) * span * profile['tailSleepArcDepth'])
            assert math.hypot(*vector) >= .25 * math.hypot(dx, dy)
            for t in (0, 1/3, 2/3, 1):
                point = (root[0] + t*dx, root[1] + t*dy)
                expected = (root[0] + t*vector[0], root[1] + t*vector[1])
                rows.append(['sleepTail', *root, *point, *tip, progress, *expected])
    for cy, tilt, side in itertools.product((80,100,126),(-.25,0,.25),(-1,1)):
        base=(29*side,-16);tip=(66*side,-98);scale=1.15;c=math.cos(tilt);ss=math.sin(tilt)
        if cy+scale*(tip[0]*ss+tip[1]*c)>=profile['earTopMargin']:result=tip
        else:
            bx=184+scale*(base[0]*c-base[1]*ss);by=cy+scale*(base[0]*ss+base[1]*c)
            length=math.dist(base,tip)*scale;dy=profile['earTopMargin']-by
            x=bx+side*math.sqrt(max(0,length*length-dy*dy));rx=(x-184)/scale;ry=(profile['earTopMargin']-cy)/scale
            result=(rx*c+ry*ss,-rx*ss+ry*c)
        assert cy+scale*(result[0]*ss+result[1]*c)>=profile['earTopMargin']-1e-8
        assert abs(math.dist(base,result)-math.dist(base,tip))<1e-8
        rows.append(['earFit',*base,*tip,184,cy,scale,tilt,side,*result])
    for angle, stretch, side, offset in itertools.product((-.8, 0, .7), (.2, 1, 4), (-1, 1), ((16, 0), (0, 6.4), (8, 3.2))):
        axis = math.sin(angle), math.cos(angle)
        tangent = tuple(stretch * x for x in axis)
        across = (-axis[1] * side + .2 * axis[0], axis[0] * side + .2 * axis[1])
        x, y = offset[0] * profile['armMarkScaleX'], offset[1] * profile['armMarkScaleY'] * side
        result = (184 + axis[0] * x - axis[1] * y, 210 + axis[1] * x + axis[0] * y)
        assert abs(math.hypot(result[0]-184,result[1]-210) - math.hypot(x,y)) < 1e-10
        rows.append(['rigidMark', *offset, 184, 210, *tangent, *across, *result])
    for fullness, amount in itertools.product((.85, 1, 1.25), (0, .5, 1)):
        jy = 8 + (profile['faceJawEdgeY'] - 8) * amount
        cy = 22 + (profile['faceJawControlY'] - 22) * amount
        chin_x = 24 + (profile['faceChinControlX'] - 24) * amount
        chin_y = 34 + (profile['faceChinY'] - 34) * amount
        points = [(-400, -400), (400, -400), (400, jy), (44 * fullness, jy)]
        for a, b, c, d in [((44 * fullness, jy), (44 * fullness, cy), (chin_x * fullness, chin_y), (0, chin_y)),
                            ((0, chin_y), (-chin_x * fullness, chin_y), (-44 * fullness, cy), (-44 * fullness, jy))]:
            for i in range(1, 17):
                t = i / 16; u = 1 - t
                points.append(tuple(u**3*a[k]+3*u*u*t*b[k]+3*u*t*t*c[k]+t**3*d[k] for k in (0, 1)))
        points.append((-400, jy))
        for index in (3, 4, 12, 19, 20, 28, 35, 36):
            rows.append(['faceJaw', fullness, amount, index, *points[index]])
    return '\n'.join('\t'.join([r[0]] + [fmt(v) for v in r[1:]]) for r in rows) + '\n'


def main():
    text = cases()
    if '--write' in sys.argv:
        GOLDEN.write_text(text, encoding='utf-8')
        print(f'wrote {GOLDEN} ({text.count(chr(10))} cases)')
    elif '--check' in sys.argv:
        if not GOLDEN.exists() or GOLDEN.read_text(encoding='utf-8') != text:
            print('tests/rig/golden.tsv is stale: run python3 tests/rig/reference.py --write', file=sys.stderr)
            sys.exit(1)
    else:
        print(__doc__)


if __name__ == '__main__':
    main()
