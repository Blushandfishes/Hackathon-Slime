# Hackathon Slime

Godot 4.7.2 像素关卡工作区，包含 8×3 个房间、分类素材库、普通史莱姆控制器和可绘制的泡泡平台。

## 打开与预览

在 Godot 项目管理器中导入 `project.godot`，按 **F5** 运行白盒关卡。打开 `scenes/levels/main/main_levels.tscn` 后按 **F6** 也可预览当前地编。Windows 本机可使用 `打开白盒项目.cmd`。

主场景保留房间预览和摆关卡用途。方向键切换房间，**M** 切换全图与单房间，**G** 切换网格，**H** 切换提示，**Home** 返回第一间。完整地编和素材使用说明见 [README_开始摆关卡.md](README_开始摆关卡.md)；资源位置与新增文件规则见 [资源与关卡目录规范](docs/resource_organization.md)。

## slime_test 二维玩法测试

打开 `scenes/levels/tests/slime_test.tscn`，按 **F6** 运行。它继承正式关卡 `main_levels`，从 014 房间直接开始二维游玩，默认已获得并选中 TNT。房间专属机关分别位于 `scenes/levels/rooms/room_001/`、`room_013/` 和 `room_017/`。

| 操作 | 按键 |
| --- | --- |
| 移动 / 二段跳 | A、D / W 或空格；兼容方向键 |
| 攀爬 / 下穿单向平台 | W、S / S |
| 选择 TNT 或普通形态 | Q 打开能力面板，点击选择；Q 或 Esc 关闭 |
| 放置 TNT | 鼠标左键；2 秒后爆炸，4 格内向外弹飞最多 10 格，实体墙会阻挡 |
| 回到 014 出生点 | R 或 F8 |
| 测试拉杆 / 木堵 / 土堵 | F10 前往 013，F11 前往 017，F12 前往 001 |
| 音乐 / 音效开关 | M / N |

接触水面会死亡并回到当前测试房间的出生点，音乐持续播放；重生清除炸药，保留本次运行已启动的浮台和已炸开的通道。Q 面板暂停玩家、炸药、机关动画和重生淡出。013 拉杆使四格水下平台在 2 秒内升起；017 指定木塞和 001 的独立土塞可被 TNT 炸开，普通石墙、木地板及其他实体地形保留。

本次仅移植 `codex/wei-world-20261028` 的指定二维玩法和两段音频，来源提交为 `c97dfc2`。项目默认入口、白盒地编和已有素材继续保留；一维开场、标题菜单、三维章节和 Windows 成品未移入。运行测试：

```text
godot --headless --fixed-fps 60 --path . --script res://tools/test_slime_test.gd
godot --headless --fixed-fps 60 --path . --script res://tools/test_ported_room_mechanisms.gd
```

实际检查记录位于 `docs/slime_test_validation.json` 和 `docs/ported_room_mechanisms_validation.json`。

## 角色与独立演示

| 内容 | 场景或目录 | 使用方式 |
| --- | --- | --- |
| 普通史莱姆 | `scenes/player/normal_slime.tscn` | 在二维场景中实例化；A/D 或方向键移动，W/空格跳跃，S 穿过单向平台 |
| 蓝色泡泡平台 | `scenes/levels/tests/bubble_platform_test.tscn` | 打开后 F6，用史莱姆测试落地触发、穿透和爆裂 |
| SlowDevelopment 泡泡平台 | `scenes/levels/tests/slowdevelopment_bubble_test.tscn` | 打开后 F6，使用同一套平台逻辑测试另一套美术 |
| Snake 动画 | `scenes/levels/tests/snake_preview.tscn` | 打开后 F6，播放盘绕、展开和变红眼；R 重新播放 |
| 003 Snake 玩法测试 | `scenes/levels/tests/room003_snake_test.tscn` | 打开后 F6；Q 变红眼，WASD 移动吃金币，R 重置 |
| 004 Mouse 玩法测试 | `scenes/levels/tests/room004_mouse_test.tscn` | 打开后 F6；Q 暂停／继续上下位移和翻转，R 重置 |
| 鼠鼠翻转素材 | `assets/animals/mouse/round_flip_16x16/` | 四张 16×16 关键帧与原尺寸 GIF；可选择任意一帧作为地图初态 |

普通史莱姆保留正面姿态与像素对齐，支持跳跃缓冲、游泳和攀爬。宿主场景通过 `in_water`、`on_climbable` 设置环境状态；`controls_enabled` 可冻结控制，`respawn()` 可重置位置。主白盒没有自动加入测试角色。

两种泡泡保留原始圆形与动画，独立到 `31_Bubbles_泡泡`。顶面碰撞为 4×1，顶边位于 8×8 图像格上方 2 世界像素，留出空隙。只有顶面落地才触发 1 秒倒计时；爆裂动画结束后隐藏 3 秒，再原位恢复碰撞并可重复触发。切换画笔时选完左侧来源，还须点选右侧对应的场景条目。

003 Snake 测试保留房间中当前的 20 格青眼初态。按 **Q** 后原地播放 0.64 秒变红眼动画，随后用 **WASD** 手动连续逐格移动；003 的 `20_Solid_实体地形`、房间边界和蛇身会阻挡前进。吃掉 `70_Interactables_交互标记` 中现有的 5 个金币，每枚增加一格蛇身；吃完最后一枚后，蛇自动沿真实成功移动的记录路线循环，首尾未闭合时先接回起点。循环阶段自动行进，**WASD** 只在手动阶段控制；**R** 恢复初始蛇身，重置轨迹和金币。控制器只在这个独立测试中启用，MainLevels 继续普通预览，项目启动场景保留。

