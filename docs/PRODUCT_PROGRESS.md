# KuroCat 产品更新进度、Bug 追踪与开发铁律文档

> **所有 AI Agent 与开发者在修改代码、回退提交或发版前，必须先完整阅读本文档！**  
> 每次完成功能改动、Bug 修复或版本发布后，必须同步更新本文档对应条目。

最后更新：2026-12-24（当前最新线上版本：`v1.8.2`）

---

## 一、不可违背的产品铁律（修改 / 回退前必查红线）

> 以下条目均为用户明确确认过的核心体验规范。**任何后续重构或 `revert` 操作都绝不允许破坏或顺手回退以下任何一条！**

1. **【红线 · 视觉】被拎起时的前臂必须和坐着时的前臂保持完全一致的外观与配色**
   - 拖拽拎起状态下的前臂（`drawDragLimb` 非背侧前臂）必须严格复刻坐姿（`drawIdleFrontLeg`）的绘制顺序与材质逻辑：
     1. 肩部从透明平滑渐隐（`0.04 → 0.32`）过渡到 `palette.legs`（或胸毛底色规则一致）；
     2. 完整映射叠加皮肤自定义 `leftArm` / `rightArm` 区域与花纹（如三色柯基 `mori-corgi-sanse` 的黑段/白爪袖）；
     3. 再绘制 `palette.paws` 爪套与爪缝线条。
   - **三端（macOS / Windows / Linux）及网页工坊必须保持一致**，绝不允许出现“坐着白转黑转白、拎起来变成黑转棕”之类的割裂。
   - **回退拖拽姿态时，绝不允许把前臂配色统一修复一起回退丢掉！**
   - **所有新增皮肤的手臂宽度固定**：以各皮肤设定的宽度为准，待机、键鼠、数位板、触摸、拎起、摆动和动作过渡都保持该宽度。关节和伸手长度可变，截面宽度禁止随动作缩窄。新增皮肤交付前检查过渡中段和极限姿势。
   - **谜拟丘打字时伸直按键手臂**：从布底臂根到手腕保持直线，手掌沿同一方向转动，伸出中段也不能弯曲；松键后平滑回收，固定臂宽和布底遮挡继续保留。

2. **【红线 · 交互】拖拽拎起姿态与交互规范**
   - **默认姿态**：保持经典**正面拎起长猫**样式（`v1.5.2` 形态，携带键盘与鼠标/数位板），不要擅自改成 3/4 侧身拱背或出现双下巴、后颈峰遮挡耳朵。
   - **原位跟手拖拽**：按住哪儿就从哪儿原位拖动窗口，**不要**每次拖拽都强制把小猫窗口跳/滑到后颈对齐光标。
   - **听歌保留耳机**：听歌触发 2.5D 耳机与飘动音符时，拖拽期间必须继续绘制 `drawMusicHeadphones`（锚定至 `headCenter` 随摆动自然贴合），不可消失。
   - **皮肤共用键鼠视线逻辑**：耿鬼与其他皮肤只打字时看向最近按下的键，键鼠同用时兼顾键位和光标，停止打字后平滑恢复跟随鼠标。
   - **谜拟丘携带道具不得穿模**：先伸手抓稳键盘上沿再携带，道具握点与手腕使用同一条轨迹。携带时键盘下移并与身体白边留出可见空隙，遮住后方的臂杆和白边，仅爪掌留在前景；键盘与鼠标 / 数位板保持原尺寸，放下沿同一路径返回。下移后的边界必须包含键盘底壳与阴影。**用户明确允许鼠标与键盘交叠**：交叠时鼠标在键盘前方，手掌在所握道具前方，按自然握持位置布置。握鼠标时手臂从布底自然下垂，手腕与手指顺着鼠标长轴衔接，避免横臂配侧转手掌。

3. **【红线 · 性能】喷枪（Airbrush）等笔刷渲染性能不可回退**
   - 喷枪笔画会沿路径密集盖章（`stepDist = max(1.4, radius * 0.34)`），严禁每帧逐点实时计算径向渐变或每帧缓存全未命中：
     - macOS：必须使用按颜色缓存的 64×64 预烘焙 `CGImage` 印章；
     - Linux：必须使用按颜色缓存的 64×64 `cairo_surface_t*` 印章；
     - Windows：使用缓存的 64×64 PARGB 印章 + `InterpolationModeBilinear`（禁止软光栅 `HighQualityBilinear`）。

4. **【红线 · 跨端一致性】四端坐标源与发版顺序**
   - `shared/rig.json` 是头部与身体坐标换算参数的唯一来源；改参数必须先改 `shared/rig.json` → 跑 `python3 scripts/gen-rig.py` → 跑 `bash scripts/check-rig.sh`。
   - 任何核心修复与交互改动必须同步覆盖 **macOS (`Sources/`)、Windows (`windows/src/`)、Linux (`linux/src/`)** 三端；修改版本号必须同步更新 6 处：`Resources/Info.plist`、`Sources/AppDelegate.swift`、`windows/resource.rc`、`windows/app.manifest`、`windows/src/main.cpp`、`linux/src/main.cpp`。
   - 若皮肤格式或上限升级（如 `formatVersion 2`、`minAppVersion`），必须**先发布桌宠新版本，再上线皮肤工坊**。

5. **【红线 · 定制版】三端彻底屏蔽应用更新**
   - macOS、Windows、Linux 仅允许用户自行安装定制包。禁止启动、定时或后台请求上游版本信息，禁止手动检查入口、更新提示、下载、安装或通过更新器切换到其他副本。不得依赖「暂不更新」、已读状态或用户偏好来屏蔽。
   - 本地更新日志仅由用户从菜单打开，首次运行与版本变化均不弹窗。插件市场和皮肤导入功能不受影响。
   - 合并上游、回退或发版时，核对三端启动流程、菜单及新增联网路径，运行 `python3 scripts/check-no-updater.py`。即使 Git 自动合并没有冲突，也要检查。

   **历史上游更新器的安全要求（仅供维护共享校验测试，定制版禁止启用更新器）**
   - 唯一可信来源是 GitHub Release（`chanke17/KuroCat`）：`/repos/chanke17/KuroCat/releases/latest` 为每个资源返回 `"digest": "sha256:<hex>"`。
   - 安装包优先从 `kurocat.cc` 国内镜像下载，失败或校验不通过时自动回退 GitHub；**只有 SHA-256 与 GitHub 公布的 digest 一致时才允许安装**；下载地址由常量 + 校验过的版本号拼出，**绝不使用 JSON 里返回的 URL**。
   - GitHub 不可达时，镜像 `https://kurocat.cc/download/download-manifest.json` 只能「提示有新版」，点击更新只打开下载页，**绝不安装未校验的文件**。
   - macOS 额外校验解压出的 `KuroCat.app` 代码签名（正式签名版需与当前 App 的 designated requirement 一致）；**禁止再用 `osascript … with administrator privileges` 提权替换**，目录不可写时改为打开下载页。
   - 共享实现：`shared/UpdateVerify.hpp`（Windows / Linux），测试：`tests/update-verify/update_verify_test.cpp`。

6. **【红线 · 提交前校验】**
   - macOS 本地/CI 提交前必须通过：`bash scripts/check-rig.sh`、`bash scripts/check-skins.sh`、`bash scripts/check-eye-closure.sh`、`tests/skin-format/parse_test.cpp`、`tests/update-verify/update_verify_test.cpp`、`./build.sh`（需要 `cmake`）；改动耳机/音乐检测时另需 `scripts/gen-music-players.py --check` 与 `tests/music-players/music_players_test.cpp`。
   - 皮肤工坊提交前必须通过：`node scripts/validate-community.mjs`。

---

## 二、明确待修 Bug 与待办进度（Backlog）

