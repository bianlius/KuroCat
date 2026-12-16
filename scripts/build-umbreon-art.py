#!/usr/bin/env python3
"""Trace the front-facing seated Umbreon reference into articulated vector parts.

Source artwork: assets/references/umbreon-sitting-front.png (front-facing seated
Umbreon reference). The reference is segmented by flat colour, split into
animatable parts (tail, torso, ears, head, eyes, both forelimbs) and traced into
polygon paths in a 200x210 art space. The native renderers animate the parts
independently; nothing is a whole-image translation or a .kurocat skin.
"""
import argparse
import json
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
REF = ROOT / "assets/references/umbreon-sitting-front.png"
OUT = ROOT / "shared/umbreon-art.json"

PALETTE = {
    "body": "#202325",
    "shadow": "#131516",
    "ink": "#000000",
    "ring": "#E6C13C",
    "ring2": "#8A7424",
    "eye": "#C92020",
    "glint": "#FFFFFF",
    "nose": "#94525A",
}
CLASS_RGB = {
    "body": (32, 35, 37),
    "shadow": (19, 21, 22),
    "ink": (0, 0, 0),
    "ring": (230, 193, 60),
    "ring2": (138, 116, 36),
    "eye": (201, 32, 32),
    "glint": (255, 255, 255),
    "nose": (148, 82, 90),
}

# Reference figure (alpha bbox) maps to art y 0..210, centred on x = 100.
S = 210.0 / 1606.0
CX = 511.5

# Head top silhouette. x in [80.7, 117.8] is measured from the reference dome;
# outside that span the curve follows the inner/lower edge of each ear, which
# is the visible head boundary behind the ear.
HEAD_TOP = [
    (68, 82), (70, 76.5), (72, 71.5), (74, 66.5), (76, 61.8), (78, 58.2), (80, 55.4),
    (80.7, 55.47), (81.2, 55.07), (82.3, 54.16), (83.9, 52.85), (85.9, 51.54),
    (88.0, 50.76), (90.1, 50.23), (92.7, 49.58), (95.4, 49.06), (98.0, 48.8),
    (100.1, 48.8), (102.2, 49.06), (104.8, 49.58), (107.4, 49.97), (110.0, 50.63),
    (112.6, 51.54), (114.7, 52.85), (116.8, 54.55), (117.8, 55.47),
    (120, 55.4), (122, 58.2), (124, 61.8), (126, 66.5), (128, 71.5), (130, 76.5), (132, 82),
]
# The head meets the body across a narrow neck: x 84.4..114.2 at y = 104.
HEAD_BOTTOM = 104.0
# Neck column extended up behind the head so the torso still covers the neck
# (and hides the head's white rim) when the head turns, tilts or bobs.
NECK_EXT_X0, NECK_EXT_X1, NECK_EXT_TOP = 86.9, 111.8, 90.0
# Hind paws stay seated behind the moving forelimbs.
HIND_PAW_SEEDS = {"left": (70, 200), "right": (125, 200)}
HIND_PAW_TOP = 191.0
# Both shoulder corners belong to the moving forelimbs. The top cut
# overlaps the sloping chest above the first change of curvature.
ARM_TOP = 121.0
# Smooth rounded bottom closing the torso behind the forelimbs and hind paws.
# It is a superellipse that hugs the haunch sides and closes flat at the belly
# (art y ~195) so no cut-out notches remain when the arms lift.
BELLY_CENTER_Y = 164.0
BELLY_HALF = 31.0
BELLY_DEPTH = 31.0
BELLY_POWER = 6.0
# Forelimbs separate from the torso and start their rounded paws below this line.
WRIST_CUT = 193.6
TAIL_CUT = [(100, 170), (104, 166.5), (108, 163.5), (112, 157), (116, 147),
            (120, 139), (124, 132), (128, 128.5), (132, 126.5), (136, 125.2),
            (138, 124.6), (142, 124.05), (146, 123.4), (150, 123.9), (154, 125.4),
            (158, 127.2), (162, 128.5), (166, 129.4), (170, 130.0), (176, 130.2),
            (184, 130.2)]
ARM_LEFT_INNER = [(143.3, 99.4), (146, 95.2), (152, 96.0), (160, 96.7), (168, 97.3),
                  (175, 98.1), (182, 98.2), (190, 98.2), (196, 98.0), (210, 98.0)]
