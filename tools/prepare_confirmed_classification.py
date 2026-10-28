"""Prepare additive classification fixes using the user's confirmed art roles.

Existing source IDs remain valid.  This manifest only adds clear, named sources
and records their legacy category/source/coordinate mapping for compatibility.
"""
from __future__ import annotations

from hashlib import sha256
import json
from pathlib import Path

from PIL import Image

from prepare_adve_assets import CATEGORIES

PROJECT = Path(__file__).resolve().parents[1]


def main():
    packs = {
        "adve": {
            "label": "ADVE",
            "source": PROJECT / "assets/tiles/adve/source/tiles.png",
            "objects": PROJECT / "assets/tiles/adve/adve_objects_16.png",
            "manifest": PROJECT / "data/adve_manifest.json",
        },
        "cavesofgallet": {
            "label": "Caves of Gallet",
            "source": PROJECT / "assets/tiles/cavesofgallet/source/cavesofgallet_tiles.png",
            "objects": PROJECT / "assets/tiles/cavesofgallet/objects_16.png",
            "manifest": PROJECT / "data/cavesofgallet_manifest.json",
        },
    }
    textures = {}
    legacy = {}
    hashes = {}
    for pack_id, pack in packs.items():
        native = Image.open(pack["source"]).convert("RGBA")
        objects = Image.open(pack["objects"]).convert("RGBA")
        background = native.getpixel((0, 0))
        keyed = native.copy()
        keyed.putdata([(r, g, b, 0 if (r, g, b, a) == background else a)
                       for r, g, b, a in native.get_flattened_data()])
        assert objects.size == (native.width * 2, native.height * 2)
        assert objects.tobytes() == keyed.resize(objects.size, Image.Resampling.NEAREST).tobytes()
        textures[pack_id] = objects
        manifest = json.loads(pack["manifest"].read_text(encoding="utf-8"))
        legacy[pack_id] = {
            group["id"]: (category["key"], {tuple(tile["coords"]) for tile in group["cells"]})
            for category in manifest["categories"] for group in category["groups"]
        }
        hashes[pack_id] = {
            "source_sha256": sha256(pack["source"].read_bytes()).hexdigest(),
            "working_texture_sha256": sha256(pack["objects"].read_bytes()).hexdigest(),
        }

    categories = [{"key": key, "behavior": behavior, "scene_node": node, "groups": []}
                  for key, behavior, node in CATEGORIES]
    indexed = {category["key"][:2]: category for category in categories}
    mappings = []
    used_ids = set()

    def add(source_id, pack_id, category_prefix, title, tiles, *, behavior=None, complete=False):
        assert source_id not in used_ids and 5200 <= source_id <= 32767
        used_ids.add(source_id)
        pack = packs[pack_id]
        source_name = f"{pack['label']} / {title}"
        records = []
        patterns = []
        category = indexed[category_prefix]
        for old_id, coord, label in tiles:
            x, y = coord
            old_category, old_coords = legacy[pack_id][old_id]
            assert tuple(coord) in old_coords
            tile_image = textures[pack_id].crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16))
            alpha = tile_image.getchannel("A")
            bounds = alpha.getbbox()
            assert bounds is not None and alpha.getextrema()[0] == 0
            origin = {"category": old_category, "source_id": old_id, "coords": [x, y]}
            record = {
                "coords": [x, y], "display_name": f"{label} [{x},{y}]",
                "asset_key": f"{pack_id}/classified/{x}_{y}",
                "alpha_bounds": [bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1]],
                "from": origin,
            }
            if behavior is not None:
                record["behavior"] = behavior
            records.append(record)
            patterns.append({
                "name": f"{pack['label']} / {title} / {label}",
                "cells": [{"position": [0, 0], "coords": [x, y]}],
            })
            mappings.append({
                "pack_id": pack_id, "from": origin,
                "to": {"category": category["key"], "source_id": source_id, "coords": [x, y]},
                "display_name": label,
                "behavior": behavior or category["behavior"],
            })
        if complete:
            left = min(tile["coords"][0] for tile in records)
            top = min(tile["coords"][1] for tile in records)
            patterns.append({"name": f"{source_name} / 完整接头组合", "cells": [
                {"position": [record["coords"][0] - left, record["coords"][1] - top],
                 "coords": record["coords"]} for record in records]})
        category["groups"].append({
            "id": source_id, "name": source_name, "pack_id": pack_id,
            "texture": "res://" + pack["objects"].relative_to(PROJECT).as_posix(),
            "terrain_rect": None, "cells": records, "patterns": patterns,
        })

    # Fixed IDs are intentionally explicit so repeated preparation is stable.
    add(5200, "adve", "70", "生物 / 地面生物",
        [(3040, (23, 0), "红色地面生物")], behavior="ground_creature")
    add(5201, "adve", "10", "植物装饰 / 绿色卷曲植物",
        [(3040, (23, 1), "绿色卷曲植物")])
    add(5202, "adve", "50", "液体 / 带土壁出水口",
        [(3040, (21, 3), "左侧出水口"), (3040, (22, 3), "右侧出水口")])
    add(5203, "adve", "10", "装饰 / 火把",
        [(3040, (19, 12), "火把")])
    add(5204, "adve", "70", "交互标记 / 木告示牌",
        [(3040, (20, 12), "木告示牌")])
    add(5205, "cavesofgallet", "70", "生物 / 蓝色飞行生物·姿态",
        [(4020, (1, 5), "蓝色飞行生物·姿态1"),
         (4020, (0, 6), "蓝色飞行生物·姿态2"),
         (4020, (1, 6), "蓝色飞行生物·姿态3")], behavior="flying_creature")
    add(5206, "cavesofgallet", "70", "生物 / 橙色飞行生物·姿态",
        [(4021, (7, 3), "橙色飞行生物·姿态1"),
         (4021, (6, 4), "橙色飞行生物·姿态2"),
         (4021, (7, 4), "橙色飞行生物·姿态3")], behavior="flying_creature")
    add(5207, "cavesofgallet", "00", "背景装饰 / 蓝绿方块",
        [(4014, (0, 7), "蓝色背景方块"), (4015, (1, 7), "绿色背景方块")])
    add(5208, "cavesofgallet", "10", "装饰 / 木支架与接头",
        [(4022, (6, 2), "木支架转角"), (4022, (7, 2), "木接头"),
         (4022, (6, 3), "竖向木支架")], complete=True)
    add(5209, "cavesofgallet", "10", "装饰 / 墙面火把",
        [(4022, (5, 5), "墙面火把")])
    add(5210, "cavesofgallet", "10", "装饰 / 工业壁灯与顶灯",
        [(4014, (6, 7), "竖向工业壁灯"), (4014, (7, 7), "横向工业顶灯")])

    all_groups = [group for category in categories for group in category["groups"]]
    records = [tile for group in all_groups for tile in group["cells"]]
    assert len(all_groups) == 11 and len(records) == 20
    assert all(group["terrain_rect"] is None for group in all_groups)
    assert not any("collision_polygon" in tile for tile in records)
    stats = {
        "tile_size": 16, "source_count": len(all_groups), "source_ids": sorted(used_ids),
        "tile_count": len(records),
        "pattern_count": sum(len(group["patterns"]) for group in all_groups),
        "category_count": len(categories),
        "category_tile_counts": {category["key"]: sum(len(group["cells"]) for group in category["groups"])
                                 for category in categories},
        "all_tiles_have_transparent_background": True,
        "working_textures_match_keyed_native_pixels": True,
        "all_legacy_mapping_coordinates_verified": True,
    }
    manifest = {
        "schema_version": 1, "tile_size": 16,
        "classification_decisions": {
            "A": "红色人形是地面生物", "B": "绿色卷曲物是植物装饰",
            "C": "两色飞行生物", "D": "蓝绿方块是背景装饰",
        },
        "existing_source_ids_preserved": True, "texture_hashes": hashes,
        "categories": categories, "legacy_mappings": mappings, "stats": stats,
    }
    target = PROJECT / "data/confirmed_classification_manifest.json"
    target.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    main()