| 优先级 | 状态 | 问题描述与明确要求 | 涉及端 | 备注 |
|---|---|---|---|---|
| **P2** | 🟢 已覆盖安装（macOS，视觉待验收） | **缩短幼鼠操作鼠标时的伸手距离**。 | macOS / Windows / Linux | 保留站位、臂宽、鼠标行程及点击动作。 |
| **P2** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠两只大鼠下移，缩短打字伸手距离**。 | macOS / Windows / Linux | 键盘与幼鼠位置不变。 |
| **P2** | 🟢 已覆盖安装（macOS） | **取消一家鼠拎起动画**。拖动时保持日常姿势，窗口原位跟手。 | macOS / Windows / Linux | 保留其他皮肤的拖拽动画设置。 |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **滑动鼠标时两只大鼠一起左移**。一家鼠跳过通用键鼠侧倾，保留整头追踪、小鼠操作和大鼠各自的按键前倾。 | macOS / Windows / Linux | 逐帧对比静止与左右滑鼠，覆盖无按键、A 键和回车键。 |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠两只大鼠打字时手臂过长**。四只手优先就近按键，远键由各自的身体前倾和侧移补偿，限制伸长并保持臂宽。 | macOS / Windows / Linux | [过渡](screenshots/maushold-typing-7.png) · [四键](screenshots/maushold-typing-12.png) · [远键](screenshots/maushold-typing-18.png) · [跨排](screenshots/maushold-typing-19.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠头身画风不一致**。收浅下巴阴影，统一耳缘、爪尖和脚底的明暗，保留整头跟随。 | macOS / Windows / Linux | [待机](screenshots/maushold-style-desk-0.png) · [转头](screenshots/maushold-style-look-left.png) · [低头](screenshots/maushold-style-look-down.png) · [伸手](screenshots/maushold-style-desk-15.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠跟随光标时只有五官移动**。三只鼠各自转动整个头部，颈肩连接点固定，保留原有双手动作。 | macOS / Windows / Linux | [左](screenshots/maushold-head-left.png) · [右](screenshots/maushold-head-right.png) · [上](screenshots/maushold-head-up.png) · [下](screenshots/maushold-head-down.png) · [近处](screenshots/maushold-head-near.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **幼鼠直立伸手操作鼠标**。正脸侧身，站位不随鼠标改变，双臂等宽伸出并随鼠标移动和点击。 | macOS / Windows / Linux | [待机](screenshots/maushold-upright-idle.png) · [中段](screenshots/maushold-upright-mid.png) · [左上](screenshots/maushold-upright-left.png) · [右下](screenshots/maushold-upright-right.png) · [点击](screenshots/maushold-upright-press.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠幼鼠改为正脸、侧身**。站立和趴在鼠标上时均露出双眼，保留两只手的操作和身体朝向。 | macOS / Windows / Linux | [站姿](screenshots/maushold-front-face-idle.png) · [趴姿](screenshots/maushold-front-face-prone.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠幼鼠站着推鼠标，手伸得过长**。改为胸腹趴在鼠标上，后腿向后舒展，双手短距离滑动。 | macOS / Windows / Linux | [过渡](screenshots/maushold-prone-mid.png) · [左上](screenshots/maushold-prone-left.png) · [右下](screenshots/maushold-prone-right.png) · [点击](screenshots/maushold-prone-press.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠幼鼠侧身时五官和手臂仍像正面**。侧脸露出近眼，鼻口转向鼠标，远臂藏在胸后，近臂屈肘向前。 | macOS / Windows / Linux | [待机](screenshots/maushold-profile-idle.png) · [中段](screenshots/maushold-profile-mid.png) · [推鼠标](screenshots/maushold-profile-push.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠幼鼠侧身时整身歪斜**。独立绘制侧身轮廓，双脚站稳，双手向前推。 | macOS / Windows / Linux | [待机](screenshots/maushold-turn-idle.png) · [中段](screenshots/maushold-turn-mid.png) · [左上](screenshots/maushold-turn-left.png) · [右下](screenshots/maushold-turn-right.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠幼鼠侧身双手推鼠标**。幼鼠在鼠标左侧随动，双手分握上沿和侧边。 | macOS / Windows / Linux | [待机](screenshots/maushold-push-idle.png) · [中段](screenshots/maushold-push-mid.png) · [左上](screenshots/maushold-push-left.png) · [右下](screenshots/maushold-push-right.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠三只鼠视线跟随不明显**。按各自眼位追踪，黑眼睛带动高光，鼻口随转头移动。 | macOS / Windows / Linux | [左看](screenshots/maushold-look-left.png) · [右看](screenshots/maushold-look-right.png) · [近处](screenshots/maushold-look-near.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠伸手僵硬、肩部间隙过大**。大鼠按键就近换手，肩根内收，手腕沿弧线落下。 | macOS / Windows / Linux | [中间键](screenshots/maushold-soft-center.png) · [四键](screenshots/maushold-soft-four.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠双臂还原和伸爪**。同一只鼠的双臂共用轮廓、爪尖阴影和指缝。待机左右镜像，活动臂沿曲线等宽伸出。 | macOS / Windows / Linux | [待机](screenshots/maushold-arms-idle.png) · [伸手](screenshots/maushold-arms-keys.png) |
| **P1** | 🟢 已覆盖安装（macOS，视觉待验收） | **一家鼠改为三口之家，消除活动手臂肩部封口线**。去掉右幼鼠，左幼鼠操作鼠标，两只大鼠就近分管键盘，支持同时伸手。下方四鼠记录为历史版本。 | macOS / Windows / Linux | [待机](screenshots/maushold-three-idle.png) · [键鼠同用](screenshots/maushold-three-keys.png) |
| **P2** | 🟢 已覆盖安装（macOS） | **一家鼠卷尾归属与形状**。两只大鼠的卷尾有较宽的尾根和白色圆尾尖，两只幼鼠保留短尾。 | macOS / Windows / Linux | [待机](screenshots/maushold-front-idle.png) |
| **P2** | 🟢 已完成（本地，视觉待验收） | **一家鼠正面并排，四只分工**。左幼鼠操作鼠标，左大鼠、右大鼠、右幼鼠按就近原则分别负责键盘左、中、右区。跨区按键可同时伸爪。 | macOS / Windows / Linux | [待机](screenshots/maushold-front-idle.png) · [键鼠同用](screenshots/maushold-front-keys.png) |
| **P1** | 🟢 已修复（本地，视觉待验收） | **一家鼠轮廓锯齿、幼鼠前臂缺口与灰块**。按参考图重描四只鼠，补齐遮挡处，修正右幼鼠够不到左侧键位的问题。 | macOS / Windows / Linux | [待机实图](screenshots/maushold-curves-idle.png) · [伸手实图](screenshots/maushold-curves-reach.png) |
| **P2** | 🟢 已完成（本地） | **增强迪莫视线跟随**。固定虹膜底色，增大瞳孔和高光位移，低头看键位更明显。 | macOS / Windows / Linux | 沿用共用键鼠视线输入与过渡。 |
| **P2** | 🟢 已完成（本地） | **角色更名为迪莫**。三端菜单和设置使用新名称，原有皮肤选择继续生效。 | macOS / Windows / Linux | 保留 `builtin:miao`。 |
| **P1** | 🟢 已修复（本地） | **迪莫腕部横线、尾巴下方后腿白缝**。腕部沿臂长方向补齐颜色，左后腿轮廓与高光固定在身体上。 | macOS / Windows / Linux | [待机、打字、键鼠同用和拎起](skins/miao.png) |
| **P1** | 🟢 已修复（本地） | **迪莫眨眼时眼底闪白**。移除静态脸部残留的睁眼轮廓，眼框、高光和虹膜由活动眼睛统一绘制。 | macOS / Windows / Linux | [眨眼过程](screenshots/miao-blink.png) |
| **P1** | 🟢 已修复（本地） | **迪莫转头时下巴和胸毛分离、脸侧悬空残线**。按参考图还原下颌弧线与胸毛上缘，转头时下巴与两侧短线随头移动。 | macOS / Windows / Linux | [左转、正面、右转](screenshots/miao-neck-turn.png) |
| **P1** | 🟢 已修复（本地） | **迪莫折耳时耳根和头顶分离**。让耳根在头顶轮廓后方转动，去掉白缝与悬空线条。 | macOS / Windows / Linux | [关闭贴纸描边检查耳根](screenshots/miao-ear-fold.png) |
| **P1** | 🟢 已修复（本地） | **迪莫伸展前肢时腹部出现透明缺口**。补齐前肢后方的躯干并清除原前臂残线，保留后爪位置和前肢宽度。 | macOS / Windows / Linux | [待机、打字、键鼠同用与拎起](skins/miao.png) |
| **P2** | 🟢 已完成（本地，视觉待验收） | **新增内置自绘角色「迪莫」**：按用户提供的坐姿参考图，以内置自绘角色方式新增蓝色小猫「迪莫」（洛克王国，三语名 迪莫 / Dimo / Димо）。黄色耳尖与额头 V 字纹、白色锯齿脸罩与胸毛、棕色大眼、张嘴尖牙与星形尾巴；待机四爪外露，敲键盘/握鼠标时前臂保持原宽伸长、后爪留在原地，支持转头、眨眼/隐私闭眼、睡眠、折耳、拎起携带键鼠、贴纸白边与自定义描边色、共用键鼠视线。 | macOS / Windows / Linux | 美术单源 `shared/miao-art.json`（68 条路径，由 `scripts/build-miao-art.py` 描摹、`scripts/gen-miao.py` 生成三端），参数在 `shared/rig.json` 的 `miao` 段；[动作表](screenshots/miao-self-drawn-poses.png) · [参考对比](screenshots/miao-reference-vs-native.png) · [四格实图](skins/miao.png) |
| **P1** | 🟢 已修复（本地，视觉待验收） | **一家鼠鼠标位置与八眼异常**。鼠标由四鼠右侧（x=328）改回画布左侧默认位（x=78），并改为左小鼠握鼠标、右小鼠敲键盘；左幼鼠臂根/爪美术移到身体左缘，握鼠标与打字时手臂都从身体自然伸出、不再穿模。八眼 `eyeX/eyeY` 数组顺序与眼路径错位（前 6 只偏 45–104 美术单位）已修正，高光不再被裁掉、眨眼不再把眼睛推离原位。 | macOS / Windows / Linux | [眼睛修复对比](screenshots/maushold-eyes-fix-comparison.png) · [键鼠场景](screenshots/maushold-mouse-eye-fix.png) · [十一动作图](screenshots/maushold-self-drawn-poses.png) |
| **P1** | 🔴 旧方案已撤回 → 🟢 已重做（本地，视觉待验收） | **一家鼠四鼠改为参考图逐只描摹的独立精灵**。此前「切割连体图」与「参数化圆形重绘」两版均被用户否定；现按官方参考图真实轮廓、色块、眼睛高光、阴影和遮挡关系逐只描摹成四套独立路径，按参考图原位叠放，静止时不露外伸手臂，描边减薄。视觉还原度大幅提升，仍需用户确认。 | macOS / Windows / Linux | [还原对比](screenshots/maushold-redrawn-vs-reference.png) · [十一动作图](screenshots/maushold-redrawn-poses.png) |
| **P2** | 🟢 已完成（本地，视觉待验收） | **新增内置自绘角色「一家鼠 · 四口之家」**：按官方 Family of Four 立绘，把两只大鼠和两只小鼠作为一个整体桌宠描摹为内置自绘角色（中 / 英 / 俄：一家鼠 / Maushold / Маушхолд）。八只眼共用眨眼与键鼠视线；四只鼠牵手成队并整体轻微摆动，左小鼠伸爪敲键盘、右小鼠伸爪握鼠标（该皮肤鼠标实际绘制在四鼠右侧，四鼠整体略左移留位、脚底与迪莫对齐不裁切）；两只大鼠不做操作臂；整体支持转头、睡眠、拎起携带键鼠、贴纸白边与自定义描边色。三端菜单、设置、命中、握点、绘制与脏检查已接入。 | macOS / Windows / Linux | 美术源 `assets/references/maushold-family-of-four-official.png` 与平涂 `maushold-sitting-front.png`；单源 `shared/maushold-art.json`（42 条路径）、`scripts/build-maushold-art.py` / `scripts/gen-maushold.py`、`shared/rig.json` 的 `maushold` 段；[十一动作图](screenshots/maushold-self-drawn-poses.png) · [参考对比](screenshots/maushold-reference-vs-native.png) |
| **P1** | 🟢 已修复（2026-12-17） | **合并上游后重新出现更新提醒**。移除应用更新器，保留菜单内的本地日志。 | macOS / Windows / Linux | 见第一节第 5 条及 `scripts/check-no-updater.py`。 |
| **P1** | 🟢 已合并（2026-12-14，本机已覆盖安装） | **从原版工程（`upstream/chanke17`）拉取 v1.8.0 → v1.8.2 最新代码并解决冲突**：合入插件市场（`.kuroplugin` v1）、统一资产拖放路由、Windows/Linux 圆角键盘与三端可选描边色、SHA-256SUMS 更新回退通道、Linux udev 权限规则与 X11/AT-SPI 加固等 33 个上游提交；逐处解决 11 个冲突，**严格保留本地自定义皮肤与红线**：耿鬼 / 谜拟丘 / 哆啦 A 梦 / 皮卡丘 / 月亮伊布造型、谜拟丘直臂打字与握鼠标、原位跟手拖拽的 scruff 跟手逻辑（Windows `main.cpp` 保留本地拖拽块，不回退到上游 helper）、哆啦 A 梦 `faceYawSqueeze` 与共享 `rig.json` 参数、`whiteOutline`。上游更新器在自动合并中丢失的状态属性（`availableUpdate*` / `isUpdating` / `suppressAutoUpdatePrompt`）、`CryptoKit/Security` 导入、`newestDownloadedCopy` / `switchToDownloadedCopy` / `testHourlyToast` 已补齐，并移除重复的 `isVersion`。 | macOS / Windows / Linux | 全部必测通过：check-rig / check-skins / check-eye-closure / parse_test / update_verify_test / music-players / `./build.sh`（Universal 双架构 + 签名）。 |
| **P2** | 🟢 已修复并覆盖安装 | **哆啦 A 梦转头显得扁、脸部中间平**：按官方设定图与多视角侧脸参考，头壳轮廓为正圆不压窄，白脸应随转头收拢、露出蓝色头壳。新增共享 `faceYawSqueeze: 0.4`（极限保留约 60% 宽度）。2026-12-09 修正深度计算顺序：深度改用**未收窄**的球面坐标（中央保持最深），收窄只作用于横向位置，`faceDepth` 调为 30，使中央与边缘的位移差不再被收窄抹平、五官视差明显增强。**不使用阴影 / 明暗渐变**；2026-12-09 进一步去除白脸原有的淡蓝边缘渐变（径向渐变外缘改为纯白），脸部为均匀纯白。正面帧造型不变。蓝壳（位图）随转头做轻微横向收窄（极限 12%，`yaw=0` 时为 1），增加球体转动感。 | macOS / Windows（Linux 尚无该角色） | 参数单源 `shared/rig.json` 并生成三端；转头预览 `docs/screenshots/doraemon-turn-squeeze.png`；深度修复对比 `docs/screenshots/doraemon-turn-bulge-fix.png`；蓝壳收窄对比 `docs/screenshots/doraemon-shell-narrow.png`；纯白对比 `docs/screenshots/doraemon-face-pure-white.png`；参考图见 `docs/screenshots/doraemon-ref-*.png`。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘眼神跟随不够明显**：设定上只有布身真眼是真眼睛，因此仅放大这组眼睛跟随共用键鼠视线的位移；脸部涂鸦眼、腮红、嘴和轮廓只随头部转动，头深保持原值。未改共用输入、弹簧和转头逻辑。 | macOS / Windows / Linux | `shared/rig.json` 提高 `bellyGazeX/Y`，新增 `bellyGazeDownY` 加大向下（尤其打字看键盘）位移，并生成三端；前后对照见 `docs/screenshots/mimikyu-gaze-comparison.png`。 |
| **P2** | 🟢 已清理（本地） | **清理未发布手绘皮肤**：移除一款停用造型的三端菜单、绘制与命中逻辑、专用参数、素材、参考描摹、生成器、测试和旧说明。 | macOS / Windows / Linux | 内置列表不保留空位，兼容旧版谜拟丘选择；当前偏好无停用造型残留。 |
| **P2** | 🟢 已修复（本地） | **谜拟丘拎起时握鼠标的手不自然**：握点下移并略向内收，前臂末端与手指沿鼠标长轴连续衔接；鼠标自然叠在键盘前方。 | macOS / Windows / Linux | 2502 组携带握姿验证指尖位于鼠标内、手腕方向连续；中段及完全拎起对比见 `docs/screenshots/mimikyu-mouse-grip-comparison.png`。 |
| **P2** | ✅ 已确认（用户要求） | **谜拟丘鼠标允许与键盘交叠**：鼠标可叠在键盘前面，手掌继续贴合鼠标；身体与键盘保持已确认的间隙。 | macOS / Windows / Linux | 当前三端绘制顺序已支持「键盘 → 鼠标 → 手掌」；本次记录规则，无运行时代码变更。 |
| **P1** | 🟢 已修复（本地，补充键盘下移） | **谜拟丘拎起时手臂与键盘穿模**：修正握点和遮挡后，按反馈进一步下移键盘并稳定横放，提前在中段与身体白边拉开距离，手臂随握点延长。 | macOS / Windows / Linux | 3618 组连续状态中段起最小间隙约 4.4，包含底壳及阴影边界；动画见 `docs/screenshots/mimikyu-lowered-keyboard-pickup.gif`，对比见 `docs/screenshots/mimikyu-lowered-keyboard-comparison.png`。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘白色外轮廓**：沿头、双耳、布身、木尾巴及伸出的黑手加一圈白边；保留黑色线稿、内部配色及直臂动作。 | macOS / Windows / Linux | 共享参数 `mimikyu.outlineWidth=2`；白边遵循布料与键盘遮挡。预览见 `docs/screenshots/mimikyu-white-outline-preview.png`。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘肚子双眼统一大小**：以画面右侧小眼睛为模板，将左眼调整为相同形状与尺寸，保留各自中心及闭眼线。 | macOS / Windows / Linux | 共享 `bellyEyes` 路径同步三端；对比见 `docs/screenshots/mimikyu-belly-eyes-comparison.png`。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘腮红、涂鸦眼与头身明暗**：按站立参考图重画不规则赭橙色腮红和密集深墨线圈；布料只用棕褐与奶油两色——脸部是内缩的奶油盆形（左下留棕褐窄边、右脸颊保持棕褐），身体是奶油圆顶腹部，领口留棕褐带，边界为硬边、不做模糊。 | macOS / Windows / Linux | 保留原外形、眼位、直臂与右移参数；对比见 `docs/screenshots/mimikyu-face-shading-comparison.png` 与 `docs/screenshots/mimikyu-cloth-shading-comparison.png`，脸部细节见 `docs/screenshots/mimikyu-face-details.png`。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘位置右移**：坐姿相对键盘向右微调 8 个画布单位，按键继续对准原键位，拎起平滑接入后颈锚点。 | macOS / Windows / Linux | 参数为 `shared/rig.json` 的 `mimikyu.seatOffsetX`；对比见 `docs/screenshots/mimikyu-position-comparison.png`。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘直臂打字**：按键手从布底沿直线伸向键位，手掌与手臂同向，松键后随伸手弹簧平滑恢复弯曲。 | macOS / Windows / Linux | 3780 组逐键伸出检查、270 组跨端姿势与实际输入循环通过；对比见 `docs/screenshots/mimikyu-straight-typing-comparison.png`。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘眼睛剪影对齐**：按站立参考图手工描摹脸部涂鸦眼与布身小眼睛，沿用头身的固定等比对齐，调整眼形、眼位、间距和倾斜角度；同步闭眼位置。 | macOS / Windows / Linux | 螺旋笔画保留；对比见 `docs/screenshots/mimikyu-eyes-comparison.png`，原生前后预览见 `docs/screenshots/mimikyu-eyes-preview.png`。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘去除褶皱线**：移除衣服和双耳内部的褶皱描线。 | macOS / Windows / Linux | 删除共享 `folds` / `earCrease` 路径与对应绘制层；参考剪影继续沿用。 |
| **P2** | 🟢 已完成（本地） | **谜拟丘参考剪影优化**：按站立参考图手工描摹头部、双耳、布身和木尾巴，再统一等比对齐现有皮肤并修正外形。保留参考歪头和不规则下摆；布下黑手及原有画法继续使用。 | macOS / Windows / Linux | 轮廓数据见 `assets/references/mimikyu-reference-contours.json`；叠加对比见 `docs/screenshots/mimikyu-silhouette-comparison.png`。 |
| **P2** | 🟢 已完成（本地皮肤） | **谜拟丘**：按两张参考图独立绘制不对称黑尖耳、歪头布偶、螺旋涂鸦眼、橙色腮红、折线嘴、破布下摆与木尾巴。打字及操作鼠标/数位板时，从布料底部伸出固定宽度的细长黑手；待机回收到布下。支持抚摸、睡眠与携带道具拎起，共用键鼠视线。 | macOS / Windows / Linux | `shared/mimikyu-art.json` 单源绘制，`shared/rig.json` 统一参数；预览见 `docs/screenshots/mimikyu-actions.png`，动作见 `docs/screenshots/mimikyu-typing.gif`。 |
| **P2** | 本机已覆盖安装，待验收 | **月亮伊布眼球还原**。补齐虹膜底色，移除侧视重影，重画单枚竖瞳。高光随视线小幅移动，眨眼时由眼睑遮挡。 | macOS / Windows / Linux | [眼睛局部对比](screenshots/umbreon-eye-detail.png) |
| **P2** | 本机已覆盖安装，待验收 | **月亮伊布比例和坐姿位置**。整体放大至原始尺寸的 111%，保留上一轮下移后的落点。 | macOS / Windows / Linux | [前后对比](screenshots/umbreon-enlarge.png) |
| **P1** | 🟢 本机已覆盖安装，视觉待验收 | **月亮伊布的头颈、前肢金环和伸展动作**。补全随头转动的下颌与颈后遮挡。肩角随前肢转向，外轮廓从胸侧平滑接到前臂，内侧亮环保持原形，外侧环随后腿保持坐姿。伸手时保留臂宽、环形和腕部接缝，移除腹下悬空白块。 | macOS / Windows / Linux | [握鼠标外轮廓对比](screenshots/umbreon-mouse-shoulder.png) · [键鼠与伸展中段](screenshots/umbreon-outline-and-arms.png) · [转头和其他姿势](screenshots/umbreon-self-drawn-poses.png) · [待机参考对比](screenshots/umbreon-reference-vs-native.png) |
| **P0** | ✅ **已发布（v1.6.0）** | **被拎起的手臂与坐下的手臂状态/颜色不一致（回归）**：已在 macOS / Windows / Linux 三端 `drawDragLimb` 恢复与坐姿 `drawIdleFrontLeg` 完全一致的肩部透明渐隐（`0.04→0.32`）+ `legs` + `leftArm`/`rightArm` 自定义花纹 + `paws` 爪套（`0.74→0.85`）；本分支合并该配色修复，三端继续在拎起时将后颈对齐到光标。 | macOS / Windows / Linux | 已通过测试并渲染三色柯基坐姿 vs 拎起对比图验证 |
| **P1** | 🟢 已完成，待发布 | **哆啦 A 梦、皮卡丘、耿鬼的头部跟随视线转动**。共用现有键鼠视线，保留头壳宽高。分层移动五官，并按投影后的耳根位置移动皮卡丘的耳朵。拎起时平滑减小转头幅度。 | macOS / Windows；耿鬼同步 Linux | 转头参数由 `shared/rig.json` 生成，头部命中区域跟随轮廓。 |
| **P1** | 🟢 已修复，待发布 | **哆啦 A 梦的头壳与项圈接缝明显**。微调头壳高度，让下巴盖过项圈上沿，同时限制压入深度。白脸填色贴近原描边，减少接缝的细蓝线。 | macOS / Windows | 核对坐姿、转头和拎起时的接缝与铃铛遮挡。 |
| **P1** | 🟢 已修复，待发布 | **哆啦 A 梦的白下巴与领圈衔接**。白脸下缘中央贴到红领圈，两颊向下收窄，正面领圈两端上方保留蓝边。 | macOS / Windows | 已检查正脸和八个转头方向，并验证 45 组抬头和拎起姿势的领圈衔接。 |
| **P1** | 🟢 已修复，待发布 | **哆啦 A 梦的红项圈遮挡层级**。恢复在头部后方绘制红带，由头部轮廓自然遮住重叠部分。铃铛继续独立绘制并按键盘轮廓裁切。 | macOS / Windows | 核对平视、低头及拎起时的项圈和铃铛遮挡。 |
| **P1** | 🟢 已修复，待发布 | **哆啦 A 梦低头时五官缺少俯转感**。增大向下转动的弧面角度，增加可见的蓝色额头，缩短眼睛到嘴的投影距离，并减小头壳整体下移。 | macOS / Windows | 核对正低头、斜低头和项圈衔接。 |
| **P1** | 🟢 已修复，待发布 | **快速移动鼠标时哆啦 A 梦的瞳孔放大**。跟随鼠标时使用常态瞳孔尺寸，手动开启「始终保持狩猎姿态」可显示狩猎圆眼。 | macOS / Windows | 检查同一视线下普通状态和快速移动状态的眼部渲染。 |
| **P1** | 🟢 已实现（本地） | **更新耿鬼正面造型与光影**：外张尖耳、额顶尖刺、下垂三指手爪、红色斜眼与露齿笑。耳缘和左侧有浅紫高光，右侧、腹底及脚底有深紫阴影。坐姿只露脚掌，手臂在各姿势保持固定宽度。与其他皮肤共用键鼠视线逻辑，闭眼时嘴巴也闭合，并可携带道具拎起。 | macOS / Windows / Linux | `shared/gengar-art.json` 单源生成 Swift / C++ 轮廓、光影路径与调色板，`shared/rig.json` 统一姿势、瞳孔活动范围、握点与手臂宽度。 |
| **P1** | 🟢 已修复（本地） | **哆啦 A 梦拎起时手臂描边缺失及肩根斜接缝**：坐姿肩部蒙版误裁掉下垂手臂的内侧轮廓。补回完整描边后，黑色与蓝色笔画共用斜切端点又产生抗锯齿暗边；现让蓝色填充在肩根略微重叠，覆盖接缝。 | macOS / Windows | Linux 尚无该角色；坐姿、手臂路径与道具握点保持原样。 |
| **P1** | 🟢 已修复（本地） | **画面左侧手臂与携带键盘相交时露出断口**：前景手臂止于肩点，而连接肩点的躯干被键盘裁掉，导致键帽或键盘边缘露进臂根。拎起时延伸袖根至项圈下方，项圈红带单独前景绘制。 | macOS / Windows | 袖根重叠参数来自 `shared/rig.json`；键盘原尺寸与握点、铃铛遮挡、坐姿保持原样。 |
| **P1** | 🟢 已修复（本地） | **皮卡丘拎起时尾巴明显缩小**：取消原有缩至 74% 的效果，拎起尾巴保持 100% 尺寸，继续随拎起与惯性摆动。 | macOS / Windows | 比例统一由 `shared/rig.json` 的 `pikachu.tailLiftScale` 控制；Linux 尚无该角色。 |
| **P1** | 🟢 已修复（本地） | **哆啦 A 梦拎起时鼠标被脚挡住**：携带的鼠标或数位板改为在身体和脚之后、手臂和手掌之前绘制，保持鼠标可见且仍由手握住。 | macOS / Windows | 仅调整哆啦 A 梦拎起时的绘制顺序；道具尺寸和握点、坐姿及皮卡丘保持原样。 |
| **P2** | 🟢 已上线（GitHub Pages 与北京源站同步部署） | **官网首页顶部「Stop Asian Hate · 记住梁杰财（Jackie Liang）」飞机拖横幅公告与行动指南弹窗**：在 `scripts/homepage/` 模板、双语配置与 `homepage/site.css` / `site.js` 中新增顶部 38px（移动端 36px）矢量飞机牵引横幅循环条（支持悬停暂停高亮、`prefers-reduced-motion` 居中静止展示、当前会话收起且不遮挡导航栏与 Live Web Pet），点击后弹出庄重易读的事迹与「你可以做的事」可执行行动清单弹窗（标题栏内置「中文 / EN」即时切换，置顶 `asianlivesmatter.news` 实时追踪站、Change.org 联署、纽约州司法行为委员会投诉、官方 GoFundMe 筹款及防骗提醒，中英文 `/en/` 同步生成并已通过无头浏览器多端零报错验收）。 | 官网（中/英） | 已合并至 `main` 并原子部署至 `kurocat.cc` 北京源站 |
| **P1** | 🟢 已发布（v1.8.0，待三端实机复测） | **桌面端插件市场适配（`.kuroplugin` v1 协议 + 三端运行时 + 极简入口）**：对齐 `KuroCat-Workshop` 插件市场 `.kuroplugin` v1 规范，在零新增外部重型依赖（不引入 WebView2 / webkit2gtk，保持 Debian 10 GCC 8、MinGW/MSVC 与 macOS Universal CI 一次编译通过）前提下三端同步落地：① 跨端解析、白名单权限治理与插件库：`shared/PluginSpec.hpp` + `shared/PluginLibrary.hpp`（Windows/Linux）与 `Sources/PluginSpec.swift` + `Sources/PluginManager.swift`（macOS），统一校验 `format="kuroplugin"`、`formatVersion=1`、权限白名单、静态安全检查（含远程 ES Module `import` 拦截与区分大小写的 JS API 匹配，不误杀正文 `Fetch`）、256 KB 入口上限与配置归一化，以 locale 无关格式持久化于 `<appDataDir>/plugins/` + `plugins-state.json`（并记录真实源文件名以可靠卸载手动拷入文件）；② 三端受控视觉姿态协议：`Sources/CatRenderer.swift`、`windows/src/CatRenderer.hpp`、`linux/src/CatRenderer.hpp` 与三端 `CatPhysics` 增量补齐统一 2 前臂双爪捂眼 / 害羞偷瞄（绝不出现 4 只手）、悬停半透淡出 `pluginOpacity`（独立 `hitTestPluginHoverZone` 严格区分猫身与键鼠区）与情绪反馈 `pluginMood`（未装插件时 100% 保持原版像素无变化）；③ macOS 完整沙箱 `WKWebView` 宿主机（`Sources/PluginHost.swift`）：系统自带 `WebKit`、非持久存储、严格 CSP、导航拦截与完整 `KuroPlugin` SDK v1.1 双向协议（含对齐的 `skinSwap` 字段、flipped 坐标系角落定位与 `pageZoom` 自适应、同名插件升级热重载、番茄钟正序圈次、模态弹窗让位、Toast 穿透与 `applicationWillTerminate` 销毁、60 FPS 动画驱动）+ 桌面专属 `appFocus` 事件，原生运行全部 7 款官方插件及第三方合规 HTML 插件；④ Windows / Linux 轻量原生插件运行时（`shared/PluginRuntime.hpp` + `windows/src/PluginOverlay.hpp` + `linux/src/PluginOverlay.hpp`）：原生加速全部 7 款官方插件，基于 `overlayVisualSignature()` 消除静态徽章空闲重绘、安全 UTF-8 截断、停用重置 `lastAppName_`、X11 `actualFormat == 32` 校验及 Linux 穿透模式保留番茄钟点击区；⑤ 三端三语（中/英/俄）极简「插件」右键/托盘子菜单、可滚动 flipped 插件管理列表、文件选择与拖拽导入 `.kuroplugin`、打开插件目录与跳转 `https://workshop.kurocat.cc/#plugins`；⑥ 新增 `tests/plugin-format/plugin_test.cpp`（含 `ru_RU.UTF-8` 逗号小数 locale 回归、ES `import`/大写 `Fetch`、空闲签名稳定性、UTF-8 截断与自定义文件名卸载回归）并接入 CI。 | macOS / Windows / Linux | PR [#139](https://github.com/chanke17/KuroCat/pull/139)；零插件时零 `WKWebView`/零叠加开销 |
| **P1** | 🟢 已发布（v1.8.0，待三端实机复测） | **新版视觉升级 — Windows/Linux 键盘圆角与三端可选描边色**：① 将 Windows（`windows/src/CatRenderer.hpp`）与 Linux（`linux/src/CatRenderer.hpp`）`drawKeyboard` 此前使用的直角四边形路径（`addQuadPoly` / `drawQuadPath`）升级为与 macOS `roundedQuadPath` 半径比例一致的抗锯齿圆角四边形（`addRoundedQuadPath` / `drawRoundedQuadPath`：阴影 `6.0`、底座 `5.5`、面板与跑马灯裁剪 `5.0`、键帽裙边 `1.6`、键帽顶面 `1.2`），兼顾全部内置配色、`.kurokb` 自定义皮肤、倾斜/水平摆放与缩放；② 三端保留原有 `whiteOutline` 布尔开关（100% 向后兼容）并新增 `outlineColor` 配置键（严格校验 `#RRGGBB`，缺省或异常回退 `#FFFFFF`，共享头文件 `shared/OutlineColor.hpp` 与 Swift `OutlineColor`），全链路覆盖坐姿/打字/尾巴/耳朵/四肢/手柄/拎起拖拽/小豆泥外描边并保持经典黑猫坐姿内部腿缝白线独立；③ 三端「外观」设置行内极简集成 5 枚高频对比色点（`#FFFFFF`、`#1F2328`、`#6B4F3B`、`#9CA3AF`、`#E6A23C`）与原生自定义颜色选择器（macOS `NSColorWell`、Windows 按需加载 `comdlg32.dll` `ChooseColorW`、Linux `GtkColorButton`），支持中/英/俄三语文案并补齐 `tests/outline-color/outline_color_test.cpp` 与 `tests/skins/main.swift` 渲染像素回归。 | macOS / Windows / Linux | PR [#138](https://github.com/chanke17/KuroCat/pull/138)；待三端实机复测 |
| **P1** | 🟢 已发布（v1.8.0，待三端实机复测） | **自定义黑猫皮肤抬头和打字时脖子、手臂等连接处出现白色空白色块（#125）**：根因由四处叠加导致：① `drawLimb` 叠加 `partTextures` 时将逆时针 `limbPath` 与顺时针 `pawRect` 合并为单条路径裁剪（macOS 非零环绕抵消、Windows GDI+ `FillModeAlternate` 奇偶抵消），在手腕/爪尖交界处挖出白色半月洞（macOS 改为嵌套 `.destinationIn` 透明层、Windows 改为 `Region::Union`，与 Linux Cairo 一致）；② macOS `drawSmoothPawOverlay` 缺少 `.drawsBeforeStartLocation`，导致任意 `paws != legs` 皮肤打字时透明层内白色蒙版在肩帽 `t < 0` 处未被擦除、直接漏出纯白半圆；③ 三端非重点色 `drawLimb` 对肩帽 `t < 0` 实心填充 `legs` 或 `belly`（`marks`/`regions` 夹取 `t ∈ [0,1]`、`partTextures` 坐姿起笔于 `x=0`、素胚白 `belly=#FFFFFF` 残留均会露出白肩块），统一改为与坐姿/拎起一致的透明肩部渐显（`0.0 → 0.16`/`0.22`）；④ `drawUnifiedSilhouette` 中自定义皮肤 `jawBodyPath`/`jawHeadPath` 互补裁剪产生抗锯齿白缝，且中性姿态下绘制的 `body` 贴图/矢量花纹停在中性下颌线、抬头（`pitch < 0`）上移 12–16 单位后露出底色 `palette.body`，现三端统一对自定义皮肤 `jawBodyPath` 上移 `1.5` 单位消除接缝，并在 `shared/PartTextureWarp.hpp` 与 `Sources/CatPhysics.swift` 为 `body` 贴图/烘焙画布增加沿中性下颌线的逐列向上 `DST_OVER` 外延（以及全头涂色 `head` 贴图外缘径向外延，稀疏贴花自动跳过）。已补齐 `tests/skins/main.swift` 与 `tests/skin-format/parse_test.cpp` 回归断言。 | macOS / Windows / Linux | Issue [#125](https://github.com/chanke17/KuroCat/issues/125) / PR [#136](https://github.com/chanke17/KuroCat/pull/136)；网页端 `KuroCat-Workshop/renderer.js` 存在同类 `drawLimb` 裁剪环绕与肩帽/下颌接缝隐患，待工坊侧同步 |
| **P1** | 🟢 已发布（v1.8.0，待多屏实机复测） | **Windows 跨屏拖动时猫窗停止跟手（PR #123 审查加固）**：将 `WM_CANCELMODE` 与 `WM_CAPTURECHANGED` 拆分，仅在 `WM_CAPTURECHANGED` 收到 `lParam == nullptr`、窗口可见/未失活、前台窗口未切换且按 `SM_SWAPBUTTON` 映射后的物理拖动键仍按下时，通过延迟消息 `WM_RECOVER_DRAG_CAPTURE` 在窗口过程外重新 `SetCapture`（带 0.5 秒 4 次防循环上限与 `GetCapture() == hwnd` 校验并同步光标坐标）；`WM_CANCELMODE`、`WM_ACTIVATE(WA_INACTIVE)`、`WM_KILLFOCUS`、`WM_SHOWWINDOW(FALSE)`、锁屏及另一窗口接管捕获时一律立即结束拖拽/旋转/缩放并保存位置，并在 `tickAndRender` 增加失捕兜底、在 `WM_DPICHANGED` 透传目标 DPI 与重入保护。 | Windows | PR [#123](https://github.com/chanke17/KuroCat/pull/123) / [#135](https://github.com/chanke17/KuroCat/pull/135) |
| **P1** | 🟢 已发布（v1.8.0，待 Wayland 实机复测） | **Linux/Wayland evdev 权限规则与状态提示缺陷（#124）**：新增唯一来源 udev 最小授权规则 `linux/99-kurocat-input-uaccess.rules`（仅 `TAG+="uaccess"`，不写 `MODE="0666"`、不 `chown`、不引入 setuid）；`linux/build_deb.sh` 将其打入 `/usr/lib/udev/rules.d/`（`0644`），`DEBIAN/control` 追加 `udev \| systemd` 依赖并新增 `0755` `DEBIAN/postinst` / `DEBIAN/postrm` 安全重载 udev；`linux/install.sh` 默认保持零密码并在末尾打印三语说明，新增 opt-in `--with-input-access`（仅在 root 或 `sudo -n true` 可用时写入 `/etc/udev/rules.d/` 并重载，失败不阻塞安装）；`linux/uninstall.sh` 安全清理 `/etc/udev/rules.d/` 规则且不触碰包管理器目录；`InputEngine.hpp` 修复 `runEvdevLoop()` 对 `open()` 失败静默忽略的问题（记录失败计数与 `errno`、可唤醒等待、`reopenEvdev()` 免重启重连），修正 `statusText()` 在 Wayland 缺 evdev 权限时不再误报「全局原始监听中」；`CatPhysics.hpp` 与 `main.cpp` 新增 `~/.config/kurocat/permissions.ini` 去重持久化与无提权按钮的一次性提示/重试检测入口，并同步更新 `.github/workflows/build.yml`、三语 README 与安装说明。 | Linux | Issue [#124](https://github.com/chanke17/KuroCat/issues/124) / PR [#134](https://github.com/chanke17/KuroCat/pull/134)；Debian 10 amd64/arm64 CI 编译打包已通过，Wayland 实机 ACL 生效待目标环境验证 |
| **P1** | 🟢 已发布（v1.8.0，待 Chrome 关标签实机复测） | **macOS 停止播放后猫一直戴着耳机，系统 Now Playing 已清空（#130）**：根因有两层：① v1.7.3 在 `NowPlayingMonitor` 中用 `FileHandle.read(upToCount: 65536)` 替代 `availableData`，该函数会循环阻塞直到读满 64 KB 或 EOF，导致短停播 JSON 帧被卡住无法及时消费；② `stream` 子进程存活但漏掉停播通知或管道 EOF/读错误未退出时，缓存的 `playing` 不会清零。现改为在 `readabilityHandler` 内以非阻塞单次 POSIX `Darwin.read` 消费流数据（不抛 ObjC 异常且不阻塞短行）；播放态下每 4 秒发起单实例、带有限超时的 `get --no-artwork --allow-missing-title` 权威快照收敛陈旧状态（正确区分 `get` 直接对象/`null` 与 `stream` 的 `payload` 包装）；补齐管道 EOF/读错误即时清零、异常子进程清理、退避重启与全链路 `generation` 代际隔离，并在 PR #140 以 `terminationHandler` + 信号量替代快照读取线程中的 `Process.waitUntilExit()` 消除 macOS Foundation 在后台 GCD 线程的偶发卡滞；新增 `scripts/check-now-playing.sh`（`tests/now-playing/main.swift`）接入 CI。 | macOS | Issue [#130](https://github.com/chanke17/KuroCat/issues/130) / PR [#132](https://github.com/chanke17/KuroCat/pull/132) / PR [#140](https://github.com/chanke17/KuroCat/pull/140)；不新增设置项，保留白名单兜底与 1.8 秒防抖 |
| **P1** | 🟢 已合并至 main 并同步至 v1.8.0（随发版同步北京源站，GSC 抓取待观察） | **官网升级：接入插件市场、自建国内下载页替代 WorkBuddy 与主仓 README 同步**：在已合入的北京源站基线与移动端响应式修复之上，完成 v2 官网升级并同步至 `v1.8.0`：① 中英文首页（`/`、`/en/`）顶部导航、皮肤墙行动区、新增 6 卡片模块化「插件市场」展示区（`#plugins`，阐明本体轻盈 + 番茄钟/密码捂眼/悬停半透/连击特效/大小写指示按需安装 + 网页端拖拽实时试玩）、FAQ 与页脚全面接入 `https://workshop.kurocat.cc/#plugins`；② 彻底清除 `homepage/` 与三语 README 中全部旧 WorkBuddy 链接，新建暖米色风格自建国内高速下载中心（`/download/`、`/en/download/` 与 `homepage/download/download-manifest.json`），支持操作系统与 ARM64 自动识别高亮、北京源站直连（`/downloads/v1.8.0/<file>`）+ GitHub Releases 备用源、SHA-256 一键复制校验与各平台安装说明；③ 更新 Nginx 配置模板（`root /srv/kurocat-site;` 隔离映射 `/downloads/` 与 `/srv/kurocat-site/current`、防目录遍历、`Content-Disposition: attachment` 与 `download-manifest.json` 短缓存），新增 SHA-256 严格校验的一键同步脚本 `scripts/sync-domestic-downloads.sh`，同步更新 `sitemap.xml`、`llms.txt`、`llms-full.txt`、`obs-guide`、`404.html`、三语 README 及 `docs/domestic-origin-deploy.md`。 | 官网 / 部署 / 文档 | PR [#137](https://github.com/chanke17/KuroCat/pull/137) 已合入；见 [domestic-origin-deploy.md](domestic-origin-deploy.md) |
| **P0** | 🟢 已纳入 v1.7.2 | **Linux/Wayland 全屏检测崩溃（#111）**：`isOtherWindowFullscreen()` 两次 `XGetWindowProperty` 调用加上 `gdk_x11_display_error_trap_push/pop` 并释放失败时的属性缓存，避免 XWayland 瞬态窗口触发 `BadWindow` SIGTRAP。 | Linux | 待原环境复测 |
| **P1** | 🟢 已纳入 v1.7.2 | **Wayland 桌面光标冻结与 Windows 布局重键（#110 / #112）**：Linux `XQueryPointer` 无子窗口（`child == 0`）时仍采纳变化的根坐标；Windows `pollAsyncFallback` 按前台线程 `HKL` 解析主键区 VK，避免 Colemak 等自定义布局出现重复键与持键提前释放。 | Linux / Windows | 已添加键盘回归，待原环境复测 |
| **P1** | 🟢 已纳入 v1.7.2（待实机复测） | **跨不同 DPI 外接显示器拖拽时窗口弹回原屏（#94 / #97）**：Windows 拖拽跨越不同 DPI 显示器时，`WM_DPICHANGED` 不再调用 `applyWindowScaleAndPosition` 读取尚未保存的旧 `settings.posX/posY`；仅在 `obsCaptureMode == 2`（原生边框绿幕窗口）下按当前画布位置重算外框。 | Windows | PR [#104](https://github.com/chanke17/KuroCat/pull/104) |
| **P2** | 🟡 已纳入 v1.7.2（待实机验证） | **密码框闭眼**：系统识别出密码框获得焦点时闭眼，并暂停按键动画、键帽提示、按键音效与今日击键/KPM 统计。 | macOS / Windows / Linux | PR [#107](https://github.com/chanke17/KuroCat/pull/107)；使用 Secure Event Input / 辅助功能、UI Automation 或 AT-SPI 焦点元数据（Linux 增加取消令牌与旧版注册签名回退）。 |
| **P1** | 🟢 已纳入 v1.7.2（Windows / Linux 待实机验证） | **打开 GarageBand / Logic 即戴耳机；v1.7.1 起浏览器播放不再戴耳机**：根因是「输出流已打开」≠「正在播放」（DAW 空闲也常开音频引擎），v1.7.1 又用白名单把浏览器排除。现三端统一改为以系统「正在播放」为主信号：macOS 读取 Now Playing（内置 `third_party/mediaremote-adapter`，补充子进程生命周期管理）、Windows 读取 SMTC 并要求会话峰值 > 0、Linux 接受任意 MPRIS `Playing` 播放器；白名单（含汽水音乐 `com.soda.music`）降为兜底并收敛到 `shared/music-players.json` 单一来源。 | macOS / Windows / Linux | PR [#95](https://github.com/chanke17/KuroCat/pull/95) + PR [#106](https://github.com/chanke17/KuroCat/pull/106)；设计见 [music-detection-design.md](music-detection-design.md)；后续：DAW 前台时的「作曲」状态（新功能，未开始） |
| **P2** | ✅ **已完成** | **README 与官网赞赏入口**：三语 README 加入赞赏码，官网中英文导航复用赞赏弹窗，图片宽度 260px。 | 文档 / 官网 | 使用作者提供的微信赞赏码 |
| **P2** | 🗑️ 已于 v1.7.3 移除 | **拖到屏幕外沿扒住边缘只露眼睛**：原 PR #103 已因 v1.7.2 线上贴边卡死与 Windows 闪退反馈在 v1.7.3 全端移除（仅保留其 `windows/build.bat` MinGW 编译修复，并在三端新增 v1.7.2 越界坐标一次性复位）。 | macOS / Windows / Linux | 原 PR [#103](https://github.com/chanke17/KuroCat/pull/103)，跟踪问题 [#115](https://github.com/chanke17/KuroCat/issues/115) |
| **P1** | 🟢 已纳入 v1.7.0（待 Windows 实机复测） | **Windows 单次按键重复键帽（#75）**：按设备和来源隔离持键，关联跨源手势，释放后 Async 防重触发，清理拔除设备。 | Windows | PR [#88](https://github.com/chanke17/KuroCat/pull/88)；macOS C++17 回归、项目检查及构建、MinGW 编译通过；Windows 11 26H2 实机验证待完成 |
| **P0** | ✅ **已发布（v1.7.0）** | **macOS 使用键盘改键工具（如 Karabiner-Elements）时运行 1–2 小时后卡死**：部分键盘被独占导致 `IOHIDManagerOpen` 报错，`tryStartHID()` 每 1.5 秒新建管理器并泄漏内核 HID 连接。现复用同一个管理器，仅权限被拒视为失败。 | macOS | PR [#87](https://github.com/chanke17/KuroCat/pull/87)；Windows / Linux 无同类问题 |
| **P1** | 🟡 已纳入 v1.7.0（待 Windows 原环境复测） | **B站直播姬能选窗口但捕获空白**：Windows 绿幕改为全新普通 HWND（APPWINDOW、固定标题栏/边框），进入/退出重建并重绑输入、会话通知和定时器；客户区独立定尺，使用不透明绿幕 DIB + WM_PAINT/WM_PRINT，禁用穿透、全屏自动隐藏与 1px 移屏。 | Windows | 已通过 MinGW 交叉编译与指定源码自检；尚未在直播姬 / OBS / 抖音实机验收 |
| **P1** | 🟡 跟进中 | **社区旧版头壳（`skull`）皮肤原文件迁移**：社区皮肤 `Dora`、`手绘侏儒兔` 仍使用 `skull` 部位（工坊打开会弹一键迁移提示，原文件暂未改，待与作者沟通）。 | KuroCat-Workshop | 见 `KuroCat-皮肤工坊修复交接.md` |
| **P1** | 🟡 长期规划 | **网页专属造型同步到桌宠端**：社区皮肤「大喵」「奶咪」使用的造型目前仅网页工坊支持，导入桌宠会退化为普通小猫（工坊已加 ⚠ 提示）。 | 三端渲染器 | 后续版本按需补齐 |
| **P0** | ✅ **已纳入 v1.6.2** | **自动更新无完整性校验**：三端此前从 `kurocat-download.app.workbuddy.host` 下载 `version.json` 与安装包，没有任何签名/哈希校验，下载地址也来自 JSON；macOS 还可通过 `osascript … with administrator privileges` 提权。镜像被攻破即可向所有点「立即更新」的用户推送任意程序（并继承输入监控权限）。现改为以 GitHub Release 的 SHA-256 为准校验后再安装，见红线第 5 条。 | macOS / Windows / Linux | 已合并至 `main`（[#64](https://github.com/chanke17/KuroCat/pull/64)） |
| **P1** | ✅ **已纳入 v1.6.2** | **完整多语言 + 俄语**：英文界面此前仍有大量中文（macOS 全部更新弹窗、`showInfoAlert`「好」、Linux GTK 对话框、换装间、皮肤导入/删除提示等）。现三端所有界面文案改为 简体中文 / English / Русский 三语，设置里可选；皮肤解析错误、Linux 安装脚本、`.desktop`、macOS 权限说明也已本地化。README 默认改为英文（`README.zh-CN.md`、`README.ru.md`），皮肤格式文档新增英文/俄文版。 | macOS / Windows / Linux / 文档 | 已合并至 `main`（[#65](https://github.com/chanke17/KuroCat/pull/65) / [#68](https://github.com/chanke17/KuroCat/pull/68)） |
| **P1** | ✅ **已纳入 v1.6.2** | **混合分辨率双屏切换焦点时桌宠消失**。全屏判断改为按前台窗口实际所在的屏幕比较。 | macOS | [#51](https://github.com/chanke17/KuroCat/issues/51) / [#53](https://github.com/chanke17/KuroCat/pull/53) |
| **P1** | 🟡 已发布签名政策，申请 SignPath Foundation 中 | **Windows 发布物签名与安全产品拦截**。CI 已接入 SignPath；[代码签名政策](CODE_SIGNING_POLICY.md) 已上线（README 三语与官网页脚均有链接），待 SignPath Foundation 审核通过后配置 `SIGNPATH_*` 凭据。之后每次发版的 Release 说明也需带上「Code signing policy」链接。Defender 隔离待 Microsoft 分析。 | Windows | [#41](https://github.com/chanke17/KuroCat/issues/41) / [#25](https://github.com/chanke17/KuroCat/issues/25) |
| **P1** | 🟡 已补恢复逻辑，待原环境复测 | **云桌面按键与自启 UAC**。登录自启使用普通权限，补齐虚拟 Delete 键映射，普通键只走回退通道时重新注册原始输入和键盘钩子。 | Windows | [#57](https://github.com/chanke17/KuroCat/issues/57) / [#67](https://github.com/chanke17/KuroCat/pull/67)，纳入 v1.6.2 |
| **P1** | 🟡 已调整检测，待原环境复测 | **实际全屏后桌宠仍然显示**。检查覆盖所在屏幕的可见窗口，包括高于普通层级的全屏窗口。 | macOS | [#59](https://github.com/chanke17/KuroCat/issues/59)，纳入 v1.6.2 |
| **P1** | ✅ **已发布（v1.7.0）** | **Linux X11 高 DPI 下视线与抚摸区域偏移**。XInput2 光标使用根窗口像素，比较前将 GTK 窗口几何换算到同一坐标系。 | Linux | PR [#74](https://github.com/chanke17/KuroCat/pull/74)；GTK 回退与 Wayland 坐标路径沿用现有逻辑 |
| **P1** | 🟡 已加鼠标位置回退，待原环境复测 | **Wayland 原生窗口中的光标无法驱动视线跟随**。XWayland 坐标停更时以现有 evdev 鼠标位移估算，收到实际坐标后重新对齐。 | Linux | [#39](https://github.com/chanke17/KuroCat/issues/39) / [#67](https://github.com/chanke17/KuroCat/pull/67)，纳入 v1.6.2 |
| **P2** | ✅ **已纳入 v1.6.2** | **无键鼠输入时听歌动画掉帧**。Windows 和 Linux 播放音乐时至少按约 30 FPS 调度，macOS 已随 v1.6.1 修复。 | Windows / Linux | [#52](https://github.com/chanke17/KuroCat/issues/52) / [#67](https://github.com/chanke17/KuroCat/pull/67) |
| **P2** | ✅ **已纳入 v1.6.2** | **身体倾斜时缓存花纹方向不一致**。Linux 缓存中立姿态下的花纹，绘制时套用身体变换，与 macOS 和 Windows 的动态花纹行为一致。 | Linux | [#56](https://github.com/chanke17/KuroCat/issues/56) / [#67](https://github.com/chanke17/KuroCat/pull/67) |
| **P2** | ⚪ 按设计保留 | **耳机杯位置与猫耳不匹配**：耳机位置为整体美观有意调整，不严格扣在猫耳上，不修复（issue 已关闭）。 | 三端渲染器 | [#60](https://github.com/chanke17/KuroCat/issues/60) |
| **P2** | ✅ **已纳入 v1.6.2** | **经典小黑猫手柄模式**：长尾绕三圈悬住面朝小猫的手柄，单键和双键实时抬爪并显示气泡。支持 Xbox、PlayStation、Nintendo Switch 首次选择和设置切换。 | macOS / Windows / Linux | [手柄设计](gamepad-mode-design.md) |
| **P2** | ✅ **已纳入 v1.6.2** | **始终保持狩猎姿态**：设置开启后保持捕猎圆眼和低伏姿势，暂停自动睡眠和摇鼠眩晕。 | macOS / Windows / Linux | [#70](https://github.com/chanke17/KuroCat/pull/70) |
| **P2** | ✅ **已纳入 v1.6.2** | **按键气泡随系统键盘布局**：气泡显示当前布局的基础字符，猫爪和键盘动画仍依据实体键位。 | macOS / Windows / Linux | [#71](https://github.com/chanke17/KuroCat/pull/71) |
| **P2** | 🟢 已纳入 v1.7.2 | **按键气泡和键帽的字形回退**：Shift 等符号和鼠标键的中文标签缺字时，使用系统已安装的其他字体绘制。手柄按键气泡和编辑模式的缩放提示同样回退。 | Linux | PR [#108](https://github.com/chanke17/KuroCat/pull/108)；通过 PangoCairo 回退字体并缓存排版 |
| **P2** | 🟢 已建机制 | **官网桌宠与工坊 `renderer.js` / `spec.js` 保持单源同步**：通过 `scripts/sync-web-renderer.sh` 与 `scripts/sync-web-spec.sh` 由 `check-rig.sh` 自动卡点。 | 官网 / 工坊 | CI 已强制校验 |
| **P1** | ✅ **已发布（v1.6.3）** | **渐变手臂/前腿抬手抓鼠标时出现明显水平分割线**：三端 `drawLimb` 此前会在自定义 `partGradients` 或 `paws != legs` 的手臂上直接叠加 `steps * 0.72` 硬边缘爪套（`colorpoint` 下 `drawLimb` 亦未优先使用 `partGradients`，且 Windows 渐变终点落在 `1.0` 而非 `0.78`）。现已在 macOS / Windows / Linux 统一改为平滑过渡爪套（`0.70 → 0.86` 透明渐显，与 `drawDragLimb` 一致），当 `paws == partGradients.to` 时跳过叠加，坐姿与抬手完全一致。 | macOS / Windows / Linux | 已通过 `dongfeng` 与 `curve-regions-demo` 坐姿/抬手渲染对比及全部回归校验 |
| **P1** | ✅ **已发布（v1.6.3）** | **手柄模式扩展到全部普通皮肤**：按渲染风格判定，支持呆猫、狸花猫和导入皮肤。手柄尾巴沿尾根至尾尖复用渐变、色块、尾尖色、花纹和 v2 尾巴贴图。小豆泥和大比格保持各自的键鼠姿态，连接手柄时隐藏键位提示。 | macOS / Windows / Linux | [手柄设计](gamepad-mode-design.md) |
| **P1** | ✅ **已发布（v1.6.3）** | **Windows 手柄布局提示被遮挡、空闲设备抢占输入**：首次布局提示置顶且初次展示不抢焦点。按实际输入在各 XInput 槽位与 Raw Input HID 之间切换，支持旧版 XInput DLL 和带尾部填充的 HID 报告。 | Windows | 待实体手柄复测 |
| **P1** | ✅ **已发布（v1.6.3）** | **比格瞳（`beagle`）多姿态对齐源 PSD 修正**：修正皮肤工坊、官网与三端桌宠的左右耳及睡姿耳/眼眶反转问题；常态头放大并拉宽眼距、左爪收于左耳后方消除截断感；睡姿补齐露出的白色后脚；拎起态头部保持不动、补齐双后脚且四肢/尾巴/耳朵围绕根部定点摆动，去除误画汗滴；生气态按 PSD 交替显示一点汗与两点汗。 | 皮肤工坊 / 官网 / macOS / Windows / Linux | 已更新图集、预览图与全部回归校验 |
| **P1** | ✅ **已发布（v1.6.3）** | **手柄尾巴外弧被右脸颊和右肩键截断**：尾根仍从臀后伸出，前后层在外弧悬空处共用同一条曲线，跨过脸颊和肩键的部分连同第一圈绘制在前景。 | macOS / Windows / Linux | [手柄设计](gamepad-mode-design.md) |
| **P2** | ✅ **已完成** | **收录社区鸿蒙 PC 移植版**：README（英 / 中 / 俄）「生态与工具」表格新增 [kurocatforharmonyos](https://github.com/544138272/kurocatforharmonyos) 入口，注明未上架官方市场、通过 DevEco Studio 安装及 Dock 图标限制。 | 文档 | [#66](https://github.com/chanke17/KuroCat/issues/66) |
| **P2** | ✅ **已发布（v1.7.0）** | **换肤过渡动画**：切换皮肤时新猫从左侧滑入、两猫顶头、旧猫从右侧滑出淡出（约 2 秒），设置可关闭（默认开启）。小豆泥、大比格及手柄姿态保持即时切换。时长与位移曲线由 `shared/SkinSwap.hpp` 统一供 Windows / Linux 使用，与 macOS 一致。 | macOS / Windows / Linux | [#76](https://github.com/chanke17/KuroCat/pull/76) |
| **P2** | ✅ **已发布（v1.7.0）** | **触控板模式（macOS）**：指针设备是触控板（MacBook 内置触控板或外接 Magic Trackpad）且没有独立鼠标时，桌上的小鼠标换成一块 Magic Trackpad 式的整面玻璃触控板，键盘不变；左爪跟随指针在玻璃上的位置，拎起时随键盘一起带走，点击和滚动不改变触控板外观。数位板连接时数位板优先。「设置 → 互动 → 触控板」可选自动检测、始终显示触控板或始终显示鼠标。 | macOS | PR [#86](https://github.com/chanke17/KuroCat/pull/86)，[触控板设计](trackpad-mode-design.md) |
| **P2** | ✅ **已发布（v1.7.0）** | **机械键盘立体键帽、机械轴音效与小猫呼噜声（白噪音）**：三端键盘改用 3D 机械键帽外观，内置实时合成红/茶/青轴敲击声与小猫呼噜声（默认「摸头与睡觉」触发，可选「常驻白噪音」，进入生气或眩晕时停止）。 | macOS / Windows / Linux | 代码实时合成（零额外音频依赖 / 资源体积） |
| **P2** | 🟢 已纳入 v1.7.2 | **Windows 设置窗口控件视觉统一**：开关、下拉框、滑块与文字标签统一为与窗口框架同风格的自绘外观（浅色 / 深色随系统），悬停缓入缓出、手形光标只在控件可点击处出现，重绘全部经离屏缓冲一步完成（切换页签不再闪烁）；交互上开关仅在本体上响应（标签文字等同空白处），点击空白处与收起下拉列表后焦点回到窗口、鼠标点击不留焦点框，下拉列表按内容定高（整行显示，超出 8 行出滚动条）；布局上各页签行距统一为 38 px、同一列的开关对齐于一条竖线，「换肤动画」独占一行，「键盘音效」「呼噜声」的下拉框与「手柄模式」左对齐，标题栏图标为托盘猫头，并修复列表滚动条覆盖、`maxRows` 缩放与滑块焦点框。 | Windows | PR [#101](https://github.com/chanke17/KuroCat/pull/101)；仅改动 `windows/src/main.cpp` |

---

## 三、历史版本更新与 Bug 修复全量记录

### 一家鼠幼鼠双臂伸展优化（2026-12-24，未发布）

- 肩部前移，双手握点随鼠标行程在表面滑动，每轴最多 3 个画布单位。右下角点击时，近侧肩腕距离从 28.2 缩至 21.8，远侧从 22.3 缩至 16.8。
- 新增四角移动与点击的中段、完全伸手检查。项目必测及 135 组跨端姿势通过，已核对渲染图。macOS 通用版已覆盖安装并重启，旧版备份在 `backups/KuroCat-20261224-142849.app`。

### 一家鼠大鼠下移（2026-12-24，未发布）

- 两只大鼠及视线起点下移 5 个原画单位（画布 6.5），键盘与幼鼠不动。伸手上限系数由 1.7 调至 1.52，臂宽不变。
- 逐键落点、135 组跨端姿势与项目必测通过。已检查待机、中段和跨排画面。macOS 通用版已覆盖安装并重启，旧版备份在 `backups/KuroCat-20261224-140519.app`。

### 一家鼠取消拎起动画（2026-12-24，未发布）

- 三端拖动一家鼠时不再切换拎起姿势、摆动身体或提起键鼠。窗口从按下位置跟随指针，其他皮肤继续使用全局动画设置。

- macOS 通用版已覆盖安装至 `/Applications/KuroCat.app` 并重启，签名与可执行文件比对通过。旧版备份在 `backups/KuroCat-20261224-135812.app`。

### 一家鼠滑动鼠标时固定大鼠站位（2026-12-23，未发布）

- 一家鼠停用通用键鼠动作带来的整组横移和侧倾，保留拎起摆动、待机呼吸、独立转头与各自的打字前倾。其他皮肤继续使用原逻辑。
- 同步模拟有无滑鼠的两组输入，在无按键、按 A、按回车三种场景下各比较 36 帧。两只大鼠的位置和身体角度逐帧一致，小鼠正常伸手。键盘、键鼠同用与停打后恢复跟随的视线检查通过。
- 项目必测和 macOS 通用版签名验证通过。已备份旧版至 `backups/KuroCat-20261223-202348.app`，覆盖安装并重启。Windows 和 Linux 未实机运行。

### 一家鼠大鼠打字前倾与手臂长度限制（2026-12-23，未发布）

- 每只大鼠按两手所需距离决定前倾和侧移，侧移最多 5.5 个原画单位，前倾投影最多约 10°。双脚先固定，超过屈身余量后随身体下沉到键盘后方。手掌中心至肩颈连接点的直线距离上限取待机肩颈至掌心距离加掌半径之和的 1.7 倍。拎起携带道具沿用原有轨迹。
- 每半边键盘优先分配给最近的手。同区双键靠近分界时由空闲手分担，按左右顺序分配。松键放缓回位，跨排组合键让近侧手臂收肘。保留小鼠、键盘布局、臂宽和整头跟随。
- 逐键落点、同区双键、135 组跨端姿势与项目必测通过。已核对跨排与最远键预览，验证 macOS 通用版签名，备份旧版至 `backups/KuroCat-20261223-201834.app` 后覆盖安装并重启。Windows 和 Linux 未实机运行。

### 一家鼠头身配色与阴影（2026-12-23，未发布）

- 收窄并调浅下巴阴影，沿脸颊轮廓过渡到肩部。耳缘、爪尖、脚底使用同一灰度，蓝色衣裤沿身体弧线收边，裤脚增加同色系阴影。
- 减轻转头时的横向压缩和眼睛相对脸部的位移。保留三只鼠各自转头、小鼠直立和双手操作。检查待机、转头、低头、伸手预览和 135 组跨端姿势。
- 项目必测和 macOS 通用版签名验证通过。旧版备份于 `backups/KuroCat-20261223-200941.app`，已覆盖安装并重启。Windows 和 Linux 未实机运行。

### 一家鼠三只鼠整头跟随光标（2026-12-23，未发布）

- 每只鼠根据自身到目标的方向转头。耳朵、脸颊、五官和阴影同步移动，轮廓在颈部平滑过渡到固定的肩膀。白边和点击判定沿用转动后的轮廓。幼鼠继续直立伸手操作鼠标。
- 对照 135 组 Swift 与 C++ 姿势，检查头顶随动和脚部固定，并核对四向及近距离预览。打字、键鼠同用和停打后恢复跟随均通过检查。
- 项目必测与 macOS 通用版签名验证通过。旧版已备份至 `backups/KuroCat-20261223-200256.app`，已覆盖安装并重启。Windows 和 Linux 未实机运行。

### 一家鼠幼鼠直立伸手操作鼠标（2026-12-23，未发布）

- 按最新要求，幼鼠操作鼠标时沿用待机的正脸、直立侧身和尾巴位置。滑动、按压和收手只改变双臂与手掌，保留双眼独立跟随键鼠的行为。此前趴姿不再使用，鞠躬方案已撤下。
- 固定两只手在鼠标上沿和近侧的落点，保留前后遮挡。检查待机、过渡与完全伸手时的站位、臂宽和双手落点。
- 项目必测、135 组姿态对照和 macOS 通用版签名验证通过。已核对旧版备份 `backups/KuroCat-20261223-195320.app` 并覆盖安装、重启。Windows 和 Linux 未实机运行。

### 一家鼠幼鼠正脸与侧身（2026-12-23，未发布）

- 按最新要求，幼鼠站立、趴下、拎起共用正面耳朵、脸颊和鼻口，双眼同步眨眼并跟随键鼠。保留侧身站位、趴姿、尾巴和前后手遮挡。此前侧脸与远眼隐藏的记录仅供追溯。
- 检查各个姿势的六眼图层数量，并验证四个方向追踪时幼鼠双眼留在轮廓内。滑到最右时右耳略遮大鼠卷尾边缘。
- 项目必测、135 组姿态对照和 macOS 通用版签名验证通过。已备份至 `backups/KuroCat-20261223-194813.app` 并覆盖安装、重启。Windows 和 Linux 未实机运行。

### 一家鼠幼鼠趴在鼠标上滑动（2026-12-23，未发布）

- 普通鼠标模式下，从侧身站姿平滑过渡到趴姿，胸腹贴住鼠标上部，后腿、短尾向后伸展，保留朝右的侧脸。操作结束后恢复站立，拎起、数位板和触控板保持各自的动作。
- 身体跟随鼠标位移的 84%，双手跟随各自的落点补足其余位移。按下鼠标时胸腹与手腕一起下沉。视线起点跟随姿态。增加中段和完全趴下时的肩腕距离检查，并核对臂宽、双手接触点与点击效果。
- 项目必测、135 组姿态对照和 macOS 通用版签名验证通过。已备份至 `backups/KuroCat-20261223-194511.app` 并覆盖安装、重启。Windows 和 Linux 未实机运行。

### 一家鼠幼鼠侧脸与双臂遮挡（2026-12-23，未发布）

- 幼鼠使用朝右的轮廓，远耳在额头后方，鼻尖与单侧嘴线贴合脸颊。侧面只露出近侧眼睛，保留视线追踪和眨眼，拎起转正时远眼逐渐显露。
- 远肩由躯干遮挡，近肩连接下弯的前臂。双手沿不同弧线搭在鼠标上沿及侧边。按曲线切线的法线计算手臂轮廓，保持整个动作的臂宽。
- 修正[转身中段](screenshots/maushold-profile-turn.png)鼻口轮廓方向，增加鼻尖宽度、可见眼数和远臂遮挡检查。项目必测、135 组姿态对照和 macOS 签名验证通过。已备份至 `backups/KuroCat-20261223-193657.app` 并覆盖安装、重启。Windows 和 Linux 未实机运行。

### 一家鼠幼鼠侧身轮廓与站姿（2026-12-23，未发布）

- 幼鼠朝右侧身时，近耳较圆、远耳略窄，脸颊、背部、前后脚和短尾沿同一方向转动。待机取消整体倾斜，推鼠标时略微前倾。近侧手臂从肩头自然弯向前方，保留双手握点、臂宽和[向右看的眼部间距](screenshots/maushold-turn-gaze.png)。
- 拎起和放下时按对应曲线在正面与侧身间连续过渡，描边和点击范围共用当前轮廓。两只大鼠、触控板和数位板保持原有动作。
- 项目必测、135 组 Swift/C++ 姿态对照及 macOS 通用版签名验证通过。已备份至 `backups/KuroCat-20261223-191814.app` 并覆盖安装、重启。Windows 和 Linux 未实机运行。

### 一家鼠幼鼠侧身双手推鼠标（2026-12-23，未发布）

- 普通鼠标模式下，幼鼠移到鼠标左侧并向右转身，移动时身体跟随鼠标位移的 90%，两手分别搭在上沿和近侧。双臂保持固定宽度，停下后一起收手。拎起时渐变回正面携带姿势，数位板和触控板保留原有操作。
- 幼鼠视线起点随站位调整，两只大鼠继续按原分区操作键盘。新增双手接触点、近侧手腕与幼鼠站位跨端对照。限制侧身向右看的幅度，保留[眼睛与脸颊的间距](screenshots/maushold-push-gaze.png)。
- 项目必测、135 组姿态对照及 macOS 通用版签名验证通过。已备份至 `backups/KuroCat-20261223-191130.app` 并覆盖安装、重启。Windows 和 Linux 未实机运行。

### 一家鼠独立视线追踪（2026-12-23，未发布）

- 沿用通用键鼠视线输入，按三只鼠各自坐姿眼位修正方向。眼睛先行，鼻口随后，幼鼠按脸型缩小位移。闭眼线与高光跟随眼睛，点击区域仍以身体轮廓为准。
- 已检查左右、[上看](screenshots/maushold-look-up.png)、[下看](screenshots/maushold-look-down.png)及两只大鼠之间的近距目标。纯打字、键鼠并用、停打恢复追踪和 135 组 Swift/C++ 姿态对照通过。
- 项目必测与 macOS 通用版签名验证通过，已备份至 `backups/KuroCat-20261223-181755.app` 并覆盖安装、重启。Windows 和 Linux 已同步，未实机运行。

### 一家鼠就近换手与肩腕弧度（2026-12-23，未发布）

- 项目必测、macOS 通用版构建及签名验证通过。已备份至 `backups/KuroCat-20261223-174128.app` 并覆盖安装、重启。Windows 和 Linux 已同步，未实机运行。

- 对照宝可梦官网[三口之家](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/925_f2.png)和[四口之家](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/925.png)的肩部与手掌，保留三只正面站位、卷尾与左幼鼠操作鼠标。伸手时肩根靠近身体，肘部和手腕分别控制曲线起止方向。爪尖增加拇指轮廓，阴影与指缝跟随手腕转动。
- 两只大鼠继续按站位分管左右键区，每只按键帽中心选择更近的手。四只手独立伸出和收回，同手换键平滑移动，中途略微抬腕。跨端场景检查五个活动爪位、待机镜像、臂宽与键位命中。
- [待机](screenshots/maushold-soft-idle.png) · [半程](screenshots/maushold-soft-mid.png) · [外侧键](screenshots/maushold-soft-keys.png) · [中间键](screenshots/maushold-soft-center.png) · [四键同按](screenshots/maushold-soft-four.png) · [拎起](screenshots/maushold-soft-lift.png)

### 一家鼠双臂还原与活动（2026-12-23，未发布）

- 项目必测、macOS 通用版构建及签名验证通过，已备份到 `backups/KuroCat-20261223-173225.app` 并覆盖安装、重启。Windows 和 Linux 共用场景通过姿势检查，未实机运行。

- 对照[正面参考图](../assets/references/maushold-front-row.png)，保留三口之家、双卷尾和原键鼠分工。去掉身体轮廓中的固定臂和爪尖残线，两臂从颈下自然垂落，使用相同的肩线、手腕、阴影和指缝。伸手时改变爪位，肩线沿前臂方向接入，爪尖细节随手腕转动。
- 检查待机左右镜像、每条手臂从肩至腕 13 个截面的宽度及按键落点。[待机](screenshots/maushold-arms-idle.png) · [半程](screenshots/maushold-arms-mid.png) · [键鼠同用](screenshots/maushold-arms-keys.png) · [向内伸手](screenshots/maushold-arms-center.png) · [拎起](screenshots/maushold-arms-lift.png)

### 一家鼠三口之家与肩部接缝（2026-12-23，未发布）

- 项目必测和 macOS 通用版构建通过，已备份至 `backups/KuroCat-20261223-172321.app`，覆盖安装并重启，签名与可执行文件一致性校验通过。Windows 和 Linux 已同步，未实机运行。

- 保留内置标识。移除右幼鼠的美术、眼睛、命中与第三键区，两只大鼠移到各自键区中央，按键帽横向位置就近分配，右大鼠接手拎起时的键盘。保留双卷尾、左幼鼠的短尾和鼠标操作。
- 活动手臂的两侧轮廓从躯干内部起笔，仅填色层向肩内延伸出圆弧。蓝上衣处由衣色过渡到前臂毛色。测试覆盖臂根两端均在身体内、肩部无封口描边、肩腕等宽及两键区同时伸爪。
- [待机](screenshots/maushold-three-idle.png) · [伸手中段](screenshots/maushold-three-mid.png) · [鼠标与左右键区](screenshots/maushold-three-keys.png) · [拎起](screenshots/maushold-three-lift.png)

### 一家鼠卷尾轮廓修正（2026-12-23，未发布）

- 项目必测、macOS 通用版构建及签名验证通过，已覆盖安装并重启。旧版备份为 `backups/KuroCat-20261223-170721.app`。

- 对照[官方立绘](../assets/references/maushold-family-of-four-official.png)，按右侧可见的尾巴重绘两只大鼠的卷尾，改用闭合轮廓表现根部、细弧与白色圆尾尖。左侧尾巴因参考图存在遮挡，沿用右侧形状并向身体内侧收拢。保留两只幼鼠的短尾和键鼠分工。[待机](screenshots/maushold-front-idle.png) · [键鼠同用](screenshots/maushold-front-keys.png)

### 一家鼠双卷尾（2026-12-23，未发布）

- 三端共用美术已更新，项目必测和 macOS 通用版构建通过。已备份旧版至 `backups/KuroCat-20261223-165850.app`，覆盖安装并重启，签名和可执行文件一致性已验证。

- 给穿浅蓝裤子的左大鼠补上卷尾。两只大鼠共用同一条曲线路径，分别向左、向右卷起，各自随身体摆动。幼鼠短尾和键鼠分工保持不变。[待机](screenshots/maushold-front-idle.png) · [同时操作键鼠](screenshots/maushold-front-keys.png)

### 一家鼠卷尾归属修正（2026-12-23，未发布）

- 正面参考图误把卷尾画在右幼鼠身上。按用户纠正，将卷尾连到穿浅蓝上衣的右大鼠身后，随大鼠独立摆动。两只幼鼠使用对称短尾，键鼠分工不变。

### 一家鼠正面站姿与三个键区（2026-12-23，未发布）

- 以仓库里的原图生成[正面参考图](../assets/references/maushold-front-row.png)，依图绘制独立矢量轮廓，沿用内置标识、浅蓝衣裤、独立待机摆动和共用键鼠视线。以下历史记录中的牵手姿势及旧分工已被本版取代。
- 左幼鼠专管指针。其余三只按键帽中心与各自站位的横向距离分区，待机摆动不改变归属。每区独立保留短按和伸爪进度，同区优先响应最后按下且仍按住的键，跨区可以同时按。固定臂宽，携带键盘时降低握点并与身体同步摆动。
- [原生待机](screenshots/maushold-front-idle.png) · [伸爪中段](screenshots/maushold-front-mid.png) · [鼠标与三个键区](screenshots/maushold-front-keys.png) · [拎起](screenshots/maushold-front-lift.png)。在共享场景测试中检查四只鼠的落点、臂宽和命中，Swift 与 C++ 对照四个爪位及道具变换。Windows、Linux 未实机运行。

### 一家鼠轮廓和前爪修复（2026-12-22，未发布）

- 对照仓库内的 `maushold-sitting-front.png` 手工描绘贝塞尔曲线。每只鼠先铺完整底色，再叠加耳朵、衣服和阴影。眼睛和高光改用椭圆，鼻子、胡须与眼睛一起转动。右侧大鼠的前爪单独盖在幼鼠耳前。四只鼠各自的贴纸轮廓随独立呼吸同步移动。
- 待机前臂改为画在毛色上的弧线，伸手时隐藏这条线，肩部和腕部不再画封口。保留左幼鼠握鼠标、右幼鼠打字，按固定宽度延长可达距离。三端共用 `shared/rig.json` 的线宽和伸长上限。
- 在一家鼠场景测试中检查两侧臂根、远端按键落点及曲线控制点边界。用 `python3 scripts/build-maushold-art.py --preview` 生成参考图与静态曲线的 SVG 对照。

### 一家鼠整家一起摇修复：改为分鼠独立闲置摆动（2026-12-22，未发布）

- 用户反馈「现在 4 只老鼠一起摇啊摇是怎么回事」。根因：`Pose` 的 `holdSway` / `holdDrift` 对整家 `body` 做绕抓取点旋转和水平漂移，四只鼠必然同步晃动。
- 修复：删除整家 `holdSway/holdDrift`，`body` 只跟随拖拽/拎起摆动；在 `mouseTransform(i)` 中为每只鼠增加独立相位与幅度的轻微上下呼吸 + 自身中心微摆（rig 新增 `idleBobGain=0.35`、`idleBobSpeed=1.7`、`idleSwayGain=0.012`、`idleSwaySpeed=1.2`，四鼠相位 `[0,1.9,3.4,5.1]`、幅度系数 `[0.9,0.7,0.75,1.0]`，睡觉/拎起时衰减）。前肢与命中改用同一 `mouseTransform`。
- 校验：C++/Swift 135 组一致、白边测试、check-rig、eye-closure、格式/更新/音乐/无更新器全过；`./build.sh` Universal + 签名通过。备份 `backups/KuroCat-20261222-152108.app`，覆盖安装重启，新 SHA-256 `115c55acf909ec0e884a35d804521b55bc0c9528ed6320651c9b78393c29dffc`。视觉仍需用户验收。

### 一家鼠白边偏移到画布左上角修复（2026-12-22，未发布）

- 用户反馈「怎么有白色边框展示到左上边？」根因：整家白边 `bodySilhouette` 只在美术坐标 (0..200, 0..113.5) 直接描边，没有套用角色世界变换，所以白色轮廓留在画布左上角，与角色分离。
- 修复：C++ `addRim(out.whiteBack, art::bodySilhouette, p.body * p.torso)`；Swift `rimmed(MausholdArt.bodySilhouette, pose.world)`。白边现在跟随角色移动/拎起/摆动，不再出现左上角残留。
- 校验：135 组 C++/Swift 姿势一致、白边像素测试通过；`./build.sh` Universal + 签名通过。备份 `backups/KuroCat-20261222-151204.app`，覆盖安装重启，新 SHA-256 `6f089fb52d06e9850d15c71bc7912894647afbc5232e99e1e3eb91902a09810c`。视觉仍需用户验收。

### 一家鼠还原度修正：改为参考图逐只描摹（2026-12-22，未发布）

- 用户反馈「现在是重新绘制了，但是每一只都不还原」。参数化圆形角色方案作废；`scripts/build-maushold-art.py` 再次重写为**参考图逐只描摹**：以 `assets/references/maushold-sitting-front.png` 为唯一美术源，按墨线把可见像素归属四鼠，逐鼠输出真实轮廓与色层（line / earShade / ear / bodyShade / body / cloth / clothShade / ink），八眼与高光也来自参考图。四套精灵独立，按参考图坐标叠放，遮挡关系由叠放顺序还原；无切割硬边、无灰色不透明块。
- 白边改为整家一次外轮廓描边（避免鼠间白缝），`outlineWidth` 2.4→1.2；两只幼鼠静止时不画前肢，只有伸手/拎起时才出现，避免参考图没有的外露手臂。
- 校验：build/gen --check、check-rig 1056、eye-closure、135 组 C++/Swift 一致、parse/update/music/no-updater 全过；`./build.sh` Universal + 签名过。备份 `backups/KuroCat-20261222-145626.app`，覆盖安装重启，新 SHA-256 `e7af7f07d90ecd5172825875ad6af19f899ef7b44c4f8aa505ef22a7d179317a`。Windows / Linux 共用场景头文件已同步但未实机运行；视觉仍需用户验收。

### 一家鼠改为四只完整老鼠分别绘制（2026-12-22，未发布）

- 用户明确纠正：「不应该研究怎么切割，而是把每只老鼠都绘制出来，然后按照参考图位置摆放」。此前「墨线约束区域生长 / Voronoi 分区 / CutCover / 视觉拉开」整套切割方案作废，不再作为交付方案。
- **美术重做**：`scripts/build-maushold-art.py` 完全重写为参数化角色绘制——四只鼠各自拥有完整双耳、头、身体、衣服、静态手臂、脚、尾巴、鼻子和五官线；白色前耳与灰色后耳按参考图区分，耳内阴影、衣服高光和脚部分缝独立成层。四鼠按官方参考坐标摆放（左幼鼠 / 左大鼠 / 右大鼠 / 右幼鼠），叠放顺序为大鼠在后、幼鼠在前，与参考图一致。生成 57 条路径（含每层独立完整鼠轮廓、层色、八眼与两只动态前爪），不再有 `CutCover`、Voronoi 或墨线分割。
- **交互**：动态前肢仍只属于两只幼鼠；左幼鼠臂根改到身体左缘（22/95.2），握左侧鼠标不再横穿身体；右幼鼠臂根改到身体左缘（162/95.2），敲键盘更自然。八眼顺序、高光、眨眼和大/小眼判断沿用已确认修复。三端绘制均改为按参考叠放顺序逐只绘制完整鼠，白边仍逐鼠生成。
- **校验**：`build-maushold-art.py --check`、`gen-maushold.py --check`、`gen-rig.py --check`、`check-rig.sh`（1056 组）、`check-eye-closure.sh`、135 组一家鼠 C++ 姿势、Swift/C++ 变换一致、皮肤格式 / 更新校验 / 音乐播放器 / `check-no-updater.py` 全部通过。`check-skins.sh` 整段仍受历史 OpenCV 环境差异（月亮伊布 stale）影响，已单独完成一家鼠相关全部步骤。
- `./build.sh`（Universal 双架构 + 签名）通过，签名校验通过。本机已备份 `backups/KuroCat-20261222-144413.app`（切割方案旧包）后覆盖安装并重启，新主二进制 SHA-256 为 `a3a5e100fdd32abd285e64e51c13f41fa566d33a0b61443926f978370bd7e799`。Windows / Linux 共用场景头文件已同步但未实机运行；视觉仍需用户验收，不提前宣称达标。[重绘对比](screenshots/maushold-redrawn-vs-reference.png) · [十一动作图](screenshots/maushold-redrawn-poses.png)。

### 一家鼠四鼠拆成独立个体、清除灰色不透明块（2026-12-22，未发布）（方案已被用户否定，仅作历史记录）

- 用户反馈「现在 4 只老鼠为一个整体，这是错误的，应该一只一只分开，且有不透明的地方没处理干净」。经确认选择「视觉拉开、各自独立」且缝隙「完全透明」。
- **根因**：初版把四鼠描成一整张连通 `bodySilhouette`，`fill_holes` 只取外轮廓、把四鼠牵手形成的鼠间缝隙全部填成实心，再用 `lineColor` 打底，于是两大鼠之间、大鼠与小鼠之间露出灰色不透明块；四鼠共用同一个 `body/world` 变换，视觉上挤成一团。
- **美术重做**：`scripts/build-maushold-art.py` 改为「墨线约束的区域生长」——先用参考图的深色墨线把 figure 切成闭合连通域，按每只鼠的头/身体/双耳种子把区域归属到四只鼠，墨线像素按邻近区域归还，边界因此沿原图墨线（自然曲线）而非直线切过耳朵/脸。曾尝试 Voronoi 直线分区，会在耳朵和脸颊留下切平硬边，已废弃。现在生成 `mouse0..3Silhouette` + 各鼠的 `bodyFill/Shade/Ear/Cloth/ClothShade`（共 65 条路径），鼠间缝隙不再填实、保持透明；另生成 `mouse{i}CutCover` 层，用 bodyColor 覆盖切边斜面。
- **渲染**：`MausholdScene.hpp` / `MausholdRenderer.swift` 改为四只鼠各自独立绘制——每只鼠用自己的 `mouseTransform(i)`（art 空间 `mouse{i}SpreadX/Y` 位移后接 body），眼睛按 `eye2i/2i+1` 归属各鼠、随各自头部变换；前肢跟随各自小鼠的 mount，`keyboardTransform`/`pointerTransform`/`dragHands`/命中检测全部按所属鼠的 mount 换算。`rig.json` 新增 8 个 spread 参数由 `gen-rig.py` 单源生成三端。四鼠视觉拉开后彼此有透明缝隙、仍保持完整轮廓。
- **校验**：`check-rig`（1056 组）、`check-eye-closure`、135 组一家鼠 C++ 姿势、Swift/C++ 变换一致、美术/生成一致性、皮肤格式/更新校验/音乐播放器/`check-no-updater.py` 全部通过；`check-skins.sh` 整段仍被历史 OpenCV 环境差异（月亮伊布 stale）卡住，已单独跑完一家鼠相关步骤。
- `./build.sh`（Universal 双架构 + 签名）通过，`codesign --verify --deep --strict` 通过。本机已备份 `backups/KuroCat-20261222-142150.app`（拆分前）后覆盖安装并重启，新主二进制 SHA-256 为 `d283b4b8e99dc2b2576e431c805f211ff4d697acf19164da4a5cd73ebe672d17`。Windows / Linux 场景共用 `MausholdScene.hpp`，源码已同步但未实机运行；视觉仍需用户验收，不提前宣称达标。[拆分前后对比](screenshots/maushold-split-comparison.png)。

### 一家鼠鼠标位置与八眼异常（2026-12-22，未发布）

- 用户反馈「一家鼠鼠标位置错误，应该在左侧，同时眼睛也异常」。确认并修复两个问题：
- **眼睛异常（根因）**：`MausholdScene.hpp` 与 `MausholdRenderer.swift` 的 `eyeX/eyeY` 数组顺序写成 `{左大鼠2眼, 右大鼠2眼, 左小鼠2眼, 右小鼠2眼}`，但 `eye0..eye7` 路径顺序是 `{左小鼠2眼, 左大鼠2眼, 右大鼠2眼, 右小鼠2眼}`。前 6 只眼睛的眨眼中轴与合成高光落点错位 45–104 美术单位：高光被 aperture 裁掉（待机呈纯黑点），眨眼时眼睛被推离原位。已把两处数组顺序改为与路径一致，并把大/小眼判断从 `i<4` 改为 `i∈[2,5]`（大鼠眼才是大眼）。修复后八只眼睛都有清晰内部高光，半眨眼位置正确。[前后对比](screenshots/maushold-eyes-fix-comparison.png)。
- **鼠标位置 + 分工**：`shared/rig.json` 的 `maushold.pupMouseBaseX` 由 328 改回 78（画布左侧默认位，与其他桌宠一致）；经用户确认改为「左小鼠握鼠标、右小鼠敲键盘」。同步交换 `State::from` / `Pose.init` 的左右目标与 reach、`keyboardTransform`/`pointerTransform` 的跟随手、命中区鼠标矩形；三端 `drawMouse` 与网页常量由 `gen-rig.py` 单源生成。
- **臂美术**：左幼鼠原本为「向右伸敲键盘」设计，臂根/爪在身体右缘（art x=42.3/49），改握左侧鼠标会让手臂横穿身体成细长杆。`scripts/build-maushold-art.py` 把 `PUP_LEFT_ROOT/WRIST/PAW` 镜像到身体左缘（22/16/13.5），同步 `rig.json` 的 `pupLeftArm*` 并重新生成 `shared/maushold-art.json` 与三端美术代码。现在握鼠标、打字时两条手臂都从各自身体外缘自然伸出，无穿模、无断臂、无悬空爪。[键鼠场景](screenshots/maushold-mouse-eye-fix.png)。
- 测试同步：`maushold_scene_test.cpp` 与 `tests/skins/main.swift` 的鼠标目标随基准改为 78/90。校验：`check-rig`（1056 组）、`check-eye-closure`、135 组一家鼠 C++ 姿势、Swift/C++ 变换一致、`build-maushold-art --check`、`gen-maushold --check`、皮肤格式/更新校验/音乐播放器/`check-no-updater.py` 全部通过；`check-skins.sh` 整段仍被历史 OpenCV 环境差异（月亮伊布 stale）卡住，已单独跑完一家鼠相关步骤。
- `./build.sh`（Universal 双架构 + 签名）通过，`codesign --verify --deep --strict` 通过。本机已备份 `backups/KuroCat-20261222-113552.app`（修复前）后覆盖安装并重启，新主二进制 SHA-256 为 `fc2fb0757811a22e97450e80f971afbaa487b03f58b311c5b5a76fed9e10217a`。Windows / Linux 源码已同步但未实机运行；视觉仍需用户验收，不提前宣称达标。

### 新增内置自绘角色「一家鼠 · 四口之家」（2026-12-18，未发布）

- 用户反馈初版「没有任何动作」，并明确设想：两只大鼠和两只小鼠牵手，左小鼠敲键盘、右小鼠握鼠标。已按此重做交互：取消中间大鼠的操作臂，改为左右小鼠各一条等宽前爪，并把鼠标绘制位置移到四鼠右侧；待机加入整队牵手摆动。
- 用户随后反馈皮肤过大，已将 `maushold.scale` 从 1.9 降到 1.3（画布宽度从 380 降到 260），并把本皮肤鼠标位置从 x=300 调到 x=292、牵手摆动幅度相应提高，缩小后动作仍清楚可见。
- 用户再反馈「一家鼠的位置不对」，已定位并修复：① 原 `seatOffsetY=96` 让四鼠脚底落到画布 y=322，超出 320 高画布被裁切且压在键盘上；改为 `seatOffsetY=22`（脚底 y=248，与迪莫 / 月亮伊布一致），新增 `seatOffsetX=-16` 让四鼠略左移、为右侧鼠标留位，拎起锚点同步偏移。② 鼠标图形原本仍画在默认左侧 x=78，右小鼠却伸向右侧 x=292 的空处；现三端 `drawMouse` 支持按角色指定基准 x，一家鼠实际把鼠标画在 `pupMouseBaseX=328`，场景鼠标目标同步为「右侧基准 + mouseOffset」，命中区域也覆盖右侧鼠标。③ 修复 Windows / Linux 一家鼠绘制分支缺少 `drawSceneEffects` / `drawSparkles`、恢复翻转状态与 `return`，导致继续落入通用猫分支重复绘制的问题。

- 用官方 Family of Four 立绘作为唯一美术源：高清原图保存为 `assets/references/maushold-family-of-four-official.png`，平涂量化图保存为 `assets/references/maushold-sitting-front.png`；`scripts/build-maushold-art.py` 描摹出 42 条路径写入 `shared/maushold-art.json`，`scripts/gen-maushold.py` 同步生成 `Sources/MausholdArt.swift` 与 `shared/MausholdArt.hpp`。四只鼠作为 rigid cluster，不做整图平移或 `.kurocat` 皮肤。
- `shared/rig.json` 新增 `maushold` 段并生成 Swift / C++ / 网页常量；`Sources/MausholdRenderer.swift` 与 `shared/MausholdScene.hpp` 实现统一姿态、八眼眨眼与视线、整队牵手摆动，以及左右小鼠一对固定宽度前爪：左小鼠敲键盘、右小鼠握鼠标，鼠标绘制位置在本皮肤中移到四鼠右侧。手绘层顺序与迪莫 / 月亮伊布一致：整体轮廓与填色在 back，两只小鼠前爪在 front，上臂每帧按根点到腕点重建等宽胶囊，白边先变换再恒等描边。
- 三端接入：`builtin:maushold` 内置 ID、中 / 英 / 俄名称、角色枚举、菜单、设置下拉、命中检测、抓握点、绘制分支和 dirty check 全部到位；Windows MinGW 交叉语法检查先后发现并修复了一处内置皮肤数组下标括号错误，以及平台坐标类型与共享 `Point` 的隐式三元转换错误。Linux 源码已接入但本机缺少 GTK/Cairo 开发包，未能实际编译。
- 校验：`gen-rig --check`、`check-rig.sh`（1056 组）、`check-eye-closure.sh`、皮肤格式 / 更新校验 / 音乐播放器测试、`check-no-updater.py`、`./build.sh`（Universal + 签名）以及 Windows MinGW 语法检查通过。新增 135 组 Swift/C++ 一家鼠姿态与变换一致性通过；白边增加 11336 个白色像素，自定义琥珀描边增加 11803 个像素。[十一动作图](screenshots/maushold-self-drawn-poses.png)与[官方参考对比](screenshots/maushold-reference-vs-native.png)已生成。
- 完整 `check-skins.sh` 已通过：月亮伊布生成器使用隔离的 OpenCV 4.10，迪莫与一家鼠使用 OpenCV 5.1，避免各自描摹结果被另一版本判为 stale；其余既有回归与新增一家鼠测试全部通过。默认环境只有 OpenCV 5.1，直接运行仍会在既有月亮伊布 stale 项停下，属历史环境差异，不是本次改动引入。视觉效果仍待用户确认，不提前宣称达标；Windows / Linux 未实机运行。
- 本机已按顺序保留备份：`backups/KuroCat-20261218-173413.app`（首版旧包）、`backups/KuroCat-20261218-175703.app`（重做动作前）、`backups/KuroCat-20261218-181758.app`（缩小前）、`backups/KuroCat-20261222-110733.app`（位置修正前）。每次均用 Universal 签名构建覆盖安装 `/Applications/KuroCat.app` 并重启；当前主二进制 SHA-256 为 `055f5d8ae3cdf9e3acd3332c10a449d8c94534f18ba67ad681283fec4295d8d1`，`codesign --verify --deep --strict` 通过。

### 迪莫视线跟随（2026-12-17，未发布）

- 补全瞳孔后方的棕色虹膜，瞳孔和高光在眼眶内移动，眨眼时仍由眼睑裁剪。见[左视、正视、右视、上视和下视对比](screenshots/dimo-gaze.png)。
- 三端共用水平 3.8、向上 2.2、向下 4.0 的位移参数，高光跟随瞳孔位移的 85%。将迪莫加入仅打字、键鼠同时操作和停打后恢复跟随光标的视线测试。
- 基于当前 1.8.2 生成 Windows x64 和 macOS 通用本地安装包。已核对 Windows 解包文件与 macOS 两个架构中的内置皮肤，尚未在 Windows 真机试装。

### 内置皮肤更名为迪莫（2026-12-17，未发布）

- 「喵喵」更名为「迪莫」，英文和俄文显示为 Dimo 和 Димо。保留内置 ID、枚举顺序及美术文件名，macOS 兼容旧名称偏好。角色造型和动作不变。
- 新旧名称读取、内置 ID、项目必测与 macOS 通用版构建通过。已备份、安装并重启，签名与二进制一致性校验通过。Windows / Linux 未实机运行。

### 迪莫前爪与尾根接缝（2026-12-17，未发布）

- 上臂和前爪分别描摹时，腕部两侧的路径之间差了一个源像素。沿腕部原有截面向两侧延续底色、阴影和高光，覆盖爪子顶边的抗锯齿细线。保留手臂宽度、爪尖分趾线与握点。
- 沿左后腿上方弧线分离尾根，让后腿和高光完整留在躯干层，尾根向后腿背面延伸，摆尾时不再出现横向白缝。只调整共享美术源并生成 Swift 和 C++ 路径，未修改三端动作参数。
- 新增前爪腕部颜色采样，覆盖待机、键鼠同用、拎起、半程与极限伸展。另检查单独的躯干轮廓能否覆盖尾根下方的后腿。[原生动作预览](skins/miao.png)。
- 接缝、135 组迪莫姿势、坐标、皮肤、闭眼、格式、更新入口和 macOS 通用版构建检查通过。本机已备份、安装并重启，签名与二进制一致性校验通过。独立工坊仓库缺失，跳过同步检查。Windows / Linux 未实机运行。

### 迪莫眨眼时眼底闪白（2026-12-17，未发布）

- 原描摹把睁眼墨线同时写入静态面部和活动眼睛。眼睛收窄时，固定下眼框把白色脸毛圈在眼睛底部，完全闭眼时也留下睁眼残影。共享美术源现在只在静态脸部铺设连续的白色底毛，清除眼框和抗锯齿边缘。生成路径只改变 `headWhite` 和 `headInk`，保留原有视线、高光、眨眼节奏与闭眼曲线。
- 在原有虹膜检查之外，新增半眨眼及隐私闭眼时两侧下眼缘的像素检查。[五阶段眨眼预览](screenshots/miao-blink.png)。半眨眼和完全闭眼每帧的残留眼框采样点均由 21 降至 0。
- 皮肤、坐标、闭眼、格式、更新入口检查和 macOS 通用版构建通过。本机已备份、安装并重启，签名与二进制一致性校验通过。独立工坊仓库缺失，跳过同步检查。Windows / Linux 未实机运行。

### 迪莫下巴与胸毛衔接（2026-12-17，未发布）

- 原头部切线穿过脸颊，把两段脸侧轮廓留在躯干上。改为沿参考图的下颌弧线分层，脸颊、下巴阴影与两侧收细的暖色短线跟随头部转动。胸毛上缘向后延伸成圆弧，遮住原先的矩形颈部。保留耳根、前肢和腹部动作。三端共用 68 条路径。查看[无贴纸描边转头预览](screenshots/miao-neck-turn.png)和[动作图](screenshots/miao-self-drawn-poses.png)。
- 新增 27 组偏转、俯仰与歪头组合，检查脸侧残片、下巴命中和头颈连续性。原生像素检查覆盖四种左右转头与抬头、低头组合。
- 头颈检查、135 组迪莫跨端姿势、坐标、皮肤、闭眼、格式、更新入口和 macOS 通用版构建通过。已备份旧版、覆盖安装并重启，签名和二进制一致性校验通过。独立工坊仓库缺失，跳过工坊同步检查。Windows / Linux 未实机运行。

### 迪莫折耳时的耳根衔接（2026-12-17，未发布）

- 旧版按正面静止图切分耳朵，折耳时耳根离开头部切口，右耳上沿还残留在头顶。现在把耳根延伸到头部后方，补全头顶弧面，将耳缘线条归入随耳转动的图层。耳朵保留原有转轴与折叠幅度，头部命中区和白边沿用修正后的轮廓。前肢与躯干美术不变。
- 移除原有两块耳根补丁，三端共享 67 条路径。新增 21 个折耳阶段与三种摆动状态下的耳根命中检查，以及竖耳、半折、完全折耳时关闭白边的像素检查。查看[耳根特写](screenshots/miao-ear-fold.png)与[原生动作图](screenshots/miao-self-drawn-poses.png)。
- 耳根检查、135 组迪莫 Swift/C++ 姿势、坐标、皮肤、闭眼、格式、更新入口及 macOS 通用版构建通过。已备份并覆盖安装，重启后签名与二进制一致性校验通过。独立工坊仓库缺失，跳过工坊同步检查。Windows / Linux 未实机运行。

### 迪莫伸展前肢时的躯干缺口（2026-12-17，未发布）

- 从参考图分离前肢时，上臂留下的缺口与肩部外缘相连，轮廓填洞无法封闭。现在先在躯干层补全两侧上臂遮住的区域，沿用腹部中央的蓝色阴影，清除前臂残留墨线。腕线以下保留原腹部曲线和后爪。三端共享美术源只改变躯干的四条路径，前肢与关节变换不变。
- 新增无贴纸描边的腹部不透明度检查，覆盖键鼠伸爪、半程和极限伸展。已查看[原生动作图](screenshots/miao-self-drawn-poses.png)与键鼠四格图。135 组迪莫 Swift/C++ 姿势、坐标、皮肤、闭眼、格式和更新入口检查通过。描摹检查分别使用 OpenCV 4.10（月亮伊布）和 5.1（迪莫）。macOS 通用版已备份旧版后覆盖安装并重启，签名与二进制一致性校验通过。Windows / Linux 未实机运行。

### 新增内置自绘角色「迪莫」（2026-12-17，未发布）

- 用户提供一张坐姿正面蓝色小猫图片（白底 JPG），按月亮伊布模式实现为内置自绘角色 `builtin:miao`：角色名三语「迪莫 / Dimo / Димо」，菜单、设置下拉框、托盘与右键皮肤菜单均已接入，并归入角色皮肤（不参与普通皮肤换肤/手柄/脚部彩蛋逻辑）。
- 参考图抠图为 `assets/references/miao-sitting-front.png`（1024×1024 RGBA，alpha 二值），映射到 200×210 美术空间（`S=204/833`、`CX=525`、`TOP=112`）。`scripts/build-miao-art.py` 用 OpenCV 调色板分类 + 几何分区描摹出 69 条路径（尾 6、躯干/胸毛 7、双耳各 6 + 耳根补丁 2、头 14、双眼 9 + 闭眼线 1、左右前肢上下段各 4、左右后爪并入躯干），写入 `shared/miao-art.json`（8590 条命令，约 158 KiB）；`--preview` 与参考图平均差 2.79/255、>40 像素差 1.30%。
- 腕线以下前爪、后爪与躯干底部在参考图中连成一片：改为按种子点取前爪填充连通域再向墨线外扩 1.5 单位且不越过相邻填充区，保证左右前肢下段只含各自前爪、后爪与躯干保持刚性。四爪全程外露，后爪恒用躯干变换。
- 伸爪帧躯干底部修正（用户反馈「暴露的躯干底部形状需要修改，后肢不动，前肢应随动作移动而非固定显示」）：原躯干底部桥接使用了含前爪的 `body_full`，把前爪像素并入躯干剪影，导致前肢伸出时前爪仍固定在中央、底部呈平板加缺口并带参考图手臂墨线。现改为仅在左右前爪掩膜范围内按 `BELLY_BOTTOM` 曲线补全躯干底部（中央贴合参考图拱线 197.5、两侧平滑下探到 203.6 并汇入后爪，待机前爪间缝隙不变），被前爪遮挡区域与原上臂走廊统一绘制干净底色、1.6 单位底部描边带与 4.5 单位下缘阴影，不再带入参考图手臂线条；后爪保持在原位，前爪只随前肢移动。
- `scripts/gen-miao.py` 生成 `Sources/MiaoArt.swift` 与 `shared/MiaoArt.hpp`（路径、颜色、左右肩部轮廓）；`shared/rig.json` 新增 `miao` 段并由 `scripts/gen-rig.py` 同步到 `shared/Rig.hpp`、`Sources/CatPhysics.swift`、`homepage/pet/renderer.js`、`homepage/pet/spec.js`（scale 1.08、outlineWidth 2.5、seatOffsetY 20、canvasGripY 140、头/眼/耳/尾枢轴、左右臂根/腕/爪、armMinStretch 0.85、armMaxStretch 3.6、armShoulderZone 14、armBendLimit 8、armShoulderBlend 4、reachDistance 9、keyboardGripU 0.67 等）。
- `shared/MiaoScene.hpp`（命名空间 `kuroumiao`）与 `Sources/MiaoRenderer.swift` 同构实现：`State::from(physics)` 读取共用键鼠视线/闭眼/睡眠/折耳/拎起状态；前臂为上段轴向分片等宽拉伸 + 下段爪部刚性的闭式解，静止时与描摹逐像素一致；`scene(pose, rimColor)` 输出 `whiteBack` 9 层、`whiteOnKeys` 4 层、睁眼 back 51 层 / 闭眼 42 层、front 16 层；贴纸白边先变换轮廓再恒等描边（宽度 `2*outlineWidth`），遵循 `whiteOutline` 与 `outlineColor`；眨眼按闭眼程度压缩眼裂并裁剪虹膜/瞳孔/高光，完全闭眼使用闭眼线，高光按 `glintTravelGain` 跟随视线。
- 三端接入：macOS `CatPhysics.swift`（枚举、名称、内置皮肤、`SkinSpec`）、`CatRenderer.swift`（握点、命中、拖拽手、指针/键盘变换、绘制分支、道具前景）、`AppDelegate.swift` / `OverlayWindow.swift` 眼睛配色；Windows `CatPhysics.hpp`（`Miao=11`、彩蛋排除）、`CatRenderer.hpp`（内置皮肤、`drawMiaoScene`、命中、握点、绘制分支）、`MiaoPainter.hpp`、`main.cpp`（名称、下拉框、菜单命令 `CMD_COAT_MIAO`、手臂伸展重绘判定）；Linux `CatPhysics.hpp`（`Miao=7`、彩蛋排除）、`CatRenderer.hpp`、`MiaoPainter.hpp`、`main.cpp`（名称、下拉框、菜单、脏检查）；共享 `shared/SkinSpec.hpp` 的 `isCharacterSkin()` 加入 `builtin:miao`。
- 测试与预览：新增 `tests/skins/miao_scene_test.cpp`（135 组姿势 TSV、层数、白边层与描边宽度、命中区、画布边界）；`tests/skins/main.swift` 新增迪莫渲染段（九状态帧、黄色耳尖/额纹像素、隐私闭眼时虹膜为 0、高光随视线偏移、白边新增 8540 像素与自定义描边色 +8782 琥珀像素、Swift/C++ 135 组变换与命中/握点比对）；`scripts/check-skins.sh` 接入迪莫生成与测试，`scripts/check-rig.sh` / `check-eye-closure.sh` / `check-gengar.sh` / `build.sh` 加入 Miao 源文件；生成 `docs/screenshots/miao-self-drawn-poses.png`、`miao-reference-vs-native.png`、`docs/skins/miao.png`，`docs/skins/lineup.png` 扩为六人，README 三语同步。
- 校验：`check-rig.sh`（1056 组 × C++/JS/Swift）、`check-eye-closure.sh`、`check-gengar.sh`、`check-no-updater.py`、`gen-rig.py --check`、`parse_test`、`update_verify_test`、`music_players_test`、`./build.sh`（Universal 双架构 + 签名）全部通过；`check-skins.sh` 的迪莫相关步骤全部 PASS（本机 OpenCV 5.1.0 对既有月亮伊布描摹有两处 1 条命令差异导致脚本第一步 `build-umbreon-art.py --check` 报陈旧，属既有环境差异，未改动 `shared/umbreon-art.json`）。Windows / Linux 未实机运行。**视觉验收仍需用户确认，不提前宣称达标。**

### 定制版恢复手动安装（2026-12-17，未发布）

- 12 月 14 日合并上游时恢复了 macOS 启动查版。此次移除 macOS 与 Linux 的启动检查、Linux 菜单检查入口，以及三端的更新器代码（含 Windows 未接入的检查与下载线程）。保留共享校验库和测试。
- 取消三端首次启动或版本变化时自动展示的本地日志，保留菜单入口。macOS 日志窗口标题改为「更新日志」。保留旧版窗口位置修复。
- 将定制版规则写入第一节和 `AGENTS.md`，增加上游更新入口检查。
- 三端入口扫描、坐标、皮肤（OpenCV 4.10）、闭眼、格式、更新校验测试、Windows MinGW 语法检查及 macOS 通用版构建通过。独立工坊仓库缺失，跳过工坊同步检查。macOS 已备份旧版、覆盖安装并重启，签名及二进制一致性校验通过。Windows / Linux 未实机运行。

### 月亮伊布眼睛还原（2026-12-16，未发布）

- 原描摹图中瞳孔与上眼睑相接，红色区域保留着原瞳孔和高光的缺口。看向侧面时，底层黑色从缺口露出，出现两枚瞳孔重叠的现象。沿坐姿参考图补齐红色眼底，用平滑曲线补全被遮挡的细长竖瞳，保留眼眶、眼位和原有配色。
- 三端沿用共用视线输入和瞳孔位移。高光按共享 `glintTravelGain=0.5` 跟随瞳孔。眨眼时用变化的眼睑轮廓裁切瞳孔和高光，保持它们自身的比例。完整闭眼沿用原闭眼线。
- [正视、侧视、斜视和半眨眼对比](screenshots/umbreon-eye-detail.png)。新增原生像素检查，对照两眼向左、居中、向右时的瞳孔宽度与位移。新增检查、135 组跨端姿势、坐标、皮肤、闭眼和格式检查通过。macOS 通用版已备份旧版后覆盖安装并重启，签名及二进制一致性校验通过。Windows / Linux 未实机运行。

### 月亮伊布再次放大（2026-12-16，未发布）

- 共享 `umbreon.scale` 从 1.07 调到 1.11，比上一版再放大约 3.7%。保持坐姿落点、拎起锚点和键鼠布局不变。[原生前后对比](screenshots/umbreon-enlarge.png)覆盖待机、键鼠同用、双键打字和拎起。中性头姿下拎起左右极限摆动时，耳尖白边仍在画布内。135 组跨端姿势、坐标、皮肤、闭眼及格式检查通过，macOS 通用版已备份旧版、覆盖安装并重启，签名及二进制一致性校验通过。Windows / Linux 未实机运行。

### 月亮伊布放大与下移（2026-12-16，未发布）

- 在 `shared/rig.json` 中把月亮伊布的 `scale` 从 1 调到 1.07，`seatOffsetY` 从 8 调到 20。放大以脚底为中心，坐姿肩点实际下移约 7.2 个画布单位。拎起时的 `canvasGripY` 从 120 调到 136，为摆动时的耳尖预留空间。三端由同一份参数生成，桌面键鼠尺寸、位置和手臂曲线算法沿用原值。
- [调整前后对比](screenshots/umbreon-scale-and-seat.png)包含待机、键鼠同用、双键打字和拎起。待机前爪搭在键盘上沿，鼠标居中时从肩点到爪心的距离由待机的约 2.12 倍降至 1.89 倍。135 组跨端姿势对照、坐标、皮肤、闭眼及皮肤格式检查通过。macOS 通用版已备份旧版后覆盖安装并重启，签名和二进制一致性校验通过。Windows / Linux 未实机运行。

### 月亮伊布握鼠标时的肩部外轮廓（2026-12-16，未发布）

- 上一轮将肩角完整划入前肢，但坐姿外缘本身有凸起，沿圆弧转动后仍会在胸口下方多拐一次。现在由 `scripts/gen-umbreon.py` 从左右前肢剪影和共享骨架提取外缘，向外伸手时用三次曲线匹配胸侧和前臂的切线。沿法线平移整个截面，保持臂宽，填色、黑线、贴纸白边和命中共同使用修正后的形状。金环与落爪位置保持原值。
- [伸手与握鼠标前后对比](screenshots/umbreon-mouse-shoulder.png)覆盖中段、鼠标偏右、居中及最左侧。待机帧与上一版逐像素一致。增加左右偏移和居中握鼠标三个姿势的实际前肢外轮廓检查，限制金环上方相邻线段的方向突变。135 组跨端姿势对照和坐标、皮肤、闭眼、格式检查通过。macOS 通用版已备份旧版后覆盖安装，签名、二进制一致性和重启确认通过。Windows / Linux 未实机运行。

### 月亮伊布肩角分区修正（2026-12-16，未发布）

- 上一轮只改了肩根弯曲，左右肩角仍留在躯干。按反馈把前肢分割上沿从美术坐标 143.3 提到 121，包含胸侧斜线、完整转角及外侧墨线。收窄背后的躯干遮挡区，伸手时不会留下第二份固定的肩角。
- 转动中心上移到 141.5，弧段覆盖肩部转角，弧段下方的金环保持刚性，伸缩集中在金环与腕部之间。待机保留原图坐姿，重新分割轮廓后边缘有少量像素差异。[肩角局部对比](screenshots/umbreon-shoulder-corner.png)包含待机、伸手中段、极限握鼠标和双键打字。
- 增加左右肩角归属和伸出检查，验证肩角在前肢内、在固定躯干外，伸出后仍在对应前肢的实际绘制路径内。135 组 Swift / C++ 姿势对照及坐标、皮肤、闭眼、格式检查通过。macOS 通用版已备份旧版后覆盖安装并重启，签名和二进制一致性校验通过。Windows / Linux 未实机运行。

### 月亮伊布肩根与胸口衔接（2026-12-16，未发布）

- 上一版前肢整体绕肩旋转，伸向鼠标时外侧墨线会斜插进胸口，打字时两条内侧线的起点也会偏移。现在肩根沿待机轮廓起笔，用一段与两侧相切的圆弧接入前臂。沿圆弧法线保留各截面宽度，金环整体移到圆弧之后，手腕与爪掌仍一起转向握点。命中检测使用对应的逆变换。
- [原生局部对比](screenshots/umbreon-shoulder-comparison.png)覆盖待机、伸向鼠标中段、鼠标最左侧及双键打字。待机帧逐像素一致。135 组 Swift / C++ 姿势对照通过，含肩根固定、弧段宽度和逆映射、金环刚性及腕部接缝检查。坐标、皮肤、闭眼和格式校验通过。macOS 通用版已备份旧版后覆盖安装并重启，签名及二进制一致性校验通过。Windows / Linux 共用场景已验证，未实机运行。

### 本地月亮伊布头颈与前肢修复（2026-12-16，未发布）

- 重新沿原图墨线分割前肢。此前按深色连通域取前腿，会把与外轮廓相接的金环挖掉。现在亮环和周围的墨线都归入对应前肢，覆盖此前将亮环固定在躯干的做法。后腿和外侧环保持坐姿。
- 下颌沿参考图延伸到下巴，鼻子、下巴描线和白边随头转动，颈部底色与阴影延伸到头后。移除伸手后留在两爪原位的白色矩形。
- 肩部绕同一支点旋转，金环到肩膀的距离固定。只在金环以下、腕部以上沿臂轴伸缩，手腕切口两端和爪掌一起旋转。键盘内的白边先画，再一次绘制完整前肢，避免键盘边缘横线。macOS 命中检测按左右臂分别取轮廓。
- 校验通过 90 组 Swift / C++ 姿势对照，新增下巴命中、金环位置与形状、手腕两侧接缝和白边检查。已查看 macOS 原生待机、转头、伸手中段、鼠标极限偏移、双键和拎起画面。坐标、皮肤、闭眼、皮肤格式及 Windows MinGW 语法检查通过。macOS 通用版已覆盖安装到 `/Applications/KuroCat.app` 并重启，签名校验通过，安装后的可执行文件与本次构建逐字节一致。Windows / Linux 未实机运行，独立工坊仓库缺失，跳过工坊文件同步检查。

### 本地月亮伊布重建（2026-12-15 ~ 12-16 · 早期迭代，未发布）

- 按用户「只能给1分」「整图移动完全错误，应改为坐姿模式」「和参考图不像啊」三次反馈，彻底放弃四足整图平移/旋转、旧 `.kurocat` 路线以及手工参数化的符号化坐姿草稿。
- **改为对坐姿参考图直接描摹拆分**：参考图 `assets/references/umbreon-sitting-front.png`（1024×1609 RGBA）。`scripts/build-umbreon-art.py` 用 OpenCV 按平涂调色板（body `#202325`、shadow `#131516`、ink `#000000`、ring `#E6C13C`、ring2 `#8A7424`、eye `#C92020`、glint `#FFFFFF`、nose `#94525A`）分割连通域，按头部/双耳/耳根补丁/颈部补丁/躯干/尾巴/左右前肢分区描摹成多边形路径，写入 `shared/umbreon-art.json`（49 条路径、约 2075 条命令）。映射 `S = 210/1606`、`CX = 511.5`，参考图 alpha bbox 映射到 200×210 美术空间。旧的 `scripts/extract-umbreon-art.py` 已删除。
- **分区与遮罩修正**：`HEAD_TOP` 在头顶区间用参考图实测值、区间外沿耳朵内缘；`head` 改为 `XX∈[60,140]`、`YY∈[HEAD_TOP, 104]`，删除 `HEAD_JAW`；`earL/earR` 条件 `YY < T`；`neck_patch` 扩为 `x∈[84.4,114.2]`、`y∈[88,104]` 随躯干绘制；耳根补丁 `ear_patch_L/R` 改为固定矩形放在头部空间；`torso_patch` 排除躯干自身墨线。解决抬耳/转头/折耳时头部两侧露出的黑色尖刺与白色缺口，`bodySilhouette`、左右 `EarSilhouette` 均只剩 1 条子路径。
- **前肢拆分与闭式求解**：按 `WRIST_CUT = 193.6` 把左右前肢拆为可轴向拉伸的上段与刚性爪部（`ArmUpper/LowerSilhouette/Shadow/Ink` 共 12 条路径）。Swift `Pose.arm` 与 C++ `Pose::arm` 用余弦定理闭式求解上段长度 `l` 与旋转 `psi/theta`，使上段末端与爪部切口严格重合（接缝误差 0），静止姿态严格恒等，爪心到肩距离受 `maxReach = sqrt(maxLen² + r² + 2·maxLen·r·cos(beta))` 约束。修复了迭代求解在静止点残留 0.36 误差的问题。
- **眼睛**：`eye_parts` 用红色块膨胀后的连通域 + 凸包选出瞳孔（最大内墨色分量），其余墨色为眼眶轮廓；`closed_lid(red, lift=2.6)` 沿红眼下边界上提生成闭眼弧线。渲染时闭眼描边 1.7；睁眼按 `sy = max(0.12, 1 - closure)` 纵向缩放，瞳孔与高光裁剪到眼眶路径内；半眨眼实测自然、瞳孔高光未溢出。
- `Sources/UmbreonRenderer.swift` 与 `shared/UmbreonScene.hpp` 重写为一一对应的描摹拆分实现：尾 6 层 → 躯干 7 层 → 耳根补丁 → 双耳绕耳根旋转 → 头 5 层 → 眼睛 → 前肢（front 层 12 层，绘制在键盘甲板之上）。后端层数睁眼 36、闭眼 29。绘制与命中共用最终变换；hitTest/hitZone 按头、双耳、躯干、尾巴、前肢上/下段分派。
- `shared/rig.json` 的 `umbreon` 段按描摹坐标重写并同步四端：scale=1.0、artCenterX=100、artSeatY=210、artGripX=100、artGripY=108、canvasGripY=120、headCenter=100/80、eyeY=84.73、leftEyeX=82.65、rightEyeX=116.05、earLeftPivot=77/60、earRightPivot=123/60、earFoldGain=0.42、tailPivot=120/156、tailWagGain=0.06、tailSleepAngle=0.22、armLeftRoot=91/148、armRightRoot=108/148、armLeftWrist=90.8/193.6、armRightWrist=107.9/193.6、armLeftPaw=88.43/201.53、armRightPaw=110.22/201.54、armMinStretch=0.8、armMaxStretch=2.0、sleepHeadDrop=6、sleepBodyDrop=2、breathBob=0.4、swayAngle=0.02、reachDistance=9 等。
- 修复 `scripts/gen-umbreon.py` 仍按旧结构遍历 `art.items()` 导致 `ValueError: t` 的问题，改为读取 `art["_palette"]` 与 `art["paths"]`。
- `tests/skins/umbreon_scene_test.cpp` 与 `tests/skins/main.swift` 重写为描摹拆分回归：90 组（raw × swing × sleep × action）Swift/C++ 12 个矩阵与左右爪目标一致、身体/道具刚性、层数（睁眼 36/闭眼 29、front 12）、上段宽度不变与拉伸范围、下段刚性、腕部切口重合、静止恒等、最大伸展、闭眼层判定、命中区域、画布边界、拎起颈后锚点；九状态原生预览与颜色断言（红眼像素、闭眼为 0、金环 > 1000）。
- 预览与文档：`docs/screenshots/umbreon-self-drawn-poses.png`（3×3 中文标签九状态动作表）与 `docs/screenshots/umbreon-reference-vs-native.png`（坐姿参考 vs 原生待机等比例对比）已用描摹版原生帧重制；待机与参考图平均差 1.01/255、>40 像素差仅 0.65%。
- 验证：`build-umbreon-art.py --check`、`gen-umbreon.py --check`、`gen-rig.py --check`、`check-rig.sh`、`check-skins.sh`、`check-eye-closure.sh`、`./build.sh`、Windows MinGW 主程序语法全部通过。**视觉验收仍需用户确认，不提前宣称达标。**

#### 白边与键鼠前肢优化（2026-12-16）

- **贴纸白边**：按用户「为月伊布皮肤包一层白边」反馈，参照谜拟丘实现。`shared/rig.json` 新增 `umbreon.outlineWidth=2.5`；Swift `UmbreonRenderer.scene` 与 C++ `kuroumbreon::scene(pose, rimColor)` 为尾、躯干、左右耳、头、左右前肢上/下段生成 `whiteBack` 9 层、前肢 4 层 `whiteOnKeys`，描边宽度 `2*outlineWidth`（轮廓先变换到世界坐标再以恒等变换描边，避免缩放变形）。绘制顺序：裁剪到画布减键盘甲板 → `whiteBack` → `back` → 恢复 → 拎起时画指针 → `front` → 键盘甲板内裁剪 → `whiteOnKeys` → 再画 `front`（爪子盖住键帽）。macOS `CatRenderer` 传入 `settings.whiteOutline` 与 `OutlineColor.nsColor(settings.outlineColor)`，Windows / Linux `drawUmbreonScene` 传 `kuro_outline::rgb24OrDefault(settings.outlineColor)`；`whiteOutline=false` 时无白边，待机主体内部像素不变。
- **键鼠前肢优化**：用户反馈「鼠标和键盘打字的手是有问题的」。`scripts/build-umbreon-art.py` 改为：前肢取非墨色连通域 + 墨线邻域 + 阴影，自 `ARM_TOP=143.3` 起整条归前肢；躯干取 `body_full & ~arms` 并用 `BELLY_TOP=160 / BELLY_BOTTOM=194 / BELLY_HALF=27` 的椭圆桥接成完整梨形（保留后腿金环与躯干外轮廓墨线），`torso_patch` 抠除前腿墨线（`erode 0.8` 防止露边）。前肢上段不再用 2×2 拉伸矩阵，改为轴向分片变形 `ArmTransform`（Swift / C++ 同构）：肩区 `[0, armShoulderZone]` 刚性，`[zone, zone+blend]` 二次平滑过渡，之后沿臂轴等宽线性拉伸，横向偏移保持不变；下段爪部仍只旋转平移，腕部切口与上段末端严格重合。`shared/rig.json` 调整 `armLeftRootX=90.5`、`armRightRootX=109.5`、`armRootY=148.5`、`armMaxStretch=4.0`，新增 `armShoulderZone=6.0`、`armShoulderBlend=12.0`，并 `gen-rig.py` 同步四端。命中检测上段用 `arm.inverseMap`、下段用 `arm.lower.inverse()`。
- **实测可达性**：握鼠标（基准与 ±14 偏移）、常规键位（L/A、K/D、M/空格、J/F、分号/G、握鼠标+右爪打字）爪心均精确到达目标；极端角落（escape/tab/触控板/数位板左下）在 `armMaxStretch=4.0` 处钳制（k≈3.5–5），避免手臂过度拉长。
- **回归与截图**：`tests/skins/umbreon_scene_test.cpp` 更新为新 TSV 列（10 个矩阵 + 两臂 12 字段）与白边层断言，新增 `whiteBack 9`、`whiteOnKeys 4`、`stroke=2*outlineWidth`、默认色 `0xFFFFFF`、自定义色 `0x1F2328`、肩区刚性、轴宽 1.0、腕部重合、逆映射回程、目标/钳制一致性；`tests/skins/main.swift` 同步列并新增 Swift 渲染断言（白边新增 7571 个白色边缘像素，自定义 `#E6A23C` 新增 7717 个琥珀像素）。重制 `umbreon-self-drawn-poses.png`、`umbreon-reference-vs-native.png`，新增 `umbreon-outline-and-arms.png`（深色底展示白边、握鼠标、打字与拎起）。`build-umbreon-art.py --preview` 平均差 1.00/255、>40 像素差 0.62%。校验：`check-skins.sh`、`gen-rig.py --check`、`check-rig.sh`、`check-eye-closure.sh`、`./build.sh`、Windows MinGW 语法全部通过。**视觉验收仍需用户确认。**

#### 四爪常在 · 金环随动 · 前爪白边修复（2026-12-16 下午）

- **撤销后爪收拢**：用户确认「后脚任何时候都不应该收起来，后脚应该一直展示」。移除上一轮的 `hindTuck` 收拢机制：rig 删除 `hindTuckInward`/`hindTuckUp`（四端同步），Swift/C++ 的 `Pose` 不再计算 `hindTuck`，渲染与命中检测中后爪恒用躯干变换（不平移）。后爪仍为独立部件（便于环绑定），绘制顺序改到躯干之后，四爪在所有姿态常驻可见。
- **金环随各自肢体**：参考图每侧两个金环（内侧亮环在前腿、外侧暗环在后腿）。美术新增 8 条环路径：`left/rightArmRing`、`left/rightArmRing2`、`left/rightHindPawRing`、`left/rightHindPawRing2`；躯干环保留作待机描边/填充基底。前肢环用 `ArmTransform.upperRigid()`（绕肩刚性旋转 ×0.35 阻尼）绘制在 front 层，保持椭圆不变形、不甩出轮廓，随上肢摆动；后爪环随后爪变换。待机逐像素与参考一致（平均差 1.20/255、>40 像素差 0.85%）。
- **前爪白边凹陷**：新增 `frontPawGap` 路径填在 whiteBack 末尾，补平两前爪之间白边的 V 形尖角待机底部呈平滑圆底。
- **校验**：`tests/skins/umbreon_scene_test.cpp` 更新层数为 back 睁眼 46 / 闭眼 39、front 16、whiteBack 12（含 gap 填充层，stroke 断言跳过 fill 层）、移除 `hindTuck` 断言与 TSV 列；`tests/skins/main.swift` 同步 TSV。白边新增 7633 像素、自定义色 +7773 琥珀像素。`check-skins.sh`（23 项 PASS）、`gen-rig.py --check`、`check-rig.sh`、`check-eye-closure.sh`、`build.sh`、Windows MinGW 语法全部通过。三张截图重制。**视觉验收仍需用户确认。**

#### 金环归属纠正 · 头身衔接 · 前肢伸展修复（2026-12-16 傍晚）

- **根因诊断**：用户反馈「头和身体衔接异常，前肢伸展不自然，鼠标/打字时前肢圆环乱跑」。逐像素复查参考图 `umbreon-sitting-front.png` 腿部特写确认：`left/rightArmRing` 那两条明亮 C 形环实际落在 `bodySilhouette` 内（17/17、18/18 个采样点），是**两侧鼓起后腿（胯部）上的环**，中间两条直前腿在参考图里根本没有环；此前把这两条环绑到会伸缩的前肢上，是「环乱跑/消失」的真正根因，而非变换补偿问题。
- **金环固定到躯干**：`left/rightArmRing`（及空的 `Ring2`）改为恒用躯干变换 `bodyT` / C++ `world` 绘制在 front 层，参考图对应关系正确且任何姿态都不脱离、不变形、不被伸出的前肢遮掉；后爪环保留随后爪。删除 C++ `ArmTransform::upperRigid()`。
- **前肢伸展自然**：`WRIST_CUT` 从实验值 182 恢复 193.6（环 y∈[158,177] 完整归上段）；Swift/C++ 前肢形变统一为短刚性肩区 `zone=min(armShoulderZone, restLen·0.25)` + 短混合 `blend=2`，之后沿臂轴拉伸（`shaftScale` 用带 zone 补偿公式，保证腕切口 `warp(restLen)=shaftLen` 严格重合）。整条前肢从胸口到爪平滑连续，消除「粗腿残留 + 细长腿」断裂与腿根尖角。
- **头身衔接**：美术新增 `headRim` 路径（43 条 headSilhouette 去掉下巴底边，只留外露轮廓，65 paths）；Swift/C++ 的白色描边层改用 `headRim` 而非 `headSilhouette`，转头/歪头/俯仰时不再有白色楔形切入颈部，待机下巴弧线与参考图保持一致。
- **校验与重制**：`build-umbreon-art.py --check`、`gen-rig.py --check`、`gen-umbreon` 幂等、`check-rig.sh`、`check-eye-closure.sh`、`check-skins.sh`（含「90 组 Swift/C++ 部件、split-limb、拎起、道具变换一致」「32 组极限转头/打字不改脸」等全部 PASS）、`./build.sh`、Windows MinGW 语法检查全部通过。三张截图重制。**视觉验收仍需用户确认。**

#### 后爪收拢 · 头颈衔接 · 前臂白缝修复（2026-12-16）

- **后爪拆分与收拢**：用户反馈「手还是不对，你没发现会有4个手吗？而且头和身体的衔接也异常了」。`scripts/build-umbreon-art.py` 新增 `HIND_PAW_SEEDS` / `HIND_PAW_TOP=191`，把左右后爪从躯干拆为独立路径 `left/rightHindPawSilhouette/Shadow/Ink`（各 3 条，美术路径 49→55 条）；`shared/rig.json` 新增 `hindTuckInward=8.0`、`hindTuckUp=25.0` 并 `gen-rig.py` 同步四端。渲染顺序：尾 → 后爪（躯干之后、躯干之前）→ 躯干 → 耳 → 头 → 眼 → 前肢；`pose.hindTuck` 取两前爪 `reachAmount` 的最大值（待机/睡眠/拎起 0，打字/握鼠标/伸爪 1），后爪平移 `(±tuck, -25·tuck)` 后（含白边描边）完全藏入躯干，只露两只工作前爪；待机保持参考图四爪。`hitTest` / `hitZone` 按收拢偏移检测后爪。
- **头颈衔接**：`torso_core` 增加 `neck_ext`（头后颈柱：`x∈[85.5,113.2]`、`y∈[90,104]` 与头部遮罩交集），让躯干在头后向上延伸覆盖颈部，转头、歪头、俯仰、睡眠低头时不再露出头部白边楔形；`neckPatch` / 躯干填充同步更新。
- **躯干圆润底部**：此前 `bridge` 仅覆盖窄腹部，前肢移开后躯干底部残留被前肢/后爪挖出的缺口与直线切边（`bodySilhouette` 甚至断成 2 段）。改为超椭圆底桥（`BELLY_CENTER_Y=164`、`BELLY_HALF=31`、`BELLY_DEPTH=31`、`BELLY_POWER=6`，自 `ARM_TOP` 起，`& (body_full | 中心缝隙)`），`bodySilhouette` 恢复单一完整轮廓；待机时底桥仍被前肢与后爪遮挡，待机与参考图平均差 1.02/255、>40 像素差 0.62%。
- **前臂内部白缝**：握鼠标/打字时前臂上段填充内部出现一条透明细缝（露出后方白边）。原因是肩区混合段为非线性变形，长直线边只映射端点形成弦线，与密集采样的墨线分离。Swift `ArmTransform.mapPath` 与 C++ `ArmTransform::mapPath` 改为先按 ≤2.0 美术单位细分直线段再映射（静止仍严格恒等，90 组 Swift/C++ 变换一致通过），移除不再使用的 `warped`。
- **回归与截图**：`tests/skins/umbreon_scene_test.cpp` 更新 `whiteBack 11`、`back` 层数（睁眼 42 / 闭眼 35，含后爪 6 层）、新增 `hindTuck` 断言与 TSV 列、后爪边界检查；`tests/skins/main.swift` 同步 `hindTuck` 列（白边新增 7556 像素、自定义描边色新增 7696 琥珀像素）。重制 `umbreon-self-drawn-poses.png`、`umbreon-reference-vs-native.png`、`umbreon-outline-and-arms.png`（待机/握鼠标/握鼠标+打字/打字 K·D/打字 M·空格/拎起）。校验：`check-skins.sh`、`gen-rig.py --check`、`check-rig.sh`、`check-eye-closure.sh`、`./build.sh`、Windows MinGW 语法全部通过。**视觉验收仍需用户确认。**

### 本地合并（2026-12-14 · 基于 `v1.8.2`，未单独发版）

- **合入原版工程 `v1.8.0` ~ `v1.8.2`**：以 `upstream/main`（`chanke17/KuroCat`）为原版，将 33 个提交（插件市场 `.kuroplugin` v1、统一资产拖放 `.kuroplugin/.kurocat/.kurokb`、Windows/Linux 圆角键盘与三端可选描边色、SHA-256SUMS/GitHub 302 更新回退通道、Linux udev 规则与 X11/AT-SPI 加固、macOS Now Playing 停播清零等）合并进本地自定义分支。解决 11 处冲突时守住第一节全部红线：保留本地皮肤（耿鬼 / 谜拟丘 / 哆啦 A 梦 / 皮卡丘 / 月亮伊布）、谜拟丘直臂打字与鼠标握持、Windows 原位跟手 scruff 拖拽、圆角键盘同时保留 `keyboardDeck` 皮肤支持、Linux 脏检查保留 gengar/mimikyu 头部与影子手判定。补齐自动合并遗漏的更新器状态属性、`CryptoKit/Security` 导入与三个辅助函数，去除重复 `isVersion`。必测与 `./build.sh`（Universal 双架构 + 签名）全部通过；本机备份旧版（`/tmp/KuroCat.app.backup-upstreamMerge-20261214-175327`，旧二进制 SHA-256 `772f2a0c…6c0ce`）后覆盖安装 `/Applications/KuroCat.app`（新二进制 SHA-256 `8ab6fb2e…b66069`），验签通过并已重启（PID 67382）。

### `v1.8.2`（2026-12-14）

- **端内更新彻底摆脱 `api.github.com` 403/429 限流（#153，三端 + 发布流水线）**：
  - 发布流水线（`.github/workflows/build.yml`）在打包后自动生成并校验涵盖全部 7 份官方构建产物的 `SHA256SUMS.txt` 并随 GitHub Release 一并上传；
  - 共享校验层（`shared/UpdateVerify.hpp`）与三端更新器（`Sources/AppDelegate.swift`、`windows/src/main.cpp`、`linux/src/main.cpp`）新增不限流 GitHub 官方回退通道：当 `api.github.com/repos/chanke17/KuroCat/releases/latest` 因 403/429 限流或异常失败时，自动向 `https://github.com/chanke17/KuroCat/releases/latest` 发起禁止跟随跳转的 HTTPS 请求解析 301/302 `Location` 标签，再拉取对应官方 `SHA256SUMS.txt`（64 KB 上限、严格格式与冲突拒绝）获取权威 SHA-256，依旧优先从 `kurocat.cc` 国内镜像下载并在哈希验签通过后原地升级（GitHub 全链路不可达时降级至 `kurocat.cc/download/download-manifest.json` 仅提示不自动安装），完整补齐 `tests/update-verify/update_verify_test.cpp`。
- **大小写不敏感卷插件覆盖升级防误删（#152，三端）**：在 `Sources/PluginManager.swift` 与 `shared/PluginLibrary.hpp` 新增跨平台底层文件同一性校验（macOS `fileResourceIdentifierKey` / inode、POSIX `(st_dev, st_ino)`、Windows `GetFileInformationByHandle`），在 APFS / NTFS 上覆盖升级仅大小写不同的 `.kuroplugin` 别名文件时先安全隔离至 `.casebak` 临时备份（写入失败可回滚）并在清理旧路径前强制校验非同一底层文件，彻底杜绝新写入插件被误删。
- **Linux X11 切窗去重与密码框焦点 AT-SPI 权威复核（#152，Linux）**：抽出纯 C++17 `shared/PasswordFocusState.hpp` 状态机，`linux/src/main.cpp` 精确读取 `_NET_ACTIVE_WINDOW` `Window` ID 并过滤同窗口重复/瞬态失败通知；`linux/src/PasswordFocus.hpp` 在真正切窗撞上 AT-SPI `GetRole` 在途或宽限期事件时，通过 AT-SPI `GetState` 权威复核 `ATSPI_STATE_FOCUSED`（并区分瞬态 IPC 失败与真实失焦，带有限重试），兼顾防漏判密码保护与切窗及时复位；同步扩充 `tests/plugin-format/plugin_test.cpp` 回归测试。

### `v1.8.1`（2026-12-14）

- **三端统一拖放安装 `.kuroplugin` 插件与接收光环（#148 / #147，三端）**：新增统一跨端资产拖放路由 `KuroDropRouter`（`shared/AssetDrop.hpp`、`Sources/AssetDrop.swift`），支持将 `.kuroplugin` / `.kuroplugin.json`（以及 `.kurocat`、`.kurokb`、预留 `.kuroacc`）直接拖到小猫身上安装：轻量文件头嗅探（≤ 4 KB）、单批 16 文件上限、512 KB 插件硬上限、原子覆盖升级自动保留/迁移用户配置（校验失败绝不破坏健康插件）、非阻塞单文件/批量合并提示与无依赖三端零空闲开销悬停接收光环（`DropHoverState` / `drawDropHoverOverlay`）；同步注册 macOS `Resources/Info.plist` `.kuroplugin` 文件类型与冷启动 `application(_:open:)` 队列，并放行 Windows 管理员权限下 UIPI 拖放消息（`WM_DROPFILES` / `WM_COPYDATA` / `0x0049`）与非提权 `IDropTarget`。新增 `tests/asset-drop/asset_drop_test.cpp` 并接入 CI。
- **全部 7 款官方插件深度打磨、原生番茄钟原位调时与全局防碰撞（#147 / #148，三端）**：
  - **番茄钟（`pomodoro-timer`）**：Windows / Linux 原生层新增原位极简调时抽屉（支持专注/休息切换、`-5m`/`+5m` 步进、`15/25/45/60m` 与 `5/10/15/30m` 快捷预设、专注→倒计时→正计时模式循环）与悬停滚轮直调（±1 分钟 / Shift ±5 分钟），修改配置即刻实时生效（含暂停态）并写入 `plugins-state.json` 持久化，同时保持静态空闲 0 FPS 重绘；macOS `pomoTimer` 空闲/暂停零唤醒并修复配置同步。
  - **其余 6 款官方插件**：统一对齐视觉与运行时加固——连击特效（`typing-combo-fx`，4 种粒子几何、≤64 粒子软上限、30/50 里程碑辉光及全端一致修饰键过滤）、Caps Lock 指示器（`caps-lock-indicator`，3 种视觉风格、默认静默与系统权威状态同步）、隐私捂眼（`paw-cover-privacy`，切窗/唤醒立即复位杜绝捂眼滞留、实色隐私护盾与双层波纹）、悬停半透（`hover-transparent`，低干扰右下角胶囊、编辑/拖拽/弹窗/OBS 隐藏自动清空）、换肤剧场（`skin-swap-theater`，深棕丝绒幕布 + 暖金内框、启动同步初始皮肤）、前台应用心情（`app-focus-mood`，严格权限门控 + 三端纯事件驱动且禁用时零开销、绝不读取窗口标题、右下角语义色点），并补齐全局角落防碰撞堆叠。
- **官网与文档同步（#143 / #144 / #145 / #146）**：端内更新镜像与隐私文档对齐 `kurocat.cc`、官网上线顶部「Stop Asian Hate · 记住梁杰财（Jackie Liang）」飞机拖横幅与双语行动指南弹窗，并补齐 OS 元数据 `.gitignore`。

### `v1.8.0`（2026-12-12）

- **桌面端 `.kuroplugin` v1 插件市场支持（#139，三端）**：在零新增外部重型依赖前提下三端同步落地 `.kuroplugin` v1 插件解析、白名单权限治理、静态安全检查与「插件」右键/托盘子菜单（支持导入、启用/停用、管理、打开目录及跳转 `workshop.kurocat.cc/#plugins`）；macOS 搭载沙箱 `WKWebView` 宿主机（支持全部 7 款官方插件及合规第三方插件），Windows / Linux 提供轻量原生运行时加速官方插件；三端增量补齐双爪捂眼/偷瞄、悬停半透与情绪姿态协议，未安装插件时零额外开销，新增 `tests/plugin-format/plugin_test.cpp` 接入 CI。
- **Windows / Linux 圆角键盘与三端可选外描边色（#138，三端）**：Windows 与 Linux 键盘阴影、底座、面板及键帽全面升级为与 macOS 一致的抗锯齿圆角四边形；三端保留 `whiteOutline` 向后兼容并新增 `outlineColor` 配置键（`#RRGGBB` 严格校验与 `#FFFFFF` 回退），在「设置 → 外观」集成 5 枚精选对比色点与原生系统颜色选择器，覆盖全姿态外描边（经典黑猫坐姿内部腿缝白线独立保留），新增 `tests/outline-color/outline_color_test.cpp` 与像素回归测试。
- **稳定性、渲染与平台修复**：
  - **自定义皮肤接缝修复（#125 / #136，三端）**：修复自定义皮肤抬头和打字时脖子、肩部、手腕连接处出现白色空白色块的问题（修复 `drawLimb` 贴图裁剪环绕抵消、补齐 macOS `drawSmoothPawOverlay` 起点延伸、统一三端肩帽透明渐显并增加 `jawBodyPath` 上移与 `body`/`head` 贴图边界外延）。
  - **Windows 跨屏拖动捕获加固（#123 / #135）**：拆分 `WM_CANCELMODE` 与 `WM_CAPTURECHANGED`，仅在安全条件下通过延迟消息 `WM_RECOVER_DRAG_CAPTURE` 恢复捕获（带防循环上限），失活/切窗/锁屏时立即收尾保存。
  - **macOS Now Playing 耳机滞留修复（#130 / #132 / #140）**：改用非阻塞单次 POSIX `Darwin.read` 消费 `stream` 输出、播放态每 4 秒权威快照收敛并补齐 EOF/异常清理与 `generation` 代际隔离，并在 #140 以 `terminationHandler` + 信号量替代快照读取线程中的 `Process.waitUntilExit()` 消除后台 GCD 线程偶发卡滞；新增 `scripts/check-now-playing.sh` 接入 CI。
  - **Linux / Wayland evdev 权限与状态可见性（#124 / #134）**：新增最小授权 `linux/99-kurocat-input-uaccess.rules` 并纳入 `.deb` 包与 `install.sh --with-input-access`，修复 Wayland 缺权限时的误报状态并提供免重启重试与一次性提示。
  - **全端精简清理（#133）**：移除三端无引用死代码、重复 UI 入口与零引用冗余资源。

### `v1.7.3`（2026-12-04）

- **Windows 构建修复与安装包重建（2026-12-10）**：恢复 `windows/src/main.cpp` 中按键音效使用的 `isWideKeySound()` 判定函数（空格 / 回车 / 退格 / 左右 Shift / Caps Lock 使用宽键音色），修复合并后项目中该函数缺失导致 Windows 端无法编译的问题；行为与 v1.7.0 原实现一致，其他逻辑未改。本机重新交叉编译并打包 `dist/KuroCat-1.7.3-Windows-x64-Setup.exe` 与 `dist/KuroCat-1.7.3-macOS-Universal.dmg`，并清理旧版 1.3.7 / 1.4.7 产物。
- **哆啦 A 梦转头圆润度（2026-12-08）**：按反馈优化左右转头时头部「不像球、像扁片」的观感。用户明确要求**不使用阴影 / 明暗渐变**。改用官方多视角参考图（2017 角色设定三视图 `doraemon-ref-official-turnaround-2017.png`、侧面画法对照 `doraemon-ref-multiview.png`）核对规律：头壳轮廓保持正圆不压窄，白脸是球面前侧的一块，随转头收窄并让蓝色头壳露出。最终在共享 `rig.json` 新增 `characterDrag.doraemon.faceYawSqueeze: 0.4`，在球面投影**之前**按偏航收窄白脸横向坐标（深度与五官间距随之变化，避免投影后压扁导致白脸变尖），`faceDepth` 回到 25 以保持低头自然；两端 `FaceSurface.project` 同步实现。白脸保持纯白、无阴影；正面帧与修改前逐像素一致；头壳宽高、下巴与项圈衔接、铃铛遮挡和拎起姿态未改动。（实验过的 `faceDepth=16`、球面阴影、投影后压扁均因效果不佳或用户拒绝而撤销。）随后按用户提供的 `Doraemon Shimeji` 手绘素材（`~/Documents/Mine/Doraemon Shimeji/img/Doraemon/`）尝试加大正面额头拱线并微调眼睛位置，但用户指出「正面明显和官方设计图不符」，遂**完整回退**该静态造型改动：mask 额头顶点恢复 38.3、眼睛恢复 y=23.4/瞳孔 y=34.4，正面帧经实测与官方基线逐像素一致。最终只保留 `faceYawSqueeze=0.4` 的转头收拢。1056 组坐标、旧皮肤、闭眼、皮肤格式、更新校验与 macOS arm64 / x86_64 通用版构建全部通过，已覆盖安装到 `/Applications/KuroCat.app` 并重启（最终备份 `/tmp/KuroCat.app.backup-foreheadRevert-20261208-212539`，最终 MD5 `f583f23805c089321dd376e4019d5ff5`）。Windows 由同一参数源同步，GUI 未在本机运行。转头预览见 `docs/screenshots/doraemon-turn-squeeze.png`。
- **哆啦 A 梦脸部去淡蓝（2026-12-09）**：按反馈去除脸部「淡淡的蓝色阴影」。白脸原用径向渐变，中心纯白、外缘淡蓝（macOS `faceEdge` 0.85/0.92/0.96、Windows `Color edge(217,235,245)`），使脸颊与下巴带淡蓝。把两端外缘色都改为纯白（macOS `faceEdge` 1/1/1、Windows `Color edge(255,255,255)`），脸部成为均匀纯白；五官、轮廓、转头收拢几何、正面造型全部不变。像素抽样：近白偏蓝像素由 35916 降到 4（仅抗锯齿残留），最大 B−R 差由 29 降到 4。三端坐标/皮肤/闭眼/皮肤格式/更新校验与 macOS arm64 / x86_64 通用版构建全部通过，已覆盖安装并重启（备份 `/tmp/KuroCat.app.backup-pureWhite-20261209-102954`，旧 MD5 `f583f23805c089321dd376e4019d5ff5`，新 MD5 `2e7158f9c6c05421575f4f55d04afd5c`，签名有效、版本 1.7.3）。Linux / 官网无该角色，无需同步。前后对比见 `docs/screenshots/doraemon-face-pure-white.png`。
- **哆啦 A 梦转头中央凸起修复（2026-12-09）**：按反馈优化「转头时中间突出不明显、圆形感不足」。定位到几何根因：`FaceSurface.project` 原先**先收窄再算深度**，收窄把白脸边缘的横向坐标拉小，边缘深度被抬到接近中央（约 17.8 vs 25），中央与边缘的球面位移差被抹平，整张脸近似整体平移。改为深度使用**未收窄**的球面坐标（中央保持最深），收窄只作用于横向位置，并把 `faceDepth` 由 25 调为 30；两端同步。正面帧不受影响（yaw=0 时收窄与深度位移均为零）。另实验过中心额外凸起、减小横向半径、鼻子单独加深、透视撑开等方案，均因变形过度或鼻子飘离而撤销，只保留最干净的深度顺序修复。1056 组坐标、皮肤（含 18 个极限角度鼻子/嘴可见、9 个脸颊点不透明白）、闭眼、格式、更新校验与 macOS 通用版构建全部通过，已覆盖安装并重启（备份 `/tmp/KuroCat.app.backup-bulge-20261209-105025`，旧 MD5 `2e7158f9c6c05421575f4f55d04afd5c`，新 MD5 `7d37244cef07ef7c14fc7dbf69ab20fa`，版本 1.7.3）。Windows 同步，GUI 未在本机运行。对比见 `docs/screenshots/doraemon-turn-bulge-fix.png`。
- **哆啦 A 梦蓝壳轻微球面收窄（2026-12-09）**：按反馈让蓝壳随转头做轻微球面透视。蓝壳是预渲染位图（`Resources/Doraemon/head.png`，纯蓝色圆 + 黑轮廓），原先只做平移/旋转，看起来像平面卡片。尝试过三种方案：(1) 改矢量路径按球面投影——因 `doraemonFaceShell` 路径与位图在下巴处尺寸不一致（路径到 81.7、位图到 77.5）会改动正面，撤销；(2) 位图竖条切片透视——外扩出界，撤销；(3) 中线分半非对称缩放——中线出现接缝/折角，撤销。最终采用**整体横向轻微收窄**：转头时以蓝壳中心为原点横向缩放 `1 - 0.12·|yaw|·(1-lift)`，`yaw=0` 时为 1（正面逐像素不变），只收窄不外扩、无接缝。这是球体投影宽度的 2D 近似（球转动时可见宽度 ∝ cos yaw），比原来的刚性平移多一点球感，但不是完整 3D 透视。两端同步（macOS 在 `drawSprite(head)` 前临时 scale，Windows 在 `head.draw` 前临时 `ScaleTransform`，均不影响白脸）。1056 组坐标、皮肤、闭眼、格式、更新校验与 macOS 通用版构建全部通过，已覆盖安装并重启（备份 `/tmp/KuroCat.app.backup-shellnarrow-20261209-114158`，旧 MD5 `7d37244cef07ef7c14fc7dbf69ab20fa`，新 MD5 `552d8cebc3985ef847f9c16ad4c93a9e`，版本 1.7.3）。对比见 `docs/screenshots/doraemon-shell-narrow.png`。
- **哆啦 A 梦转头回到「只压白脸」（2026-12-09）**：上一版蓝壳整体横向收窄 12% 被反馈「效果很差」，遂回退该改动。期间排查到一个真实 bug：先做的「整体变窄变高」方案把缩放挂在 `pose.head` **之后**，此时头已被平移走，仍用画布坐标 `(64,47)` 作缩放中心，整个头被拉偏压扁——用户看到的「转头都变扁了」即此。修正为在 `pose.head` **之前**（头的局部坐标）缩放后才正常。随后用四方向对比图（`docs/screenshots/doraemon-turn-4ways.png`：A 只压白脸 / B 白脸大幅压缩 / C 头整体变窄变高 / D 折中）让用户选择，用户先选 **A：只压白脸、蓝色头壳轮廓保持正圆**（`faceYawSqueeze=0.18`、`faceYawGain=0.55`），随后改用 **B：白脸大幅压缩 + 大幅偏移**，最终把 `characterDrag.doraemon` 定为 `faceYawSqueeze=0.32`、`faceYawGain=0.75`、`faceDepth=38.6`，`ballNarrow` / `ballTall` / `facePerspective` 全部归零，并清理掉整体缩放、`Pose.shellYaw`、透视用的 `yawAngle` / `pitchAngle` 等死代码。几何依据：球体绕垂直轴自转时轮廓宽度不变，转动感只能来自表面——白脸向转向侧收窄（squeeze）并由最靠近观察者的中心带动横向位移（`sinYaw * depth`），头壳保持正圆不动。正面 `yaw=0` 时 squeeze 与位移均为零，逐像素不变。1056 组坐标、皮肤、闭眼、格式、更新校验与 macOS arm64 / x86_64 通用版构建全部通过，已覆盖安装并重启（先装 A：备份 `/tmp/KuroCat.app.backup-faceA-20261209-134937`、MD5 `98352f34bd0bf921279516bd35694e36`；后改 B：备份 `/tmp/KuroCat.app.backup-faceB-20261209-135303`、新 MD5 `cd3adb5020dd71717be8cf659f699df5`；签名有效、版本 1.7.3）。方案 B 预览见 `docs/screenshots/doraemon-turn-faceB.png`。Windows 端 `FaceSurface::project` 与 Swift 实现一致、参数同源，GUI 未在本机运行。
- **谜拟丘眼神跟随增强（2026-12-08）**：设定上布身真眼才是谜拟丘的眼睛，脸部两只只是伪装上的涂鸦，因此只放大布身真眼跟随共用键鼠视线的绘制位移。左右 `bellyGazeX=5.0`、向上 `bellyGazeY=3.6`；向下（含打字看键盘）单独加大到 `bellyGazeDownY=9.0`，因为原先下看和打字时方向仍不明显。脸部涂鸦眼、腮红、嘴、头部和布身轮廓保持原有规则，`headDepth` 未改。共用键鼠视线、打字/键鼠同用/停键恢复的行为没有改动，中性视线画面逐像素不变，向上看位移也未变。270 组跨端姿势新增布身真眼变换矩阵对照，9 个视线方向检查真眼位移阈值、真眼仍在布轮廓内，另用真实打字视线 `gaze.y≈0.78` 检查下看位移，并验证脸部涂鸦眼矩阵不受视线影响。动作、剪影、眼睛形状、白边、携带、输入循环、坐标、皮肤、闭眼、格式与更新校验全部通过；macOS 通用版构建通过。原生渲染中布身两眼左右位移约由 3.5 px 增至 10 px，低头位移在上一版基础上再增约 8.6 px（2x 预览）。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。前后四方向对照见 `docs/screenshots/mimikyu-gaze-comparison.png`。
- **谜拟丘阴影重做（2026-12-07）**：按用户提供的参考图重做布料明暗，并按要求与参考图逐像素对齐。参考图只有两种布色——棕褐 `#A29476` 与奶油 `#D5CDAC`，因此撤掉上一版的多档渐变方案（`FillGradient` 与三端渐变原语一并回退），改回纯色平涂：整只布偶先铺棕褐，脸部再叠一块**内缩的奶油盆形**（左侧与左下留出棕褐窄边，右脸颊保持棕褐），身体叠一块**奶油圆顶腹部**，领口因此自然留下一道棕褐带。边界位置由参考图的 50% 混色点实测得出（脸界近乎水平于 `y≈141`，到 `x≈126` 后下探到 `y≈153`；圆顶最高点在 `x≈90, y≈196`），换算用 `assets/references/mimikyu-reference-contours.json` 的固定等比对齐（1 美术单位 = 3.5 参考像素）。按用户要求**边界不做模糊处理**，两色之间是干净的硬边（只有 1 像素抗锯齿），不加描边色阶、不加渐变。绘制顺序改为先铺底色、再铺奶油、最后描墨线，避免奶油盖掉轮廓内半宽。绘制源仍是 `shared/mimikyu-art.json` 单源生成。奶油区与参考图重合 IoU 0.87（差异集中在腮红涂鸦与背景光晕处）；270 组跨端姿势、剪影与眼睛阈值、3618 组拎起/放下、皮肤/坐标/闭眼/格式回归全部通过；`docs/screenshots/mimikyu-character.png`、`mimikyu-actions.png` 已更新，头部对照见 `docs/screenshots/mimikyu-cloth-shading-comparison.png`。

- **谜拟丘改名（2026-12-07）**：三端显示名由「谜拟丘（手绘）」统一为「谜拟丘」，英文 `Mimikyu`、俄文 `Мимикью`。macOS 的 `CatCoatTheme` 用 `rawValue` 作持久化键，新增 `CatCoatTheme.saved(_:)` 兼容旧值，已保存的选择不会回落到经典黑猫；Windows / Linux 存的是枚举数值，只改显示文案。

- **合并原版 `202bcc3`（v1.7.3）**：纳入 v1.7.0–v1.7.3 的机械立体键帽、红/茶/青/麻将键音与呼噜白噪音、系统「正在播放」耳机检测（`shared/music-players.json` + macOS `mediaremote-adapter`、Windows SMTC、Linux MPRIS）、密码框自动闭眼、macOS 触控板模式、Windows 自绘设置与跨 DPI 拖拽、Linux PangoCairo 字形回退，并移除 v1.7.2 的实验性「贴边扒边」（含升级复位）。三端保留哆啦 A 梦 / 皮卡丘 / 耿鬼、拎起时后颈对齐与本地手动更新策略。
- 修复 `build.sh` 签名身份解析：改为按证书 SHA-1 哈希选择，避免钥匙串内同名「Apple Development」证书触发 `ambiguous` 而退回 ad-hoc 签名。
- 修复回归测试夹具：`tests/trackpad/main.swift` 与 `tests/gengar/main.swift` 的 `RenderSettings` 桩补 `alwaysHunt` / `characterCoat` / `trackpadMode`，`scripts/check-skins.sh` 的触控板用例补入角色渲染器源文件。
- **合并远端手绘皮肤分支（2026-12-07）**：把 `origin/main`（`ca2480d`，手绘谜拟丘与跨端皮肤渲染优化）并入本地 `v1.7.3` 主线，保留 `v1.7.0`–`v1.7.3` 全部功能与本地哆啦 A 梦 / 皮卡丘 / 耿鬼改动。共解决 9 处冲突：六处版本号统一为 `1.7.3`；Windows `CatRenderer` 同时保留喷枪印章缓存（`ScratchBitmapSlot`）与谜拟丘场景绘制；网页尾巴前后层级在保留手柄模式判断的前提下接入长尾入睡规则。

### 本地手绘皮肤线（原 `v1.6.4` 分支，2026-12-01 ~ 2026-12-05，已并入主线）

- **清理未发布手绘皮肤（2026-12-05）**：按用户要求移除一款停用造型的三端内置入口、枚举、渲染与命中分支、携带动画、专用骨架参数、生成器、绘制源、参考描摹、测试及预览，共清理 42 个专用路径，并移除对应旧规则、进度条目和开发记录。重新生成三端与网页坐标常量，源码及新可执行文件中的专用标识扫描均为零。Windows / Linux 内置列表收紧且不保留空位，旧版谜拟丘选择可继续读取。135 张谜拟丘动作图与清理前逐像素一致；270 组跨端姿势、3780 组逐键直臂、3618 组抬起 / 放下、2502 组鼠标握姿、共用视线、遮挡及边界检查通过。1056 组坐标、旧皮肤、闭眼、格式和更新校验通过；macOS arm64 / x86_64 通用版及稳定签名通过，已覆盖安装 `/Applications/KuroCat.app` 并重启，当前谜拟丘显示正常。安装后二进制 SHA-256 与构建一致；偏好中无停用造型选择残留。Windows / Linux 源码已同步，GUI 未在本机运行。

- **优化谜拟丘拎起时的鼠标握姿（2026-12-05）**：原先鼠标手的携带位置偏高且偏外，手掌随横向前臂转动，与鼠标长轴脱节。新增独立鼠标携带手位 `mouseHangingWristX=36` / `mouseHangingWristY=278`，下移并略向内收；额外携带旋转减为 `mouseCarryAngle=0.28`。抓握准备阶段平滑调整前臂末端切线，使手腕和手指沿鼠标自身长轴衔接，携带后继续共享握点；放下沿同一姿势返回。允许鼠标叠在键盘前方，保留键盘下移及身体间隙、数位板原轨迹和固定臂宽。参数由 `shared/rig.json` 单源生成，Swift 与 Windows / Linux 共用 C++ 同步。2502 组携带握姿核对手指方向、前臂末端衔接、三个指尖位于鼠标椭圆内及完全拎起时的下垂手位；3618 组抬起 / 放下状态的握点、连续性、边界与键盘间隙继续通过。270 组跨端姿势、3780 组逐键直臂、600 组 C++ 伸手、30 组数位板、219 个遮挡样本、120 帧实际输入及回收、白边与共用视线通过。10 张待机、打字、闭眼及数位板画面与上一版逐像素一致，已查看拎起中段、完全拎起及左右摆动。1056 组坐标、旧皮肤、闭眼、格式和更新校验通过，macOS arm64 / x86_64 通用版及稳定签名通过。已备份旧应用与偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面确认新版正常显示；拎起效果由原生逐帧渲染和握姿检查验证。安装后二进制 SHA-256 与构建一致、稳定签名要求校验通过。Windows / Linux 共用 C++ 已验证，GUI 未在本机运行。对比见 `docs/screenshots/mimikyu-mouse-grip-comparison.png`，动画见 `docs/screenshots/mimikyu-mouse-grip-pickup.gif`。

- **确认谜拟丘鼠标与键盘可交叠（2026-12-04）**：用户明确允许鼠标与键盘重叠。检查三端携带绘制入口，当前顺序已支持键盘先画、鼠标在其前景、手掌最后覆盖；将该规则写入产品铁律与皮肤说明，继续按自然握持位置布置道具，并保持键盘与身体的间隙。本次仅更新文档，运行时代码及安装版本沿用上一轮已验证构建。

- **按反馈下移谜拟丘携带键盘（2026-12-04）**：上一轮修正了握点及遮挡，但键盘仍贴近身体。现将右手与键盘上沿的携带高度统一到画布 `keyboardCarryY=258`，比原完全拎起的中性握点下移约 25 个画布单位；新增 `keyboardLoweringEnd=0.3` 提前完成下移，让中段即有空隙。携带键盘去掉额外倾斜和摆动旋转，保留原尺寸、上沿握点及左右位置跟随，手臂相应延长并维持固定宽度；左手及鼠标 / 数位板的轨迹沿用原值。参数由 `shared/rig.json` 单源生成，Swift 与 Windows / Linux 共用 C++ 同步。3618 组抬起 / 放下状态新增身体白边至键盘上沿的距离检查，从携带进度 25% 起最小间隙约 4.426；底部边界补入键盘 4.5 单位底壳及 3 单位阴影，并对每张原生预览四边检查透明像素。134 张原生动作图均无裁切，水平及斜放布局中段 / 完全拎起均已查看，8 张非携带画面逐像素一致。270 组跨端姿势、3780 组逐键直臂、600 组 C++ 伸手、30 组数位板、221 个遮挡样本、120 帧实际输入及回收、白边内部像素与三类共用视线通过；1056 组坐标、旧皮肤、闭眼、格式及更新校验通过。macOS arm64 / x86_64 通用版构建和稳定签名通过，已备份旧应用及偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面确认新版正常运行；下移效果由逐帧原生预览及间距、边界检查验证。安装后二进制 SHA-256 与构建一致，稳定签名要求校验通过。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。动画见 `docs/screenshots/mimikyu-lowered-keyboard-pickup.gif`，对比见 `docs/screenshots/mimikyu-lowered-keyboard-comparison.png`。

- **修复谜拟丘拎起时手臂与键盘穿模（2026-12-03）**：旧实现把手腕与道具分别插值，过渡中段握点会分离，携带时还沿用打字的整臂键盘前景。现将拎起拆为先伸手抓稳、再共同携带两段，键盘上沿与手腕共用同一条轨迹，鼠标及数位板也与左手握点一致；放下反向沿同一路径返回。新增共享 `keyboardGripV=0`、`pickupReachEnd=0.22` 及道具角度 / 摆动参数，调整携带手位为 `hangingWristX=55` / `hangingWristY=254`，保持键盘原尺寸并为两种布局及极限摆动保留边界。携带时臂杆和白边被键盘裁掉，键盘前景仅重绘爪掌；三端同步姿势、命中、道具变换及绘制顺序。角色绘制源、固定臂宽、白边、坐姿和打字逻辑继续使用，8 张非携带画面与修复前逐像素一致。270 组 Swift / C++ 对照增加道具变换，3618 组细分抬起 / 放下状态验证握点贴合、原尺寸、边界及连续性；30 组数位板握点通过。实心测试板验证 208 个臂杆 / 白边样本被正确遮住，保留前景爪掌；130 张原生动作图无画布裁切，输出 41 帧携带动画。3780 组逐键直臂、600 组 C++ 伸手、120 帧实际双键输入及回收、三类共用视线、白边内部像素、参考剪影、1056 组坐标、旧皮肤、闭眼、格式及更新校验通过。macOS arm64 / x86_64 通用版构建与稳定签名通过，已备份旧应用和偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面确认新版正常运行；拎起效果由原生逐帧预览与遮挡检查验证。安装后二进制 SHA-256 与构建一致，稳定签名要求校验通过。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。动画见 `docs/screenshots/mimikyu-pickup.gif`，对比见 `docs/screenshots/mimikyu-carry-fix-comparison.png`。

- **谜拟丘白色外轮廓（2026-12-03）**：新增固定白色描边，覆盖头、耳朵、布身、木尾巴及伸出的黑手和爪掌。外缘宽度由 `shared/rig.json` 的 `mimikyu.outlineWidth=2` 控制并生成常量；头身等轮廓先投影到画布，手臂描边抵消角色缩放，动作中保持白边厚度。各组白边在该组颜色之前绘制，头身和耳尾交叠处由原填色盖住，手臂继续裁掉布内臂根；键盘上的白边单独前景裁切，携带鼠标或数位板时仍维持原遮挡顺序。Swift、共享 C++ 场景及 Windows / Linux 绘制入口同步，原手绘源和各姿势黑手宽度沿用当前版本。270 组跨端对照增加白边变换、路径定位及宽度，六种原生动作核对白色外缘 6354 个新增像素与 59762 个内部像素，内部颜色保持、白边无画布裁切；87 张动作预览均保留透明边界。3780 组逐键直臂、600 组 C++ 伸手、120 帧实际输入及回收、三类共用视线、原绘制轮廓与眼睛、1056 组坐标、旧皮肤、闭眼、格式及更新校验通过。macOS arm64 / x86_64 通用版构建及稳定签名通过，已备份旧应用及偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面确认新版正常运行；白边由透明通道检查与深色底原生预览确认。安装后二进制 SHA-256 与构建一致，稳定签名要求校验通过。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。预览见 `docs/screenshots/mimikyu-white-outline-preview.png`，对比见 `docs/screenshots/mimikyu-white-outline-comparison.png`。

- **谜拟丘布身双眼以右眼统一尺寸（2026-12-03）**：将共享 `bellyEyes` 中的左眼替换为画面右眼模板的平移副本，保持原左眼中心；右眼和已等宽、等弧度的闭眼线沿用原值。仅改变布身睁眼路径，三端由同一绘制源生成，原眨眼与视线变换继续使用。参考文件保留原始描摹 `paths`，以独立的 `approvedAdjustments` 记录用户要求；既有比较脚本明确展示尺寸调整，继续按原阈值校验目标外形和位置。左右眼路径逐坐标平移误差小于 `1e-6`，87 张动作图的透明度逐像素一致，完全闭眼画面逐像素一致；已检查四档眨眼中段。270 组跨端姿势、3780 组逐键直臂、600 组 C++ 伸手、120 帧实际双键输入与回收、三类共用视线、参考剪影、1056 组坐标、旧皮肤、闭眼、格式及更新校验通过。macOS arm64 / x86_64 通用版构建及稳定签名通过，已备份旧应用和偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面确认双眼尺寸调整已生效；安装后二进制 SHA-256 与构建一致，稳定签名要求校验通过。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。对比见 `docs/screenshots/mimikyu-belly-eyes-comparison.png`。

- **谜拟丘面部笔触与头身阴影参考优化（2026-12-03）**：以用户提供的站立参考图为主，将平行腮红线改成边缘有缺口的赭橙色涂抹，叠加少量浅色擦痕；涂鸦眼保留已经对齐的外围笔画，移除内部直线交叉，改用更深、更密的不规则交叠曲线。头部使用灰褐色上半脸与浅布色下半脸，身体采用浅布底色和颈下、左侧灰褐阴影，去掉额外的 `headLight` / `bodyLight` 分层，减少顶部弧带和腹部亮斑。共享绘制源、调色板及 Swift / C++ 绘制顺序同步，三端继续裁切阴影到真实头身轮廓。整体轮廓路径、布身真眼、木尾巴与全部 rig 参数逐项保持；87 张动作图的二值剪影一致且没有画布边界裁切，涂鸦眼外包轮廓 IoU 仍为 0.9624 / 0.9660。270 组跨端姿势、3780 组逐键直臂、600 组 C++ 伸手、120 帧双键输入及回收、三类共用视线、参考剪影、1056 组坐标、旧皮肤、闭眼、格式和更新校验通过。macOS arm64 / x86_64 通用版构建及稳定签名通过，已备份旧应用及偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面确认新版腮红、涂鸦眼和头身明暗显示生效；安装后二进制 SHA-256 与构建一致，稳定签名要求校验通过。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。对比见 `docs/screenshots/mimikyu-face-shading-comparison.png`，细节见 `docs/screenshots/mimikyu-face-details.png`。

- **谜拟丘位置向右微调（2026-12-03）**：新增共享坐姿横向偏移 `mimikyu.seatOffsetX=8`，三端身体、头耳、尾巴及布底臂根随坐姿整体右移，手腕通过逆变换继续对准实际键位及鼠标；拎起时随既有插值接入原后颈锚点。由 `scripts/gen-rig.py` 生成三端及网页常量，Swift 与 Windows / Linux 共用 C++ 场景同步。原生待机角色画面精确右移 8 个画布单位，完全拎起角色画面逐像素一致；87 张动作图均保留透明画布边界。270 组跨端姿势、3780 组逐键直臂及落键、600 组 C++ 伸手、120 帧实际双键输入与回收、三类共用视线、原尺寸道具边界及眼睛和整身剪影检查通过；1056 组坐标、旧皮肤、闭眼、格式及更新校验通过。macOS arm64 / x86_64 通用版构建及稳定签名通过，已备份旧应用和偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面确认右移后的角色正常显示；安装后二进制 SHA-256 与构建一致、稳定签名要求校验通过。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。对比见 `docs/screenshots/mimikyu-position-comparison.png`。

- **谜拟丘打字手臂伸直（2026-12-03）**：按键期间将手臂曲线控制点放到臂根与手腕的中点，手掌沿同一方向转动；伸出中段直接使用直线，松键后由既有伸手弹簧逐渐恢复弯曲。左右手独立判断按键状态，握鼠标与笔的手继续使用原姿势，布底臂根遮挡和固定 `4.2` 臂宽沿用原值。Swift 与 Windows / Linux 共用 C++ 场景同步。新增直线误差、手掌朝向、逐截面宽度与落键位置检查：Swift 在两种键盘布局、全部键位、左右手、三档身体倾斜和五档伸出进度共 3780 组通过，C++ 另有 600 组键盘范围检查；270 组跨端对照增加控制点，120 帧实际双键输入与回收逐帧验证打字直臂。12 张待机、视线、闭眼、鼠标、数位板、抚摸、完全拎起及睡眠画面与修改前逐像素一致；原眼睛及整身参考剪影检查通过。1056 组坐标、旧皮肤、闭眼、格式及更新校验通过。macOS arm64 / x86_64 通用版构建和稳定签名通过；已备份旧应用及偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面确认新版正常运行，安装后二进制 SHA-256 与构建一致、稳定签名要求校验通过。打字动作由原生渲染及实际输入循环验证；Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。原生打字前后对比见 `docs/screenshots/mimikyu-straight-typing-comparison.png`。

- **谜拟丘眼睛参考剪影对齐（2026-12-03）**：手工描摹站立参考图的两只涂鸦眼和两只布身小眼睛，继续使用已确认的整身等比对齐，不为比较图单独移动眼睛。修正涂鸦眼偏低、眼线角度不足，以及布身眼睛偏高、间距过大的问题；保留螺旋笔画，按其带描边的凸包外轮廓比较。脸部左右眼相对于描摹数据的 IoU 为 0.2015→0.9624、0.5287→0.9660，中心误差均小于参考空间 0.1 像素；布身两眼直接使用描摹曲线映射，闭眼线随新眼位移动，眨眼中心由 `shared/rig.json` 的 `bellyBlinkY` 统一生成。指标只衡量人工描摹轮廓的重合，不代表自动分割原图的准确率。新增 `tests/mimikyu/eyes.cpp` 与 `scripts/compare-mimikyu-eyes.py`，接入 `check-mimikyu.sh`。共享绘制源仅修改四组眼睛路径，87 张动作图的透明度与修改前逐像素一致。270 组 Swift / C++ 姿势、三类共用视线、120 帧实际双键输入及回收、眼睛与整身剪影检查、1056 组坐标、旧皮肤、闭眼、格式及更新校验全部通过；检查眨眼中段、闭眼、打字、拎起与睡眠渲染。macOS arm64 / x86_64 通用版构建和稳定证书签名通过，已备份旧应用及偏好，覆盖安装 `/Applications/KuroCat.app` 并重启，桌面截图确认新版眼睛生效；安装后二进制 SHA-256 与构建一致，签名要求校验通过。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机运行。参考叠加见 `docs/screenshots/mimikyu-eyes-comparison.png`，细节见 `docs/screenshots/mimikyu-eye-details.png`，原生前后预览见 `docs/screenshots/mimikyu-eyes-preview.png`。

- **去除谜拟丘衣服与耳朵的褶皱（2026-12-03）**：删除共享绘制源中的 `folds`、`earCrease` 路径及 Swift / C++ 对应描线层，三端同步去掉布身、下摆及耳内的细褶皱线。其余路径和调色板逐项相同，参考剪影与底部黑手骨架沿用当前版本。270 组跨端姿势与剪影阈值、1056 组坐标、旧皮肤、闭眼、格式及更新校验通过，macOS 通用版构建及稳定签名通过。87 张预览的二值轮廓一致，76 帧透明度逐像素一致，余下 11 帧各有 2–4 个线端抗锯齿像素变化。已备份旧应用和偏好，覆盖安装并重启；安装后二进制 SHA-256 与构建相同、签名校验通过。原生渲染预览确认褶皱线已去除；本轮桌面截图接口返回 cgWindowNotFound，未取得实时桌面截图，运行进程已确认。Windows / Linux 共享 C++ 场景已验证，GUI 未在本机运行。预览见 `docs/screenshots/mimikyu-no-creases-preview.png`。

- **按参考剪影优化谜拟丘轮廓（2026-12-03）**：以用户提供的 514×500 站立图为主要基准，手工描摹头部、双耳、布身及木尾巴；第二张图仅用于核对布下黑手关系。统一按耳尖、下摆和固定中轴等比对齐，保留歪头，省略背景、光晕、阴影和姿态黑手。修正竖耳倾斜位置、横耳下垂、头部饱满度和位置、左右不对称的布身及下摆，以及木尾巴的宽度和折角。原调色板保留，五官、原有色块和木纹随部位映射，耳尖及木纹按实际轮廓裁切。头部转动中心和睡眠落差由 `shared/rig.json` 同步调整，底部黑手骨架、宽度和道具握点保持原值；其他角色骨架字段逐项保持。`tests/mimikyu/silhouette.cpp` 导出真实原生轮廓，`scripts/compare-mimikyu-silhouette.py` 生成整身及分部叠加图，接入 `check-mimikyu.sh`。相对于人工描摹轮廓，整身 IoU 为 0.5886→0.9686；头含耳为 0.4599→0.9698，布身为 0.7005→0.9677，木尾巴为 0.5531→0.9351。这些数字只衡量与描摹轮廓的重合，不代表原图像素分割准确率。270 组跨端姿势、头身与尾根连接、等宽黑手、原尺寸道具边界及三类共用视线检查通过；实际双键输入及回收 120 帧验证通过，87 张动作图保留透明边界。1056 组坐标、旧皮肤、闭眼、皮肤格式与更新校验通过；macOS 通用版使用稳定证书构建签名，已备份旧应用及偏好，覆盖安装到 `/Applications/KuroCat.app` 并重启，桌面确认新版谜拟丘轮廓显示生效。安装后二进制 SHA-256 与构建一致、签名校验通过。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机编译或运行。对比见 `docs/screenshots/mimikyu-silhouette-comparison.png`，分部见 `docs/screenshots/mimikyu-part-contours.png`，预览见 `docs/screenshots/mimikyu-contour-preview.png`。

- **新增谜拟丘独立手绘皮肤（2026-12-03）**：参考用户两张图片绘制完整布偶轮廓、涂鸦脸、下摆和木尾巴，使用独立 Swift / C++ 原生场景，加入三端换肤菜单及设置。黑手臂根藏在下摆内，通过共用爪位和新增的平滑伸出弹簧延长、回收；沿曲线法线构造固定 `4.2` 绘制单位宽度的手臂，爪尖为三根细指。布料逆轮廓遮住臂根，键盘前景单独覆盖，避免上排按键吞手；拎起保持同一黑手外观与宽度，并携带原尺寸键鼠或数位板。布偶螺旋眼保持涂鸦，下方真眼眨眼并反馈共用视线。绘制源为 `shared/mimikyu-art.json`，遮挡逆轮廓由生成器推导；三端姿势参数来自 `shared/rig.json`。270 组 Swift / C++ 姿势、下摆遮挡、固定臂宽、命中与拎起锚点检查通过；携带握点上调至 `hangingWristY=278`，270 组姿势 × 两种布局验证键盘保持原尺寸且完整位于画布内，87 张原生动作 PNG 均保留透明边界；实际双键输入与回收 120 帧逐截面检查通过，只打字、键鼠同用、停止打字恢复光标三类视线与经典皮肤一致。1056 组坐标、旧皮肤、闭眼、格式及更新校验全部通过；macOS arm64 / x86_64 通用版构建和稳定证书签名成功。macOS 已覆盖安装至 `/Applications/KuroCat.app`，旧应用和偏好已备份，安装后签名及可执行文件 SHA-256 与构建一致，重启后桌面已确认「谜拟丘」造型显示生效。Windows / Linux 共用 C++ 场景已验证，GUI 未在本机编译或运行。预览见 `docs/screenshots/mimikyu-actions.png`，打字动画见 `docs/screenshots/mimikyu-typing.gif`。

- 按要求撤回未发布的原创夜行兽试作，移除三端内置入口、绘制资源与专用动作参数。 坐标、皮肤、闭眼、皮肤格式和耿鬼回归通过，macOS 通用版重建完成。

> 以下 2026-12-01 起关于月亮伊布的历史条目均属于已作废的 `.kurocat` 通用皮肤路线；相关皮肤文件、预览和测试入口已删除，当前唯一有效实现见第二节「月亮伊布改为内置自绘角色」。

- 修复月亮伊布入睡时的尾巴自交和分段描边接缝。长尖尾沿连续弧线转到前爪旁，尾根贴随臀部，整条尾巴及金环使用同一轮廓绘制。与醒来共用轨迹，平滑过渡到坐姿。三端与官网使用 `shared/rig.json` 统一参数。macOS 查看 12 个睡眠阶段并运行 1380 帧原生入睡与唤醒模拟，尾尖到尾根最小距离约 30 画布单位，唤醒时尾尖每帧最大位移从首轮修复的约 20 降至约 12。经典黑猫睡姿逐帧比对一致。 1056 组坐标检查、皮肤、闭眼、格式及更新校验通过。macOS 通用版已覆盖安装并重启。

- 月亮伊布按最新反馈调整比例：使用现有皮肤参数把尾巴长度从 `1.12` 调至 `0.90`、粗细从 `1.50` 调至 `1.20`，整体缩小约 20%；叶形耳横向参数从 `1.00` 调至 `1.30`，让耳朵中段加宽约 30%，尖耳顶、窄耳根、轴长及金环位置沿用原值。仅更新共用 `.kurocat` 数据，三端使用同一份参数；脸型、手臂宽度和固定圆环保留。工程工具生成及校验、992 组跨端坐标、皮肤、闭眼、格式校验及 macOS 通用版构建通过；已查看 16 种姿势并检查无新增耳尾裁切。更新预览及 `docs/screenshots/umbreon-proportion-comparison.png`，已原生导入并重启；桌面截图确认新比例及听歌耳机正常。
- 月亮伊布按用户立绘重画长耳与长尾：耳朵窄根外张、两侧鼓起后收成长尖；尾巴从单点尾根斜向伸展为长梭形，取消短卷曲路径。耳、尾金环下移到中段，弧形边界贴合表面，保留较长黑色尖部，并增加侧面分块阴影。新增可选 `earLance` / `tailLance`（默认 0），三端、本地网页与工程 MCP 工具同步。长耳靠近画布顶端时沿耳根向外旋转，保持轴长，边界计算包含整身摆动，避免转头和拎起时裁掉耳尖；参数来自 `shared/rig.json`。圆润脸型、手臂宽度、固定圆环、共用键鼠视线和拖拽耳机沿用上一版。工程工具生成与校验、992 组 Swift / C++ / JS 检查、皮肤/闭眼/格式/更新校验及 macOS 通用版构建通过；黑猫、暹罗猫 32 张原有动作逐字节一致。查看 16 种姿势并检查边界，没有新增耳尾裁切；对照图见 `docs/screenshots/umbreon-reference-shape-comparison.png`。已覆盖安装、导入新版并重启，桌面截图确认长耳、梭形长尾、弧形环带和听歌耳机正常。Windows / Linux GUI 未在本机运行，未发布线上工坊。
- 月亮伊布按最新反馈恢复上一版圆润脸及下巴分色，保留尖尾；尾根移至臀部外轮廓，粗细从连接尖点逐渐展开后再收至尾尖。`earPointiness` 从中性值到上限逐渐缩小圆帽，1.5 时两侧共用一个耳尖。新增可选 `marks[].preserveShape`：手臂花纹中心沿骨架移动，尺寸与比例固定，仅随局部方向旋转，解决伸手时金环拉长的问题；旧皮肤默认行为保持原样。三端与本地网页渲染、解析和 MCP 工具同步，参数来自 `shared/rig.json`。 工程工具生成与校验、924 组 Swift / C++ / JS 坐标检查、皮肤/闭眼/格式/更新校验和 macOS 通用版构建通过；原黑猫、暹罗猫 32 张动作逐字节一致。检查月亮伊布 16 种姿势，并以像素差分测量 10 种动作下的 20 个手臂圆环，尺寸保持在 23–24 像素且未拉长。更新预览与对照图，覆盖安装、原生导入后重启；桌面截图确认圆脸、尖耳、尖尾根和听歌耳机正常。Windows / Linux GUI 未在本机运行。
- 本地 `1.6.4` 增加可选 `shape.faceTaper` / `shape.tailTaper`（0–1，默认 0）。按用户提供的月亮伊布立绘，把脸型改成上部饱满、下巴圆钝的水滴轮廓，尾巴改为根部宽厚、末端收尖的锥形；金环、渐变和贴图沿尾巴粗细映射，待机与拎起共用轮廓规则。拎起时停用原有通用下巴线，避免与水滴下巴重叠。三端与本地网页解析、渲染及工程 MCP 生成工具同步，轮廓参数来自 `shared/rig.json`。新皮肤导出 `formatVersion: 2` / `minAppVersion: 1.6.4`，六处桌宠版本号同步；未发布到线上或皮肤工坊。870 组 Swift / C++ / JS 坐标与轮廓检查、皮肤与闭眼回归、格式校验及 macOS 通用版构建通过；黑猫和暹罗猫 32 张原有动作画面逐字节一致。已查看月亮伊布 16 种姿势、更新预览与前后对照图，覆盖安装并原生导入换上新版后重启；桌面截图确认水滴脸、尖尾与听歌耳机正常显示。Windows / Linux GUI 未在本机运行。
- 修复月亮伊布收颈后脸颊两侧出现折角，以及转头时头身分色边缘呈直角缺口的问题。窄颈轮廓的控制点逐渐与脸颊切线对齐，下巴分色跟随头部外轮廓；默认及宽颈皮肤沿用原路径。macOS、Windows、Linux 与网页同步，坐标参数来自 `shared/rig.json`。新增 192 组头颈切线和下巴投影回归，原 582 组坐标案例保持原值，共 774 组 Swift / C++ / JS 检查通过。月亮伊布 16 种姿势已查看，经典黑猫和暹罗猫合计 32 张动作、拎起和摆动画面与修复前逐字节一致。皮肤、闭眼、格式检查及 macOS 通用版构建通过，已覆盖安装、导入更新后的皮肤并重启；桌面截图确认转头时头部圆润且听歌耳机正常显示。Windows / Linux GUI 未在本机运行。
- 按用户提供的月亮伊布正面坐姿图更新皮肤：放大头部、收窄颈部与耳根，使用深蓝头身配色、下巴弧线及随头部运动的颈下阴影，让头与胸口有明确层次。使用现有 `.kurocat` 的 `headBody`、`partGradients` 和体型参数，三端读取同一份数据。保留手臂骨架、金环与共用键鼠视线；检查转头、打字、数位板、闭眼、拎起中段及极限摆动，并更新预览与前后对照图。工程工具、Swift 与共享 C++ 解析通过，坐标、皮肤、闭眼、皮肤格式检查及 macOS 通用版构建通过。已通过应用原生导入换上新版并重启，旧版皮肤归档备份；桌面截图确认新版头身分界和听歌耳机正常显示。
- 新增 `skins/umbreon.kurocat` 月亮伊布皮肤（2026-12-01），由工程自带 MCP `generate_cat_skin` 制作并经 `validate_kurocat_json` 校验。参考[宝可梦官方图鉴](https://tw.portal-pokemon.com/pokedex/0197/)使用黑灰底色、红眼和金色环纹，耳、尾及四肢花纹绑定各自部位。macOS 原生渲染覆盖待机、四向转头、打字、鼠标、数位板、摸头、闭眼、四档拎起及左右摆动共 16 个姿势；共享 C++ 解析器可加载，花纹未扩展各姿势的剪影范围。保存透明预览与姿势对照图，并安装到本机默认皮肤库。坐标、皮肤、闭眼、皮肤格式检查及 macOS 通用版构建通过。
- 恢复哆啦 A 梦的红项圈在头部后方，移除随低头幅度变化的项圈裁切。
- 参考官方动图调整哆啦 A 梦的低头项圈。下巴沿头部轮廓逐渐遮住红带上缘，红带下侧和铃铛保持可见。[低头设计参考](https://store.line.me/stickershop/product/7908/ja)
- 参考藤子·F·不二雄制作公司官方动图的正面低头中段和斜侧低头，调整哆啦 A 梦的向下俯转与嘴部留白，沿用原有造型和前景项圈。[正面低头动图](https://store.line.me/stickershop/product/7908/ja) · [斜侧低头动图](https://store.line.me/stickershop/product/28321/ja)
- 调整哆啦 A 梦低头时的绘制顺序，红项圈完整露在下巴前，铃铛独立绘制并继续由键盘遮挡。
- 取消哆啦 A 梦仅因鼠标移动过快产生的瞳孔放大和眼部光晕，眼睛与头部继续跟随光标。
- 让哆啦 A 梦的下巴略向下贴入项圈，并让白脸填色覆盖描边内缘的蓝色细线。下移量随下巴与项圈的重叠收小，给铃铛留出空间。
- 修正哆啦 A 梦拎起时铃铛的遮挡顺序。前景项圈沿铃铛外沿留空，露出铃铛顶部，重叠时键盘仍遮住铃铛。
- 减小哆啦 A 梦侧转时头壳相对项圈的横移，保留白脸和五官的转头透视。加入左右转头时项圈两端的接触检查。
- 根据小红书原帖第 1 张正面图收窄白脸底部，两侧蓝边延伸到领圈上方，白下巴中央与领圈相接。按第 4、11 和 17 张图核对转头时的衔接，并检查正面白下巴宽度与九个姿势的下巴覆盖。[《其实，我今天是哆啦A梦》](https://xhslink.com/o/8TYWdV2a1zV)
- 恢复哆啦 A 梦参考图改动前的白脸轮廓、五官、描边和光影。参考手办照片调整转动时的透视幅度，白脸和五官共同投影，正脸使用原造型。[奇谭俱乐部坐姿哆啦 A 梦](https://kitan.jp/products/suwaru_doraemon/) · [万代 ROBOT 魂哆啦 A 梦](https://tamashiiweb.com/item/13151/?wovn=zh-CHS)
- 修正哆啦 A 梦抬头时头身分离。根据项圈位置平滑限制头壳上抬，覆盖从坐姿到完全拎起的极限姿势。
- 哆啦 A 梦转头时将白脸和五官投影到同一椭球弧面。新增远近两侧宽度对比，检查白脸会随转向改变透视，拎起时逐渐回正。
- 修正三款角色转头时头壳被压窄的问题。哆啦 A 梦的头壳和白底五官分层移动，皮卡丘的双耳用投影后的耳根定位并保留尺寸，耿鬼沿原有头身轮廓移动五官。三款皮肤共用键鼠视线，拎起锚点和道具使用原有尺寸。
- 合并原版 `cbe3a3e`，纳入 v1.6.0 至 v1.6.3 及其后续主分支更新。三端保留后颈对齐、经典拎起姿势及定制角色原有动作，并接入原版的前臂渐变修复、手柄模式和换肤动画。哆啦 A 梦、皮卡丘和耿鬼使用各自的键鼠姿势和即时换肤。
- 本分支 macOS 和 Windows 沿用手动安装更新，保留本地更新日志。Linux 接入原版的 SHA-256 下载校验。
- **紧急移除「拖到屏幕边缘只露头」（原 #103）与升级复位**：根据 v1.7.2 发布后收到的贴边卡死与闪退反馈（[#115](https://github.com/chanke17/KuroCat/issues/115)），在 macOS / Windows / Linux 三端、共享头文件（`shared/EdgePeek.hpp`）、单测（`tests/edge-peek/edge_peek_test.cpp`）及 CI 中完整移除该实验性功能（保留原 PR 中的 `windows/build.bat` MinGW 修复）；从 v1.7.2 升级启动时若持久化坐标超出屏幕工作区，一次性将其自动夹回最近显示器工作区内并持久化，防止小猫仍停在屏幕外。
- **跨端稳定性与闪退修复**：
  - **Windows**：将 `CatRenderer::cachedScratchBitmap` 替换为带占用槽位与 RAII 借用生命周期的 `ScopedScratchBitmap` 池，消除嵌套或容量清理引发的悬垂指针风险，并补齐 `drawEye3D` 分配失败前的 `g.Restore(st)`；将 `renderCat` 中的 `Gdiplus::Bitmap` / `Gdiplus::Graphics` 限制在内层作用域，确保在 `UpdateLayeredWindow` / `InvalidateRect` 之前完成析构与刷新；修复设置开关窄列下 `measureSwitchColumns` / `switchColumns` 中 `std::clamp` 上界小于下界的未定义行为；移除 Edge Peek 项并恢复设置窗口 `H = 604`；在 `wWinMain` 入口注册零堆分配 `SetUnhandledExceptionFilter` 崩溃诊断日志（写入 `%LOCALAPPDATA%\KuroCat\crash.log`）。
  - **macOS**：`NowPlayingMonitor` 改为在 `proc.run()` 成功后再安装 `readabilityHandler`，以 `read(upToCount:)` 替代会抛 Objective-C 异常的 `availableData` 并在空数据/EOF 时及时解绑句柄；修复 `CatRenderer` 比格犬分支缺失 `ctx.restoreGState()` 与 `drawEditOverlay` 的图形状态泄漏；`InputEngine.suppressStats` 收紧密码框检测节流（`IsSecureEventInputEnabled()` + `minInterval: 0.05`）消除击键统计时间差。
  - **Linux**：`PasswordFocus.hpp` 加固 D-Bus / AT-SPI `onOwnerChanged` 与 `onEvent` 的空指针与 `GVariant` 签名/子项类型校验（`g_variant_get_child_value` + `G_VARIANT_TYPE_INT32`），避免畸形事件引发未定义行为或崩溃。
- **完整保留 v1.7.2 核心改进**：包括 [#95](https://github.com/chanke17/KuroCat/pull/95) + [#106](https://github.com/chanke17/KuroCat/pull/106) 系统「正在播放」耳机检测（macOS `mediaremote-adapter`、Windows SMTC + 峰值、Linux MPRIS、`shared/music-players.json` 含汽水音乐）、[#107](https://github.com/chanke17/KuroCat/pull/107) 密码框自动闭眼、[#101](https://github.com/chanke17/KuroCat/pull/101) Windows 自绘设置界面、[#104](https://github.com/chanke17/KuroCat/pull/104) 跨 DPI 拖拽防弹回、[#108](https://github.com/chanke17/KuroCat/pull/108) Linux PangoCairo 字形回退以及 [#110](https://github.com/chanke17/KuroCat/issues/110) / [#111](https://github.com/chanke17/KuroCat/issues/111) / [#112](https://github.com/chanke17/KuroCat/issues/112) 回归修复。

### `v1.7.2`（2026-12-03）

- **密码框安全输入模式闭眼（#107）**：三端系统识别密码框获得焦点（macOS `IsSecureEventInputEnabled`/AX、Windows UIA/`ES_PASSWORD`、Linux AT-SPI）时小猫自动闭眼，并暂停打字动画、键帽气泡、按键音效与今日击键/KPM 统计；Linux AT-SPI 增加 `GCancellable` 生命周期保护与旧版 `(s)` 注册签名回退。
- **屏幕贴边扒边（#103）**：三端支持拖到屏幕四边外沿吸附并只露眼睛与前爪，鼠标靠近探头、拖回约 46px 解锁；修复 macOS 探头 Y 轴反转、Linux 动态输入区域/退出恢复与 HiDPI 离屏表面、三端 `scruff=0` 吸附采样统一及旋转/翻转遮罩坐标对齐，合并 `windows/build.bat` 脚本修复。
- **Windows 设置窗口控件视觉统一（#101）**：开关、下拉框、滑块与文字标签改为自绘风格与离屏缓冲，修复下拉列表非客户区遮盖滚动条、`maxRows` 固定 8 行及滑块键盘焦点提示。
- **Windows 跨不同 DPI 显示器拖拽防弹回（#104）**：`WM_DPICHANGED` 不再读取未保存的旧 `posX/posY` 拉回原屏（#94 / #97）。
- **Linux 字体回退与缓存（#108）**：键帽、手柄气泡与编辑提示的非 ASCII 符号改用 PangoCairo 回退字体并缓存排版结果，字号改为按字符数判断。
- **耳机检测改为系统「正在播放」信号（#95 + #106，三端）**：修复打开 GarageBand / Logic（空闲时也常开音频引擎）即戴耳机，以及 v1.7.1 起浏览器（YouTube / B 站）播放不再戴耳机的问题；macOS 27.2 实测 Apple Music、Safari、Chrome 均登记 Now Playing，GarageBand 空闲与播放时都不登记。
  - **macOS**：新增 `Sources/NowPlayingMonitor.swift`，通过内置 `third_party/mediaremote-adapter`（BSD-3，`/usr/bin/perl` 加载框架，15.4+ 可用，无权限弹窗）读取 Now Playing；启动时先自检，之后常驻一个 `stream --no-diff` 进程（退出后 2→60 秒退避重启），退出或关闭时同步终止 `self-test` 与 `stream` 进程并设 `SIGKILL` 兜底，helper 遇 EOF 主动退出。`playing == true` 且 `playbackRate > 0`、且不是 KuroCat 自身时视为播放；`build.sh` 用 cmake 编译该框架并打包至 `Contents/Frameworks`，签名改为先签内嵌代码再签 App（指定要求不变）。
  - **Windows**：新增 `windows/src/Smtc.cpp`（原生 WinRT ABI，运行时加载 `combase.dll`，Win7/8 仍可启动）。非系统、非自身且峰值 > 0 的音频会话，在 SMTC 报告有应用 Playing 或其进程在白名单内时视为播放。MinGW 构建无 SMTC，仅用白名单。
  - **Linux**：任意 MPRIS 播放器（含 Chromium / Firefox）`PlaybackStatus == "Playing"` 即可，删除 Linux 白名单，保留排除自身 PID。
  - **白名单单一来源**：`shared/music-players.json`（含汽水音乐 `com.soda.music`）→ `scripts/gen-music-players.py` 写入 `shared/MusicPlayers.hpp` 与 `Sources/AppDelegate.swift` 的标记块，`gen-music-players.py --check`（CI）校验是否过期；`docs/CODE_SIGNING_POLICY.md` 明确 Windows 发布物不捆绑第三方可执行文件或 DLL。
- **隐藏停呼噜、缓存收敛与音频修复（#96 / #89 / #99）**：
  - #96：三端隐藏与全屏隐藏显式清零呼噜目标；macOS 屏幕休眠同样淡出，音频启动失败后等待 1.5 秒重试。
  - #96：Linux 头部缓存移除缩放、倾斜维度，绘制时变换；转头点头按 1/16 量化，缓存最多 32 张（`CairoPatternCache` 保持 256）。
  - #89：Windows / Linux OBS 隐藏桌面时以原桌面位置计算视线，禁止逻辑位置的抚摸命中并清零悬停状态。macOS 仅改变窗口层级。
  - #99：Windows `waveOut` 使用 48 kHz 双声道、6 个 10 ms 缓冲、启动预填充、按队列顺序回收和 5 ms 等待上限（加写失败保护）；保留合成器跨块状态。VoiceMeeter 原环境听感仍待实机确认。
  - 音效变体按每类按键避免连续重复，删除不可达分支与冗余钳制；CI 增加键盘状态测试，三语 README 补充麻将音与默认呼噜设置。
- **Linux / Windows 新增回归修复（#110 / #111 / #112）**：
  - #111：Linux `isOtherWindowFullscreen()` 两次 `XGetWindowProperty` 补齐 `gdk_x11_display_error_trap_push/pop`，修复 Wayland/XWayland 下 `BadWindow` SIGTRAP 崩溃。
  - #110：Linux `XQueryPointer` 无子窗口（`child == 0`）时仍接受变化的根坐标，修复桌面/面板区域光标冻结。
  - #112：保留 Windows 内核已应用的 `Scancode Map`，不在 Raw Input 重复映射；`pollAsyncFallback` 按前台布局查询主键区 VK，修复 Colemak 等自定义布局下重复键与持键提前释放。

### `v1.7.1`（2026-12-02）

- **专属音乐软件耳机检测重构（不再被自身呼噜/敲击音误触发）**：三端取消「全局声卡有声音即戴耳机」兜底，改为严格识别可信音乐播放器（网易云音乐、Apple Music、QQ 音乐、Spotify、酷狗、酷我、汽水音乐、YouTube Music 桌面端、Tidal、洛雪音乐、foobar2000、IINA、VLC 等）且排除 KuroCat 自身与浏览器/通讯软件：
  - macOS 14.2+ 使用 CoreAudio Process Object API（`prs#`/`ppid`/`pbid`/`piro`，零权限弹窗）逐进程校验 bundle ID（含 `.helper` 子进程）并辅以 `DistributedNotificationCenter` 暂停态否决；macOS 11–14.1 仅使用被动播放通知。
  - Windows WASAPI 逐 Session 校验 `GetProcessId()`（排除自身、系统音与 `AUDCLNT_S_NO_SINGLE_PROCESS`）匹配 `shared/MusicPlayers.hpp` 进程白名单并仅核对该 Session 音量峰值，移除 `endpointAudible` 兜底。
  - Linux 仅通过 MPRIS D-Bus 校验属主 PID、`DesktopEntry` 与进程名命中白名单且 `PlaybackStatus == "Playing"`，移除 `isAlsaPlaybackRunning()` 兜底。
- **键盘音效重写 + 新增「麻将音」**：三端（`shared/KeySound.hpp`、`Sources/KeySound.swift`）改用阻尼多模态腔体共振叠加 + 极短微瞬态，取消向上峰值归一化改为仅限幅防爆音（大幅降低吵闹感与白噪音沙声，拉开红轴沉稳闷厚与茶轴木质段落差异），新增 **麻将音（`Mahjong = 4`）** 并同步三端三语设置项与持久化上限。
- **5 项音频与渲染隐藏 Bug 修复**：
  1. Windows / Linux 音频设备临时不可用时不再永久锁定 `unavailable_` 静音，改为退避重试自动恢复；写入流失败时（两端均同步）清空过期按键并退避 500 ms 后重连，避免紧循环空转；
  2. 三端呼噜音量为 `0` 时 `PurrSynth::isActive()` 不再永久保持活跃占住声卡，macOS `KeySoundEngine.scheduleStop()` 在仍在淡出期间自动重调度定时停止（不再停留在陈旧 `stopWork` 导致引擎常驻）；
  3. macOS 熟睡 + 跑马灯分层渲染路径 `CatRenderer.canSplitLayers` 排除 `physics.skinSwap != nil`，修复熟睡切皮肤跳过换肤动画的问题；
  4. Linux ALSA 回退路径在 `snd_pcm_recover` 后重试写入并循环补写短写帧，不再丢弃 PCM 块；同步消除 Windows/Linux `preview()` 分离线程 `[this]` 悬空风险并补齐 `waveOutPrepareHeader` / `waveOutWrite` 错误恢复；
  5. **Linux 自定义皮肤头部花纹冻结**：`linux/src/CatRenderer.hpp` 为头部/头骨烘焙缓存键补齐量化 `yaw / pitch / tilt / headScale / headSurface`，并将缓存容量升级为 256 项 FIFO 淘汰，修复导入皮肤转头/点头时面部条纹滞留在首帧姿态、滑出头部轮廓的问题；同时 macOS 音乐被动通知缓存绑定播放器启动/退出生命周期，防止崩溃重启后沿用旧状态。

### `v1.7.0`（2026-12-01）

- **小猫呼噜声（白噪音合成，2026-12-01）**：在「设置 → 互动」中为三端新增**「呼噜声」**（`关闭 / 摸头与睡觉（默认）/ 常驻白噪音（生气/眩晕停止）`）与**「呼噜音量」**（默认 55%，选择/拖动可试听）。日常摸头（`petHeadIntensity`/`petBodyIntensity`）与睡觉（`sleepiness`/`lieIntensity`）时自动渐入温暖低频呼噜声与轻柔呼吸白噪音（约 25 Hz 脉动 + 2.45 秒吸/呼气包络，代码实时合成，0 音频资源体积）；「常驻白噪音」模式下平时也会轻声呼噜伴随；只要进入**生气（anger）或眩晕（dizzy / scruffDizzy）**状态立即平滑渐出停止。共享逻辑在 `shared/KeySound.hpp`（`PurrSynth` / `purrTargetLevel`）与 `Sources/KeySound.swift`，复用 macOS `AVAudioEngine`、Windows `waveOut`、Linux `dlopen` PulseAudio/ALSA 音频管线，空闲自动释放设备。

- **机械键盘：立体键帽 + 可选键盘音效（2026-12-01）**：应用户反馈，三端键盘改为机械键帽外观——键帽整块作为深色「裙边」，顶面内缩并留出约 2px 前壁，按下时只有顶面下沉约 1.4px（不再整键平移），顶面后缘加一道高光；暗色键盘顶面略提亮保证层次；机身厚度 4.5 → 6px。几何与配色参数三端一致（`keycapInset` / `keycapShades`）。新增**可选**键盘音效：设置 →「互动」→「键盘音效」可选 关闭（默认）/ 红轴 / 茶轴 / 青轴，并可调音量（macOS / Linux 滑块，Windows 5 档下拉）；选择时会试听。音效在代码中实时合成（无音频资源，`shared/KeySound.hpp` 供 Windows / Linux，`Sources/KeySound.swift` 为 macOS 同配方移植），按下 / 抬起各有声音，空格、回车、Shift、退格、大写锁定为更低沉的卫星轴音色，每次随机微调音高避免机械重复。输出：macOS `AVAudioEngine`；Windows `waveOut`（winmm，兼容 Win7）；Linux 运行时 `dlopen` PulseAudio / PipeWire（回退 ALSA），无新增编译或安装依赖，缺少音频库时静默。设备仅在有按键时打开、空闲约 1.5–2 秒后释放。三端「卡键复位」路径不再触发 `onKeyUp`，避免复位时一串抬起音。新增测试 `tests/key-sound/key_sound_test.cpp`（已接入 CI）。

- **触控板模式（macOS，#86）**：无独立鼠标且连接 Magic Trackpad / 内置触控板时，桌上的小鼠标换成整面玻璃触控板，左爪随指针位置在触控板上移动、拎起随键盘带走，点击不改变触控板外观；数位板优先，「设置 → 互动 → 触控板」可选自动检测、始终触控板或始终鼠标。

- **Windows 单次按键重复键帽 / 计数（#75 / #88）**：提取纯 C++17 `KeyboardState.hpp`，Raw 按设备与规范化键位跟踪，Hook 独立跟踪并延迟 40ms 优先让 Raw 接管；按系统事件时间（30ms 关联窗口）、接收时间（1s 历史）、扫描码与规范化 VK 一对一关联跨源手势，保留统一上升沿与同源快速连击。拔除设备释放其持键；Async 释放后 80ms 内不复活旧手势，静默 200ms 后修复漏抬键；过滤 overrun / phantom，规范化 E0/E1。

- **macOS 改键工具下长时间运行卡死（#87）**：HID 管理器改为只创建一次并复用，部分设备被独占时不再反复重建，修复内核 HID 连接泄漏与内存上涨。
- **Windows 渲染性能（#83）**：主合成从 GDI+ `CompositingQualityHighQuality` 改为 `HighSpeed`，并缓存键帽图例字体；720×640 基准 18.4ms→约4.1ms，1080×960 36.6ms→约6.7ms，视觉差平均 1.06/255，眼睛 80×80 超采样仍保留 HighQuality。
- **Windows / Linux 额外鼠标集合过滤**：忽略键盘设备附加的鼠标 HID collection 防误触；Linux X11 统一根窗口像素坐标系修复高 DPI 光标与抚摸偏移（#74）。
- **Windows 直播窗口模式重构**：绿幕模式使用从未 layered 的全新普通应用窗口，固定原生边框、复用内置缩放与 GDI+ 猫绘制；切换完整重绑窗口资源、保护进程级清理，关闭标题栏返回桌宠。标准 WM_PAINT 提交与客户区坐标适配，绿幕兜底首帧，直播豁免全屏隐藏；仅透明捕获允许后台移屏，修复恢复时移屏位置被覆盖。设置与托盘提供中英俄模式说明。MinGW SDK 音量计接口补兼容声明并显式链接 ole32；macOS/Linux 沿用各自捕获机制及文案，不套用 Windows WGC/B站推荐。交叉编译与 rig/皮肤/闭眼/皮肤格式自检通过，B站直播姬原环境捕获效果待复测。

- **代码签名政策**：新增 [`docs/CODE_SIGNING_POLICY.md`](CODE_SIGNING_POLICY.md)（签名范围、团队角色、隐私政策，中英双语），README 三语与官网页脚加入「Code signing policy」链接，为申请 SignPath Foundation 免费签名做准备（[#41](https://github.com/chanke17/KuroCat/issues/41)）。
- **换肤过渡动画**：三端切换皮肤时播放「新猫滑入 → 顶头 → 旧猫滑出」过渡，外观设置新增开关（[#76](https://github.com/chanke17/KuroCat/pull/76)）。
- Linux X11 在计算光标跟随与抚摸命中时统一窗口和 XInput2 光标的坐标单位，修复高 DPI 缩放下的位置偏差。
- **GitHub README 三语视觉重设计（2026-11-30）**：英 / 中 / 俄 README 顶部改为「主视觉 → 真实演示 GIF → 一句话介绍 → 对比表 → 工作原理 → 功能列表」；新增 `assets/readme/` 下三语 `hero*.svg`（黑猫按键盘 + 键帽弹出，配色取自 `linux/kurocat.svg`）与 `how-it-works*.svg`（三端输入 API → 原生渲染 → 透明叠加层），生成脚本见 `assets/readme/source/`。徽章统一为黑色，标题去 emoji；安装、FAQ、生态、代码签名政策等正文保持原样。仅文档改动，不涉及代码。
- **耳机黑猫新图标（2026-11-30）**：应用图标与官网 favicon 统一换成「戴耳机的小黑猫」，矢量源在 `assets/readme/source/catart.py`，`python3 scripts/gen-icons.py` 一键生成 `assets/brand/kurocat-icon.svg`、macOS `Resources/AppIcon.icns`、Windows `windows/kurocat.ico`、Linux `linux/kurocat.svg` 与 `homepage/` 下全部 favicon；官网首页（中 / 英）与 OBS 指南的导航 logo 也改用新图标。官网分享卡片 `og-cover.png` 由旧版网站截图换成耳机猫头图样式，并新增英文版 `og-cover-en.png`（英文首页 og:image / twitter:image / JSON-LD 改用英文卡片，中英 og:image:alt 同步更新）；404 页图标同步换新。分享卡片同样由 `scripts/gen-icons.py` 生成。Windows `resource.rc` 新增 `1 ICON`，exe 首次带上资源管理器 / 任务栏图标（含 256px，exe 约增 48 KB）。README 三语头图换成同款耳机猫按 Fn / F1，「工作原理」图右侧改用新图标。三端托盘 / 菜单栏小图标仍为代码绘制，未改。

### 本地修复（2026-11-29 · 未发布）

- 对照宝可梦中心的耿鬼坐姿抱枕和 Takara Tomy Arts 的坐姿手办，重画较短而宽的脚掌。三趾顺着斜边向外展开，脚掌内侧用深紫色过渡到身体。复用现有坐姿和拎起轨迹，7 张坐姿图的变化限于脚部，4 张完全拎起图逐像素一致。[宝可梦中心](https://www.pokemoncenter-online.com/4905330031686.html) · [Takara Tomy Arts](https://www.takaratomy-arts.co.jp/items/item.html?n=Y895258)
- 应用用户确认的正面草图，把原曲线等比缩放到坐姿的双脚，包含从内向外降低的三圆趾、圆脚跟、细边线与脚跟阴影。拎起过渡使用等价的曲线分段，全拎起画面与上一版逐像素一致，坐姿其他部位也保持一致。
- 耿鬼按键时，前臂顺着键位伸出，手掌在身体倾斜时仍朝键盘正前方。手臂沿原有的固定宽度绘制，离开键位时平滑恢复。逐键验证双手在两种键盘布局上的角度，并比对待机、摸头、睡觉和完全拎起的画面。
- 修复按 H 时前臂仍向内倾斜的情况。瞄准键位后即拉直靠近手掌的一段前臂，肩部用曲线接入，袖宽全程固定。通过原生按键回调逐帧验证水平及倾斜键盘上的 H 短按、鼠标切换到 H 长按及 G 短按。
- 修正 Windows 右键菜单中皮卡丘条目的参数，验证皮卡丘与耿鬼均可编译进 Windows x86-64 构建。macOS 通用版、角色渲染回归和共享坐标检查通过。
- 耿鬼打字时整条手臂沿肩点与手腕之间的直线伸出，手爪沿同一方向转动。双臂在两种键盘布局上逐键验证直线与宽度，并逐帧复测 H、G 的按键和离键动画。
- 任一只手按键时，耿鬼双臂使用同一打字姿势，空闲手与握鼠标的手也保持直线。逐帧检查 H 单按、G 配合鼠标及 H + G 同时按键，验证双臂宽度及手腕位置。
- 修复 F 等内侧键位的整条手臂向内倾斜。按键手的肩点在躯干范围内对齐手腕，臂侧明暗从脸部下方渐显。两种键盘布局均验证 F 短按和长按的落键角度，逐键检查肩部连接及手臂宽度。
- 修复打字时臂根与身子的接缝。肩部重叠区域用透明度过渡保留躯干明暗，伸出躯干的手臂保持不透明。臂侧高光和阴影沿手臂渐显。通过 F 键渲染抽查明暗过渡，并沿手臂中心检查躯干边界处无透明细缝。
- 按用户确认的规则调整打字手臂。肩点固定在身体两侧，肩点、手腕和手爪沿同一条直线转向键位，保留原有臂宽和肩根的明暗过渡。逐键验证两套键盘布局，逐帧复测 F、H、键鼠同用及双手按键。
- 参考宝可梦官方动画图鉴中耿鬼一只手举树果、另一只手自然下垂的姿势，左右手分别选择自己的动作。按键手从肩点到手掌成直线，空闲手自然下垂，握鼠标的手维持握姿。逐帧验证 F、H 单手按键、键鼠同用及双手按键后先松开一只手。[耿鬼官方动画图鉴](https://www.youtube.com/watch?v=6ZByh9FSIkM)
- 将耿鬼双臂和爪掌的轮廓加宽 12.5%。待机、打字、握鼠标、拎起与姿势过渡共用同一臂宽，并复测两种键盘布局的肩根贴合。
- 增大耿鬼瞳孔的移动范围，为斜眼的内侧留出可见的瞳孔面积。
- 按用户确认的规则，耿鬼直接使用其他皮肤共用的键鼠视线逻辑。只打字时看向键位，键鼠同用时混合两种输入，停键后恢复跟随光标。规范已写入 `AGENTS.md`。
- 耿鬼的嘴巴随眼睛闭合逐渐收起牙齿，完全闭眼时只保留一条闭嘴笑线。复用了露齿笑的上缘弧线，并验证眨眼、摸头闭眼、睡觉和重新睁眼。

### 本地修复（2026-11-28 · 基于 `v1.5.4`，未发布）
- 按参考图新增独立原生「耿鬼 / Gengar」皮肤，三端接入菜单、设置、持久化与命中检测。保留原有皮肤保存标识，不升级 `.kurocat` 格式。
- 耿鬼使用单源矢量轮廓、紫色身体、红眼与分齿笑口。眼睛跟随鼠标并能闭合，手臂连接鼠标和键盘，拎起时保留道具原尺寸与正确遮挡层次。
- 按追加的角色设定图修正耿鬼比例：圆厚头身与对称外张双耳，三簇额顶毛刺；缩小背刺并与三角短尾独立后置；三指尖爪与手臂连成无腕缝的轮廓，短腿向外撇，补齐爪部、背刺和尾巴的点击范围。收小笑口、调整斜眼与尖瞳反光，并减弱额头高光。新增静态全身预览，与键鼠、闭眼和拎起姿势一起检查。
- 随后按用户补充的正面照重画：平滑圆顶连入外张双耳，只露小型后置冠刺；正面不再显示侧面背刺和尾巴。眼睛和笑嘴上移，笑口加宽压扁，瞳孔改为圆底竖瞳，手臂向外下垂、双腿变短粗。按要求去掉身体、耳朵、四肢的全部渐变、阴影、高光与内部描线，三端使用单源纯色调色板。新增跨额头、耳朵、冠刺、腹部、手臂及双脚的像素取样检查，防止阴影回归。
- 按最新参考更新冠刺、下垂手臂、腿部和脸部比例，并加入分块光影。浅紫色高光沿耳缘、额顶、左臂和左侧腹部，深紫色阴影在右侧和腹底及腿内侧，眼睛和牙齿也使用独立明暗层。手臂光影沿实际曲线随握点移动。像素检查覆盖耳缘、双臂、腹底、眼睛和牙齿的明暗颜色。
- 参考哆啦 A 梦的屈膝脚部，把耿鬼的双脚改为坐姿，圆膝叠在腹部前方并保留尖爪与紫色光影。拎起时双脚随进度下垂，鼠标和数位板仍在双脚前方。11 张渲染前后对比确认变化集中在双脚所在区域，90 组 Swift / C++ 姿势、命中及道具边界检查通过。
- 按用户纠正，把圆膝改为身体底部露出的扁脚掌，保留尖爪与光影。耿鬼的手臂两侧从同一条曲线等距生成，并连续接上手爪。回归检查在 90 组姿势中沿手臂测量轮廓宽度。新增皮肤的手臂宽度要求已写入 `AGENTS.md`。
- 根据坐姿参考图，把坐姿双脚转向前方，脚趾朝上，脚掌贴在身体下缘。只随拎起进度过渡脚掌的角度和位置，复用原有轮廓和光影。11 张前后对比确认坐姿画面仅脚部像素变化，4 张完全拎起画面逐像素一致。
- 重画坐姿下半身，放宽并放平腹部下缘，在两侧画正面朝外的完整脚掌。坐姿轮廓随拎起进度过渡到原轮廓，皮肤配色、五官、手臂宽度及道具握点使用原值。4 张完全拎起的对比图逐像素一致。
- 单独重画坐姿脚掌轮廓，做成三个错落的圆趾、饱满掌面和圆脚跟。圆弧与拎起时原有的直线趾边对应插值。对比 7 张坐姿画面，变化限于脚掌区域，4 张完全拎起画面逐像素一致。
- 新增 `scripts/check-gengar.sh`：验证 90 组 Swift / C++ 身体、脸部、双脚与握点姿势一致、拎起锚点、道具尺寸与画布边界、透明区域和双脚命中、摸头闭眼与键鼠动作不干扰脸部。经典猫型的历史回归仅针对猫型，角色皮肤由专用检查覆盖。
- 本机验证 macOS 通用版与共享 C++ 场景逻辑；Windows / Linux 已同步实现，未在本机完成各自 GUI 编译或设备验证。
- 优化哆啦 A 梦拎起时携带道具的遮挡顺序：身体与脚 → 鼠标 / 数位板 → 手臂与手掌。通过角色绘制回调在画布坐标系中插入道具，两端同步；不调整道具尺寸或握点。
- 鼠标遮挡验证：18 种拎起与惯性摆动姿势的像素检查通过；静止拎起对比中，原先被脚覆盖的 116 个鼠标像素恢复显示。坐姿和皮卡丘逐像素一致，现有回归及 macOS 通用版编译通过。
- 按用户要求取消皮卡丘拎起时尾巴缩至 74% 的效果，改为保持 100% 原尺寸。macOS 与 Windows 共用 `shared/rig.json` 中的比例，保留尾巴旋转、摆动及坐姿按键动作。
- 尾巴尺寸验证：直接渲染尾巴，检查 5 档拎起进度 × 3 档尾巴摆动，修复后面积均为坐姿的约 100%，仅有栅格化误差，旧版完全拎起时仅约 54.76%；角色回归及通用版编译通过。
- 修复哆啦 A 梦拎起时手臂黑色描边被坐姿肩部蒙版裁掉的问题，macOS 与 Windows 同步。完整轮廓随拎起进度平滑显现，保留原坐姿表现与携带道具的动画。
- 后续修复肩膀连接处的斜线：黑色外轮廓与蓝色填充在同一斜切端点收尾会留下抗锯齿暗边。蓝色填充沿原切线向肩内略微延伸，保留外轮廓并覆盖接缝；macOS 与 Windows 同步。
- 修复画面左侧手臂与键盘交界的断口：前景袖根沿原切线延伸至项圈下方；从原矢量绘制中导出独立项圈红带，并在前景重绘，维持铃铛随躯干位于键盘后方。两端同步，原五张角色素材重新生成后字节一致，坐姿逐像素一致。
- 新增键盘遮挡回归：隐藏整个躯干后，1× / 2× / 4× 缩放、左右摆动与上下惯性组合下，两只前景手臂均应与项圈及头部连续相接，共 36 次手臂连通性检查。
- 验证：双臂内侧描边与 1× / 2× / 3× / 4× 肩根无暗缝像素检查通过，并检查 12 张拎起过渡与摆动图；修复前后坐姿逐像素一致。macOS 角色、皮肤、闭眼、582 点坐标与皮肤格式检查通过，arm64 / x86_64 通用版编译成功；Windows 未在本机编译。

### `v1.5.4`（2026-11-27 · 当前线上最新）
### `v1.6.3`（2026-11-30）

- **README 收录社区鸿蒙 PC 移植版（2026-11-30）**：英 / 中 / 俄三份 README 的「生态与工具」表格新增 [kurocatforharmonyos](https://github.com/544138272/kurocatforharmonyos)（[#66](https://github.com/chanke17/KuroCat/issues/66)）。
- **抬手/抓鼠渐变爪套平滑过渡**：修复 macOS / Windows / Linux 三端 `drawLimb` 与 `drawIdleFrontLeg` 在带 `partGradients`（如 `dongfeng`）或 `paws != legs` 皮肤上出现 `0.72` 硬分割线的问题，统一为 `0.70 → 0.86` 平滑渐变过渡并同步修复 Windows 重点色前臂渐变终点（`1.0 → 0.78`）。

- **普通皮肤手柄模式**：三端统一开放标准与呆猫渲染风格，按皮肤尾巴数据绘制缠绕段。三端的键位选择卡优先可见，小豆泥和大比格使用普通姿态，暂缓未确认设备的键位提示。
- **手柄尾巴层级**：三端在悬空外弧交接前后层，尾巴连续越过右脸颊和右肩键，接入前景第一圈。光影从缠绕段开始，统一白描边保留在底层。
- **Windows 手柄提示与识别**：键位选择窗置顶并保持非激活展示。综合每个 XInput 槽位和 HID 设备的实际输入锁定最近使用的手柄，补充 `xinput1_3.dll` 兜底，接受尾端有额外字节的 HID 报告。
- **比格瞳（`beagle`）多姿态还原**：皮肤工坊、官网及三端桌宠同步修正左右耳/睡姿耳/眼眶反转，常态放大头部并拉宽眼距、优化左爪层级，睡姿露出白色后脚，拎起态头部保持不动并补齐双后脚、四肢/尾巴/耳朵围绕根部定点摆动，生气态支持一点汗与两点汗交替显示。
- **官网 SEO 404 修复（2026-11-30）**：将 `scripts/homepage/template.html`、`homepage/index.html`、`homepage/en/index.html` 中 `<script type="importmap">` 的目录前缀 `"three/addons/": "./vendor/three/"` 改为精确映射 `RoundedBoxGeometry.js` 与 `RoomEnvironment.js` 两个模块文件，避免 Googlebot 解析目录路径请求 `/vendor/three/` 触发 Search Console 404 告警。

### `v1.6.2`（2026-11-29）

#### 手柄模式
- 经典小黑猫用长尾绕三圈悬住朝向自己的手柄。单键抬同侧爪，双键抬双爪，按键气泡即时跟随输入，摇杆可驱动视线。
- 首次连接时可确认 Xbox、PlayStation 或 Nintendo Switch 布局，之后可在「设置 → 互动 → 手柄模式」里改选、自动询问或关闭。macOS 读取 Game Controller，Windows 读取 XInput 和 Raw Input HID，Linux 读取 evdev 或 joydev。

#### 按键气泡与多语言界面
- 按键气泡根据系统公开的当前键盘布局显示基础字符，实体键位继续驱动猫爪和键盘动画。输入法候选及组合文本沿用按键标签（#69 / #71）。
- macOS 权限提示按文案宽度调整显示和点击区域，三端缩短容易被截断的俄文设置标签（#68）。

#### 桌宠互动与 OBS
- 三端双击打开缩放编辑框后，点击框外自动退出。角点缩放和旋转仍在框内操作。
- 三端「设置 → 互动」新增「始终保持狩猎姿态」。开启时保持捕猎圆眼和低伏姿势，暂停自动睡眠和快速晃鼠触发的眩晕（#70）。
- 三端启用 OBS 绿幕时暂停键盘流光，退出绿幕后恢复原本的流光设置。
- Windows 自动戴耳机需要应用或输出设备测到音量峰值。停播后仍保留原有的短暂静音缓冲。

#### 全屏、输入和音乐动画（含 #67）
- **macOS** 检测实际覆盖窗口所在屏幕的全屏窗口，并在睡眠唤醒后恢复全屏检测（#59）。
- **Windows** 自启注册表命令改为普通权限启动。普通按键只通过回退通道到达时恢复键盘输入，支持云桌面没有扫描码的 Delete 键（#57）。
- **Linux** 在 XWayland 光标坐标停更时用已有 evdev 相对位移保持视线跟随，精确坐标恢复后重新对齐。抚摸和悬停判定仅使用精确坐标（#39）。
- **Windows / Linux** 持续播放音乐时保持约 30 FPS 的动画调度，沿用 #54 提供的修复（#52）。
- **Linux** 复杂皮肤的身体花纹保留缓存，并在显示时随身体倾斜和压缩（#56）。

#### Windows 发布签名
- 版本标签构建可使用 SignPath。配置 `SIGNPATH_API_TOKEN` 仓库 Secret 和 `SIGNPATH_ORGANIZATION_ID`、`SIGNPATH_PROJECT_SLUG`、`SIGNPATH_SIGNING_POLICY_SLUG` 三项仓库变量后，发布流程会验证签名，再用签名文件生成 EXE 和 ZIP（#41）。
- 仓库当前尚未配置 SignPath。Defender 检测结果需由 Microsoft 分析（#25）。

#### 多屏全屏判断（#53）
- macOS 以重叠面积最大的屏幕为准判断前台窗口是否全屏，解决焦点切到外接大屏后桌宠被误隐藏的问题（#51）。

#### 多语言（#65）
- **界面语言**：新增俄语，三端设置里的语言选项改为 简体中文 / English / Русский；默认仍为简体中文。
  - macOS：`AppLanguage` + `L(zh, en, ru)`（`UserDefaults` 键 `KuroCat.Language` 取值 `zh` / `en` / `ru`）；新增 `Resources/*.lproj/InfoPlist.strings`（输入监控权限说明三语）。
  - Windows：`CatSettings::language`（注册表 `Language` = 0/1/2，同时继续写 `LanguageEnglish` 兼容旧版）+ `pickLang()`。
  - Linux：`settings.language`（配置 `language=0/1/2`，继续写 `isEnglish`）+ `T()` / `TS()`；`.desktop` 加 `Name[ru]`/`Comment[ru]`，`install.sh` / `uninstall.sh` 按终端语言输出，新增 `INSTALL.en.txt` / `INSTALL.ru.txt`。
  - 共享：`shared/UiLanguage.hpp`（`kuro_i18n::tr()`），`SkinSpec.hpp` / `KeyboardSkinSpec.hpp` / 两端 `SkinLibrary.hpp` 的错误信息随界面语言切换；`parse_test` 增加英/俄抽查（默认仍断言中文）。
  - 修复英文界面残留中文：macOS 更新弹窗与 `showInfoAlert`、Linux 更新/换装间/删除对话框、Windows 换装间与托盘气泡、内置皮肤名等。
- **文档**：`README.md` 改为英文版，中文移至 `README.zh-CN.md`，新增 `README.ru.md`，三份顶部互相切换；新增 `docs/skin-format.en.md`、`docs/skin-format.ru.md`。

#### 自动更新校验（#64）
- **安全修复 · 自动更新校验**：三端改为先请求 GitHub Release API 获取版本号与资源 SHA-256，再从 GitHub（失败时回退 WorkBuddy 镜像）下载，**哈希一致才安装**；下载地址只由常量 + 校验过的 tag 拼接。GitHub 不可达时镜像只做新版提示，点击更新改为打开下载页。
- **macOS**：使用 CryptoKit 校验 SHA-256，并用 Security 框架校验新 `KuroCat.app` 代码签名（正式签名版需与当前 App 的 designated requirement 一致，本地 ad-hoc 构建仅做哈希校验）；移除 `osascript` 管理员提权路径，目录不可写时提示并打开下载页。
- **Windows**：`fetchWorkBuddyPath` 改为通用 `fetchHttpsPath`（带 GitHub `Accept` 头、256 MB 上限），保留 `MZ`/大小检查并新增 SHA-256 校验。
- **Linux**：`curl --proto '=https'` / `wget --https-only`，校验通过后才 `tar -xzf … --no-same-owner`。
- 默认下载页改为 `https://github.com/chanke17/KuroCat/releases/latest`，镜像页仅在 GitHub 不可达时使用。
- 新增共享实现 `shared/UpdateVerify.hpp` 与测试 `tests/update-verify/update_verify_test.cpp`。

### `v1.6.1`（2026-11-28）
- 修复 macOS v2 皮肤头身裁剪和音乐播放时的渲染帧率，调整拎起下巴、爪尖与暹罗猫坐姿前臂。

### `v1.6.0`（2026-11-28）
- 支持 12 拆件像素图层及头部、四肢变形，并在应用内更新提示中展示更新日志。
- 恢复三端原位跟手拖拽及坐姿与拎起前臂的配色一致性。

### `v1.5.4`（2026-11-27）
- **交互优化**：拖拽时**点击处即平滑对齐小猫后颈**（三端同步新增 `scruffPinchCanvasPoint`，按住拖拽时窗口平滑将后颈滑到光标处，惯性取纯鼠标位移，轻点/双击不跳动）。
- **性能优化**：修复**带喷枪（Airbrush）皮肤严重卡顿**问题（macOS 预烘焙 64×64 `CGImage` 印章、Linux 预烘焙 64×64 `cairo_surface_t*` 印章、Windows 降级软光栅 `HighQualityBilinear` 为 `Bilinear`）。
- **拖拽回退与保留**：将拖拽动画回退至经典正面拎起样式，完整保留**听歌拖拽保留 2.5D 耳机与飘动音符**以及 `v1.5.3` 全部皮肤工坊/Rig 升级。
- **已知回归（P0 待修）**：本次回退误带回了旧版 `drawDragLimb` 前臂配色逻辑，已在 v1.6.0 恢复前臂与坐姿统一。

本地分支合并此版本时保留了哆啦 A 梦、皮卡丘和原有的手动更新方式，并补齐 MinGW 构建需要的 WASAPI 音频峰值接口声明。

macOS 和 Windows 的哆啦 A 梦、皮卡丘新增专属拎起姿势。拖动时各自的后颈对齐光标，身体和四肢随惯性摆动，双手携带键盘和鼠标或数位板。
拎起过程中，道具以原尺寸随双手移动和旋转，键盘握点靠近中部。

### `v1.5.3`（2026-11-27）
- **皮肤格式与四端坐标统一**：
  - 引入唯一坐标源 `shared/rig.json`、`scripts/gen-rig.py`、`shared/Rig.hpp` 与 582 点跨端回归测试 `scripts/check-rig.sh`（C++ / Swift / 官网 JS / 工坊 JS 逐点一致）。
  - 支持 `formatVersion: 2`、`minAppVersion` 版本提示，皮肤花纹数量上限由 `256` 提升至 **`1024`**。
- **皮肤工坊（`workshop.kurocat.cc`）重大修复**：
  - 修复头壳（`skull`）花纹转头时与眼睛滑脱问题：钢笔工具改为「头 / 脸」，打开旧皮肤弹出一键迁移提示条。
  - 新增「转头检查」三视图（向左转 / 正脸 / 向右转）、顶部版本兼容标签（`桌宠 x.y.z+ 可用`）、拆件画板体型与眼睛参考位校准。
- **听歌拖拽修复**：修复听歌时拖拽导致 2.5D 耳机与音符消失的问题（三端同步）。
- **设置界面与历史 P0/P1 整合**：
  - Windows & Linux 设置窗口统一为与 macOS 一致的极简纯白 3 标签页 UI。
  - 修复 Windows 蓝牙/浏览器音频检测回归、主副键交换拖拽、托盘隐藏、更新弹窗崩溃（#49）、高 DPI 重命名皮肤弹窗裁切（#35）、垂尾末端沿曲线绘制（#37）及 macOS 键盘跑马灯多模式（#45）。

### `v1.5.2`（2026-11-27）
- 跨平台性能大修、内存与安装包瘦身、macOS 极简纯白设置 UI。
- 修复 Windows `CatSettings` 字段名与 `WM_HOOK_KEY_EVENT` 消息 ID 冲突。

### `v1.5.1`（2026-11-26）
- 同步 Windows / Linux / macOS / MCP 四端版本号字符串，修复自动更新弹窗死循环问题。

### `v1.5.0`（2026-11-26）
- 新增 Douni 风格（比格犬/特殊造型 `BeagleAtlas`）、`.kurokb` 自定义键盘皮肤系统、2D 拖拽物理、旋转编辑框、原生设置 UI，修复暹罗猫生气表情渲染。

### `v1.4.9`（2026-11-26）
- 新增**听歌自动戴 2.5D 耳机与节拍律动**（三端同步）。
- 修复 Win11 蓝牙音频检测、更新弹窗、macOS 坐姿喷枪渲染、倒三角打哈欠嘴型、银河麒麟 Win+D 显示桌面与 150% DPI 窗口适配。
- 官网 Three.js / GSAP 自托管移除外部 CDN 依赖；MCP 升级至 1.4.9。

### `v1.4.8`（2026-11-26）
- 三端同步支持 `soft` / `airbrush` / `smudge` 柔边笔刷花纹渲染与打哈欠嘴型优化；修复 `tailInFront` 与 Linux X11 `None` 宏编译问题。

### `v1.4.7`（2026-11-26）
- 合并性能/移植/镜像三分支：对齐坐姿前臂根部与打字肩膀、大幅降低 macOS 空闲/跑马灯/睡眠 CPU 占用（#15）、修复水平翻转文字与鼠标映射、支持自定义皮肤目录、PR #34/#28 动画与手写笔握持中点对齐、瞳色覆盖，修复 #9/#11/#30。

### `v1.4.6`（2026-11-25）
- 修复皮肤图层顺序 / `points` / `partGradients`、颈部挂件 `lieS` 钳制与后腿体型参数；上线新版 `kurocat.cc` 官网并合并整点报时 Toast（#31）。

### `v1.4.5`（2026-11-25）
- 修复皮肤眼睛/嘴巴/`headBody`/花纹/`dazed` 渲染 Bug；强化皮肤删除与重命名入口；新增可开关水平键盘、滚轮/双指缩放、跨版本持久化按键/撸猫统计；全平台支持 `hindLeg` 部位与未知未来部位向前兼容跳过。

### `v1.4.4`（2026-11-25）
- 推出正面拎起长猫拖拽动画、拖拽动画开关，修复数位板/生气/OBS 绿幕捕获问题；发布零依赖 KuroCat MCP Server 并绑定 `kurocat.cc` 与 `workshop.kurocat.cc` 域名。

### `v1.4.3`（2026-11-25）
- 优化拎起动画避开耳朵、橘白背毛与浅色毛发睡眠眼皮可见度；修复 macOS 睡眠帧率（#20）与双色猫白前腿/卷尾接缝（#22）。

### `v1.4.2`（2026-11-25）
- Windows 移除 `.bat` 更新脚本改为原生自更新、补齐 `VERSIONINFO`/`asInvoker` manifest，将皮肤工坊提升至一级菜单；补充 SignPath 代码签名与隐私政策文档。

### `v1.4.0` – `v1.4.1`（2026-11-25）
- 正式上线本地 `.kurocat` 自定义皮肤系统、换装间、饰品挂件、2.5D 数位板与压感笔自动识别、团球睡与三段晕倒动画、经典黑猫白描边（三端）、Windows 置顶看门狗与 WPS/UIPI 权限提示。

### `v1.3.0` – `v1.3.7`（2026-11-23 – 2026-11-24）
- 4 款内置毛色、重绘暹罗猫、按键徽章与键帽字符显示、悬停甩尾彩蛋、OBS 透明/绿幕直播捕获模式、应用内自更新与国内镜像检查；修复卡键/卡爪（#11）、Windows Alt 菜单闪烁（#9）。

### `v1.2.0` – `v1.2.1`（2026-11-23）
- 全平台开机自启动、修复 Windows 穿透解锁与 GDI+ 暹罗猫肩膀渐变环绕伪影。
