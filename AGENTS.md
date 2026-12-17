# KuroCat Agent 开发规范（必读）

任何 AI Agent 或开发者在修改本仓库代码、回退提交或发布新版本之前，**必须先完整阅读**：

- [docs/PRODUCT_PROGRESS.md](docs/PRODUCT_PROGRESS.md)

## 强制执行清单

1. **改前必读**：开始任何任务前，先阅读 `docs/PRODUCT_PROGRESS.md` 第一节「不可违背的产品铁律」与第二节「明确待修 Bug 与待办进度」，确认本次改动不会破坏已确认的视觉/交互/性能红线。
2. **严禁误回退**：执行 `git checkout` / `git revert` 或重构渲染器（尤其是 `drawNativeScruffDragCat`、`drawDragLimb`、`drawMark`）时，必须逐条核对红线清单（例如：**拎起前臂必须与坐姿前臂完全一致**、**点击处即对齐后颈**、**听歌拖拽保留耳机**、**喷枪印章缓存不可退化**）。
3. **三端同步**：macOS（`Sources/`）、Windows（`windows/src/`）、Linux（`linux/src/`）的行为、配置项与修复必须同步；涉及坐标参数必须修改 `shared/rig.json` 并运行 `python3 scripts/gen-rig.py`。
4. **改后必测**：
   - `bash scripts/check-rig.sh`
   - `bash scripts/check-skins.sh`
   - `bash scripts/check-eye-closure.sh`
   - `c++ -std=c++17 -O2 -I shared tests/skin-format/parse_test.cpp -o /tmp/parse_test && /tmp/parse_test`
   - `c++ -std=c++17 -O2 -I shared tests/update-verify/update_verify_test.cpp -o /tmp/update_verify_test && /tmp/update_verify_test`（改动自动更新逻辑时）
   - `python3 scripts/gen-music-players.py --check && c++ -std=c++17 -O2 -I shared tests/music-players/music_players_test.cpp -o /tmp/music_players_test && /tmp/music_players_test`（改动 `shared/music-players.json` 或耳机/音乐检测时）
   - `./build.sh`（macOS，需要 `cmake` 编译内置的 `third_party/mediaremote-adapter`）
5. **改后必更新文档**：每次完成 Bug 修复、功能变更或发版后，必须同步更新 `docs/PRODUCT_PROGRESS.md` 中的待办状态与版本履历。
6. **新增皮肤的手臂宽度固定**：以皮肤设定的手臂宽度为准。待机、操作键鼠或数位板、触摸、拎起及过渡过程都保持同一宽度。关节可以弯曲、长度可以变化，禁止因伸手、摆动或动作插值把手臂画细。交付前检查动作中段和极限姿势。
7. **皮肤共用键鼠视线逻辑**：耿鬼与其他皮肤使用同一套视线输入与过渡。只打字时看向最近按下的键，键鼠同用时兼顾键位和光标，停止打字后恢复跟随鼠标。调整眼睛跟随时，复测这三种情况。
8. **定制版彻底屏蔽应用更新**。macOS、Windows、Linux 仅允许用户自行安装定制包。禁止恢复启动或后台查版、手动检查入口、新版本提示、下载、安装及更新器切换副本。仅保留用户从菜单打开的本地更新日志。合并上游、回退或发版后运行 `python3 scripts/check-no-updater.py`，并核对新增的联网和菜单入口。
