"""Prepare the supplied ADVE sheet using its actual 24 x 21 native 8px grid."""
from __future__ import annotations

from hashlib import sha256
import json
from pathlib import Path
import shutil

from PIL import Image

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(r"C:\Users\24569\Desktop\黑客松Jam\白盒素材\adve\adve")
DEST = PROJECT / "assets/tiles/adve"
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


def rect(x, y, w, h):
    return [(cx, cy) for cy in range(y, y + h) for cx in range(x, x + w)]


def main():
    DEST.mkdir(parents=True, exist_ok=True)
    originals = DEST / "source"
    originals.mkdir(exist_ok=True)
    (originals / ".gdignore").write_text("", encoding="utf-8")
    original_hashes = {}
    for file in SOURCE.iterdir():
        if file.is_file():
            shutil.copy2(file, originals / file.name)
            original_hashes[file.name] = sha256(file.read_bytes()).hexdigest()
            assert (originals / file.name).read_bytes() == file.read_bytes()
    source = Image.open(SOURCE / "tiles.png").convert("RGBA")
    assert source.size == (192, 168)
    background = source.getpixel((0, 0))
    visible = set()
    for y in range(21):
        for x in range(24):
            crop = source.crop((x * 8, y * 8, x * 8 + 8, y * 8 + 8))
            if any(pixel != background for pixel in crop.get_flattened_data()):
                visible.add((x, y))
    credit = {(x, 19) for x in range(15, 24)} & visible
    game_art = visible - credit
    solid_sheet = source.resize((384, 336), Image.Resampling.NEAREST)
    solid_sheet.save(DEST / "adve_tiles_16.png")
    objects = source.copy()
    objects.putdata([(r, g, b, 0 if (r, g, b, a) == background else a)
                     for r, g, b, a in source.get_flattened_data()])
    objects.resize((384, 336), Image.Resampling.NEAREST).save(DEST / "adve_objects_16.png")
    categories = [{"key": key, "behavior": behavior, "scene_node": node, "groups": []}
                  for key, behavior, node in CATEGORIES]
    indexed = {c["key"][:2]: c for c in categories}
    covered = set()
    next_id = 3000

    def add(category, name, cells, *, opaque=False, pattern=False, terrain=None, primary=True):
        nonlocal next_id
        coords = sorted(set(cells), key=lambda c: (c[1], c[0]))
        assert coords and all(0 <= x < 24 and 0 <= y < 21 for x, y in coords)
        assert not set(coords) & credit
        texture = "res://assets/tiles/adve/adve_tiles_16.png" if opaque else "res://assets/tiles/adve/adve_objects_16.png"
        working = solid_sheet if opaque else objects.resize((384, 336), Image.Resampling.NEAREST)
        tile_records = []
        for x, y in coords:
            alpha = working.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16)).getchannel("A").getbbox()
            bounds = [0, 0, 16, 16] if alpha is None else [alpha[0], alpha[1], alpha[2] - alpha[0], alpha[3] - alpha[1]]
            tile_records.append({"coords": [x, y], "display_name": f"{name} [{x},{y}]",
                                 "asset_key": f"adve/{x}_{y}", "alpha_bounds": bounds})
        patterns = []
        if pattern:
            left, top = min(x for x, y in coords), min(y for x, y in coords)
            patterns.append({"name": f"ADVE / {name}", "cells": [
                {"position": [x - left, y - top], "coords": [x, y]} for x, y in coords]})
        indexed[category]["groups"].append({"id": next_id, "name": "ADVE / " + name,
                                           "texture": texture, "terrain_rect": terrain,
                                           "cells": tile_records, "patterns": patterns})
        next_id += 1
        if primary:
            covered.update(coords)

    themes = [("泥土", 1, 1), ("石砖", 9, 1), ("苔藓", 1, 8),
              ("暗岩", 9, 8), ("雪地", 1, 15), ("砖土", 9, 15)]
    for name, x, y in themes:
        cells = rect(x, y, 5, 5)
        add("20", name + "地形", cells, opaque=True, pattern=True, terrain=[x, y, 5, 5])
        add("00", name + "背景", cells, opaque=True, pattern=True, primary=False)
    add("20", "石雕方块", set(rect(17, 8, 3, 3)) & visible, opaque=True, pattern=True)
    add("00", "深色底墙", [(0, 0)], opaque=True)
    add("00", "背景框架", rect(17, 3, 3, 4), opaque=True, pattern=True)
    add("00", "暗砖背景", set(rect(19, 14, 3, 2)) & visible, opaque=True, pattern=True)
    add("30", "木桥平台", rect(17, 2, 5, 1), pattern=True)
    add("40", "木梯", rect(17, 12, 1, 3), pattern=True)
    add("40", "铁链", [(18, 12)])
    add("50", "静态水面", [(17, 1), (18, 1)], pattern=True)
    add("50", "静态熔岩面", [(19, 1), (20, 1)], pattern=True)
    add("50", "静态垂直水流", rect(21, 4, 1, 3), pattern=True)
    add("50", "静态熔岩管", rect(23, 3, 1, 4), pattern=True)
    add("60", "静态火焰", [(22, 0)])
    add("70", "金币与罐", [(21, 8), (22, 8)])
    add("70", "蓝色旗帜", [(22, 10), (22, 11)], pattern=True)
    # Standalone details and decorative overhangs, keeping complete stamp patterns.
    for name, x, y in [("泥土碎块", 7, 1), ("石砖碎块", 15, 1), ("苔藓碎块", 7, 8),
                       ("暗岩碎块", 15, 8), ("雪地碎块", 7, 15), ("砖土碎块", 15, 15)]:
        cells = (set(rect(x, y, 2, 2)) & game_art) - covered
        if cells:
            add("10", name, cells, pattern=True)
    for name, x, y, w in [("草木和蘑菇", 1, 0, 5), ("木栅栏", 10, 0, 3),
                          ("花草", 1, 7, 4), ("岩顶碎草", 10, 7, 2),
                          ("雪地植物", 2, 14, 2), ("泥土垂挂", 1, 6, 4),
                          ("苔藓垂挂", 1, 13, 4), ("冰柱垂挂", 1, 20, 4)]:
        cells = (set(rect(x, y, w, 1)) & game_art) - covered
        if cells:
            add("10", name, cells, pattern=True)
    remaining = game_art - covered
    if remaining:
        add("10", "火把植物与边角装饰", remaining)
    assert game_art <= covered
    assert sum(len(c["groups"]) for c in categories) > 0
    assert all(c["groups"] for c in categories)
    # The working solid texture is an exact nearest-neighbour copy of every pixel.
    with Image.open(DEST / "adve_tiles_16.png") as check:
        assert check.resize(source.size, Image.Resampling.NEAREST).tobytes() == source.tobytes()
    stats = {"native_grid": [24, 21], "native_tile_px": 8, "working_tile_px": 16,
             "visible_art_cells": len(visible), "playable_unique_art_cells": len(game_art),
             "credit_cells_excluded": len(credit), "terrain_themes": len(themes),
             "category_count": len(categories), "source_count": next_id - 3000,
             "category_tile_counts": {c["key"]: sum(len(g["cells"]) for g in c["groups"]) for c in categories},
             "pattern_count": sum(len(g["patterns"]) for c in categories for g in c["groups"])}
    manifest = {"schema_version": 1, "tile_size": 16, "source_root": str(SOURCE),
                "author_credit_in_source": "EGORDORICHEV", "original_file_sha256": original_hashes,
                "original_tsx_outdated": True, "decor_background_key_rgba": list(background),
                "categories": categories, "stats": stats}
    manifest_path = PROJECT / "data/adve_manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    main()
