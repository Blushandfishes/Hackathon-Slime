# Hackathon Slime 白盒工作区

双击 `打开白盒项目.cmd`，直接用本机 Godot 4.7.2 打开 `scenes/levels/main/main_levels.tscn`。也可以在 Godot 项目管理器中导入 `project.godot`。F5、F6 都可以运行这份白盒。

## 地图规格

- 横向 8 间、纵向 3 间，共 24 间；房间按行编号 001—024。
- 每间 40×22 格，每格实际 8×8 像素，每间尺寸 320×176。
- 全图尺寸 2560×528 像素，即 320×66 格；坐标从左上角 (0,0) 开始。
- 内部预览画面 320×180，房间上下各多显示 2 像素，与参考项目一致。
- 项目保留参考工程的 640×360 全局画面、1280×720 窗口、GL Compatibility、最近邻过滤、物理层和像素吸附设置。

当前场景采用 8×3 房间规格，十一个绘制图层（含独立泡泡层和动物层）支持继续摆放关卡；房间标尺、素材和预览功能保留。标尺只是辅助线，没有墙体碰撞；布局预览不包含测试角色。

## 绘制关卡

### 已接入的房间机关

白盒中新增 `Room013`、`Room017`、`Room001` 三个机关子场景，现有九个 TileMapLayer 的格子、位置与相机数据保持原样。机关只在运行实例中替换精确匹配的目标格子：013 的拉杆与四格水下平台、017 上方 10 格木塞、001 的 29 组共 66 格浅褐色土塞。普通实体地形和其他房间的格子继续保留；重新运行会恢复机关初始状态。

玩法测试使用 `scenes/levels/tests/slime_test.tscn`，打开后 F6；F10/F11/F12 可分别前往这三个房间。主白盒仍用于原来的地编预览。详细操作与测试命令见 `README.md` 的 slime_test 一节。

选择场景树中的 `TileMapLayer`，在底部 TileMap 面板选择图集和瓦片并绘制。来源列表和 **图案 / Patterns** 中分别以 **低饱和素材 / …**、**阴影素材 / …**、**ADVE / …**、**Caves of Gallet / …** 标注，可以在同一图层混合摆放。

分类素材以 `assets/tiles/tilesets/library_all/shadow_low_saturation/` 为基础；背景、后景、交互标记和前景层使用 `assets/tiles/tilesets/library_all/animals_and_caves/` 中的分类集，动物层使用 `library_all/mouse_phase_select/40_animals_动物.tres`，普通单向平台与泡泡使用各自的专用集。原“旧素材”已替换为桌面 `黑客松Jam/分类` 的图片，并命名为“阴影素材”；原“新素材”改名为“低饱和素材”。阴影图集位于 `assets/tiles/shadow_materials/atlases/`，582 张原图副本保存在同目录的 `source/`。各套来源使用独立编号，已有地编和动画配置均保留。

ADVE 来自 `C:\Users\24569\Desktop\黑客松Jam\白盒素材\adve`，已按背景、装饰、实体地形、单向平台、攀爬、液体、危险物和交互标记分类。六套地形提供完整地块图案和边缘连接；桥、梯子、旗帜和背景框架等也可直接从图案盖章。液体按原图提供静态的水面、水流、熔岩面及熔岩管分段。

ADVE 原生为 8×8，绘制版使用最近邻放大为 16×16，配合现有 0.5 图层缩放保持原像素比例。装饰版已处理统一底色透明，地形和填充格保留原底色。独立分类 TileSet 在 `assets/tiles/tilesets/adve/`，绘制图集在 `assets/tiles/adve/`；原图和 Tiled 源文件保存在 `assets/tiles/adve/source/`。原图署名为 EGORDORICHEV，随原文件保留。

ADVE 地形更外一圈现已单独整理在 **ADVE / 前景装饰 / …** 来源和图案中，包括 24 格外围植物、侧边和下挂装饰，以及六套共 24 格独立碎块。选择 `80_Foreground_前景装饰` 即可在前景绘制；这些瓦片使用透明底、没有实体碰撞。砖土地形原图没有额外外圈，独立碎块已保留。含补充内容的完整 ADVE 独立分类集在 `assets/tiles/tilesets/adve/with_foreground/`。

