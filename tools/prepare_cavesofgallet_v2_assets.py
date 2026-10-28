"""Prepare the added Caves of Gallet V2 art without replacing the original pack."""
from __future__ import annotations

from hashlib import sha256
import json
from pathlib import Path
import shutil

from PIL import Image

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = Path(r"C:\Users\24569\Desktop\黑客松Jam\白盒素材\cavesofgallet")
INPUT = SOURCE / "cog_tileset_version2.png"
DEST = PROJECT / "assets/tiles/cavesofgallet/v2"
BG = (33, 38, 63)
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


def rect(x, y, width, height):
    return [(cx, cy) for cy in range(y, y + height) for cx in range(x, x + width)]


def has_art(image, coord):
    x, y = coord
    pixels = image.crop((x * 8, y * 8, x * 8 + 8, y * 8 + 8)).get_flattened_data()
    return any(p[3] > 0 and p[:3] != BG for p in pixels)


def main():
    DEST.mkdir(parents=True, exist_ok=True)
    originals = DEST / "source"
    originals.mkdir(exist_ok=True)
    (originals / ".gdignore").write_text("", encoding="utf-8")
    shutil.copy2(INPUT, originals / INPUT.name)
    assert (originals / INPUT.name).read_bytes() == INPUT.read_bytes()
    original = Image.open(INPUT).convert("RGBA")
    old = Image.open(SOURCE / "cavesofgallet_tiles.png").convert("RGBA")
    assert original.size == (280, 144)
    assert original.crop((0, 0, 64, 96)).tobytes() == old.tobytes()

    cleaned = original.copy()
    cleaned.putdata([(r, g, b, 0 if a < 248 else a)
                     for r, g, b, a in original.get_flattened_data()])
    keyed = cleaned.copy()
    keyed.putdata([(r, g, b, 0 if (r, g, b) == BG else a)
                   for r, g, b, a in cleaned.get_flattened_data()])
    working = {
        "solid": cleaned.resize((560, 288), Image.Resampling.NEAREST),
        "objects": keyed.resize((560, 288), Image.Resampling.NEAREST),
        "templates": original.resize((560, 288), Image.Resampling.NEAREST),
    }
    filenames = {"solid": "tiles_16.png", "objects": "objects_16.png", "templates": "templates_16.png"}
    for role, image in working.items():
        image.save(DEST / filenames[role])
        with Image.open(DEST / filenames[role]) as check:
            expected = {"solid": cleaned, "objects": keyed, "templates": original}[role]
            assert check.resize(original.size, Image.Resampling.NEAREST).tobytes() == expected.tobytes()
    # Verify that cleanup changes only the designated guide alpha and bottom color key.
    for src, clean, obj in zip(original.get_flattened_data(), cleaned.get_flattened_data(), keyed.get_flattened_data()):
        assert clean[:3] == src[:3]
        assert clean[3] == (0 if src[3] < 248 else src[3])
        assert obj[:3] == clean[:3]
        assert obj[3] == (0 if obj[:3] == BG else clean[3])

    categories = [{"key": key, "behavior": behavior, "scene_node": node, "groups": []}
                  for key, behavior, node in CATEGORIES]
    indexed = {category["key"][:2]: category for category in categories}
    next_id = 4500
    assigned_art = set()

    def add(category, title, cells, *, role="solid", terrain=None, patterns=(), mark_art=True):
        nonlocal next_id
        coords = sorted(set(cells), key=lambda p: (p[1], p[0]))
        assert coords and all(0 <= x < 35 and 0 <= y < 18 for x, y in coords)
        # Old 8x12 region is deliberately absent; its IDs and existing users stay intact.
        assert all(not (x < 8 and y < 12) for x, y in coords)
        records = []
        for x, y in coords:
            alpha = working[role].crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16)).getchannel("A").getbbox()
            bounds = [0, 0, 16, 16] if alpha is None else [alpha[0], alpha[1], alpha[2] - alpha[0], alpha[3] - alpha[1]]
            records.append({"coords": [x, y], "display_name": f"{title} [{x},{y}]",
                            "asset_key": f"cavesofgallet/v2/{x}_{y}", "alpha_bounds": bounds})
        stamps = []
        for pattern_title, pattern_coords in patterns:
            pattern_coords = sorted(set(pattern_coords), key=lambda p: (p[1], p[0]))
            assert pattern_coords and set(pattern_coords) <= set(coords)
            left = min(x for x, y in pattern_coords)
            top = min(y for x, y in pattern_coords)
            stamps.append({"name": f"Caves of Gallet / V2 / {pattern_title}", "cells": [
                {"position": [x - left, y - top], "coords": [x, y]} for x, y in pattern_coords]})
        indexed[category]["groups"].append({
            "id": next_id, "name": f"Caves of Gallet / V2 / {title}",
            "texture": "res://assets/tiles/cavesofgallet/v2/" + filenames[role],
            "terrain_rect": terrain, "cells": records, "patterns": stamps,
        })
        next_id += 1
        if mark_art:
            assigned_art.update(c for c in coords if has_art(cleaned, c))

    themes = [("苔藓", 0), ("金属", 3), ("泥土", 6), ("灰岩", 9), ("雪地", 12), ("工业框架", 15)]
    background_cells = set()
    background_patterns = []
    region_art = set()
    for title, y in themes:
        main_cells = rect(8, y, 3, 3)
        corners = [c for c in rect(11, y, 3, 3) if has_art(cleaned, c)]
        add("20", title + "地形扩展", main_cells, terrain=[8, y, 3, 3],
            patterns=[(title + "地块", main_cells)])
        if corners:
            add("20", title + "内角变体", corners)
        background_cells.update(main_cells)
        background_cells.update(corners)
        background_patterns.append((title + "背景地块", main_cells))
        region_art.update(c for c in rect(8, y, 6, 3) if has_art(cleaned, c))
    add("00", "地形背景（含内角）", background_cells, patterns=background_patterns)

    metal = rect(0, 12, 2, 3)
    wood = rect(2, 12, 2, 3)
    add("40", "宽金属梯", metal, role="objects", patterns=[("宽金属梯", metal)])
    add("40", "宽木梯", wood, role="objects", patterns=[("宽木梯", wood)])
    region_art.update(metal)
    region_art.update(wood)

    colored_reference = [c for c in rect(14, 0, 18, 3) if has_art(cleaned, c)]
    assert len(colored_reference) == 27
    add("10", "彩色连接参考", colored_reference, role="objects",
        patterns=[("彩色连接参考", colored_reference)])
    region_art.update(colored_reference)
    guide_cells = []
    for c in rect(14, 0, 21, 18):
        x, y = c
        if any(0 < p[3] < 248 for p in original.crop((x * 8, y * 8, x * 8 + 8, y * 8 + 8)).get_flattened_data()):
            guide_cells.append(c)
    add("10", "黑白拼接模板（参考）", guide_cells, role="templates", mark_art=False,
        patterns=[("黑白拼接模板（参考整图）", guide_cells)])

    assert region_art <= assigned_art
    all_visible_new = {(x, y) for y in range(18) for x in range(35)
                       if not (x < 8 and y < 12) and has_art(cleaned, (x, y))}
    assert all_visible_new == region_art
    old_hashes = {sha256(old.crop((x * 8, y * 8, x * 8 + 8, y * 8 + 8)).tobytes()).hexdigest()
                  for y in range(12) for x in range(8)}
    novel = {c for c in all_visible_new
             if sha256(cleaned.crop((c[0] * 8, c[1] * 8, c[0] * 8 + 8, c[1] * 8 + 8)).tobytes()).hexdigest() not in old_hashes}
    stats = {
        "native_tile_px": 8, "working_tile_px": 16, "native_grid": [35, 18],
        "original_old_top_left_pixel_identical": True,
        "existing_92_art_cells_not_reimported": True,
        "additional_unique_art_positions": len(all_visible_new),
        "additional_positions_not_matching_old_pixels": len(novel),
        "covered_unique_art_positions": len(region_art & assigned_art),
        "terrain_expansion_themes": len(themes), "wide_ladder_cells": len(metal) + len(wood),
        "colored_reference_cells": len(colored_reference), "guide_reference_cells": len(guide_cells),
        "category_count": len(categories), "nonempty_category_count": sum(bool(c["groups"]) for c in categories),
        "source_count": next_id - 4500,
        "tile_count": sum(len(g["cells"]) for c in categories for g in c["groups"]),
        "category_tile_counts": {c["key"]: sum(len(g["cells"]) for g in c["groups"]) for c in categories},
        "pattern_count": sum(len(g["patterns"]) for c in categories for g in c["groups"]),
        "animations_in_source": 0,
    }
    manifest = {"schema_version": 1, "tile_size": 16, "source_root": str(SOURCE),
                "original_file_sha256": {INPUT.name: sha256(INPUT.read_bytes()).hexdigest()},
                "decor_background_key_rgba": [*BG, 255], "working_guide_alpha_cutoff": 248,
                "categories": categories, "stats": stats}
    (PROJECT / "data/cavesofgallet_v2_manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    main()
