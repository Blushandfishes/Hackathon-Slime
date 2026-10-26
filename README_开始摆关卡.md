# Hackathon Slime 白盒工作区

双击 `打开白盒项目.cmd`，直接用本机 Godot 4.7.2 打开 `scenes/levels/whitebox_test1.tscn`。也可以在 Godot 项目管理器中导入 `project.godot`。F5、F6 都可以运行这份白盒。

## 地图规格

- 横向 8 间、纵向 3 间，共 24 间；房间按行编号 001—024。
- 每间 40×22 格，每格实际 8×8 像素，每间尺寸 320×176。
- 全图尺寸 2560×528 像素，即 320×66 格；坐标从左上角 (0,0) 开始。
- 内部预览画面 320×180，房间上下各多显示 2 像素，与参考项目一致。
- 项目保留参考工程的 640×360 全局画面、1280×720 窗口、GL Compatibility、最近邻过滤、物理层和像素吸附设置。

当前场景为 8×3 个空白房间，九个绘制图层中的瓦片内容已全部清空；房间标尺、素材和预览功能保留，可直接重新摆放关卡。标尺只是辅助线，没有墙体碰撞；布局预览不包含测试角色。

## 绘制关卡

选择场景树中的 `TileMapLayer`，在底部 TileMap 面板选择瓦片并绘制。素材、图案、地形连接规则、液体和动画配置均复制自 `D:\A_Level Greybox Test`。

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

九层继续使用 16×16 TileSet，并统一缩放为 0.5，因此实际世界格为 8×8。保留图层缩放即可；普通节点在世界坐标中使用 8 像素步长。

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

`docs/whitebox_validation.json` 记录当前 8×3 空白场景的尺寸、图层、依赖和导航检查结果。`tools/validate_whitebox.gd` 可在 Godot 无窗口模式下复查白盒。`docs/reference_layout_copy.json` 与 `docs/godot_ai_connection.json` 保留此前的复制和连接验收记录。

历史场景备份保存在 `docs/backups/`。`tools/import_reference_layout.gd` 保留此前 8×4 地图的迁移逻辑；当前空白场景不需要运行此脚本。
