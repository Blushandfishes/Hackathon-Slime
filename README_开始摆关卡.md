# Hackathon Slime 白盒工作区

双击 `打开白盒项目.cmd`，用本机 Godot 4.7.2 打开工程；也可以在 Godot 项目管理器中导入 `project.godot`。**F5** 进入 `scenes/ui/start_screen.tscn` 开始页，点击下方“开始游戏”，横线从中央向两侧展开、左侧蓝点出现后接入主游戏 `scenes/levels/slime_adventure.tscn`。开始图为 `assets/ui/start_background.png`，可在开始场景中编辑按钮位置与字号；过渡脚本为 `scripts/ui/start_screen.gd`。**F8** 仍直接重置一维剧情；打开 `scenes/levels/whitebox_test1.tscn` 后按 **F6** 运行原地编预览。

主游戏从 **014 房间的一维状态**开始，移动速度由 135 调至 **100 像素/秒**。曲翘点最初隐藏，按 D 向右移动到屏幕右侧，撞到看不见的墙后显示“呀！好痛、看来这里有一堵我看不见的墙”的提示。身后靠近屏幕中央的曲翘点随后出现并持续发出水波纹；按 A 返回，越接近，辉光、空间扭曲和局部二维地图显现越明显。到达后按 Z，以史莱姆所在切片为基准展开二维。展开后 A/D 移动、W 或空格跳跃（空中再按一次可二段跳，落地恢复）、S 穿过单向平台，梯子上用 W/S 上下移动。Q 打开能力选择，获得道具前没有可选能力，获得 TNT 后可选择 TNT 或普通形态；再按 Q 或 Esc 关闭。

主游戏中触及水面会死亡，短暂淡出后回到出生点，007 测试水池也会致死。自然游玩默认重生于 014 出生点；使用测试快捷入口后，会重生在该测试房间的安全出生点。死亡清除已放置的炸药，但保留获得的能力及已触发机关。独立角色控制器仍保留 `in_water` 接口，供其他演示场景使用。

**013 房间的拉杆**由接触自动触发，将原水下四格金属平台在 **2 秒**内整体升到水面。浮台顶面从世界 Y=329.5 升到 Y=319，水面为 Y=320，保留 1 像素的站立安全间隙；美术和单向碰撞同步移动，死亡后不复位。浮台场景为 `scenes/levels/room_013_lift.tscn`，放置在世界 `(1280,176)`，`Spawn` 为房间内 `(300,120)`。主游戏只在运行时替换四格原平台与原拉杆，白盒地编文件不改写。

**F7** 进入或重置 **007 测试房间**，**F8** 重新开始 014 房间的一维流程。测试房间位于世界坐标 `(1920, 0)`，独立场景为 `scenes/tests/room_007_test.tscn`，出生标记 `Spawn` 的房间内坐标为 `(28, 152)`。房内提供 8 / 16 / 24 像素台阶、两种泡泡平台、梯子与水池，可以直接编辑该场景。普通史莱姆的独立角色场景默认仍为二维，主游戏负责一维模式和展开动画。

**019 房间的宝箱**在接触时自动授予并选中 TNT，按**鼠标左键**放置，**2 秒**后爆炸，可重复使用。爆炸对 **4 格（32 像素）**内的玩家生效，方向为 TNT 指向玩家所在位置；空旷处击飞 **10 格（80 像素）**，遇实体墙壁停止，不造成爆炸伤害。普通与击飞状态均保持 **15×15** 显示尺寸，使用原素材包的四向无翻滚动画。Q 能力菜单打开期间，炸药倒计时与击飞过程暂停。

按 **F9** 可直接进入 019 房间测试，按 **F10** 进入 013 房间测试拉杆、浮台与触水重生。F7 / F8 / F9 / F10 清除已放置的炸药，但本次运行获得的道具会保留；重新按 F5 运行时重置获取状态。Q 菜单还会暂停一维特效与浮台升起。019 的地编沿用原图，定位场景 `scenes/levels/room_019_tnt.tscn` 放在世界坐标 `(640, 352)`，`Spawn` 为局部 `(176, 136)`，`ChestSpawn` 为局部 `(124, 136)`。主游戏只在运行时替换交互层 `(95, 60)` 的原装饰宝箱；原白盒文件与贴图不改写。

**F11** 进入 017 房间，TNT 可炸开上方 5×2 格木封堵，打通向上的通道；下方木地板保留。**F12** 进入 001 房间，浅褐色土块的 29 处短堵口可分别炸开。两处爆破都同步移除画面与碰撞、播放碎屑；普通石墙遮挡爆炸，死亡和重入后通路保持开放，新运行恢复。F11/F12 同样保留已取得的道具，不直接发放 TNT，测试前可先按 F9 开箱。

