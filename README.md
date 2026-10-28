# 维世界 / Hackathon Slime

## 下载与运行（2026-10-28）

本分支保存已验收的游戏更新，独立于 `main`，未执行合并。

- **Windows 64 位成品**：[下载维世界.exe](releases/windows-x64/维世界.exe)（44.21 MB；进入文件页点击 Download raw file）。单个 EXE 内嵌游戏资源。
- **编辑项目**：使用 Godot 4.7.2 导入根目录 `project.godot`，按 F5 从菜单开始。
- **发行说明与校验**：[Windows 发行记录](docs/windows-release-20261028/README.md)，[游玩说明](releases/windows-x64/游玩说明.txt)。

菜单使用“维世界”像素标题；同一首背景音乐贯穿菜单、一维、二维和三维，史莱姆起跳与二段跳带跳跃音效。M 切换音乐，N 切换音效。

Godot 4.7.2 像素关卡工作区，包含 8×3 个房间、分类素材库、普通史莱姆控制器和可绘制的泡泡平台。

## 打开与预览

在 Godot 项目管理器中导入 `project.godot`，按 **F5** 进入开始页 `scenes/ui/start_screen.tscn`。页面使用提供的原图，下方的小字 **“开始游戏”** 可点击；点击后图片淡出，一条带淡红辉光的线从画面中央向两侧展开，左侧蓝色史莱姆小点随后出现，再接入 `scenes/levels/slime_adventure.tscn`。动画约 1.6 秒，展开先快后慢，完成后才启用游戏操作。

游戏从 **014 房间的一维状态**开始：曲翘点最初隐藏，按 D 向右走到屏幕右侧撞墙后，身后的曲翘点出现并持续发出水波纹；按 A 返回，越靠近它，辉光、空间扭曲和局部二维地图越明显。到达后按 Z 展开二维。一维速度由 135 调至 **100 像素/秒**。Windows 本机也可使用 `打开白盒项目.cmd` 打开工程。

主游戏使用 **1280×720 原生渲染**，摄像机缩放为 4，仍显示同样的 320×180 世界范围。原像素素材和关卡尺寸不变，字体、辉光、扭曲和水波在更高分辨率下渲染。

二维操作：**A/D** 移动，**W / 空格** 跳跃，空中再次按下可二段跳，落地后恢复，**S** 穿过单向平台，梯子上用 **W/S** 上下移动；**Q** 打开能力选择，按 **Q / Esc** 关闭。获得道具前能力栏为空，获得 TNT 后可选择 **TNT / 普通形态**。史莱姆显示尺寸为 **15×15**，保持正面朝向。

地图中的棕红色木脚手架可从下方穿过、落在顶面站立，按 S 可向下穿过；下方支架不挡住身体。全图现有 19 格和全部 5 种拼接样式已通过实际碰撞检查，保留原有正确的单向碰撞配置。

主游戏中**接触水面即死亡**，短暂淡出后回到出生点，007 测试水池也遵循该规则。自然游玩默认回到 014 的出生点；测试快捷入口会将重生点设在相应房间的安全位置。死亡清除已放置的 TNT，保留已获得的能力和已拉动的机关。

接触 **013 房间的拉杆**后，原水下四格金属平台会作为一个整体在 **2 秒**内浮起。最终平台顶面位于水面上方 1 像素，贴图和碰撞同步升起，可以站立并跳回岸边；死亡后平台保持升起状态。

接触 **019 房间的宝箱**会自动获得并选中 TNT。选中后按**鼠标左键**放置，可重复使用；空中放置的 TNT 会自然下落，放置 **2 秒**后爆炸。爆炸将 **4 格（32 像素）**内的玩家沿 **TNT 指向玩家**的方向推出 **10 格（80 像素）**，遇到实体墙壁提前停止，爆炸本身不造成伤害。击飞使用素材包的四向无翻滚动画，斜向击飞仍按实际方向计算。

