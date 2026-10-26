# Hackathon Slime 白盒工作区

双击 `打开白盒项目.cmd`，直接用本机 Godot 4.7.2 打开 `scenes/levels/whitebox_test1.tscn`。也可以在 Godot 项目管理器中导入 `project.godot`。F5、F6 都可以运行这份白盒。

## 地图规格

- 横向 8 间、纵向 3 间，共 24 间；房间按行编号 001—024。
- 每间 40×22 格，每格实际 8×8 像素，每间尺寸 320×176。
- 全图尺寸 2560×528 像素，即 320×66 格；坐标从左上角 (0,0) 开始。
- 内部预览画面 320×180，房间上下各多显示 2 像素，与参考项目一致。
- 项目保留参考工程的 640×360 全局画面、1280×720 窗口、GL Compatibility、最近邻过滤、物理层和像素吸附设置。

当前场景采用 8×3 房间规格，九个绘制图层支持继续摆放关卡；房间标尺、素材和预览功能保留。标尺只是辅助线，没有墙体碰撞；布局预览不包含测试角色。

## 绘制关卡

选择场景树中的 `TileMapLayer`，在底部 TileMap 面板选择图集和瓦片并绘制。当前九层同时提供新旧两套素材，来源列表和 **图案 / Patterns** 中分别以 **新素材 / …**、**旧素材 / …** 标注，可以在同一图层混合摆放。

当前场景使用 `tilesets/combined/` 中的合并素材面板。旧素材仍完整保留在 `assets/atlases/`、`assets/tiles/` 和 `tilesets/` 根目录；新素材及独立分类集也继续保留。两套来源使用独立编号，已有地编和新素材的动画配置均保留。

新素材共 582 张 PNG，已无损整理为 79 张分类图集、736 个独立的 16×16 静态切片。原图副本保存在 `assets/jam_scene/source/`，绘制用图集在 `assets/jam_scene/atlases/`，八类 TileSet 在 `tilesets/jam_scene/`；前后景装饰共用装饰类。

大图可逐个 16×16 格绘制，也可在 TileMap 的 **图案 / Patterns** 中选择完整云、树、门等物件一次盖章，共保留 15 个多格物件图案。10 张动画图保留静态帧切片，并另设动画来源供预览和摆放；液体的表面与内部帧分别循环。

液体需要播放动画时，在来源列表选择名称包含 **动画** 的 blue、crimson、lava 或 swamp，或使用对应的动画图案。普通图集中的切片用于摆放静态帧。动画来源与图案已修复保存后编号截断的问题，已摆放的液体同步保留。

| 图层 | 用途 |
| --- | --- |
| 00_Background_背景墙 | 无碰撞背景墙 |
| 10_BackDecor_后景装饰 | 树木、岩石等后景 |
| 20_Solid_实体地形 | 实体地形和箱子 |
| 30_OneWay_单向平台 | 单向穿越平台 |
| 40_Climb_梯子藤蔓 | 攀爬物 |
| 50_Liquids_液体 | 液体及表面动画 |
| 60_Hazards_危险物 | 尖刺等危险标记 |
| 70_Interactables_交互标记 | 门、钥匙、开关等标记 |
| 80_Foreground_前景装饰 | 前景遮挡装饰 |

新素材按原图像素切成 16×16 TileSet，旧素材保留原有切割、完整物件、碰撞、地形连接和动画。九层继续统一缩放为 0.5，因此实际世界格为 8×8。房间仍为 320×176，8×3 房间范围不变；普通节点在世界坐标中使用 8 像素步长。

## 运行时预览

| 按键 | 功能 |
| --- | --- |
| 方向键 | 切换相邻房间，边缘循环 |
| M | 切换全图与单房间 |
| 全图中左键 | 点击进入对应房间 |
| G | 显示或隐藏网格与标尺 |
| H | 显示或隐藏操作提示 |
| Home | 返回第 001 间 |

## Godot AI

Godot AI 4.3.0 已启用，运行辅助 autoload 已配置。项目使用本机现有的 Godot AI 服务（HTTP 8001 / WebSocket 9501），与参考工程共用服务，并以独立项目会话连接。打开编辑器后可在 Godot AI 面板确认连接状态。

本机 Codex 保留原有定制连接方式，因此插件的客户端检测可能显示“Codex needs to be re-configured”；绿色“Server connected”和本项目此前的实际验收结果表明连接可用。

## 检查

`docs/whitebox_validation.json` 记录当前 8×3 场景的尺寸、图层、素材引用和导航检查结果。`docs/combined_tilesets_build.json` 记录两套素材的合并结果，`docs/combined_scene_validation.json` 检查合并前后已摆瓦片和图层位置是否保持一致。`docs/jam_tileset_build.json` 和 `data/jam_scene_manifest.json` 保留新素材的生成与切片记录。

日常摆关卡不需要运行生成脚本。`tools/prepare_jam_assets.py` 和 `tools/build_jam_tilesets.gd` 会覆盖新生成的图集和 TileSet；`tools/build_combined_tilesets.gd` 会重新生成合并素材面板。手工调整这些资源后请先另存副本。

历史场景备份保存在 `docs/backups/`。`docs/reference_layout_copy.json` 与 `docs/godot_ai_connection.json` 保留此前的复制和连接验收记录。`tools/import_reference_layout.gd` 保留此前 8×4 地图的迁移逻辑，日常摆放不需要运行此脚本。