001 的场景为 `scenes/levels/room_001_breakable.tscn`，出生点 `(72,128)`；只识别该房间 `20_Solid` 层素材 `vol2/terrain/sky_left.png`。017 场景为 `scenes/levels/room_017_breakable.tscn`，世界位置 `(0,352)`、局部出生点 `(112,120)`；可在 `blockage_cells` 调整原图木封堵的格子范围。两者在运行副本上处理，不改写白盒场景。棕红色 ADVE 木脚手架已有正确的单向薄碰撞：从下方穿过、从上方站立、S 下穿，支架无侧面碰撞；全图 19 格及 5 个拼接样式均已实测。

## 地图规格

001 原宝箱（交互层格子 `(34,15)`，世界中心 `(276,124)`）在主游戏中由 `DimensionGate` 替换为三维曲翘点。入口位置会根据该房间宝箱素材的实际位置定位，因此编辑白盒中的宝箱标记即可移动入口。游戏中会显示靠近提示、水波、扭曲和三维预览，到达后按 Z 旋转展开并切入 `chapters/world3d/scenes/main.tscn`；Q 可暂停过程。

合并后的三维章节在 `chapters/world3d/` 内完整可编辑，后续 `room_2`、`room_3`、`boss`、`end` 的跳转均已接通。三维脚本中的 `Glb.find_player()` 同时支持入口预览和正式关卡，移动映射为 WASD/方向键。入口逻辑为 `scripts/gameplay/dimension_gate_3d.gd`，合成效果为 `world3d_reveal.gdshader`，场景交接及二维现场保存在 `dimensional_journey.gd`。白盒地编与外部原三维工程不被运行过程改写。

- 横向 8 间、纵向 3 间，共 24 间；房间按行编号 001—024。
- 每间 40×22 格，每格实际 8×8 像素，每间尺寸 320×176。
- 全图尺寸 2560×528 像素，即 320×66 格；坐标从左上角 (0,0) 开始。
- 单房间的逻辑视野为 320×180，房间上下各多显示 2 世界像素，原 F6 白盒预览仍使用该尺度。
- F5 主游戏使用 1280×720 原生渲染、4 倍摄像机缩放，保持相同的世界视野与物理尺寸。字体和曲翘特效在高分辨率下渲染，原像素素材不重绘；GL Compatibility、最近邻过滤和像素对齐保留。

原地编场景采用 8×3 房间规格，九个绘制图层支持继续摆放关卡；房间标尺、素材和预览功能保留。标尺只是辅助线，没有墙体碰撞。F6 布局预览不生成角色；F5 主游戏在这份地编上接入普通史莱姆、007 测试房间、013 拉杆浮台与 019 宝箱道具。

## 绘制关卡

选择场景树中的 `TileMapLayer`，在底部 TileMap 面板选择图集和瓦片并绘制。当前九层同时提供四套素材，来源列表和 **图案 / Patterns** 中分别以 **新素材 / …**、**旧素材 / …**、**ADVE / …**、**Caves of Gallet / …** 标注，可以在同一图层混合摆放。

当前场景使用 `tilesets/library_all/` 中的分类素材库。旧素材保留在 `assets/atlases/`、`assets/tiles/` 和 `tilesets/` 根目录；新素材及独立分类集也继续保留。各套来源使用独立编号，已有地编和动画配置均保留。

ADVE 来自 `C:\Users\24569\Desktop\黑客松Jam\白盒素材\adve`，已按背景、装饰、实体地形、单向平台、攀爬、液体、危险物和交互标记分类。六套地形提供完整地块图案和边缘连接；桥、梯子、旗帜和背景框架等也可直接从图案盖章。液体按原图提供静态的水面、水流、熔岩面及熔岩管分段。

ADVE 原生为 8×8，绘制版使用最近邻放大为 16×16，配合现有 0.5 图层缩放保持原像素比例。装饰版已处理统一底色透明，地形和填充格保留原底色。独立分类 TileSet 在 `tilesets/adve/`，绘制图集在 `assets/adve/`；原图、Tiled 示例和预览保存在 `assets/adve/source/`。原图署名为 EGORDORICHEV，随原文件保留。

ADVE 地形更外一圈现已单独整理在 **ADVE / 前景装饰 / …** 来源和图案中，包括 24 格外围植物、侧边和下挂装饰，以及六套共 24 格独立碎块。选择 `80_Foreground_前景装饰` 即可在前景绘制；这些瓦片使用透明底、没有实体碰撞。砖土地形原图没有额外外圈，独立碎块已保留。含补充内容的完整 ADVE 独立分类集在 `tilesets/adve/with_foreground/`。

Caves of Gallet 同样按原生 8×8 切片并最近邻放大为 16×16，已按八种用途整理，包含洞窟地形、背景、木桥、梯子与链条、静态液体、火焰、终端箱体和装饰。独立分类集在 `tilesets/cavesofgallet/`，图集与原文件在 `assets/cavesofgallet/`；水流和熔岩按原图的静态拼接段提供。

