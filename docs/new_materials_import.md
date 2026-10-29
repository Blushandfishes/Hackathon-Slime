# 新增素材包与瓦片集

本次导入桌面“黑客松Jam/素材”中的六套资源。主关卡已接入九类组合素材库，原有瓦片编号、碰撞、图案和地编数据保留。

## 直接使用

打开 `scenes/levels/main/main_levels.tscn`，选择相应 `TileMapLayer`，在底部 TileMap 面板选择以素材包名称开头的来源或图案。各层当前使用 `assets/tiles/tilesets/library_all/new_materials/` 中的组合瓦片集。

| 类别 | 图层/素材库文件 |
| --- | --- |
| 背景墙 | `00_Background_背景墙` |
| 后景装饰 | `10_BackDecor_后景装饰` |
| 实体地形 | `20_Solid_实体地形` |
| 单向平台 | `30_OneWay_单向平台` |
| 梯子、绳链 | `32_Climb_梯子` |
| 液体 | `50_Liquids_液体` |
| 尖刺等危险物 | `60_Hazards_危险物` |
| 拾取物、入口和角色姿态标记 | `70_Interactables_交互标记` |
| 花草、藤蔓等前景装饰 | `80_Foreground_前景装饰` |

六个名称前缀为 `0x72`、`Desert Ruins`、`Temple`、`Cave Starter`、`Stringstar Fields`、`Ruin Entrance`。独立素材包按用途拆分为 34 份 `.tres`，位于 `assets/tiles/tilesets/new_materials/素材包名/`。

## 分类与切片

| 素材包 | 原生网格 | 内容 |
| --- | --- | --- |
| 0x72 | 8×8 | 苔藓和泥岩地形、砖墙、绳链、木构件、花草、光点及人形静态姿态 |
| Desert Ruins | 16×16 | 砂岩砖、洞窟边缘、拱门、断墙、尖刺和碎屑 |
| Temple | 16×16 | 两套九宫格地形、圆石、单向平台、梯子、尖刺、宝箱、钥匙、药水等 |
| Cave Starter | 16×16 | 16 格洞壁及完整 4×4 墙面图案 |
| Stringstar Fields | 16×16 | 地形、平台、秋树、花草、垂藤和三层独立远景 |
| Ruin Entrance | 8×8 | 岩地、断柱、砖墙、雕像、灯笼、木桥、梯链、藤蔓、月亮及静态水流/熔岩 |

8×8 资源使用最近邻放大两倍，统一为项目的 16×16 TileSet；现有图层缩放仍为 0.5。16×16 资源保留原尺寸。完整树、地块、拱门、雕像、背景等提供可直接盖章的图案。地形带实体碰撞，平台使用单向碰撞，危险物使用独立危险层；背景和装饰无碰撞。部分不规则地形使用实际透明轮廓的凸包，圆石与 Temple 尖刺另有明确多边形。

两个 Aseprite 文件都只有一个时间轴帧，没有动画标签。导出的水流、熔岩和姿态按静态资源标注。

## Ruin Entrance 去重

从 Aseprite 源图中识别到 887 个有效格，对应 781 种不同像素，其中 99 种已存在于项目中；这些已存在的图像共出现 152 格，直接复用原瓦片引用。素材内部 106 个重复格通过规范引用合并。

最终只新增 682 张唯一像素切片，打包在一张 `256×688` 图集中。不同用途需要不同碰撞时共享同一贴图区域，避免重复存储图像。完整图案会引用保留的坐标，复用条目也能在 `Ruin Entrance / 复用 / …` 图案中找到。

`Ruins.png`、`demonstrate.png`、JPEG 是示意画面，仅保留在不参与导入的 `source/`。右侧半透明黑白连接模板和 Stringstar 的调色板点已从工作贴图排除；原始源文件保留原字节。

## 资源位置与重建

- 工作贴图：`assets/tiles/new_materials/`。
- 原始素材：各包的 `source/`，带 `.gdignore`，不会重复导入演示图片。
- Stringstar 远景：`assets/backgrounds/new_materials/stringstar/`。
- 非史莱姆人形姿态：`assets/npcs/new_materials/tileset_0x72/`。
- 分类和提取规则：`data/new_materials_import_spec.json`；生成清单：`data/new_materials_manifest.json`。
- 预览：`docs/new_materials_preview.png`。

日常摆关卡无需重建。需要重建时先保存场景，再依次运行 `tools/prepare_new_materials.py`、Godot 的 `res://tools/build_new_materials.gd`、`tools/apply_new_materials.py`，最后运行 `res://tools/validate_new_materials.gd`。准备脚本默认读取项目内原稿，新增目录复制源文件时才需要传 `--source`。

构建检查记录：`docs/new_materials_build.json`；接入记录：`docs/new_materials_assignment.json`；资源与碰撞验证：`docs/new_materials_validation.json`。
