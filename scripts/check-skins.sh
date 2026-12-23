#!/usr/bin/env bash
# Native renderer regression and action sheets; never launches the app or changes settings.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CHECK_DIR="$(mktemp -d)"
trap 'rm -rf "$CHECK_DIR"' EXIT
python3 "$ROOT/scripts/generate-coat-patterns.py" --check
python3 "$ROOT/scripts/build-umbreon-art.py" --check
python3 "$ROOT/scripts/gen-umbreon.py" --check
c++ -std=c++17 -O2 "$ROOT/tests/skins/umbreon_scene_test.cpp" -o "$CHECK_DIR/umbreon-scene"
"$CHECK_DIR/umbreon-scene" "$CHECK_DIR/umbreon-poses.tsv"
python3 "$ROOT/scripts/build-miao-art.py" --check
python3 "$ROOT/scripts/gen-miao.py" --check
c++ -std=c++17 -O2 "$ROOT/tests/skins/miao_scene_test.cpp" -o "$CHECK_DIR/miao-scene"
"$CHECK_DIR/miao-scene" "$CHECK_DIR/miao-poses.tsv"
python3 "$ROOT/scripts/build-maushold-art.py" --check
python3 "$ROOT/scripts/gen-maushold.py" --check
c++ -std=c++17 -O2 "$ROOT/tests/skins/maushold_scene_test.cpp" -o "$CHECK_DIR/maushold-scene"
"$CHECK_DIR/maushold-scene" "$CHECK_DIR/maushold-poses.tsv"
python3 - "$ROOT" "$CHECK_DIR" <<'PY'
from pathlib import Path
import subprocess,sys
root,out=map(Path,sys.argv[1:])
p=(root/'Sources/CatPhysics.swift').read_text().replace('private(set) ','')
(out/'CatPhysics.swift').write_text(p)
# Forks can contain the release history without publishing its tags.
baseline = 'refs/tags/v1.3.5'
if subprocess.run(['git', '-C', str(root), 'cat-file', '-e', baseline], stderr=subprocess.DEVNULL).returncode:
 baseline = 'e30e0c15209939d1aee4f2692c8e9e422050fb1b'
sources=[('LegacyRenderer',subprocess.check_output(['git','-C',str(root),'show',baseline+':Sources/CatRenderer.swift'],text=True)),('CurrentRenderer',(root/'Sources/CatRenderer.swift').read_text())]
patterns=subprocess.check_output(['git','-C',str(root),'show',baseline+':Sources/CoatPatterns.swift'],text=True)
(out/'BaselinePatterns.swift').write_text(patterns.replace('CoatPatterns','BaselinePatterns').replace('CoatMark','BaselineMark'))
for name,source in sources:
 source=source.replace('enum CatRenderer {','enum '+name+' {').replace('CatSettings.shared','RenderSettings.shared')
 source=source.replace('private static func coatMarkPoint','static func coatMarkPoint').replace('private static func projectHead3D','static func projectHead3D')
 if name!='CurrentRenderer':source=source.replace('CatHitZone',name+'CatHitZone')
 (out/(name+'.swift')).write_text(source)
PY
swiftc -module-cache-path "$CHECK_DIR/cache" \
 "$CHECK_DIR/BaselinePatterns.swift" "$ROOT/Sources/KeyMap.swift" "$ROOT/Sources/InputEngine.swift" "$ROOT/Sources/CoatPatterns.swift" "$ROOT/Sources/BeagleAtlas.swift" \
 "$ROOT/Sources/DoraemonRenderer.swift" \
 "$ROOT/Sources/PikachuRenderer.swift" "$ROOT/Sources/GengarArt.swift" "$ROOT/Sources/GengarRenderer.swift" "$ROOT/Sources/MimikyuArt.swift" "$ROOT/Sources/MimikyuRenderer.swift" \
 "$ROOT/Sources/UmbreonArt.swift" "$ROOT/Sources/UmbreonRenderer.swift" \
 "$ROOT/Sources/MiaoArt.swift" "$ROOT/Sources/MiaoRenderer.swift" \
 "$ROOT/Sources/MausholdArt.swift" "$ROOT/Sources/MausholdRenderer.swift" \
 "$CHECK_DIR/CatPhysics.swift" "$CHECK_DIR/LegacyRenderer.swift" "$CHECK_DIR/CurrentRenderer.swift" \
 "$ROOT/tests/skins/main.swift" -o "$CHECK_DIR/check" \
 -framework AppKit -framework CoreGraphics -framework QuartzCore -framework IOKit -framework ApplicationServices -framework Carbon
KUROCAT_ROOT="$ROOT" KUROCAT_UMBREON_POSES="$CHECK_DIR/umbreon-poses.tsv" KUROCAT_MIAO_POSES="$CHECK_DIR/miao-poses.tsv" KUROCAT_MAUSHOLD_POSES="$CHECK_DIR/maushold-poses.tsv" "$CHECK_DIR/check" "${1:-$CHECK_DIR}"

# Trackpad component: same renderer copy, drawn without the app.
swiftc -module-cache-path "$CHECK_DIR/cache" \
 "$ROOT/Sources/KeyMap.swift" "$ROOT/Sources/InputEngine.swift" "$ROOT/Sources/CoatPatterns.swift" "$ROOT/Sources/BeagleAtlas.swift" \
 "$ROOT/Sources/DoraemonRenderer.swift" "$ROOT/Sources/PikachuRenderer.swift" "$ROOT/Sources/GengarArt.swift" "$ROOT/Sources/GengarRenderer.swift" "$ROOT/Sources/MimikyuArt.swift" "$ROOT/Sources/MimikyuRenderer.swift" \
 "$ROOT/Sources/UmbreonArt.swift" "$ROOT/Sources/UmbreonRenderer.swift" \
 "$ROOT/Sources/MiaoArt.swift" "$ROOT/Sources/MiaoRenderer.swift" \
 "$ROOT/Sources/MausholdArt.swift" "$ROOT/Sources/MausholdRenderer.swift" \
 "$CHECK_DIR/CatPhysics.swift" "$CHECK_DIR/CurrentRenderer.swift" \
 "$ROOT/tests/trackpad/main.swift" -o "$CHECK_DIR/trackpad" \
 -framework AppKit -framework CoreGraphics -framework QuartzCore -framework IOKit -framework ApplicationServices -framework Carbon
KUROCAT_ROOT="$ROOT" "$CHECK_DIR/trackpad" "${1:-$CHECK_DIR}/trackpad-frames"