Caves of Gallet 同样按原生 8×8 切片并最近邻放大为 16×16，已按八种用途整理，包含洞窟地形、背景、木桥、梯子与链条、静态液体、火焰、终端箱体和装饰。独立分类集在 `assets/tiles/tilesets/cavesofgallet/`，图集与原文件在 `assets/tiles/cavesofgallet/`；水流和熔岩按原图的静态拼接段提供。

`00_Background_背景墙` 和 `10_BackDecor_后景装饰` 现均已补齐 Caves 图集左下的 15 格流水、6 格岩浆，每层提供 12 个图案。选择对应图层，在来源中选 **Caves of Gallet / 流水 / …** 或 **Caves of Gallet / 岩浆 / …**，可逐格绘制，也可在 **图案 / Patterns** 中直接选择直瀑、水花、水池边缘或垂直岩浆流整段。它们使用透明背景、没有碰撞，均为原图的静态分段；原版与 V2 共用这一区域，使用同一套切片即可。

Caves 原版与 V2 共用的三种藤蔓已从普通植物装饰中识别出来；现统一归入 `80_Foreground_前景装饰` 的 **Caves of Gallet / 藤蔓 / 分枝·直垂·弯曲** 来源。图案中可以单独选择分枝藤叶、直垂藤蔓和弯曲藤蔓；旧装饰来源继续兼容已有摆放。此前含藤蔓的原版独立分类集仍保留在 `assets/tiles/tilesets/cavesofgallet/with_vines/`。

补充的 `cog_tileset_version2.png` 已归入 **Caves of Gallet / V2 / …** 来源：六套扩展地形、内角和宽梯保持独立分类；拼接示例和黑白辅助模板放在装饰类的参考来源中。V2 原图为 8×8 网格，绘制版同样使用 16×16 切片；有效美术已去除半透明辅助底，参考模板另保留原样。原有 Caves 瓦片编号和已摆内容继续保留。

此前的分类集位于 `assets/tiles/tilesets/library_all/classified/` 和 `vines_foreground/`；当前场景引用以上述最新分类集为准。**32_Climb_梯子** 保留梯子、绳索和铁链；原先攀爬类的新旧森林藤蔓、悬挂藤蔓和 Caves 藤蔓共 9 格素材、3 个藤蔓图案统一移入 **80_Foreground_前景装饰**。已摆的 10 格藤蔓同步原位移到前景，其余地编保留。前景和后景分别使用独立素材集。`docs/vines_foreground_build.json` 和 `docs/vines_foreground_independent_audit.json` 记录此前的藤蔓迁移及核验结果。

动物素材统一在 `40_animals_动物`，专用瓦片集为 `assets/tiles/tilesets/library_all/mouse_phase_select/40_animals_动物.tres`。Snake 只显示003当前初态的静态切片和完整图案；ADVE 地面生物、Caves 蓝橙飞行生物、阴影与低饱和素材中的萤火虫和青蛙，以及鼠鼠素材继续保留。绿色卷曲物归入装饰类的 **ADVE / 植物装饰 / 绿色卷曲植物**；蓝绿方块归入背景类的 **Caves of Gallet / 背景装饰 / 蓝绿方块**。

绘制动物时选中 `40_animals_动物`，在 **图案 / Patterns** 中选择“Snake / 房间003 / 当前初始形态”，即可按现有20格布局盖章。Snake 的20段动画场景选项已从绘制面板收起，原 SpriteFrames 供运行时使用。鼠鼠来源 `6200`“鼠鼠 / 上下翻转动画 / 选择起始帧1—4”和 `6201`“鼠鼠 / 上下翻转动画 / 已摆放来源·起始帧1—4”都可直接点选四格中的任意一帧，或使用对应的 **图案 / Patterns**。所选的是翻转中的起始相位，004运行时从该帧继续4 FPS循环，无需旋转底图；原33个第1帧摆位保留。

单独测试004鼠鼠时，打开 `scenes/levels/tests/room004_mouse_test.tscn` 按 **F6**。当前33只按左右相邻（含斜向）分成17只和16只两条波浪链，保留所摆高低形状，在现有通道内按2秒周期逐列起伏，并从所选初帧按原4 FPS翻转。**Q** 暂停当下的位移和翻转画面，再按 **Q** 从原位置、帧和进度继续；**R** 才恢复所摆位置、所选初帧并重新运动。该独立测试不启用003 Snake玩法，不写回 MainLevels 地编，也不改变项目主启动场景。

