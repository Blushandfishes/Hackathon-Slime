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
| 鼠鼠翻转素材 | `assets/animals/mouse/round_flip_16x16/` | 四张 16×16 关键帧与原尺寸 GIF；在 `40_animals_动物` 中可绘制 4 FPS 循环动画 |

普通史莱姆保留正面姿态与像素对齐，支持跳跃缓冲、游泳和攀爬。宿主场景通过 `in_water`、`on_climbable` 设置环境状态；`controls_enabled` 可冻结控制，`respawn()` 可重置位置。主白盒没有自动加入测试角色。

两种泡泡保留原始圆形与动画，独立到 `31_Bubbles_泡泡`。顶面碰撞为 4×1，顶边位于 8×8 图像格上方 2 世界像素，留出空隙。只有顶面落地才触发 1 秒倒计时；爆裂动画结束后隐藏 3 秒，再原位恢复碰撞并可重复触发。切换画笔时选完左侧来源，还须点选右侧对应的场景条目。

Snake 提供拼接模块、16/32 像素动画资源和独立预览；20 段原版动画现可在 `40_animals_动物` 中直接绘制，展开和变红眼等单次动画播放后停在末帧。鼠鼠的四帧翻转动画也已接入动物层，按 4 FPS 循环播放。它们用于美术与动画展示；`assets/characters/slime/` 仅放史莱姆资源，动物资源统一在 `assets/animals/`。

## 当前素材库

阴影素材、低饱和素材、ADVE、Caves of Gallet 及确认后的分类素材共同保留。原分类素材保留在 `assets/tiles/tilesets/library_all/shadow_low_saturation/`；背景、后景、动物、交互标记和前景层使用 `assets/tiles/tilesets/library_all/animals_and_caves/` 中的最新分类集，普通单向平台与泡泡使用各自的专用集：

- `阴影素材 / …`：使用桌面 `黑客松Jam/分类` 的全部 582 张图片，替换原来的“旧素材”。65 张图集保留原坐标与尺寸，并保留碰撞、地形连接及动画。
- `低饱和素材 / …`：原来的“新素材”，仅更改来源、地形与图案名称。
- `30_OneWay_单向平台` 仅保留普通平台，泡泡独立在 `31_Bubbles_泡泡`（`assets/tiles/tilesets/library_all/bubbles/35_Bubbles_泡泡.tres`）；藤蔓在 `80_Foreground_前景装饰`，梯子、绳索和铁链在 `32_Climb_梯子`。
- `40_animals_动物` 使用 `animals_and_caves/40_animals_动物.tres`，集中 ADVE、Caves、Snake、萤火虫、青蛙和鼠鼠。原来已摆放的 20 格 Snake 按原坐标和方向迁入；未有原生动画的动物保留原姿态。选择动物层后，在 **图案 / Patterns** 中可直接选择静态姿态或动画；选 Snake 场景来源时再点击右侧具体动画条目。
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
