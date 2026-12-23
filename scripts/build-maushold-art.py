#!/usr/bin/env python3
"""Front-facing outlines traced from assets/references/maushold-front-row.png.
Both arms use the same articulated outline. The base includes only the torso.
"""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "shared/maushold-art.json"
S = 1
PALETTE = dict(ink="#1E1E22", line="#303038", earShade="#919398", ear="#C5C7C9",
               body="#F7F6F4", cloth="#CFDAE8", clothShade="#B4C2D3")


def trace(data):
    words = iter(data.split())
    return [[op, *(round(float(next(words)) * S, 3)
                   for _ in range(dict(M=2, L=2, Q=4, C=6, Z=0)[op]))]
            for op in words]


def oval(x, y, a, b, tilt=0):
    k = .552285
    def point(u, v):
        return [round((x + a*u + tilt*v)*S, 3), round((y + b*v)*S, 3)]
    result = [["M", *point(1, 0)]]
    for u, v in [(1, 0), (0, 1), (-1, 0), (0, -1)]:
        result.append(["C", *point(u-k*v, v+k*u), *point(-v+k*u, u+k*v), *point(-v, u)])
    return result + [["Z"]]


def build():
    paths = {}
    rig = json.loads((ROOT / "shared/rig.json").read_text())["maushold"]
    for i in range(3):
        adult = i in (1, 2)
        kind = "adult" if adult else "pup"
        cx = rig[f"mouse{i}X"]
        prefix = f"mouse{i}"
        # Mirror the torso and tail separately.
        def put(key, data, *, mirror=False):
            flip = (mirror or i == 0) if key == "Tail" else i in (0, 2)
            commands = trace(data)
            for cmd in commands:
                for j in range(1, len(cmd), 2):
                    cmd[j] = cx + (-1 if flip else 1) * cmd[j]
            paths[prefix+key] = commands

        if adult:
            put("Silhouette", """M -7 30 C -6 2 -42 -4 -48 26 C -53 48 -42 58 -27 57
                Q -27 71 -11 76 Q -15.5 85 -15 99 Q -14 110 -8 110 Q 0 111 0 104
                Q 0 111 8 110 Q 14 110 15 99 Q 15.5 85 11 76
                Q 27 71 27 57 C 42 59 53 46 48 26 C 42 -4 6 2 7 30 Q 0 28 -7 30 Z""")
            put("Ear", """M -49 39 Q -44 55 -27 54 L -27 57 Q -45 59 -49 39
                M 49 39 Q 44 55 27 54 L 27 57 Q 45 59 49 39""")
            # The underside follows the cheek curves to the fixed shoulders.
            # Repeat the same soft crescent under the feet, clipped by the silhouette.
            feet = """M -15 100 Q -12 111 -3 107 Q -1 106 0 104
                Q 1 106 3 107 Q 12 111 15 100 L 15 112 L -15 112 Z"""
            put("Shade", """M -27 57 C -25 80 25 80 27 57 Q 27 71 11 76
                Q 0 80 -11 76 Q -27 71 -27 57 Z """ + (feet if i == 2 else ""))
            put("Line", """M -10 31 L -7 30 M 7 30 L 10 31 M -27 57 Q -27 55 -26 53
                M 27 57 Q 27 55 26 53""")
            put("Detail", """M -21 30 L -19 32 M -26 34 L -23 36 M -28 40 L -25 41 M -30 45 L -27 45
                M 21 30 L 19 32 M 26 34 L 23 36 M 28 40 L 25 41 M 30 45 L 27 45""")
            put("Cloth", """M -16 91 Q -10 92 -3.5 92 C -4 98 4 98 3.5 92
                Q 10 92 16 91 L 16 112 L -16 112 Z""" if i == 1 else
                "M -11 76 Q 0 80 11 76 Q 14 83 15 91 Q 0 94 -16 91 Z")
            put("ClothShade", feet if i == 1 else "M -11 76 Q 0 80 11 76 L 12 77 Q 0 82 -12 77 Z")
            put("Face", "M -4 61 L 0 58.6 L 4 61")
            put("Nose", "M -2.5 57.5 C -2.5 56 2.5 56 2.5 57.5 Q 2 58.6 0 59.6 Q -2 58.6 -2.5 57.5 Z")
            # Trace the visible adult tail in the original family portrait.
            # A broad base tapers into the loop and ends in a white bulb.
            root = f'{rig["adultTailRootOffsetX"]} {rig["adultTailRootY"]}'
            put("Tail", f"""M {root}
                C 17 105 27.5 109 28 99 C 28.3 91 17 90 17 98
                Q 17 102 21.2 101.8
                C 18.6 97.2 26.3 95 26.2 100.1 C 26.2 102.6 24 103.8 22 103
                C 13 104 14.2 91 22.1 91.1 C 32 91.3 32.4 106.8 23 107.7
                Q 17 108.5 12 103 Z""", mirror=i == 1)
            if i == 1:
                # The left curl sits further behind the forearm in the reference.
                for cmd in paths[prefix+"Tail"]:
                    for j in range(1, len(cmd), 2):
                        cmd[j] += rig["adultTailLeftInset"]
        else:
            put("Silhouette", """M -3 70 C -5 56 -23 59 -23 75 Q -23 85 -13 84
                Q -13 87 -11.5 89 Q -10 91 -7 92 Q -10 96 -9 104 Q -9 111 -4 110 Q 0 110 0 107
                Q 0 110 4 110 Q 9 111 9 104 Q 10 96 7 92 Q 13 90 13 84
                Q 23 85 23 75 C 23 59 5 56 3 70 Q 0 69 -3 70 Z""")
            put("Ear", "M -23 76 Q -20 82 -13 81 L -13 84 Q -22 85 -23 76 M 23 76 Q 20 82 13 81 L 13 84 Q 22 85 23 76")
            pup_feet = """M -9 104 Q -6 111 0 107 Q 6 111 9 104 L 10 112 L -10 112 Z"""
            put("Shade", "M -7 92 Q 0 93 7 92 Q 0 95 -7 92 Z " + pup_feet)
            put("Line", "M -4 70.5 L -3 70 M 3 70 L 4 70.5 M -13 84 L -12.5 81 M 13 84 L 12.5 81 M 0 107 Q 0 107 0 107")
            put("Detail", "M -9 71 L -8 72.5 M -12 73 L -10.5 74 M -13 76 L -11.5 76.5 M 9 71 L 8 72.5 M 12 73 L 10.5 74 M 13 76 L 11.5 76.5")
            put("Face", "M -1 83 Q 0 82.5 1 83 L 0 84 Z M -2 85 L 0 84 L 2 85")
            put("Tail", "M 8 104 Q 15 106 16 100")
            put("Cloth", "")
            put("ClothShade", "")
            # Reuse the front head in every pose. Replace only the torso,
            # hind legs, tail and the join between the left cheek and back.
            def body_pose(pose, torso, feet, tail, shade):
                def local(data):
                    commands = trace(data)
                    for cmd in commands:
                        for j in range(1, len(cmd), 2):
                            cmd[j] += cx
                    return commands

                front = paths[prefix+"Silhouette"]
                outline = front[:5] + local(torso) + front[12:]
                lines = paths[prefix+"Line"][:-2] + local(feet)
                for key, commands in (("Silhouette", outline), ("Line", lines),
                                      ("Tail", local(tail)), ("Shade", local(shade))):
                    assert [c[0] for c in commands] == [c[0] for c in paths[prefix+key]]
                    paths[pose+key] = commands

            body_pose("side", """Q 9 97 8 103 Q 11 109 5.5 109 Q 1 109 0 106
                Q 2 111 -5 110 Q -11 110 -10.5 103 Q -11 96 -6.5 91.5 Q -13 90 -13 84""",
                "M 0 106 Q 0 106 0 106", "M -9 103 Q -17 104 -18 98",
                """M 7 92 Q 0 93 -6.5 91.5 Q 0 95 7 92 Z
                M -10.5 103 Q -7 111 0 106 Q 6 110 8 103 L 11 112 L -11 112 Z""")
        for e in range(2):
            x = cx + (2*e-1)*rig[kind+"EyeOffset"]
            y = rig[kind+"EyeY"]
            a, b = (3.45, 3.8) if adult else (1.75, 1.9)
            paths[f"eye{2*i+e}Silhouette"] = oval(x, y, a, b)
            paths[f"eye{2*i+e}Glint"] = oval(x-a*.24, y-b*.25, b*.26, b*.26)
    # Normalized in the paw frame: +x outward, +y toward the fingertips.
    paths["pawTip"] = trace("""M 1 0 C 1 .7 .65 1.12 .1 1.1
        C -.24 1.09 -.44 .93 -.5 .72 C -.89 .87 -1.08 .46 -1 0""")
    paths["pawShade"] = trace("""M -1.1 0 Q -.92 .55 -.51 .34
        C -.26 .72 .65 .99 1 .12 L 1 1.2 L -1.1 1.2 Z""")
    paths["pawCrease"] = trace("M -.5 .72 Q -.6 .48 -.45 .18 M .26 .82 L .32 1.02")
    return {"_palette": PALETTE, "paths": paths}


