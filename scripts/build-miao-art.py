#!/usr/bin/env python3
"""Trace the front-facing seated Dimo (洛克王国 迪莫) reference into articulated vector parts.

Source artwork: assets/references/miao-sitting-front.png (front-facing seated
Miao reference, transparent background). The reference is segmented by flat
colour, split into animatable parts (star tail, torso + chest fluff, ears, head,
eyes, both split forelimbs) and traced into polygon paths in a 200x210 art
space. The native renderers animate the parts independently; nothing is a
whole-image translation or a .kurocat skin.
"""
import argparse
import json
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
REF = ROOT / "assets/references/miao-sitting-front.png"
OUT = ROOT / "shared/miao-art.json"

PALETTE = {
    "body": "#5896F4",
    "shadow": "#4576CF",
    "light": "#73B1F2",
    "line": "#234C84",
    "white": "#E8E7E0",
    "whiteShade": "#C3C2BE",
    "warmLine": "#6C5F5E",
    "yellow": "#F6C623",
    "yellowShade": "#D9A31A",
    "cheek": "#F38A51",
    "ink": "#2B2626",
    "iris": "#644145",
    "irisLight": "#806E68",
    "mouth": "#7A3844",
    "tongue": "#DC7283",
    "glint": "#FFFFFF",
}
CLASS_RGB = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) for k, v in PALETTE.items()}

# Reference figure (alpha bbox) maps to art y 6..210, centred on x = 100.
S = 204.0 / 833.0
CX = 525.0
TOP = 112.0

# Trace the jaw through the two warm creases on the reference. Above the
# collar the entire cheek belongs to the head, even at its widest point.
CHIN = [(0, 124.25), (6, 124.1), (10, 123.6), (15, 122.5), (20, 121),
        (25, 119.2), (28, 118), (30, 117.3)]
COLLAR_TOP = 117.3
# Inner ear contours continue under the crown. The outside edge and yellow
# tip are traced from the reference. The hidden root turns with the ear.
EAR_INNER = [(34, 80), (38, 83), (44, 86), (52, 88), (59, 86), (66, 79)]
# Star tail boundary against the haunch: max x per y.
TAIL_CUT = [(70, 0), (76, 40), (80, 44), (90, 46), (100, 47), (108, 50), (115, 55),
            (122, 59), (130, 62), (140, 63.5), (150, 64)]
# Follow the ink along the top of the left hind leg. Its highlight must
# remain attached to the leg rather than rotating with the star tail.
HAUNCH_TOP = [(50, 158.5), (52, 155.25), (54, 152.6), (56, 150.5),
              (58, 148.75), (60, 147.5), (62, 146.5), (64, 145.75)]
# Forelimb edges: outer / inner ink lines per y.
ARM_TOP = 128.0
WRIST_CUT = 193.5
LEFT_OUTER = [(128, 62.5), (134, 64.5), (138, 63.8), (145, 62.5), (155, 63.0), (160, 64.2),
              (170, 66.9), (180, 69.5), (189, 71.8), (194, 72.6)]
LEFT_INNER = [(128, 85.0), (140, 86.5), (150, 87.5), (160, 88.7), (170, 92.2), (180, 92.6),
              (189, 93.4), (194, 94.0)]
RIGHT_INNER = [(128, 114.0), (140, 113.0), (150, 111.5), (160, 110.0), (164, 110.5),
               (170, 108.1), (180, 107.8), (189, 106.9), (194, 106.4)]
RIGHT_OUTER = [(128, 134.0), (140, 135.5), (150, 135.5), (160, 135.0), (170, 132.8),
               (180, 131.0), (189, 128.4), (194, 127.9)]
