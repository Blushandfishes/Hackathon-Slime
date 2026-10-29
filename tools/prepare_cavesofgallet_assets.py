"""Prepare the original Caves of Gallet 8px tiles for 16px Godot palettes."""
from __future__ import annotations

from hashlib import sha256
import json
from pathlib import Path
import shutil

from PIL import Image

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(r"C:\Users\24569\Desktop\黑客松Jam\白盒素材\cavesofgallet")
DEST = PROJECT / "assets/tiles/cavesofgallet"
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
    for file in sorted(SOURCE.glob("*.png")):
        copied = originals / file.name
        shutil.copy2(file, copied)
        original_hashes[file.name] = sha256(file.read_bytes()).hexdigest()
        assert copied.read_bytes() == file.read_bytes()
    native = Image.open(SOURCE / "cavesofgallet_tiles.png").convert("RGBA")
    assert native.size == (64, 96)
    background = native.getpixel((0, 0))
    visible = set()
    for y in range(12):
        for x in range(8):
            pixels = native.crop((x * 8, y * 8, x * 8 + 8, y * 8 + 8)).get_flattened_data()
            if any(p[3] and p != background for p in pixels):
                visible.add((x, y))
    assert len(visible) == 92
    tiles = native.resize((128, 192), Image.Resampling.NEAREST)
    tiles.save(DEST / "tiles_16.png")
    keyed = native.copy()
    keyed.putdata([(r, g, b, 0 if (r, g, b, a) == background else a)
                   for r, g, b, a in native.get_flattened_data()])
    objects = keyed.resize((128, 192), Image.Resampling.NEAREST)
    objects.save(DEST / "objects_16.png")
    categories = [{"key": k, "behavior": b, "scene_node": n, "groups": []}
                  for k, b, n in CATEGORIES]
    indexed = {c["key"][:2]: c for c in categories}
    covered = set()
    next_id = 4000

    def add(category, name, cells, *, opaque=False, terrain=None,
            patterns=(), primary=True):
        nonlocal next_id
        coords = sorted(set(cells), key=lambda p: (p[1], p[0]))
        assert coords and all(0 <= x < 8 and 0 <= y < 12 for x, y in coords)
        assert all((x, y) in visible or (x, y) == (0, 0) for x, y in coords)
        working = tiles if opaque else objects
        tile_records = []
        for x, y in coords:
            alpha = working.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16)).getchannel("A").getbbox()
            bounds = [0, 0, 16, 16] if alpha is None else [alpha[0], alpha[1], alpha[2] - alpha[0], alpha[3] - alpha[1]]
            record = {"coords": [x, y], "display_name": f"{name} [{x},{y}]",
                      "asset_key": f"cavesofgallet/{x}_{y}", "alpha_bounds": bounds}
            if category == "20" and (x, y) == (6, 8):
                record["collision_polygon"] = [[-8, 8], [8, -8], [8, 8]]
            tile_records.append(record)
        pattern_records = []
        for title, pattern_coords in patterns:
            pattern_coords = sorted(set(pattern_coords), key=lambda p: (p[1], p[0]))
            assert pattern_coords and set(pattern_coords) <= set(coords)
            left = min(x for x, y in pattern_coords)
            top = min(y for x, y in pattern_coords)
            pattern_records.append({"name": "Caves of Gallet / " + title, "cells": [
                {"position": [x - left, y - top], "coords": [x, y]}
                for x, y in pattern_coords]})
        indexed[category]["groups"].append({
            "id": next_id, "name": "Caves of Gallet / " + name,
            "texture": "res://assets/tiles/cavesofgallet/" + ("tiles_16.png" if opaque else "objects_16.png"),
            "terrain_rect": terrain, "cells": tile_records, "patterns": pattern_records})
        next_id += 1
        if primary:
            covered.update(coords)

    moss = rect(0, 1, 3, 3)
    gray = [(0, 4), (1, 4), (2, 4), (0, 5), (2, 5), (2, 6)]
    dirt = [(3, 4), (4, 4), (5, 4), (3, 5), (4, 5), (3, 6), (4, 6), (5, 6)]
    snow = rect(5, 8, 3, 2)
    industrial = [(3, 1), (4, 1), (5, 1), (3, 2), (4, 2), (3, 3), (4, 3)]
    add("20", "苔藓地形", moss, opaque=True, terrain=[0, 1, 3, 3], patterns=[("苔藓地块", moss)])
    add("20", "灰岩边缘", gray, opaque=True, patterns=[("灰岩边缘", gray)])
    add("20", "泥土边缘", dirt, opaque=True, patterns=[("泥土地块", dirt)])
    add("20", "雪地斜坡", snow, opaque=True, patterns=[("雪地斜坡", snow)])
    add("20", "工业框架", industrial, opaque=True, patterns=[("工业框架", industrial)])
    # Retire source 4005 after merging its tile into 4006; keep later IDs stable.
    next_id += 1
    add("00", "岩砖与梁柱", [(x, 0) for x in range(7)] + [(3, 7), (2, 7), (5, 7)], opaque=True)
    for name, cells in [("苔藓背景", moss), ("灰岩背景", gray), ("泥土背景", dirt)]:
        add("00", name, cells, opaque=True, patterns=[(name, cells)], primary=False)
    platforms = [(6, 1), (7, 1)]
    add("30", "木平台", platforms, patterns=[("木平台", platforms)])
    wooden = [(6, 5), (6, 6)]
    metal = [(7, 5), (7, 6)]
    add("40", "木梯", wooden, patterns=[("木梯", wooden)])
    add("40", "金属梯", metal, patterns=[("金属梯", metal)])
    add("40", "铁链", [(7, 0)])
    water = [(0, 7), (0, 8), (1, 8), (1, 9), (3, 9),
             (0, 10), (1, 10), (2, 10), (3, 10), (0, 11), (1, 11),
             (2, 11), (3, 11), (2, 8), (6, 7), (7, 7), (0, 9), (2, 9)]
    add("50", "静态水面与水流", water,
        patterns=[("垂直水流", [(3, 9), (3, 10), (3, 11)]),
                  ("水池边缘", rect(0, 9, 3, 3))])
    add("50", "静态绿色液体", [(1, 7)])
    lava = [(3, 8), (4, 7), (4, 8), (4, 9), (4, 10), (4, 11)]
    add("50", "静态熔岩", lava, patterns=[("垂直熔岩流", [(4, y) for y in range(7, 12)])])
    add("60", "静态火焰", [(4, 7)], primary=False)
    terminals = [(5, 2), (5, 3)]
    add("70", "终端与箱体", terminals, patterns=[("终端箱体", terminals)])
    plants = [(5, 10), (6, 10), (7, 10)]
    add("10", "植物与苔藓装饰", plants, patterns=[("植物装饰", plants)])
    blue_flying = [(0, 6), (1, 5), (1, 6)]
    add("10", "静态蓝色飞行物", blue_flying)
    orange_flying = [(6, 4), (7, 3), (7, 4)]
    add("10", "静态橙色飞行物", orange_flying)
    remaining = visible - covered
    if remaining:
        add("10", "碎片与木构件", remaining)
    assert visible <= covered
    assert all(category["groups"] for category in categories)
    with Image.open(DEST / "tiles_16.png") as check:
        assert check.resize(native.size, Image.Resampling.NEAREST).tobytes() == native.tobytes()
    with Image.open(DEST / "objects_16.png") as check:
        assert check.resize(native.size, Image.Resampling.NEAREST).tobytes() == keyed.tobytes()
    stats = {
        "native_tile_px": 8, "working_tile_px": 16, "native_grid": [8, 12],
        "visible_art_cells": len(visible), "covered_unique_art_cells": len(visible & covered),
        "category_count": len(categories), "source_count": sum(len(c["groups"]) for c in categories),
        "tile_count": sum(len(g["cells"]) for c in categories for g in c["groups"]),
        "category_tile_counts": {c["key"]: sum(len(g["cells"]) for g in c["groups"]) for c in categories},
        "pattern_count": sum(len(g["patterns"]) for c in categories for g in c["groups"]),
        "animations_in_source": 0,
    }
    manifest = {"schema_version": 1, "tile_size": 16, "source_root": str(SOURCE),
                "original_file_sha256": original_hashes, "decor_background_key_rgba": list(background),
                "categories": categories, "stats": stats}
    (PROJECT / "data/cavesofgallet_manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    main()
