#!/usr/bin/env bash
# Render and exercise the character skins without launching the app or changing user settings.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CHECK_DIR="$(mktemp -d)"
trap 'rm -rf "$CHECK_DIR"' EXIT
python3 "$ROOT/scripts/gen-gengar.py" --check
python3 "$ROOT/scripts/gen-rig.py" --check
c++ -std=c++17 -O2 "$ROOT/tests/gengar/scene_test.cpp" -o "$CHECK_DIR/gengar-cpp"
"$CHECK_DIR/gengar-cpp" "$CHECK_DIR/poses.tsv"
python3 - "$ROOT" "$CHECK_DIR" <<'PY'
from pathlib import Path
import sys
root, out = map(Path, sys.argv[1:])
physics = (root/'Sources/CatPhysics.swift').read_text().replace('private(set) ', '')
(out/'CatPhysics.swift').write_text(physics.replace('CatSettings.shared', 'RenderSettings.shared'))
renderer = (root/'Sources/CatRenderer.swift').read_text().replace('CatSettings.shared', 'RenderSettings.shared')
renderer = renderer.replace('private static func drawMouse(', 'static func drawMouse(')
(out/'CatRenderer.swift').write_text(renderer)
PY
bundle="$CHECK_DIR/KuroCat.app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources"
cp "$ROOT/Resources/Info.plist" "$bundle/Info.plist"
cp -R "$ROOT/Resources/Doraemon" "$bundle/Resources/"
swiftc -module-cache-path "$CHECK_DIR/cache" \
    "$ROOT/Sources/KeyMap.swift" "$ROOT/Sources/InputEngine.swift" \
    "$ROOT/Sources/CoatPatterns.swift" "$ROOT/Sources/BeagleAtlas.swift" "$ROOT/Sources/DoraemonRenderer.swift" \
    "$ROOT/Sources/PikachuRenderer.swift" "$ROOT/Sources/GengarArt.swift" "$ROOT/Sources/GengarRenderer.swift" "$ROOT/Sources/MimikyuArt.swift" "$ROOT/Sources/MimikyuRenderer.swift" \
    "$ROOT/Sources/UmbreonArt.swift" "$ROOT/Sources/UmbreonRenderer.swift" "$CHECK_DIR/CatPhysics.swift" \
    "$ROOT/Sources/MiaoArt.swift" "$ROOT/Sources/MiaoRenderer.swift" \
    "$ROOT/Sources/MausholdArt.swift" "$ROOT/Sources/MausholdRenderer.swift" \
    "$CHECK_DIR/CatRenderer.swift" "$ROOT/tests/gengar/main.swift" -o "$bundle/MacOS/KuroCat" \
    -framework AppKit -framework CoreGraphics -framework QuartzCore -framework IOKit -framework ApplicationServices
"$bundle/MacOS/KuroCat" "${1:-$CHECK_DIR}" "$CHECK_DIR/poses.tsv"
