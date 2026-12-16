#!/usr/bin/env bash
# Verify the independent artwork, pose parity and native rendered actions without changing app settings.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CHECK_DIR="$(mktemp -d)"
trap 'rm -rf "$CHECK_DIR"' EXIT
python3 "$ROOT/scripts/gen-mimikyu.py" --check
python3 "$ROOT/scripts/gen-rig.py" --check
c++ -std=c++17 -O2 "$ROOT/tests/mimikyu/scene_test.cpp" -o "$CHECK_DIR/scene"
"$CHECK_DIR/scene" "$CHECK_DIR/poses.tsv"
c++ -std=c++17 -O2 "$ROOT/tests/mimikyu/silhouette.cpp" -o "$CHECK_DIR/silhouette"
"$CHECK_DIR/silhouette" > "$CHECK_DIR/contours.json"
python3 "$ROOT/scripts/compare-mimikyu-silhouette.py" --after "$CHECK_DIR/contours.json" --output "${1:-$CHECK_DIR}/contours" --check
c++ -std=c++17 -O2 "$ROOT/tests/mimikyu/eyes.cpp" -o "$CHECK_DIR/eyes-check"
"$CHECK_DIR/eyes-check" > "$CHECK_DIR/eyes.json"
python3 "$ROOT/scripts/compare-mimikyu-eyes.py" --after "$CHECK_DIR/eyes.json" --output "${1:-$CHECK_DIR}/eyes" --check
python3 - "$ROOT" "$CHECK_DIR" <<'PY'
from pathlib import Path
import sys
root,out=map(Path,sys.argv[1:])
physics=(root/'Sources/CatPhysics.swift').read_text().replace('private(set) ','')
for key in ('activeSkin','characterCoat','flipHorizontal','rotationDeg','alwaysHunt','showKeyBadges'):
 physics=physics.replace('CatSettings.shared.'+key,'RenderSettings.shared.'+key)
(out/'CatPhysics.swift').write_text(physics)
s=(root/'Sources/CatRenderer.swift').read_text().replace('CatSettings.shared','RenderSettings.shared')
(out/'CatRenderer.swift').write_text(s)
PY
swiftc -module-cache-path "$CHECK_DIR/cache" \
 "$ROOT/Sources/KeyMap.swift" "$ROOT/Sources/InputEngine.swift" "$ROOT/Sources/CoatPatterns.swift" \
 "$ROOT/Sources/BeagleAtlas.swift" "$ROOT/Sources/DoraemonRenderer.swift" "$ROOT/Sources/PikachuRenderer.swift" \
 "$ROOT/Sources/GengarArt.swift" "$ROOT/Sources/GengarRenderer.swift" \
 "$ROOT/Sources/MimikyuArt.swift" "$ROOT/Sources/MimikyuRenderer.swift" \
 "$ROOT/Sources/UmbreonArt.swift" "$ROOT/Sources/UmbreonRenderer.swift" \
 "$CHECK_DIR/CatPhysics.swift" "$CHECK_DIR/CatRenderer.swift" "$ROOT/tests/mimikyu/main.swift" -o "$CHECK_DIR/check" \
 -framework AppKit -framework CoreGraphics -framework QuartzCore -framework IOKit -framework ApplicationServices -framework Carbon
"$CHECK_DIR/check" "${1:-$CHECK_DIR}" "$CHECK_DIR/poses.tsv"