# Rounded torso bottom closing the body behind the forelimbs. It follows the
# reference arch between the front paws at the centre and dips to meet the
# hind paws at the sides, so the idle composite is unchanged while moved arms
# expose a clean belly instead of paw stubs or a flat slab.
BELLY_BOTTOM = [(64, 203.8), (68, 203.6), (72, 203.3), (76, 202.9), (80, 202.4),
                (84, 201.7), (87, 201.0), (90, 200.1), (92, 199.3), (94, 198.4),
                (96, 197.7), (100, 197.5), (104, 197.7), (106, 198.4), (108, 199.3),
                (110, 200.1), (113, 201.0), (116, 201.7), (120, 202.4), (124, 202.9),
                (128, 203.3), (132, 203.6), (136, 203.8)]
def art_to_px(ax, ay):
    return CX + (ax - 100.0) / S, TOP + (ay - 6.0) / S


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


def path_from_mask(mask, eps=0.55, min_area=18.0):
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
        pts = [(100.0 + (float(x) - CX) * S, 6.0 + (float(y) - TOP) * S) for x, y in approx]
        area2 = sum(pts[j][0] * pts[(j + 1) % len(pts)][1] -
                    pts[(j + 1) % len(pts)][0] * pts[j][1] for j in range(len(pts)))
        is_hole = hierarchy[i][3] != -1
        if is_hole and area2 > 0:
            pts.reverse()
        if not is_hole and area2 < 0:
            pts.reverse()
        subs.append((is_hole, pts))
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

    blur = cv2.medianBlur(img[:, :, :3], 3)
    bb, gg, rr = (blur[:, :, i].astype(int) for i in range(3))
    names = list(CLASS_RGB)
    dists = np.stack([(rr - c[0]) ** 2 + (gg - c[1]) ** 2 + (bb - c[2]) ** 2
                      for c in CLASS_RGB.values()], axis=0)
    idx = np.argmin(dists, axis=0)
    idx = np.where(figure, idx, -1)
    # Thin dark-blue ink lines (toe seams, leg edges, ear rims) are eroded by
    # blur and nearest-colour matching; recover them from the original pixels.
    dark_line = figure & (rr < 78) & (gg < 108) & (bb < 178) & (bb > 60)
    idx = np.where(dark_line, names.index("line"), idx)
    raw = {name: (idx == i) for i, name in enumerate(names)}

    xs = 100.0 + (np.arange(W) - CX) * S
    ys = 6.0 + (np.arange(H) - TOP) * S
    XX, YY = np.meshgrid(xs, ys)
    interp_x = lambda pts: np.interp(xs, [p[0] for p in pts], [p[1] for p in pts])[None, :]
    interp_y = lambda pts: np.interp(ys, [p[0] for p in pts], [p[1] for p in pts])[:, None]

    # --- Part masks ---------------------------------------------------------
    dx = np.abs(XX - 100)
    bottom = np.interp(dx, *zip(*CHIN))
    # Assign the entire sloping rim to the ear, including the fine lines
    # above the forehead that otherwise float in place when the ears fold.
    crown = (XX >= 81) & (XX <= 117)
    head = figure & (XX >= 50) & (XX <= 150) & (YY <= bottom)
    head &= crown | (YY >= 44)
    # Reconstruct the skull behind the roots as a continuous rounded cap.
    # Share it with the sticker rim and hit testing through headSilhouette.
    cap = ((XX - 100) / 51)**2 + ((YY - 72) / 39)**2 <= 1
    cap &= (YY <= 62) & ~crown
    head &= crown | (YY > 62) | cap
    head |= cap

    def ear_mask(x):
        tip = figure & (x < 81) & (YY < 35)
        root = (YY >= 35) & (YY <= 68) & (x <= interp_y(EAR_INNER))
        root &= figure | (x >= 78)
        return tip | root, root

    ear_l, root_l = ear_mask(XX)
    ear_r, root_r = ear_mask(200 - XX)

    cut = interp_y(TAIL_CUT)
    haunch = interp_x(HAUNCH_TOP)
    tail = figure & (YY >= 70) & (YY < haunch) & (XX <= cut)

    left_outer = interp_y(LEFT_OUTER)
    left_inner = interp_y(LEFT_INNER)
    right_inner = interp_y(RIGHT_INNER)
    right_outer = interp_y(RIGHT_OUTER)
    blue = raw["body"] | raw["shadow"] | raw["light"] | raw["line"]
    arm_zone_l = figure & (YY >= ARM_TOP) & (XX >= left_outer) & (XX <= left_inner)
    arm_zone_r = figure & (YY >= ARM_TOP) & (XX >= right_inner) & (XX <= right_outer)
    arm_core_l = fill_holes(clean(arm_zone_l & blue & (YY < WRIST_CUT + 0.2), 20)) & (YY <= WRIST_CUT + 0.1)
    arm_core_r = fill_holes(clean(arm_zone_r & blue & (YY < WRIST_CUT + 0.2), 20)) & (YY <= WRIST_CUT + 0.1)
    # Below the wrist cut the paws, hind paws and torso bottom all touch, so
    # pick the front-paw fill component by seed and grow into its ink outline
    # without crossing the neighbouring fill regions.
    fill_lower = (raw["body"] | raw["shadow"] | raw["light"]) & (YY >= WRIST_CUT)
    _, lower_lab = cv2.connectedComponents(fill_lower.astype(np.uint8), 8)

    def lower_paw(seed_x, seed_y):
        col = int(round(CX + (seed_x - 100.0) / S))
        row = int(round(TOP + (seed_y - 6.0) / S))
        k = int(lower_lab[row, col])
        assert k > 0, "front paw seed missed its fill component"
        core = lower_lab == k
        grow = dilate(core, 1.5) & figure & (YY >= WRIST_CUT)
        return core | (grow & ~(fill_lower & ~core))

    paw_l = lower_paw(80, 200)
    paw_r = lower_paw(119, 200)
    upper_l = arm_core_l & (YY < WRIST_CUT)
    upper_r = arm_core_r & (YY < WRIST_CUT)
    arm_l = upper_l | paw_l
    arm_r = upper_r | paw_r
    arms = arm_l | arm_r

    # Keep the raised cheek out of the stationary torso. The shared source
    # has no transparent boundary between the underside of the jaw and fur.
    body_full = figure & ~tail & (YY >= ARM_TOP)
    body_own = body_full & ~arms

    # Rounded bottom closing the torso behind the forelimbs. It only fills the
    # area the front paws covered in the reference; the centre gap stays open
    # above the reference arch so the idle composite is unchanged.
    belly_bottom = interp_x(BELLY_BOTTOM)
    belly = (YY >= WRIST_CUT) & (YY <= belly_bottom)
    # Round the neck behind the moving jaw. At the sides the neck narrows
    # before meeting the two pointed tufts of the chest.
    neck = (dx <= 28) & (YY >= 106 + 11 * (dx / 28)**3) & (YY <= 127)
    collar = figure & (YY >= COLLAR_TOP) & (YY < ARM_TOP) & (dx <= 34.6)
    neck_ext = neck | collar
    # Both arm cutouts open onto the shoulder edge, so fill_holes alone
    # cannot close them. Restore the covered torso before tracing its outline,
    # clipping just the paws to the seated belly curve.
    torso_core = body_own | upper_l | upper_r | neck_ext
    torso_mask = fill_holes(torso_core | (belly & (paw_l | paw_r)))
    # Continue the shaded centre of the belly behind both arms. Keep the
    # exterior ink, never the reference forelimbs' interior seams or toes.
    hidden_torso = torso_mask & ~body_own & ~neck_ext
    # The traced arm masks stop partway through the original ink. Cover the
    # full seam on the body layer only, leaving hind toes and chest untouched.
    seam = dilate(upper_l | upper_r, 2.2) & (YY < WRIST_CUT)
    belly_shade = (hidden_torso | seam) & erode(torso_mask, 1.0) & (YY <= belly_bottom - 1.6)

    # Retain the lower fur detail, but never sample the moving jaw into
    # the chest. A solid shaded underlay covers the neck even in profile.
    light_pair = raw["white"] | raw["whiteShade"]
    chest_core = component_at(light_pair & (YY >= 118) & (YY <= 172), 100, 140)
    chest = fill_holes(dilate(chest_core, 0.9)) & figure & (YY >= ARM_TOP) & (YY <= 172)
    chest |= neck_ext
    warm = raw["warmLine"] | raw["ink"] | raw["iris"] | raw["irisLight"]
    # Only the outer collar and the lower fur edges are fixed. The two
    # short creases beside the chin travel with the jaw instead.
    chest_ink = chest & warm & ((YY >= ARM_TOP) | (dx > 28))
    chest_ink |= neck & ~erode(neck, 0.65) & (YY < COLLAR_TOP)
    chest_fill = chest & ~raw["whiteShade"] & ~warm & (YY > bottom + 0.65)
    chest_shade = chest & ~chest_fill & ~chest_ink
    # Overlap adjacent paint layers to prevent a blue hairline where their
    # antialiased edges meet.
    chest_fill |= dilate(chest_fill, 0.45) & chest & (YY < 152)
    chest_shade |= chest_ink & (YY < ARM_TOP)
    chest_shade |= chest & (YY > 152)

    # --- Eyes ---------------------------------------------------------------
    ink = clean(raw["ink"], 12)
    eye_boxes = {"left": (64, 96, 72, 108), "right": (104, 138, 72, 108)}
    eye_seed = {"left": (80, 90), "right": (123, 90)}
    eyes = {}
    for side, (x0, x1, y0, y1) in eye_boxes.items():
        box = (XX >= x0) & (XX <= x1) & (YY >= y0) & (YY <= y1)
        sil = component_at(ink & box, *eye_seed[side])
        outer = fill_holes(sil)
        # Complete the brown iris behind the pupil. The traced dark area
        # includes the upper lid and a cutout for the glint, neither of which
        # belongs in a moving pupil. Fit its oval to the rounded lower tip.
        tip = sil & erode(outer, 2.0) & (YY >= 94)
        pupil_x = np.median(XX[tip])
        pupil_mask = ((XX - pupil_x) / 3.8)**2 + ((YY - 87.6) / 7.1)**2 <= 1
        iris = erode(outer, 1.1) & (YY >= 86.3 + 0.045 * (XX - pupil_x)**2)
        iris_light = outer & raw["irisLight"]
        glint_zone = clean((raw["white"] | raw["glint"]) & box & outer, 20)
        n_g, glint_lab, glint_stats, _ = cv2.connectedComponentsWithStats(glint_zone.astype(np.uint8), 8)
        glint = glint_lab == (1 + int(np.argmax(glint_stats[1:, cv2.CC_STAT_AREA]))) if n_g > 1 else glint_zone
        # Small pure-white glint pixels inside the eye are white, not face white.
        eyes[side] = dict(sil=sil, outer=outer, pupil=pupil_mask,
                          iris=iris, irisLight=iris_light, glint=glint)
    eye_outer_all = eyes["left"]["outer"] | eyes["right"]["outer"]

    # --- Head fills (eyes blanked so the animated eye group owns that area) --
    # Bleed blue over the cut edge by one source pixel so antialiasing
    # cannot draw a hairline arc through the middle of the forehead.
    join = cap & (YY < 55) & figure
    head_fill_mask = (head & raw["body"]) | eye_outer_all | (dilate(join, 0.5) & figure)
    # Clear the traced eye AND its antialiased fringe from the static face.
    # Only the animated aperture should paint the lashes, pupil and lower rim.
    eye_backing = dilate(eye_outer_all, 1.3)
    head_white = head & (raw["white"] | eye_backing)
    head_white_shade = head & raw["whiteShade"] & ~eye_backing

    # The chin shadow moves with the face. Taper the warm outline on both
    # sides, letting the centre blend into the matching neck shade.
    chin = head & (YY >= COLLAR_TOP)
    head_white_shade |= chin & ~head_white
    head_white_shade |= dilate(head_white_shade, 0.35) & head_white & (YY > 109)
    head_white_shade |= dilate(chin, 0.35) & (YY > bottom) & (dx < 25)
    jaw_line = chin & (YY > bottom - np.clip((dx - 6) / 14, 0, 1) * 0.75)

    crease = 127.6 - (dx - 7) * 0.7
    jaw_line |= (dx >= 7) & (dx <= 14.5) & (YY > bottom - 0.5) & (np.abs(YY - crease) <= (dx - 7) * 0.055)

    # Mouth region: cavity + tongue + teeth inside the mouth outline.
    mouth_seed = component_at(raw["mouth"] | raw["tongue"], 100, 104)
    mouth_region = fill_holes(dilate(mouth_seed, 1.2)) & head & ~eye_outer_all & (YY >= 96) & (YY <= 121)
    head_mouth = mouth_region & raw["mouth"]
    head_tongue = mouth_region & raw["tongue"]
    head_teeth = mouth_region & (raw["white"] | raw["glint"])
    edge_zone = dilate(mouth_region, 2.0)
    blueish = raw["shadow"] | raw["light"] | raw["line"] | raw["body"]
    rim_fix = dilate(mouth_region, 1.2) & ~mouth_region & blueish
    head_ink = head & ~eye_backing & (ink | rim_fix | (raw["line"] & edge_zone))
    head_nose = head & (ink | raw["iris"] | raw["warmLine"]) & (XX >= 96) & (XX <= 106) & (YY >= 92) & (YY <= 98)

    # --- Trace --------------------------------------------------------------
    paths = {}
    # Continue the tail behind the haunch. Only its hidden end overlaps,
    # so the highlight and outline of the stationary leg stay in front.
    root = (XX >= 55.5) & (XX <= 64) & (YY >= haunch - 1.0) & (YY <= haunch + 4)
    root &= XX >= 55.5 + (YY - haunch) * 0.72
    paths["tailSilhouette"] = path_from_mask(tail | root)
    paths["tailFill"] = path_from_mask(tail & raw["body"])
    paths["tailShadow"] = path_from_mask((tail & raw["shadow"]) | root)
    paths["tailLight"] = path_from_mask(tail & raw["light"])
    paths["tailYellow"] = path_from_mask(tail & raw["yellow"])
    paths["tailYellowShade"] = path_from_mask(tail & raw["yellowShade"])

    # Torso + chest
    paths["bodySilhouette"] = path_from_mask(torso_mask)
    visible_torso = torso_mask & body_own & ~belly_shade
    body_fill = visible_torso & ~(raw["shadow"] | raw["light"] | raw["line"] | chest)
    body_fill |= visible_torso & chest & raw["body"]
    paths["bodyFill"] = path_from_mask(body_fill)
    paths["bodyShadow"] = path_from_mask((visible_torso & raw["shadow"] & ~chest) | belly_shade)
    paths["bodyLight"] = path_from_mask(visible_torso & raw["light"] & ~chest)
    paths["chestFill"] = path_from_mask(chest_fill)
    paths["chestShade"] = path_from_mask(chest_shade)
    paths["chestInk"] = path_from_mask(chest_ink)

    # Ears
    for side, mask, root in (("left", ear_l, root_l), ("right", ear_r, root_r)):
        # Do not duplicate forehead fur or facial colours on a rotating ear.
        underlap = root & (XX > 64) & (XX < 136)
        paths[f"{side}EarSilhouette"] = path_from_mask(mask)
        paths[f"{side}EarFill"] = path_from_mask((mask & ~underlap & raw["body"]) | (underlap & erode(mask, 0.75)))
        for layer in ("shadow", "light", "yellow", "yellowShade"):
            paths[f"{side}Ear{layer[0].upper() + layer[1:]}"] = path_from_mask(mask & ~underlap & raw[layer])

    # Head
    paths["headSilhouette"] = path_from_mask(head)
    head_rim_mask = head & (YY <= bottom - 2.5)
    paths["headRim"] = path_from_mask(head_rim_mask)
    paths["headFill"] = path_from_mask(head_fill_mask & ~eye_outer_all)
    paths["headShadow"] = path_from_mask(head & raw["shadow"] & ~eye_outer_all)
    paths["headLight"] = path_from_mask(head & raw["light"] & ~eye_outer_all)
    paths["headWhite"] = path_from_mask(head_white)
    paths["headWhiteShade"] = path_from_mask(head_white_shade)
    paths["jawLine"] = path_from_mask(jaw_line)
    paths["headYellow"] = path_from_mask(head & raw["yellow"])
    paths["headYellowShade"] = path_from_mask(head & raw["yellowShade"])
    paths["headCheek"] = path_from_mask(head & raw["cheek"])
    paths["headInk"] = path_from_mask(head_ink)
    paths["headNose"] = path_from_mask(head_nose)
    paths["headMouth"] = path_from_mask(head_mouth)
    paths["headTongue"] = path_from_mask(head_tongue)
    paths["headTeeth"] = path_from_mask(head_teeth)

    # Eyes
    for side, e in eyes.items():
        paths[f"{side}EyeSilhouette"] = path_from_mask(e["outer"])
        paths[f"{side}EyeIris"] = path_from_mask(e["iris"])
        paths[f"{side}EyeIrisLight"] = path_from_mask(e["irisLight"])
        paths[f"{side}EyePupil"] = path_from_mask(e["pupil"])
        paths[f"{side}Glint"] = path_from_mask(e["glint"], eps=0.6)

    # Closed eyelids: a gentle downward arc per eye.
    closed = []
    for side in ("left", "right"):
        outer = eyes[side]["outer"]
        cols = np.where(outer.any(axis=0))[0]
        rows = np.where(outer.any(axis=1))[0]
        x0 = 100.0 + (cols.min() - CX) * S
        x1 = 100.0 + (cols.max() - CX) * S
        cy = 6.0 + ((rows.min() + rows.max()) / 2.0 - TOP) * S + 2.5
        w = x1 - x0
        closed.append(["M", round(x0 + w * 0.08, 2), round(cy - 1.2, 2)])
        closed.append(["Q", round((x0 + x1) / 2, 2), round(cy + 4.2, 2), round(x1 - w * 0.08, 2), round(cy - 1.2, 2)])
    paths["closedEyes"] = closed

    # Forelimbs
    for side, upper, lower in (("left", upper_l, paw_l), ("right", upper_r, paw_r)):
        # Continue each wrist cross-section longitudinally across the cut.
        # The paw paint overlaps the forearm paint, hiding the antialiased
        # top edge of the paw silhouette without widening either part.
        wrist_row = np.searchsorted(ys, WRIST_CUT) - 1
        overlap = np.abs(YY - WRIST_CUT) <= 1.5
        band = overlap & upper[wrist_row, :]
        paths[f"{side}ArmUpperSilhouette"] = path_from_mask(upper | band)
        paths[f"{side}ArmLowerSilhouette"] = path_from_mask(lower)
        for name, pigment in (("Fill", "body"), ("Shadow", "shadow"), ("Light", "light")):
            paint = raw[pigment]
            bridge = band & paint[wrist_row, :]
            paths[f"{side}ArmUpper{name}"] = path_from_mask((upper & paint) | bridge)
            paths[f"{side}ArmLower{name}"] = path_from_mask((lower & paint) | bridge)

    art = {"_palette": PALETTE, "paths": paths}
    return art, dict(figure=figure, raw=raw, head=head, ear_l=ear_l, ear_r=ear_r, tail=tail,
                     torso_mask=torso_mask, chest=chest, upper_l=upper_l, upper_r=upper_r,
                     paw_l=paw_l, paw_r=paw_r, eyes=eyes)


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
            elif c[0] == "Q":
                a = np.array(cur[-1]); b = np.array(c[1:3]); end = np.array(c[3:5])
                for t in np.linspace(0, 1, 13)[1:]:
                    u = 1 - t
                    cur.append(tuple(u * u * a + 2 * u * t * b + t * t * end))
            elif c[0] == "C":
                a = np.array(cur[-1])
                b, c1, end = np.array(c[1:]).reshape(3, 2)
                for t in np.linspace(0, 1, 13)[1:]:
                    u = 1 - t
                    cur.append(tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c1 + t ** 3 * end))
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

    order = [
        ("tailSilhouette", "line"), ("tailFill", "body"), ("tailShadow", "shadow"),
        ("tailLight", "light"), ("tailYellow", "yellow"), ("tailYellowShade", "yellowShade"),
        ("bodySilhouette", "line"), ("bodyFill", "body"), ("bodyShadow", "shadow"), ("bodyLight", "light"),
        ("chestFill", "white"), ("chestShade", "whiteShade"), ("chestInk", "warmLine"),
        ("leftEarSilhouette", "line"), ("leftEarFill", "body"), ("leftEarShadow", "shadow"),
        ("leftEarLight", "light"), ("leftEarYellow", "yellow"), ("leftEarYellowShade", "yellowShade"),
        ("rightEarSilhouette", "line"), ("rightEarFill", "body"), ("rightEarShadow", "shadow"),
        ("rightEarLight", "light"), ("rightEarYellow", "yellow"), ("rightEarYellowShade", "yellowShade"),
        ("headSilhouette", "line"), ("headFill", "body"), ("headShadow", "shadow"), ("headLight", "light"),
        ("headWhite", "white"), ("headWhiteShade", "whiteShade"), ("jawLine", "warmLine"),
        ("headYellow", "yellow"), ("headYellowShade", "yellowShade"),
        ("headCheek", "cheek"), ("headInk", "ink"), ("headNose", "ink"), ("headMouth", "mouth"),
        ("headTongue", "tongue"), ("headTeeth", "white"),
        ("leftEyeSilhouette", "ink"), ("leftEyeIris", "iris"), ("leftEyeIrisLight", "irisLight"),
        ("leftEyePupil", "ink"), ("leftGlint", "glint"),
        ("rightEyeSilhouette", "ink"), ("rightEyeIris", "iris"), ("rightEyeIrisLight", "irisLight"),
        ("rightEyePupil", "ink"), ("rightGlint", "glint"),
        ("leftArmUpperSilhouette", "line"), ("leftArmUpperFill", "body"),
        ("leftArmUpperShadow", "shadow"), ("leftArmUpperLight", "light"),
        ("leftArmLowerSilhouette", "line"), ("leftArmLowerFill", "body"),
        ("leftArmLowerShadow", "shadow"), ("leftArmLowerLight", "light"),
        ("rightArmUpperSilhouette", "line"), ("rightArmUpperFill", "body"),
        ("rightArmUpperShadow", "shadow"), ("rightArmUpperLight", "light"),
        ("rightArmLowerSilhouette", "line"), ("rightArmLowerFill", "body"),
        ("rightArmLowerShadow", "shadow"), ("rightArmLowerLight", "light"),
    ]
    for n, c in order:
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
                  [0, S * scale, scale * (6.0 - TOP * S)]], dtype=np.float32)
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
            raise SystemExit(f"{OUT.name} is stale; run python3 scripts/build-miao-art.py")
    else:
        OUT.write_text(text)
        n_cmds = sum(len(v) for v in art["paths"].values())
        print(f"wrote {OUT.relative_to(ROOT)}: {len(art['paths'])} paths, {n_cmds} commands, {len(text)//1024} KiB")
    if args.preview:
        render_preview(art, args.preview)
        compare(art, args.preview)


if __name__ == "__main__":
    main()