火把、木支架、工业壁灯与顶灯已在装饰类独立命名，木告示牌在交互标记类，带土壁出水口在液体类。原有混合来源继续保留并标注“旧分类兼容”，用于兼容既有摆放；新绘制优先选清楚命名的分类来源。本次新增来源和原位置对照见 `data/confirmed_classification_manifest.json`，资源核对见 `docs/confirmed_classification_build.json`。

低饱和素材共 582 张 PNG，已无损整理为 79 张分类图集、736 个独立的 16×16 静态切片。原图副本保存在 `assets/tiles/jam_scene/source/`，绘制用图集在 `assets/tiles/jam_scene/atlases/`，八类 TileSet 在 `assets/tiles/tilesets/jam_scene/`；前后景装饰共用装饰类。阴影素材另有 65 张图集，保留原“旧素材”的完整物件、图集布局与动画条带。

大图可逐个 16×16 格绘制，也可在 TileMap 的 **图案 / Patterns** 中选择完整云、树、门等物件一次盖章，共保留 15 个多格物件图案。10 张动画图保留静态帧切片，并另设动画来源供预览和摆放；液体的表面与内部帧分别循环。

液体需要播放动画时，在来源列表选择名称包含 **动画** 的 blue、crimson、lava 或 swamp，或使用对应的动画图案。普通图集中的切片用于摆放静态帧。动画来源与图案已修复保存后编号截断的问题，已摆放的液体同步保留。

| 图层 | 用途 |
| --- | --- |
| 00_Background_背景墙 | 无碰撞背景墙 |
| 10_BackDecor_后景装饰 | 树木、岩石等后景 |
| 20_Solid_实体地形 | 实体地形和箱子 |
| 30_OneWay_单向平台 | 普通单向穿越平台 |
| 31_Bubbles_泡泡 | 蓝色、灰白泡泡平台 |
| 32_Climb_梯子 | 梯子、绳索和铁链 |
| 40_animals_动物 | 动物静态姿态、拼接模块与原版动画 |
| 50_Liquids_液体 | 液体及表面动画 |
| 60_Hazards_危险物 | 尖刺等危险标记 |
| 70_Interactables_交互标记 | 门、钥匙、开关等标记 |
| 80_Foreground_前景装饰 | 前景遮挡装饰及藤蔓 |

### 独立泡泡平台

两套泡泡已从 `30_OneWay_单向平台` 独立到 **`31_Bubbles_泡泡`**。专用瓦片集为 `assets/tiles/tilesets/library_all/bubbles/35_Bubbles_泡泡.tres`，只包含蓝色与灰白泡泡；原来摆放的 33 颗已按相同坐标、来源编号和方向迁移。30 层只保留普通单向平台，其余地编保持原样。

美术保留作者原始的圆形、透明边缘、阴影与完整动画，没有缩成新的像素块。蓝色完整画面为 8×8 世界像素；灰白按原图比例适配在同一个 8×8 格内。原图、原始帧表和两套独立的 SpriteFrames 都保留。只把顶面碰撞收窄为 **4×1 世界像素**，并将其顶边移到图像方格上方 **2 像素**；碰撞底边与图像方格之间留 1 像素空隙，使角色站立面与圆形画面分开。

只有角色从上方落到平台时才开始独立的 **1 秒**倒计时，离开或重复踩踏不会重置。到时立即失去支撑并播放约 0.5 秒的原生爆裂动画；动画结束后完全隐藏，隐藏满 **3 秒**原位重现，恢复碰撞并可再次触发。侧面和下方穿过不触发，未踩踏的泡泡不会自行消失。

绘制时选中 `31_Bubbles_泡泡`，打开底部 **TileMap** 面板。在左侧选蓝色或灰白来源后，**再点击右侧对应的场景名称**：蓝色 `blue_water_bubble`，灰白 `slowdevelopment_bubble`，然后用绘制工具（D）放置。只切换左侧来源会保留上一次的画笔。左侧相同的白色场记板是 Godot 的通用场景图标；红色箭头是编辑器的单向碰撞辅助标记，运行时不会显示。