**017 房间的挡路木块**可用 TNT 炸开，打开向上的通道。爆炸会同步移除木块的画面与碰撞，玩家走远后炸药仍能破坏范围内的木块；普通石墙保留。已炸开的通道在本次运行内保持开放，重新 F5 运行恢复。

**001 房间的浅褐色土块**同样可以炸开，共 29 处独立堵口、66 格。每个短堵口受到爆炸后碎裂，普通石砖会挡住爆炸，远处堵口保留；不会一次清空整个房间。

**001 房间原宝箱处现为通往三维章节的曲翘点**，持续放出蓝色水波。根据下方提示靠近它，二维空间会逐渐扭曲，辉光中显现真正的三维关卡；到达后按 **Z**，二维平面绕入口旋转展开，以先快后慢的动画进入三维世界。过渡中 **Q** 可暂停和恢复。014 的一维开场仍是整个游戏的起点。

三维章节已合并在 `chapters/world3d/`，包含指定“123D-动物守卫版”的关卡、史莱姆、守卫、机关、美术和音效，在同一个游戏窗口衔接。进入后用 **WASD / 方向键**移动；根据关卡引导解锁 **Z 降维、X 升维**，平面跳跃使用 **W / 空格**。二维现场和已取得的 TNT 保存在本次运行中。三维关卡使用原版 1152×648 逻辑画布以保持角色投影和维度遮罩对齐，窗口仍为 1280×720。Windows 配置使用已实际验证的原生 OpenGL。

可按 **F12** 前往 001，经过土块谜题到原宝箱位置体验入口。原始三维项目的资源已复制到工程内，移动本工程后仍可运行；资源来源和原文件校验见 `data/world3d_merge_manifest.json`。

**F7** 进入或重置 **007 测试房间**，**F8** 重新开始 014 房间的一维流程。测试房间包含 8 / 16 / 24 像素台阶、两种踩踏后 2 秒爆裂的泡泡、梯子与水池；在 `scenes/tests/room_007_test.tscn` 中可继续编辑。

**F9** 可直接进入 019 房间测试宝箱和 TNT，**F10** 进入 013 房间测试拉杆、水面和浮台，**F11** 进入 017 房间测试炸开木块，**F12** 进入 001 房间测试土块。F7—F12 会清除已放置的炸药，保留本次运行已获得的道具；测试入口不会直接赠送 TNT，需先在 019 开箱。重新 F5 运行后需再次开箱。打开 Q 能力界面时，一维特效、浮台升起、碎屑、炸药倒计时与击飞过程一起暂停。

原地编场景 `scenes/levels/whitebox_test1.tscn` 保留，打开后按 **F6** 运行布局预览：方向键切换房间，**M** 切换全图与单房间，**G** 切换网格，**H** 切换提示，**Home** 返回第一间。完整地编和素材使用说明见 [README_开始摆关卡.md](README_开始摆关卡.md)。

## 角色与独立演示

| 内容 | 场景或目录 | 使用方式 |
| --- | --- | --- |
| 普通史莱姆 | `scenes/player/normal_slime.tscn` | 在二维场景中实例化；A/D 或方向键移动，W/空格二段跳，S 穿过单向平台 |
| 001 可破坏土块 | `scenes/levels/room_001_breakable.tscn` | 按原地图中的浅褐色土块自动识别独立堵口；获得 TNT 后按 F12 测试 |
| 007 测试房间 | `scenes/tests/room_007_test.tscn` | 编辑测试地编；运行主游戏后按 F7 进入或重置 |
| 013 拉杆浮台 | `scenes/levels/room_013_lift.tscn` | 在原地编上替换拉杆与四格水下平台；运行主游戏后按 F10 测试 |
| 017 可破坏木块 | `scenes/levels/room_017_breakable.tscn` | 对应原地编的挡路木块；获得 TNT 后按 F11 测试向上通路 |
| 019 TNT 宝箱定位 | `scenes/levels/room_019_tnt.tscn` | 在原 019 地编上定位出生点与宝箱；运行主游戏后按 F9 测试 |
| 蓝色泡泡平台 | `scenes/tests/bubble_platform_test.tscn` | 打开后 F6，用史莱姆测试落地触发、穿透和爆裂 |
| SlowDevelopment 泡泡平台 | `scenes/tests/slowdevelopment_bubble_test.tscn` | 打开后 F6，使用同一套平台逻辑测试另一套美术 |
| 石鳞蛇动画 | `scenes/tests/stone_scale_snake_preview.tscn` | 打开后 F6，播放盘绕、展开和变红眼；R 重新播放 |
| 鼠鼠翻转素材 | `assets/characters/mouse/round_flip_16x16/` | 四帧 16×16 图集，每帧 250 毫秒，1 秒循环；附 GIF 预览和动画参数 |