ARM_RIGHT_INNER = [(143.3, 99.4), (146, 103.6), (152, 102.8), (160, 102.15),
                   (168, 101.5), (175, 100.7), (182, 100.55), (190, 100.6),
                   (196, 100.7), (210, 100.7)]


def art_to_px(ax, ay):
    return CX + (ax - 100.0) / S, ay / S + 1.0


def clean(mask, min_area=25):
    n, lab, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    out = np.zeros_like(mask)
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= min_area:
            out[lab == i] = True
    return out


def fill_holes(mask):
    m = (mask.astype(np.uint8)) * 255
    contours, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    out = np.zeros_like(m)
    cv2.drawContours(out, contours, -1, 255, thickness=cv2.FILLED)
    return out > 0


def dilate(mask, art_units):
    r = max(1, int(round(art_units / S)))
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))
    return cv2.dilate(mask.astype(np.uint8), kernel) > 0


def erode(mask, art_units):
    r = max(1, int(round(art_units / S)))
    kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))
    return cv2.erode(mask.astype(np.uint8), kernel) > 0


def component_at(mask, artx, arty):
    n, lab = cv2.connectedComponents(mask.astype(np.uint8), 8)
    px, py = art_to_px(artx, arty)
    px = int(round(px)); py = int(round(py))
    label = lab[py, px]
    assert label != 0, f"seed ({artx},{arty}) not inside mask"
    return lab == label