Caves 原版与 V2 共用的三种藤蔓已从普通植物装饰中识别出来；现统一归入 `80_Foreground_前景装饰` 的 **Caves of Gallet / 藤蔓 / 分枝·直垂·弯曲** 来源。图案中可以单独选择分枝藤叶、直垂藤蔓和弯曲藤蔓；旧装饰来源继续兼容已有摆放。此前含藤蔓的原版独立分类集仍保留在 `tilesets/cavesofgallet/with_vines/`。

补充的 `cog_tileset_version2.png` 已归入 **Caves of Gallet / V2 / …** 来源：六套扩展地形、内角和宽梯保持独立分类；拼接示例和黑白辅助模板放在装饰类的参考来源中。V2 原图为 8×8 网格，绘制版同样使用 16×16 切片；有效美术已去除半透明辅助底，参考模板另保留原样。原有 Caves 瓦片编号和已摆内容继续保留。

当前场景的大部分分类素材库位于 `tilesets/library_all/classified/`，包含前景补充和已确认用途的素材。40 和 80 两层使用 `tilesets/library_all/vines_foreground/` 的专用分类集：**40_Climb_梯子** 保留梯子、绳索和铁链；原先攀爬类的新旧森林藤蔓、悬挂藤蔓和 Caves 藤蔓共 9 格素材、3 个藤蔓图案统一移入 **80_Foreground_前景装饰**。已摆的 10 格藤蔓同步原位移到前景，其余地编保留。前景现在有独立素材集，后景继续使用原装饰集。`docs/vines_foreground_build.json` 和 `docs/vines_foreground_independent_audit.json` 记录迁移及核验结果。

已确认的生物来源在 `70_Interactables_交互标记`：**ADVE / 生物 / 地面生物**、**Caves of Gallet / 生物 / 蓝色飞行生物·姿态** 和 **橙色飞行生物·姿态**。来源内的姿态可逐格选取，图案中也有单格预设。绿色卷曲物归入装饰类的 **ADVE / 植物装饰 / 绿色卷曲植物**；蓝绿方块归入背景类的 **Caves of Gallet / 背景装饰 / 蓝绿方块**。

火把、木支架、工业壁灯与顶灯已在装饰类独立命名，木告示牌在交互标记类，带土壁出水口在液体类。原有混合来源继续保留并标注“旧分类兼容”，用于兼容既有摆放；新绘制优先选清楚命名的分类来源。本次新增来源和原位置对照见 `data/confirmed_classification_manifest.json`，资源核对见 `docs/confirmed_classification_build.json`。

新素材共 582 张 PNG，已无损整理为 79 张分类图集、736 个独立的 16×16 静态切片。原图副本保存在 `assets/jam_scene/source/`，绘制用图集在 `assets/jam_scene/atlases/`，八类 TileSet 在 `tilesets/jam_scene/`；前后景装饰共用装饰类。

大图可逐个 16×16 格绘制，也可在 TileMap 的 **图案 / Patterns** 中选择完整云、树、门等物件一次盖章，共保留 15 个多格物件图案。10 张动画图保留静态帧切片，并另设动画来源供预览和摆放；液体的表面与内部帧分别循环。

液体需要播放动画时，在来源列表选择名称包含 **动画** 的 blue、crimson、lava 或 swamp，或使用对应的动画图案。普通图集中的切片用于摆放静态帧。动画来源与图案已修复保存后编号截断的问题，已摆放的液体同步保留。

| 图层 | 用途 |
| --- | --- |
| 00_Background_背景墙 | 无碰撞背景墙 |
| 10_BackDecor_后景装饰 | 树木、岩石等后景 |
| 20_Solid_实体地形 | 实体地形和箱子 |
| 30_OneWay_单向平台 | 单向穿越平台 |
| 40_Climb_梯子 | 梯子、绳索和铁链 |
| 50_Liquids_液体 | 液体及表面动画 |
| 60_Hazards_危险物 | 尖刺等危险标记 |
| 70_Interactables_交互标记 | 门、钥匙、开关等标记 |
| 80_Foreground_前景装饰 | 前景遮挡装饰及藤蔓 |

### 泡泡单向平台

`30_OneWay_单向平台` 已加入 **Graksyn / 04-Blue_Water01 / 泡泡平台（踩踏2秒爆裂）**。它是带独立逻辑的场景瓦片，可从来源列表或图案中选择并绘制；每个泡泡各自计时。角色可以从下方穿过，只有落在泡泡顶面才开始倒计时，离开或重复踩踏不会重置；2 秒后失去支撑，播放约 0.5 秒爆裂动画后消失，重新加载关卡恢复。