普通史莱姆保留正面姿态与像素对齐，支持二段跳、跳跃缓冲和攀爬。独立角色场景默认使用二维控制，并保留 `in_water` 游泳接口供其他演示使用；主游戏改为触水死亡，不启用游泳。宿主场景通过 `on_climbable` 设置攀爬状态，`controls_enabled` 可冻结控制，`respawn()` 可重置位置。原白盒场景继续用于地编预览，角色与游戏流程由新主场景接入。

两种泡泡各占一格，只有从顶面踩上时才开始独立的 2 秒倒计时，离开或重复踩踏不会重置。到时关闭支撑碰撞，播放爆裂后删除；重新加载场景恢复。在 `30_OneWay_单向平台` 的场景来源或图案中选取泡泡即可绘制。

石鳞蛇提供拼接模块、16/32 像素动画资源和独立预览，目前用于美术展示。鼠鼠保留为独立素材包，尚未添加角色控制或场景播放逻辑。

## 当前素材库

旧素材、Jam、ADVE、Caves of Gallet 及确认后的分类素材共同保留。当前场景使用的 TileSet 以场景内引用为准：

- `30_OneWay_单向平台`：`tilesets/library_all/bubbles_slowdevelopment/`，包含两种泡泡。
- `40_Climb_梯子` 与 `80_Foreground_前景装饰`：`tilesets/library_all/vines_foreground/`；藤蔓统一作为前景装饰，梯子、绳索和铁链留在攀爬层。
- `70_Interactables_交互标记`：`tilesets/library_all/stone_snake/`，在原分类素材上补入石鳞蛇模块。
- 其余图层：`tilesets/library_all/classified/`。

原始素材、作者说明、生成说明和导入清单随项目保留；历史场景及验收记录位于 `docs/`。日常摆关卡无需重新运行素材构建或迁移脚本。

## 检查

使用 Godot 可执行文件运行下列命令（将 `godot` 替换为本机路径）：

```text
godot --headless --path . --script res://tools/validate_whitebox.gd
godot --headless --path . --script res://tools/validate_combined_scene.gd
godot --headless --path . --script res://tools/validate_jam_animation_ids.gd
godot --headless --path . --script res://tools/audit_material_classification.gd
godot --headless --fixed-fps 60 --path . --script res://tools/test_bubble_platform.gd
godot --headless --fixed-fps 60 --path . --script res://tools/test_bubble_platform.gd -- --slowdevelopment
godot --headless --fixed-fps 60 --path . --script res://tools/test_room013_lift.gd
godot --headless --fixed-fps 60 --path . --script res://tools/test_water_contact.gd
godot --headless --fixed-fps 60 --path . --script res://tools/test_room013_gameplay.gd
```

这些检查刷新对应的 `docs/` 报告，不保存或重建地编场景。组合检查的 `--capture-before` 选项用于迁移前建立基线，常规验证时不要添加。

2026-10-27 的整合结果见 `docs/integration_validation.json`：泡泡行为、动画和素材分类检查通过，全部资源引用存在；关卡仍有 13 格后景装饰位于地图范围外，且当前地编与历史快照不同，因此范围检查和历史布局比较保留失败结果，已编辑的格子与原快照均原样保留。