def path_from_mask(mask, eps=0.9, min_area=18.0):
    """Trace a boolean mask into polygon subpaths (outer positive, holes negative)."""
    m = (mask.astype(np.uint8)) * 255
    contours, hierarchy = cv2.findContours(m, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    if hierarchy is None:
        return []
    hierarchy = hierarchy[0]
    subs = []
    for i, cnt in enumerate(contours):
        if cv2.contourArea(cnt) < min_area:
            continue
        approx = cv2.approxPolyDP(cnt, eps, True)[:, 0, :]
        if len(approx) < 3:
            continue
        pts = [(100.0 + (float(x) - CX) * S, (float(y) - 1.0) * S) for x, y in approx]
        area2 = sum(pts[j][0] * pts[(j + 1) % len(pts)][1] -
                    pts[(j + 1) % len(pts)][0] * pts[j][1] for j in range(len(pts)))
        is_hole = hierarchy[i][3] != -1
        if is_hole and area2 > 0:
            pts.reverse()
        if not is_hole and area2 < 0:
            pts.reverse()
        subs.append((is_hole, pts))
    # Non-zero winding: outer subpaths first, holes second.
    cmds = []
    for is_hole in (False, True):
        for hole, pts in subs:
            if hole != is_hole:
                continue
            cmds.append(["M", round(pts[0][0], 2), round(pts[0][1], 2)])
            for x, y in pts[1:]:
                cmds.append(["L", round(x, 2), round(y, 2)])
            cmds.append(["Z"])
    return cmds


def build():
    img = cv2.imread(str(REF), cv2.IMREAD_UNCHANGED)
    assert img is not None and img.shape[2] == 4, "reference RGBA not found"
    b, g, r, a = (img[:, :, i].astype(int) for i in range(4))
    H, W = a.shape
    figure = a >= 128

    names = list(CLASS_RGB)
    dists = np.stack([(r - c[0]) ** 2 + (g - c[1]) ** 2 + (b - c[2]) ** 2
                      for c in CLASS_RGB.values()], axis=0)
    idx = np.argmin(dists, axis=0)
    cls = np.where(figure, idx, -1)
    C = {name: clean(cls == i, 25) for i, name in enumerate(names)}

    xs = 100.0 + (np.arange(W) - CX) * S
    ys = (np.arange(H) - 1.0) * S
    XX, YY = np.meshgrid(xs, ys)
    T = np.interp(xs, [p[0] for p in HEAD_TOP], [p[1] for p in HEAD_TOP])[None, :]

    # --- Part masks ---------------------------------------------------------
    head = figure & (XX >= 60) & (XX <= 140) & (YY >= T) & (YY <= HEAD_BOTTOM)
    earL = figure & (XX < 100) & (XX >= 30) & (YY < 95) & (YY < T)
    earR = figure & (XX >= 100) & (XX <= 170) & (YY < 95) & (YY < T)

    cut = np.interp(YY.ravel(), [p[0] for p in TAIL_CUT], [p[1] for p in TAIL_CUT]).reshape(H, W)
    tail = figure & (YY >= 100) & (YY <= 184) & (XX > cut)

    body_fill = C["body"]
    # Follow the actual outer and inner ink lines. Flood filling only the
    # dark fur cuts a C-shaped hole where the gold meets the outer contour.
    def boundary(points):
        return np.interp(ys, *zip(*points))[:, None]

    left_edge = boundary([(121, 80.3), (132.7, 74.9), (136, 74.5), (143.3, 74.8), (149, 75.8), (158, 77.6),
                          (168, 79.8), (178, 82.4), (184, 83.7), (194.2, 83.45)])
    right_edge = boundary([(121, 118.4), (132.7, 123.7), (136, 124.1), (143.3, 123.8), (149, 123), (158, 121),
                           (168, 118.8), (178, 116.2), (184, 115), (194.2, 115.3)])
    shaft = figure & ~tail & (YY >= ARM_TOP) & (YY <= WRIST_CUT + 0.5)
    upperL = shaft & (XX >= left_edge) & (XX <= boundary(ARM_LEFT_INNER) + 0.4)
    upperR = shaft & (XX <= right_edge) & (XX >= boundary(ARM_RIGHT_INNER) - 0.4)
    non_ink = figure & ~C["ink"]
    legs = component_at(non_ink & (YY >= 143.5), 90, 170) | component_at(non_ink & (YY >= 143.5), 110, 170)
    paws = fill_holes(legs | (dilate(legs, 1.2) & C["ink"])) & figure & (YY >= WRIST_CUT)
    armL = upperL | (paws & (XX <= 100))
    armR = upperR | (paws & (XX > 100))
    arms = armL | armR

    ears = earL | earR
    body_full = figure & ~(head | ears | tail)
    body_own = body_full & ~arms

    # Hind paws: non-ink components at the bottom corners plus their ink
    # outline/toe lines.
    hind = {}
    for side, seed in HIND_PAW_SEEDS.items():
        core = fill_holes(component_at(non_ink, *seed))
        ring = dilate(core, 1.1) & C["ink"] & body_full
        hind[side] = fill_holes(core | ring) & (YY >= HIND_PAW_TOP) & figure
    hind_paws = hind["left"] | hind["right"]

    # Rounded bottom closing the torso behind the forelimbs/hind paws. It stays
    # inside the original body silhouette and inside the idle coverage (front
    # limbs + hind paws), so the idle composite is unchanged while the exposed
    # body bottom is a clean curve instead of cut-out notches.
    bt = np.abs((XX - 100.0) / BELLY_HALF)
    bu = np.abs((YY - BELLY_CENTER_Y) / BELLY_DEPTH)
    belly = (YY >= ARM_TOP - 0.3) & (bt ** BELLY_POWER + bu ** BELLY_POWER <= 1.0)
    # Bridge the thin gap between the two front paws at the very bottom so the
    # torso silhouette has no slit once the arms reach away.
    gap = (XX >= 96.0) & (XX <= 104.0) & (YY >= 190.0) & (YY <= 206.0)
    # Narrow the hidden chest behind each shoulder. Keeping the reference
    # corners in this bridge would leave a second, stationary shoulder.
    inset = boundary([(121, 80.8), (131, 81.5), (139, 81), (145, 79), (150, 75.3), (156, 70)])
    chest = (YY >= ARM_TOP - 0.3) & (YY < 156) & (XX >= inset) & (XX <= 198.7 - inset)
    bridge = (chest | (belly & (YY >= 156))) & (body_full | gap)
    # Complete the jaw through the nose and chin. Keep the moving chin
    # separate from the stationary neck, including the dark outline.
    chin = component_at(body_fill & (YY >= 98) & (YY <= 110), 94, 104)
    head |= fill_holes(dilate(chin, 0.9)) & figure & (YY >= 103)
    neck_ext = (XX >= NECK_EXT_X0) & (XX <= NECK_EXT_X1) & (YY >= NECK_EXT_TOP) & (YY <= 105.5)
    body_own &= (YY < ARM_TOP) | (YY >= 150) | chest
    torso_core = (body_own & ~hind_paws & (YY > 105.5)) | bridge | neck_ext
    torso_mask = fill_holes(torso_core)
    # Ink inside the shoulder/neck cut belongs to the moving parts.
    own_ink = body_own & ~hind_paws & C["ink"] & (YY > 110) & ~bridge
    # Keep a thin ink contour along the torso silhouette; the bridge fills the
    # interior with body colour only.
    inner = erode(torso_mask, 0.8)
    torso_patch = inner & ~own_ink & ~hind_paws

    # --- Eyes ---------------------------------------------------------------
    redL = component_at(C["eye"], 81, 86)
    redR = component_at(C["eye"], 118, 86)
    ink = C["ink"]
    n_ink, ink_lab = cv2.connectedComponents(ink.astype(np.uint8), 8)

    def eye_parts(red):
        near = dilate(red, 0.4) & ink
        labels = set(np.unique(ink_lab[near])) - {0}
        comp = np.isin(ink_lab, list(labels))
        # The pupil touches the upper lid, so fill_holes(red) would leave
        # a permanent pupil-shaped notch behind the moving eye.
        hull = cv2.convexHull(cv2.findNonZero(red.astype(np.uint8)))
        iris = np.zeros(red.shape, np.uint8)
        cv2.fillConvexPoly(iris, hull, 1)
        return fill_holes(comp), iris > 0

    silL, irisL = eye_parts(redL)
    silR, irisR = eye_parts(redR)
    glintL = component_at(C["glint"], 82, 81)
    glintR = component_at(C["glint"], 117, 81)

    # --- Head fills (eyes blanked so the animated eye group owns that area) --
    head_fill_mask = (head & body_fill) | silL | silR
    # --- Ear / body / tail patches ------------------------------------------
    tail_patch_poly = (XX > cut - 9.0) & (XX <= cut + 2.0) & (YY >= 138) & (YY <= 178) & figure
    tail_patch = tail_patch_poly & (tail | body_full)
    ear_patch_L = (XX >= 64) & (XX <= 88) & (YY >= T - 3) & (YY <= T + 10) & figure
    ear_patch_R = (XX >= 112) & (XX <= 136) & (YY >= T - 3) & (YY <= T + 10) & figure

    # --- Trace --------------------------------------------------------------
    paths = {}
    paths["tailSilhouette"] = path_from_mask(tail)
    paths["tailPatch"] = path_from_mask(tail_patch, eps=1.0)
    for clsname, outname in [("body", "tailFill"), ("shadow", "tailShadow"),
                             ("ring", "tailRing"), ("ring2", "tailRing2")]:
        paths[outname] = path_from_mask(tail & C[clsname])

    paths["bodySilhouette"] = path_from_mask(torso_mask)
    paths["torsoPatch"] = path_from_mask(torso_patch, eps=1.0)
    body_fill_mask = (body_own & ~hind_paws & C["body"]) | torso_patch

    # Leg rings: the reference has two gold rings on each side. The inner ring
    # sits on the FORE leg (x~79-85 / 113-120, y~158-177) and must travel with
    # the stretching forelimb; the outer ring sits on the HIND paw/leg
    # (x~69-75 / 123-130, y~170-190) and stays with it. Split them out of the
    # torso fill so each ring follows its own limb while the seated pose stays
    # pixel-identical to the reference.
    leg_gold = (C["ring"] | C["ring2"]) & (YY >= 150) & (YY <= 195)
    n_ring, ring_lab, ring_stats, _ = cv2.connectedComponentsWithStats(leg_gold.astype(np.uint8), 8)
    front_ring, hind_ring = {}, {}
    for i in range(1, n_ring):
        x, y, w, h, area = ring_stats[i]
        if area < 500:
            continue
        comp = ring_lab == i
        cx = 100.0 + (x + (w - 1) / 2.0 - CX) * S
        # x<100 => left side; small cx (outer) vs large cx (inner).
        if cx < 100:
            (hind_ring if cx < 78 else front_ring)["left"] = comp
        else:
            (front_ring if cx < 122 else hind_ring)["right"] = comp
    assert set(front_ring) == {"left", "right"}, f"front rings: {front_ring.keys()}"
    assert set(hind_ring) == {"left", "right"}, f"hind rings: {hind_ring.keys()}"
    front_rings = front_ring["left"] | front_ring["right"]
    hind_rings = hind_ring["left"] | hind_ring["right"]
    leg_rings = front_rings | hind_rings

    for clsname, outname in [("body", "bodyFill"), ("shadow", "bodyShadow"),
                             ("ring", "bodyRing"), ("ring2", "bodyRing2")]:
        mask = body_fill_mask if outname == "bodyFill" else body_own & ~hind_paws & C[clsname]
        if clsname == "shadow":
            # Continue the neck shadow behind the moving jaw. Remove the
            # narrow strip between the resting legs from the exposed belly.
            mask |= inner & (YY <= 111)
            mask &= ~((YY >= ARM_TOP) & (XX > 96) & (XX < 103))
        if clsname in ("ring", "ring2"):
            mask = mask & ~leg_rings
        paths[outname] = path_from_mask(mask)

    for side in ("left", "right"):
        paw = hind[side]
        paths[f"{side}HindPawSilhouette"] = path_from_mask(paw)
        paths[f"{side}HindPawShadow"] = path_from_mask(paw & C["shadow"])
        paths[f"{side}HindPawInk"] = path_from_mask(paw & C["ink"])
        # Outer ring rides with the hind paw; inner ring rides with the forelimb.
        paths[f"{side}HindPawRing"] = path_from_mask(hind_ring[side] & C["ring"])
        paths[f"{side}HindPawRing2"] = path_from_mask(hind_ring[side] & C["ring2"])
        paths[f"{side}ArmRing"] = path_from_mask(front_ring[side] & C["ring"])
        paths[f"{side}ArmRing2"] = path_from_mask(front_ring[side] & C["ring2"])

    paths["leftEarSilhouette"] = path_from_mask(earL)
    paths["leftEarPatch"] = path_from_mask(ear_patch_L, eps=1.0)
    paths["leftEarFill"] = path_from_mask(earL & C["body"])
    paths["leftEarRing"] = path_from_mask(earL & C["ring"])
    paths["leftEarRing2"] = path_from_mask(earL & C["ring2"])
    paths["rightEarSilhouette"] = path_from_mask(earR)
    paths["rightEarPatch"] = path_from_mask(ear_patch_R, eps=1.0)
    paths["rightEarFill"] = path_from_mask(earR & C["body"])
    paths["rightEarRing"] = path_from_mask(earR & C["ring"])
    paths["rightEarRing2"] = path_from_mask(earR & C["ring2"])

    paths["headSilhouette"] = path_from_mask(head)
    paths["headFill"] = path_from_mask(head_fill_mask)
    paths["headRing"] = path_from_mask(head & C["ring"])
    paths["headRing2"] = path_from_mask(head & C["ring2"])
    paths["headNose"] = path_from_mask(head & C["nose"])

    # Complete the hidden pupil behind the glint and upper lid. The visible
    # edges follow the reference's narrow sides and rounded lower tips.
    def pupil(cx):
        curves = [["M", cx, 75.0],
                ["C", cx + 1.8, 75.0, cx + 2.25, 79.2, cx + 2.15, 84.2],
                ["C", cx + 2.05, 88.15, cx + 1.03, 91.0, cx, 91.0],
                ["C", cx - 1.03, 91.0, cx - 2.05, 88.15, cx - 2.15, 84.2],
                ["C", cx - 2.25, 79.2, cx - 1.8, 75.0, cx, 75.0], ["Z"]]
        return [[op, *(round(v, 2) for v in values)] for op, *values in curves]

    for side, silhouette, iris, center, glint in (
            ("left", silL, irisL, 84.35, glintL), ("right", silR, irisR, 114.35, glintR)):
        paths[side + "EyeSilhouette"] = path_from_mask(silhouette)
        paths[side + "EyeRed"] = path_from_mask(iris)
        paths[side + "Pupil"] = pupil(center)
        paths[side + "Glint"] = path_from_mask(glint, eps=0.6)

    # Forelimbs are split at the wrist line into a stretchable upper shaft and a
    # rigid paw, so reaching the keyboard/mouse keeps the paw shape intact.
    for side, upper, lower, edge in (("left", upperL, paws & (XX <= 100), left_edge),
                                      ("right", upperR, paws & (XX > 100), right_edge)):
        # Include the ink bordering the ring and a continuous outer seam.
        outline = upper & (C["ink"] | (np.abs(XX - edge) < 0.8))
        paths[f"{side}ArmUpperSilhouette"] = path_from_mask(upper)
        paths[f"{side}ArmUpperShadow"] = path_from_mask(upper & C["shadow"])
        paths[f"{side}ArmUpperInk"] = path_from_mask(outline)
        paths[f"{side}ArmLowerSilhouette"] = path_from_mask(lower)
        paths[f"{side}ArmLowerShadow"] = path_from_mask(lower & C["shadow"])
        paths[f"{side}ArmLowerInk"] = path_from_mask(lower & C["ink"])

    # Closed eyelids: lower eye boundary lifted into a curved lid line.
    def closed_lid(red, lift=2.6):
        solid = fill_holes(red)
        cols = np.where(solid.any(axis=0))[0]
        pts = []
        for x in np.linspace(cols.min() + 2, cols.max() - 2, 9):
            xi = int(round(x))
            rows = np.where(solid[:, xi])[0]
            if len(rows) == 0:
                continue
            pts.append((100.0 + (x - CX) * S, (rows.max() - 1.0) * S - lift))
        cmds = [["M", round(pts[0][0], 2), round(pts[0][1], 2)]]
        for i in range(1, len(pts) - 1):
            mx = (pts[i][0] + pts[i + 1][0]) / 2
            my = (pts[i][1] + pts[i + 1][1]) / 2
            cmds.append(["Q", round(pts[i][0], 2), round(pts[i][1], 2), round(mx, 2), round(my, 2)])
        cmds.append(["L", round(pts[-1][0], 2), round(pts[-1][1], 2)])
        return cmds

    paths["closedEyes"] = closed_lid(redL) + closed_lid(redR)

    art = {"_palette": PALETTE, "paths": paths}
    return art, dict(figure=figure, C=C, head=head, earL=earL, earR=earR, tail=tail,
                     armL=armL, armR=armR, body_full=body_full, body_own=body_own,
                     torso_mask=torso_mask, bridge=bridge, hind_paws=hind_paws,
                     neck_ext=neck_ext,
                     redL=redL, redR=redR, silL=silL, silR=silR)


def render_preview(art, out_path, scale=4):
    """Rasterize the traced layers the same way the native renderers draw them."""
    from PIL import Image

    W, H = int(200 * scale), int(212 * scale)
    canvas = np.full((H, W, 3), 255, dtype=np.float32)
    palette = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5))
               for k, v in art["_palette"].items()}

    def raster(commands):
        mask = np.zeros((H, W), dtype=np.uint8)
        cur = []
        subs = []
        for c in commands:
            if c[0] == "M":
                if cur:
                    subs.append(cur)
                cur = [(c[1], c[2])]
            elif c[0] == "L":
                cur.append((c[1], c[2]))
            elif c[0] == "C":
                a = np.array(cur[-1])
                b, c1, end = np.array(c[1:]).reshape(3, 2)
                for t in np.linspace(0, 1, 13)[1:]:
                    u = 1 - t
                    cur.append(tuple(u**3*a + 3*u*u*t*b + 3*u*t*t*c1 + t**3*end))
            elif c[0] == "Z":
                if cur:
                    subs.append(cur)
                    cur = []
        if cur:
            subs.append(cur)
        outer, holes = [], []
        for pts in subs:
            if len(pts) < 3:
                continue
            area2 = sum(pts[j][0] * pts[(j + 1) % len(pts)][1] -
                        pts[(j + 1) % len(pts)][0] * pts[j][1] for j in range(len(pts)))
            arr = np.array([[round(x * scale), round(y * scale)] for x, y in pts], dtype=np.int32)
            (outer if area2 > 0 else holes).append(arr)
        if outer:
            cv2.fillPoly(mask, outer, 255)
        for h in holes:
            cv2.fillPoly(mask, [h], 0)
        return mask > 0

    def paint(name, color):
        cmds = art["paths"].get(name, [])
        if not cmds:
            return
        mask = raster(cmds)
        canvas[mask] = palette[color]

    for n, c in [("tailPatch", "body"), ("tailSilhouette", "ink"), ("tailFill", "body"),
                 ("tailShadow", "shadow"), ("tailRing", "ring"), ("tailRing2", "ring2"),
                 ("leftHindPawSilhouette", "body"), ("leftHindPawShadow", "shadow"), ("leftHindPawInk", "ink"),
                 ("leftHindPawRing", "ring"), ("leftHindPawRing2", "ring2"),
                 ("rightHindPawSilhouette", "body"), ("rightHindPawShadow", "shadow"), ("rightHindPawInk", "ink"),
                 ("rightHindPawRing", "ring"), ("rightHindPawRing2", "ring2"),
                 ("bodySilhouette", "ink"), ("bodyFill", "body"), ("torsoPatch", "body"), ("bodyShadow", "shadow"),
                 ("bodyRing", "ring"), ("bodyRing2", "ring2"),
                 ("leftEarPatch", "body"), ("leftEarSilhouette", "ink"), ("leftEarFill", "body"),
                 ("leftEarRing", "ring"), ("leftEarRing2", "ring2"),
                 ("rightEarPatch", "body"), ("rightEarSilhouette", "ink"), ("rightEarFill", "body"),
                 ("rightEarRing", "ring"), ("rightEarRing2", "ring2"),
                 ("headSilhouette", "ink"), ("headFill", "body"), ("headRing", "ring"),
                 ("headRing2", "ring2"), ("headNose", "nose"),
                 ("leftEyeSilhouette", "ink"), ("leftEyeRed", "eye"), ("leftPupil", "ink"),
                 ("leftGlint", "glint"),
                 ("rightEyeSilhouette", "ink"), ("rightEyeRed", "eye"), ("rightPupil", "ink"),
                 ("rightGlint", "glint"),
                 ("leftArmUpperSilhouette", "body"), ("leftArmUpperShadow", "shadow"), ("leftArmUpperInk", "ink"),
                 ("leftArmRing", "ring"), ("leftArmRing2", "ring2"),
                 ("leftArmLowerSilhouette", "body"), ("leftArmLowerShadow", "shadow"), ("leftArmLowerInk", "ink"),
                 ("rightArmUpperSilhouette", "body"), ("rightArmUpperShadow", "shadow"), ("rightArmUpperInk", "ink"),
                 ("rightArmRing", "ring"), ("rightArmRing2", "ring2"),
                 ("rightArmLowerSilhouette", "body"), ("rightArmLowerShadow", "shadow"), ("rightArmLowerInk", "ink")]:
        paint(n, c)
    img = Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8))
    img.save(out_path)
    return img


