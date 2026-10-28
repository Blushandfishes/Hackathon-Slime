"""Add the three existing Caves of Gallet vine tiles to the climb palette."""
from __future__ import annotations

from hashlib import sha256
import json
from pathlib import Path

from PIL import Image

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(r"C:\Users\24569\Desktop\黑客松Jam\白盒素材\cavesofgallet")
TEXTURE = PROJECT / "assets/tiles/cavesofgallet/objects_16.png"
CATEGORIES = [
    ("00_Background_背景墙", "background", "00_Background_背景墙"),
    ("10_装饰_前后景共用", "decoration", "10_BackDecor_后景装饰"),
    ("20_Solid_实体地形", "solid", "20_Solid_实体地形"),
    ("30_OneWay_单向平台", "oneway", "30_OneWay_单向平台"),
    ("40_Climb_梯子藤蔓", "climb", "40_Climb_梯子藤蔓"),
    ("50_Liquids_液体", "liquid", "50_Liquids_液体"),
    ("60_Hazards_危险物", "hazard", "60_Hazards_危险物"),
    ("70_Interactables_交互标记", "marker", "70_Interactables_交互标记"),
]


def main():
    native = Image.open(SOURCE / "cavesofgallet_tiles.png").convert("RGBA")
    working = Image.open(TEXTURE).convert("RGBA")
    assert native.size == (64, 96) and working.size == (128, 192)
    background = native.getpixel((0, 0))
    specs = [(5, "分枝藤叶"), (6, "直垂藤蔓"), (7, "弯曲藤蔓")]
    records, patterns = [], []
    visible_counts = []
    for x, title in specs:
        coords = [x, 10]
        source_tile = native.crop((x * 8, 80, x * 8 + 8, 88))
        keyed = source_tile.copy()
        keyed.putdata([(r, g, b, 0 if (r, g, b, a) == background else a)
                       for r, g, b, a in source_tile.get_flattened_data()])
        tile = working.crop((x * 16, 160, x * 16 + 16, 176))
        assert tile.tobytes() == keyed.resize((16, 16), Image.Resampling.NEAREST).tobytes()
        bounds = tile.getchannel("A").getbbox()
        assert bounds is not None
        records.append({
            "coords": coords, "display_name": f"{title} [{x},10]",
            "asset_key": f"cavesofgallet/vines/{x}_10",
            "alpha_bounds": [bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1]],
        })
        patterns.append({"name": f"Caves of Gallet / 藤蔓 / {title}",
                         "cells": [{"position": [0, 0], "coords": coords}]})
        visible_counts.append(sum(p[3] > 0 for p in tile.get_flattened_data()))
    categories = [{"key": key, "behavior": behavior, "scene_node": node, "groups": []}
                  for key, behavior, node in CATEGORIES]
    climb = next(c for c in categories if c["behavior"] == "climb")
    climb["groups"].append({
        "id": 5000, "name": "Caves of Gallet / 藤蔓 / 分枝·直垂·弯曲",
        "texture": "res://assets/tiles/cavesofgallet/objects_16.png",
        "terrain_rect": None, "cells": records, "patterns": patterns,
    })
    stats = {
        "native_tile_px": 8, "working_tile_px": 16, "native_grid": [8, 12],
        "category_count": len(categories), "nonempty_category_count": 1,
        "source_count": 1, "source_ids": [5000], "tile_count": len(records),
        "pattern_count": len(patterns), "vine_coords": [r["coords"] for r in records],
        "working_visible_pixel_counts": visible_counts,
        "category_tile_counts": {c["key"]: sum(len(g["cells"]) for g in c["groups"])
                                 for c in categories},
        "existing_decoration_sources_preserved": True, "animations_in_source": 0,
    }
    manifest = {
        "schema_version": 1, "tile_size": 16, "pack_id": "cavesofgallet",
        "source_root": str(SOURCE), "decor_background_key_rgba": list(background),
        "original_file_sha256": {"cavesofgallet_tiles.png": sha256((SOURCE / "cavesofgallet_tiles.png").read_bytes()).hexdigest()},
        "working_texture_sha256": sha256(TEXTURE.read_bytes()).hexdigest(),
        "categories": categories, "stats": stats,
    }
    target = PROJECT / "data/caves_vines_manifest.json"
    target.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    check = json.loads(target.read_text(encoding="utf-8"))
    assert len(check["categories"]) == 8 and check["stats"]["tile_count"] == 3
    assert all(len(pattern["cells"]) == 1 for pattern in patterns)
    print(json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    main()