可复用场景位于 `scenes/platforms/`；脚本的 `pop_delay` 默认 1 秒、`respawn_delay` 默认 3 秒。试玩场景为 `scenes/levels/tests/bubble_platform_test.tscn` 和 `scenes/levels/tests/slowdevelopment_bubble_test.tscn`。`slime_test` 继承白盒，因此同步获得独立泡泡层。实际画面对比见 `docs/bubble_grid8_preview.png`，碰撞间距示意见 `docs/bubble_platform_spacing_preview.png`；全部帧、生命周期和原地迁移核验记录在 `docs/bubble_grid_bounds_validation.json`、两套 `bubble_behavior_validation.json`、`docs/bubble_separation_validation.json` 中。

### Snake 素材与003独立测试

003房间当前20格青眼 Snake 的位置和方向完整保留，绘制素材收敛为初态实际使用的8种静态切片、1个完整初态图案。其他动物素材保持原样；独立 Snake 原素材仍位于 `assets/tiles/tilesets/animals/Snake/`。

打开 `scenes/levels/tests/room003_snake_test.tscn` 按 **F6** 单独测试。按 **Q** 原地播放0.64秒青眼变红眼，随后 **WASD** 手动连续逐格移动；003的 `20_Solid_实体地形`、房间边界和自身会阻挡前进。吃掉 `70_Interactables_交互标记` 中现有5个金币，每枚长1格；吃完最后一枚后自动沿真实成功移动的记录路线循环，首尾未闭合时先接回起点。循环阶段自动行进，**WASD** 只在手动阶段控制；**R** 恢复初态并重置轨迹和全部金币。MainLevels 普通预览不加载控制器，项目启动场景保留。

`assets/animals/Snake/` 保留原稿、16/32 像素素材、动画帧表和可直接使用的 SpriteFrames。打开 `scenes/levels/tests/snake_preview.tscn` 按 F6 可观看盘绕、展开、青眼变红眼，R 重新播放。该场景展示美术与动画，没有添加敌人行为。`data/snake_manifest.json` 与 `docs/stone_snake_import_validation.json` 记录导入及核验结果；素材准备脚本默认读取项目自带 `source/`，无需原电脑的桌面目录。

可复用的整蛇预制体为 `scenes/animals/Snake/Snake.tscn`，保持固定左上原点；16 像素版在项目的 0.5 缩放下每节为 8 像素。展开动画按 10 FPS 播放 12 帧，红眼变化按 12.5 FPS 播放 8 帧，结束后保持对应姿态。完整蛇和四向蛇头分别提供 16/32 两档 SpriteFrames，合计 20 段动画资源。`docs/stone_snake_animation_validation.json` 记录帧数、帧率、画布和实际播放衔接检查。

低饱和素材按原图像素切成 16×16 TileSet，阴影素材保留原有切割、完整物件、碰撞、地形连接和动画。十一个绘制层统一缩放为 0.5，因此实际世界格为 8×8。房间仍为 320×176，8×3 房间范围不变；普通节点在世界坐标中使用 8 像素步长。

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

`docs/whitebox_validation.json` 记录当前 8×3 场景的尺寸、图层、素材引用和导航检查结果。`docs/adve_tilesets_build.json`、`docs/cavesofgallet_tilesets_build.json` 和对应的 `data/*_manifest.json` 记录两套新增素材的分类导入结果；`docs/combined_scene_validation.json` 检查导入前后已摆瓦片和图层位置是否保留。此前两套素材的记录见 `docs/combined_tilesets_build.json`、`docs/jam_tileset_build.json` 和 `data/jam_scene_manifest.json`。

日常摆关卡不需要运行生成脚本。`tools/prepare_jam_assets.py` 和 `tools/build_jam_tilesets.gd` 会覆盖新生成的图集和 TileSet；`tools/build_combined_tilesets.gd` 会重新生成合并素材面板。手工调整这些资源后请先另存副本。

新增包的原图准备脚本为 `tools/prepare_adve_assets.py`、`tools/prepare_cavesofgallet_assets.py`。`tools/build_adve_tilesets.gd` 负责首次追加这些分类集，导入完成后可直接绘制，不需要再次运行。

历史场景备份保存在 `docs/backups/`。`docs/reference_layout_copy.json` 与 `docs/godot_ai_connection.json` 保留此前的复制和连接验收记录。`tools/import_reference_layout.gd` 保留此前 8×4 地图的迁移逻辑，日常摆放不需要运行此脚本。