def compare(art, out_path):
    """Side-by-side reference (warped into art space) vs traced preview."""
    from PIL import Image

    scale = 4
    W, H = int(200 * scale), int(212 * scale)
    ref = cv2.imread(str(REF), cv2.IMREAD_UNCHANGED)
    b, g, r, a = (ref[:, :, i].astype(np.float32) for i in range(4))
    alpha = (a / 255.0)[..., None]
    rgb = np.dstack([r, g, b]) * alpha + 255.0 * (1 - alpha)
    M = np.array([[S * scale, 0, scale * (100.0 - CX * S)],
                  [0, S * scale, -S * scale]], dtype=np.float32)
    warped = cv2.warpAffine(rgb.astype(np.uint8), M, (W, H), borderValue=(255, 255, 255))
    traced = np.array(Image.open(out_path).convert("RGB"))
    diff = np.abs(warped.astype(int) - traced.astype(int)).mean(axis=2)
    print(f"mean abs diff: {diff.mean():.2f}  >40 pixels: {(diff > 40).mean() * 100:.2f}%")
    side = np.concatenate([warped, traced,
                           np.repeat(np.clip(diff * 2, 0, 255).astype(np.uint8)[..., None], 3, 2)],
                          axis=1)
    Image.fromarray(side).save(out_path.replace(".png", "-compare.png"))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--preview", default="")
    args = parser.parse_args()
    art, _ = build()
    text = json.dumps(art, ensure_ascii=False, separators=(",", ":")) + "\n"
    if args.check:
        if not OUT.exists() or OUT.read_text() != text:
            raise SystemExit(f"{OUT.name} is stale; run python3 scripts/build-umbreon-art.py")
    else:
        OUT.write_text(text)
        n_cmds = sum(len(v) for v in art["paths"].values())
        print(f"wrote {OUT.relative_to(ROOT)}: {len(art['paths'])} paths, {n_cmds} commands, {len(text)//1024} KiB")
    if args.preview:
        render_preview(art, args.preview)
        compare(art, args.preview)


if __name__ == "__main__":
    main()