绘制泡泡时，先选中 `30_OneWay_单向平台`，点击底部 **TileMap** 面板（`TileSet` 用于配置素材）。在左侧来源列表选 **Graksyn / 04-Blue_Water01 / …**，再点击右侧的 **blue_water_bubble** 场景条目，点击上方铅笔图标 **绘制工具（D）**，即可在地图空白处左键绘制。场景来源显示一条场景名称，不显示普通图集的切片网格；也可在 **图案** 页选择完整泡泡盖章。

原美术每帧为 24×24，完整保留作者的 84 帧待机循环与 5 帧爆裂动画，使用 10 FPS。地图仍使用 16×16 格和 0.5 图层缩放；泡泡显示缩放为原图的 2/3，因此关卡中的完整尺寸为 8×8 像素，占一格，顶面碰撞同步缩小。素材位于 `assets/bubbles/blue_water01/`，原始帧、作者说明和帧表随素材保留。

泡泡可复用场景为 `scenes/platforms/blue_water_bubble.tscn`，其中的 `pop_delay` 默认 2 秒。现有普通史莱姆已接入落地平台通知；独立演示场景为 `scenes/tests/bubble_platform_test.tscn`，打开后 F6 可试玩。原白盒保留已有地编；主游戏的 007 测试房间另提供两种泡泡，按 F7 可重置测试。

新增 **SlowDevelopment / Bubble / 灰白泡泡（8×8格内·踩踏2秒爆裂）** 与原蓝色泡泡同时保留在 `30_OneWay_单向平台`。绘制方法相同：在底部 **TileMap** 面板选择该来源，点选 **slowdevelopment_bubble** 场景条目，再用绘制工具（D）放置。每颗泡泡的所有画面均限制在 **8×8 方格内**，首次踩踏后 **2 秒**失去支撑并播放原生爆裂，约 0.5 秒后删除；离开不重置，底部和侧面接触不触发。

新素材图集为 20 帧，每帧 24×28，静态泡泡为 24×24；待机使用完整静态图，爆裂使用原图第 14—19 帧，原文件在 `assets/bubbles/slowdevelopment/` 中保留。两套泡泡使用独立场景和动画资源，共用踩踏逻辑。每套按照全部动画的最大帧尺寸使用固定缩放：蓝色最大为 8×8，灰白最大约 6.86×8；生成、待机和爆裂都不会超出一格，切换动画也不再额外放大或缩小。顶面碰撞为 6×1，包含在各自方格内。当前 30 层使用 `tilesets/library_all/bubbles_grid8/30_OneWay_单向平台.tres`，原蓝泡来源编号 6000、灰白泡来源编号 6001 保留。独立新泡试玩场景为 `scenes/tests/slowdevelopment_bubble_test.tscn`。`docs/bubble_grid8_preview.png` 为实际引擎的并排截图，`docs/bubble_grid_bounds_validation.json` 记录全部 115 帧与碰撞范围的检查结果。

### 石鳞蛇素材与动画预览

`70_Interactables_交互标记` 使用 `tilesets/library_all/stone_snake/` 中的素材集，在原有分类素材上增加 **石鳞蛇 / 青眼拼接模块** 和 **石鳞蛇 / 红眼四向蛇头**，共 22 格、2 个完整拼接图案。原有来源编号与已摆内容保留；独立素材集位于 `tilesets/stone_scale_snake/`。

`assets/stone_scale_snake/` 保留原稿、16/32 像素素材、动画帧表和可直接使用的 SpriteFrames。打开 `scenes/tests/stone_scale_snake_preview.tscn` 按 F6 可观看盘绕、展开、青眼变红眼，R 重新播放。该场景展示美术与动画，没有添加敌人行为。`data/stone_snake_manifest.json` 与 `docs/stone_snake_import_validation.json` 记录导入及核验结果；素材准备脚本默认读取项目自带 `source/`，无需原电脑的桌面目录。

可复用的整蛇预制体为 `scenes/creatures/stone_scale_snake.tscn`，保持固定左上原点；16 像素版在项目的 0.5 缩放下每节为 8 像素。展开动画按 10 FPS 播放 12 帧，红眼变化按 12.5 FPS 播放 8 帧，结束后保持对应姿态。完整蛇和四向蛇头分别提供 16/32 两档 SpriteFrames，合计 20 段动画资源。`docs/stone_snake_animation_validation.json` 记录帧数、帧率、画布和实际播放衔接检查。

新素材按原图像素切成 16×16 TileSet，旧素材保留原有切割、完整物件、碰撞、地形连接和动画。九层继续统一缩放为 0.5，因此实际世界格为 8×8。房间仍为 320×176，8×3 房间范围不变；普通节点在世界坐标中使用 8 像素步长。

## 原白盒的运行时预览（F6）

以下按键用于 `whitebox_test1.tscn` 的布局预览；F5 主游戏使用上方的角色操作和测试快捷键。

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
