# 资源与关卡目录规范

本项目按用途分类资源，按正式关卡、测试关卡和房间机制区分场景。主入口为 `res://scenes/levels/main/main_levels.tscn`，由原 `whitebox_test1.tscn` 更名整理而来。

## 美术与声音资源

| 目录 | 内容与放置规则 |
| --- | --- |
| `assets/characters/slime/normal/` | 普通史莱姆贴图、图集和动画数据。`characters` 仅放史莱姆相关内容。 |
| `assets/characters/slime/tnt/` | 史莱姆 TNT 能力使用的四向角色动画及其帧资源。 |
| `assets/animals/mouse/` | 鼠鼠原尺寸动画、关键帧等动物素材。 |
| `assets/animals/Snake/` | 原“石鳞蛇”的贴图、动画、拼接部件、资源和必要源文件；对外统一称为 `Snake`。 |
| `assets/tiles/` | 所有瓦片集及其贴图、源素材、图集和构建资源。 |
| `assets/platforms/bubbles/` | 泡泡平台的动画素材与帧资源。 |
| `assets/items/tnt/` | TNT 道具图标及道具资源。 |
| `assets/vfx/explosions/` | 爆炸、闪光、烟尘等视觉特效。 |
| `assets/audio/music/` | 背景音乐。 |
| `assets/audio/sfx/` | 游戏音效。 |
| `assets/ui/icons/` | 界面图标。 |
| `assets/ui/themes/` | Godot 界面主题资源。 |
| `assets/ui/fonts/` | 界面字体及其授权文件。 |
| `assets/backgrounds/` | 独立背景图片；用于绘制地图的背景墙瓦片仍放在 `tiles`。 |
| `assets/backgrounds/murals/textures/` | 壁画系列原图；对应可复用场景位于 `scenes/backgrounds/murals/`，尺寸按世界格数配置。 |

`assets/tiles/` 下保留各素材包和用途分组：

```text
assets/tiles/
├── adve/
├── atlases/
├── cavesofgallet/
├── jam_scene/
├── shadow_materials/
├── forest/
├── vol2/
├── vol3/
├── custom_liquids/
└── tilesets/          # Godot TileSet .tres，沿用原有分类与素材库层次
```

`Snake` 动物自身的拼接部件和动画放在 `assets/animals/Snake/`；将它们用于地图绘制的 TileSet 资源统一放在 `assets/tiles/tilesets/`。内部稳定资源标识 `stone_scale_snake` 及现有 `stone_snake_*frames*.tres` 文件名保留，以兼容构建数据和已有资源。

尚无内容的标准分类目录用 `.gitkeep` 保留，后续有实际资源时按用途放入。

## 场景与脚本

```text
scenes/levels/
├── main/
│   └── main_levels.tscn
├── tests/
│   ├── slime_test.tscn
│   ├── bubble_platform_test.tscn
│   ├── slowdevelopment_bubble_test.tscn
│   └── snake_preview.tscn
└── rooms/
    ├── room_001/room_001_breakable.tscn
    ├── room_013/room_013_lift.tscn
    └── room_017/room_017_breakable.tscn
```

- `main` 存放正式关卡；项目默认启动 `main_levels.tscn`。
- `tests` 存放机制验证、角色测试和素材预览关卡，可在 Godot 中单独运行。
- `rooms/room_编号/` 存放对应房间专门设计的机制场景。新增房间沿用三位编号，例如 `room_024`。
- 关卡专用脚本在 `scripts/levels/` 中对应分类；主关卡与布局辅助脚本位于 `scripts/levels/main/`，房间脚本位于 `scripts/levels/rooms/room_编号/`。
- 可复用动物场景位于 `scenes/animals/`；Snake 场景为 `scenes/animals/Snake/Snake.tscn`，脚本为 `scripts/animals/Snake/snake_visual.gd` 与 `snake_preview.gd`。
- 道具、平台和 UI 场景分别使用 `scenes/items/`、`scenes/platforms/`、`scenes/ui/`；通用行为放入相应脚本分类，避免混入关卡目录。

## 源文件、引用与清理规则

`source/` 保留用于重建资源的原始 PNG、动画 JSON、图集坐标、必要清单及授权资料。源目录内的 `.gdignore` 用于阻止 Godot 将构建输入重复导入，不应随意删除。第三方 `LICENSE`、作者署名和包含授权信息的 README 必须保留。

素材预览图、放大演示 GIF、生成提示词和无实际用途的说明，经核查没有场景、脚本、资源或构建工具依赖后清理。不要仅按名称批量删除：`animated_*_preview.png` 中部分文件实际上是游戏使用的动画条带，已保留其有效引用。

移动资源时同步更新 `res://` 引用、导入旁文件、构建工具与 `data/` 清单；保留资源 UID，避免已有场景失去关联。Snake 构建清单使用 `data/snake_manifest.json`。新增素材优先使用用途明确的英文名称，角色、道具与特效分别归类。

历史验证报告和 `docs/backups/` 作为记录保留，内容中的旧路径表示记录产生时的状态。此次移动与删除明细见 `docs/resource_organization_manifest.json`。

## 整理后的检查

`python tools/maintenance/validate_resource_structure.py` 检查现有引用、目录、导入设置、素材清单和迁移前后的关卡数据；Godot 使用 `res://tools/maintenance/validate_resources.gd` 检查全部场景、资源与脚本能否加载。整理结果及回归记录见 `docs/resource_organization_validation.json`。

全部资源加载、两套泡泡、房间机关、Snake 动画与阴影素材检查通过。`slime_test` 的 77 项检查中，有两项普通地形一致性检查在整理前快照与整理后均未通过；结果和失败项一致，已记录，未为通过检查而改动地编或玩法。