Snake 原版 16/32 像素 SpriteFrames 和动画预览继续保留，绘制面板只提供003当前初始形态。其他动物素材保持原样；动物资源位于 `assets/animals/`。

004 Mouse 测试读取当前33只鼠鼠的摆放，按左右相邻（含斜向相邻）分成17只和16只两条波浪链。保留原先高低形状，各列在现有通道内以2秒周期依次起伏，翻转按原4 FPS从所选初帧播放。按 **Q** 暂停当下的位置和翻转画面，再按 **Q** 从暂停的位置、帧和进度继续；按 **R** 才回到所摆位置、所选初帧并重新运动。该场景只测试鼠鼠，不启用003的 Snake 玩法；运行不写回 MainLevels 地编，项目启动场景保留。

## 当前素材库

壁画系列使用独立背景分类，史莱姆王已作为 6×6 格摆件放在 002 房间的 `11_Mural_壁画` 节点下。使用方式和后续图片登记见 [壁画背景资源](docs/murals.md)。

桌面“黑客松Jam/素材”的六套新增资源已接入九类绘制图层，当前组合素材库位于 `assets/tiles/tilesets/library_all/new_materials/`，保留原有素材并追加新来源。新增资源的分类、独立瓦片集、完整图案和 Ruin 去重说明见 [新增素材使用说明](docs/new_materials_import.md)。

阴影素材、低饱和素材、ADVE、Caves of Gallet 及确认后的分类素材共同保留。原分类素材保留在 `assets/tiles/tilesets/library_all/shadow_low_saturation/`；背景、后景、交互标记和前景层使用 `assets/tiles/tilesets/library_all/animals_and_caves/` 中的分类集，动物层、普通单向平台与泡泡使用各自的专用集：

- `阴影素材 / …`：使用桌面 `黑客松Jam/分类` 的全部 582 张图片，替换原来的“旧素材”。65 张图集保留原坐标与尺寸，并保留碰撞、地形连接及动画。
- `低饱和素材 / …`：原来的“新素材”，仅更改来源、地形与图案名称。
- `30_OneWay_单向平台` 仅保留普通平台，泡泡独立在 `31_Bubbles_泡泡`（`assets/tiles/tilesets/library_all/bubbles/35_Bubbles_泡泡.tres`）；藤蔓在 `80_Foreground_前景装饰`，梯子、绳索和铁链在 `32_Climb_梯子`。
- `40_animals_动物` 使用 `assets/tiles/tilesets/library_all/mouse_phase_select/40_animals_动物.tres`。Snake 只保留003当前初态使用的 8 种静态切片和“Snake / 房间003 / 当前初始形态”图案，20 格已摆放位置、方向保留；原20段场景选项不再展示，SpriteFrames 原资源供运行时使用。ADVE、Caves、萤火虫、青蛙和鼠鼠等其他动物继续保留。
- 鼠鼠的两个来源都能直接点选四格中的任意一格：`6200`“鼠鼠 / 上下翻转动画 / 选择起始帧1—4”和 `6201`“鼠鼠 / 上下翻转动画 / 已摆放来源·起始帧1—4”。所选的是翻转过程中的起始相位，004运行时从这一帧继续按4 FPS播放，无需旋转底图；也可用对应的 **图案 / Patterns** 摆放。原33个第1帧摆位保留。
- `00_Background_背景墙` 与 `10_BackDecor_后景装饰` 每层补齐 Caves 左下角的 21 格静态流水与岩浆、12 个图案。来源中可逐格选择，**图案 / Patterns** 中可直接盖章直瀑、水花、水池边缘和垂直岩浆流；这些切片没有碰撞。原版与 V2 共用这一区域，沿用同一套原图切片。

原始阴影图片在 `assets/tiles/shadow_materials/source/`，绘制图集在 `assets/tiles/shadow_materials/atlases/`。013 房间的拉杆和移动平台同步使用阴影贴图。`slime_test` 继承当前白盒，会同步使用这套瓦片集。导入与地编保留检查见 `docs/shadow_material_validation.json` 和 `docs/shadow_scene_preservation.json`。

构建所需的原始素材、帧表、授权资料和导入清单继续保留；未被使用的生成提示词、说明和演示预览已清理，TNT 来源与动画参数移到 `docs/asset_sources/tnt.md`。所有瓦片图像与 TileSet 位于 `assets/tiles/`；历史场景及验收记录位于 `docs/`。日常摆关卡无需重新运行素材构建或迁移脚本。

## 检查

使用 Godot 可执行文件运行下列命令（将 `godot` 替换为本机路径）：

```text
godot --headless --path . --script res://tools/validate_whitebox.gd
godot --headless --path . --script res://tools/validate_combined_scene.gd
godot --headless --path . --script res://tools/validate_jam_animation_ids.gd
godot --headless --path . --script res://tools/audit_material_classification.gd
godot --headless --fixed-fps 60 --path . --script res://tools/test_bubble_platform.gd
godot --headless --fixed-fps 60 --path . --script res://tools/test_bubble_platform.gd -- --slowdevelopment
```

这些检查刷新对应的 `docs/` 报告，不保存或重建地编场景。组合检查的 `--capture-before` 选项用于迁移前建立基线，常规验证时不要添加。

2026-10-27 的整合结果见 `docs/integration_validation.json`：泡泡行为、动画和素材分类检查通过，全部资源引用存在；关卡仍有 13 格后景装饰位于地图范围外，且当前地编与历史快照不同，因此范围检查和历史布局比较保留失败结果，已编辑的格子与原快照均原样保留。