def preview(art):
    """Side-by-side SVG for reviewing the curves before regenerating native code."""
    from base64 import b64encode
    from math import hypot
    from tempfile import NamedTemporaryFile

    ref = ROOT / "assets/references/maushold-front-row.png"
    image = b64encode(ref.read_bytes()).decode()
    rig = json.loads((ROOT / "shared/rig.json").read_text())["maushold"]
    width = rig["lineWidth"]
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1680" height="472" viewBox="0 0 840 236">',
           '<rect width="840" height="236" fill="white"/>',
           f'<image width="416" height="236" href="data:image/png;base64,{image}"/>',
           f'<g transform="translate(424) scale(2)" stroke-linecap="round" stroke-linejoin="round">']

    def draw(name, color, stroke=0):
        data = " ".join(" ".join(map(str, cmd)) for cmd in art["paths"][name])
        if data:
            paint = f'fill="none" stroke="{PALETTE[color]}" stroke-width="{width*stroke}"' if stroke else f'fill="{PALETTE[color]}"'
            svg.append(f'<path d="{data}" {paint}/>')

    for i in (1, 2, 0):
        prefix = f"mouse{i}"
        adult = i in (1, 2)
        if adult:
            draw(prefix+"Tail", "body")
            draw(prefix+"Tail", "line", 1)
        else:
            draw(prefix+"Tail", "line", 2.6)
            draw(prefix+"Tail", "body", 1)
        draw(prefix+"Silhouette", "body")
        for key, color in (("Ear", "ear"), ("Shade", "ear"), ("Cloth", "cloth"), ("ClothShade", "clothShade")):
            draw(prefix+key, color)
        draw(prefix+"Silhouette", "line", 1)
        draw(prefix+"Line", "line", 1)
        draw(prefix+"Detail", "earShade", .85)
        draw(prefix+"Face", "earShade" if adult else "ink", .85 if adult else 1)
        if adult:
            draw(prefix+"Nose", "ink")
        kind = "adult" if adult else "pup"
        for sign in (-1, 1):
            svg.append(f'<g transform="translate({rig[f"mouse{i}X"]} 0) scale({sign} 1)">')
            x, y = rig[kind+"RootOffset"], rig[kind+"RootY"]
            px, py = rig[kind+"PawOffset"], rig[kind+"PawY"]
            r = rig[kind+"ArmRadius"]
            dx, dy = px-x, py-y
            start = min(dy*rig["armShoulderSlope"], r*rig["armElbowLimit"])
            finish = dx*rig["armWristSlope"] - min(dy*.32, r*rig["armWristLimit"])
            c, d = 3*dx-2*start-finish, start+finish-2*dx
            sx, sy = rig[kind+"NeckOffset"], rig[kind+"NeckY"]
            outer, inner = [], []
            for j in range(13):
                t = j / 12
                u, v = x+t*(start+t*(c+t*d)), y+t*dy
                nx, ny = dy, -(start+t*(2*c+3*t*d))
                scale = r / hypot(nx, ny)
                nx, ny = nx*scale, ny*scale
                if j == 0:
                    shoulder = f"C {sx+r*.55} {sy+r*.28} {u+nx+ny*.7} {v+ny-nx*.7}"
                outer.append(f"{u+nx} {v+ny}")
                inner.append(f"{u-nx} {v-ny}")
            cap = []
            for op, *pts in art["paths"]["pawTip"][1:]:
                cap.append(op)
                for u, v in zip(pts[::2], pts[1::2]):
                    cap.append(f"{px+nx*u-ny*v} {py+ny*u+nx*v}")
            arm = (f"M {sx} {sy} {shoulder} " + " L ".join(outer)
                   + " " + " ".join(cap) + " L " + " L ".join(reversed(inner[:-1])))
            svg.append(f'<path d="{arm}" fill="{PALETTE["body"]}" stroke="{PALETTE["line"]}" stroke-width="{width}"/>')
            svg.append(f'<clipPath id="arm{i}_{sign}"><path d="{arm}"/></clipPath>')
            svg.append(f'<g clip-path="url(#arm{i}_{sign})"><g transform="matrix({nx} {ny} {-ny} {nx} {px} {py})">')
            draw("pawShade", "ear")
            draw("pawCrease", "line", .8/r)
            svg.append('</g></g></g>')
        for e in (2*i, 2*i+1):
            draw(f"eye{e}Silhouette", "ink")
            draw(f"eye{e}Glint", "body")
    with NamedTemporaryFile(mode="w", suffix=".svg", prefix="maushold-", delete=False) as out:
        out.write("\n".join(svg + ["</g></svg>"]))
        print(out.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--preview", action="store_true")
    args = parser.parse_args()
    if args.preview:
        preview(build())
        raise SystemExit
    data = json.dumps(build(), separators=(",", ":")) + "\n"
    if args.check:
        if not OUT.exists() or OUT.read_text() != data:
            raise SystemExit("Run python3 scripts/build-maushold-art.py to refresh the artwork")
    else:
        OUT.write_text(data)
