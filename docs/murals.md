# 壁画背景资源

壁画按完整图片作为无碰撞的背景摆件管理。该分类用于史莱姆王及后续同系列美术，不需要把一张壁画拆成几十个瓦片。

## 当前壁画

史莱姆王已放入 `scenes/levels/main/main_levels.tscn` 的 `11_Mural_壁画/SlimeKing_Room002`，位于 **002 房间**。左上角世界坐标为 `(440,64)`，即全图格坐标 `(55,8)`。主关卡默认相机保持不变，从第一间向右切换一次即可看到第二间。

项目每格为 8×8 世界像素，6×6 格对应 **48×48 世界像素**。原始图片为 1254×1254，保持原文件、透明通道及透明边距，通过场景中的显示缩放适配尺寸。这里的 6×6 指整张图片画布；透明边距没有自动裁掉。

壁画深度为 `-20`，在背景墙 `-50`、后景装饰 `-30` 前面，在实体地形 `0` 后面。它不包含碰撞、触发器或玩法逻辑。主关卡的继承场景也会获得这张背景壁画。

## 分类目录

| 位置 | 用途 |
| --- | --- |
| `assets/backgrounds/murals/textures/` | 壁画图片。`slime_king.png` 与提供的 PNG 字节一致，仅使用便于引用的英文文件名。 |
| `scenes/backgrounds/murals/mural_base.tscn` | 壁画通用模板。 |
| `scenes/backgrounds/murals/slime_king.tscn` | 可直接复用、拖入关卡的史莱姆王壁画。 |
| `scripts/backgrounds/mural_2d.gd` | 根据格数计算显示尺寸，保持图片比例。 |
| `data/murals_manifest.json` | 名称、来源、文件校验、尺寸及摆放位置清单。 |

壁画属于背景美术，独立于角色、动物及地形瓦片分类。

## 摆放与后续图片

在 Godot 中将 `slime_king.tscn` 拖入 `11_Mural_壁画`，移动壁画实例即可。位置按 8 世界像素吸附，不要依靠手动缩放修改大小。在检查器的“壁画”分组里，`Footprint Cells` 表示占几格；`Artwork` 指定图片。默认保持比例，非正方形图片会在指定范围内居中。`Show Editor Footprint` 可以显示编辑器尺寸框，运行时不显示。

后续图片可用同一模板登记，默认仍为 6×6 格。例如在工程目录运行：

```text
python tools/import_mural.py "新壁画.png" --id new_mural --title "新壁画名称" --cells 6 6
```

这会生成独立图片和壁画场景，并更新分类清单；已有不同图片不会被悄悄覆盖。随后把新场景拖入 `11_Mural_壁画`。不同壁画可以分别设置格数，原图比例与透明度继续保留。

验证脚本为 `res://tools/validate_murals.gd`，结果见 `docs/murals_validation.json`；002 房间实际渲染预览见 `docs/murals/slime_king_room002.png`。
