# Hackathon Slime

Godot 4.7.2 像素关卡工作区，包含 8×3 个房间、分类素材库、普通史莱姆控制器和可绘制的泡泡平台。

## 打开与预览

在 Godot 项目管理器中导入 `project.godot`，按 **F5** 运行白盒关卡。打开 `scenes/levels/whitebox_test1.tscn` 后按 **F6** 也可预览当前地编。Windows 本机可使用 `打开白盒项目.cmd`。

主场景保留房间预览和摆关卡用途。方向键切换房间，**M** 切换全图与单房间，**G** 切换网格，**H** 切换提示，**Home** 返回第一间。完整地编和素材使用说明见 [README_开始摆关卡.md](README_开始摆关卡.md)。

## 角色与独立演示

| 内容 | 场景或目录 | 使用方式 |
| --- | --- | --- |
| 普通史莱姆 | `scenes/player/normal_slime.tscn` | 在二维场景中实例化；A/D 或方向键移动，W/空格跳跃，S 穿过单向平台 |
| 蓝色泡泡平台 | `scenes/tests/bubble_platform_test.tscn` | 打开后 F6，用史莱姆测试落地触发、穿透和爆裂 |
| SlowDevelopment 泡泡平台 | `scenes/tests/slowdevelopment_bubble_test.tscn` | 打开后 F6，使用同一套平台逻辑测试另一套美术 |
| 石鳞蛇动画 | `scenes/tests/stone_scale_snake_preview.tscn` | 打开后 F6，播放盘绕、展开和变红眼；R 重新播放 |
| 鼠鼠翻转素材 | `assets/characters/mouse/round_flip_16x16/` | 四帧 16×16 图集，每帧 250 毫秒，1 秒循环；附 GIF 预览和动画参数 |

普通史莱姆保留正面姿态与像素对齐，支持跳跃缓冲、游泳和攀爬。宿主场景通过 `in_water`、`on_climbable` 设置环境状态；`controls_enabled` 可冻结控制，`respawn()` 可重置位置。主白盒没有自动加入测试角色。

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
```

这些检查刷新对应的 `docs/` 报告，不保存或重建地编场景。组合检查的 `--capture-before` 选项用于迁移前建立基线，常规验证时不要添加。

2026-10-27 的整合结果见 `docs/integration_validation.json`：泡泡行为、动画和素材分类检查通过，全部资源引用存在；关卡仍有 13 格后景装饰位于地图范围外，且当前地编与历史快照不同，因此范围检查和历史布局比较保留失败结果，已编辑的格子与原快照均原样保留。
