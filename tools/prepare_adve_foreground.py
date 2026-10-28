"""Expose ADVE terrain fringe as clearly named transparent foreground stamps.

This supplemental manifest preserves every existing atlas source ID and reuses
the already prepared 16px object sheet.  Native atlas coordinates stay the same
when the 8px source is enlarged with nearest-neighbour sampling.
"""
from __future__ import annotations

from hashlib import sha256
import json
from pathlib import Path

from PIL import Image

from prepare_adve_assets import CATEGORIES


PROJECT = Path(__file__).resolve().parents[1]
SOURCE = PROJECT / "assets/tiles/adve/source/tiles.png"
OBJECTS = PROJECT / "assets/tiles/adve/adve_objects_16.png"
TEXTURE = "res://assets/tiles/adve/adve_objects_16.png"


def rectangle(x, y, width, height):
    return {(cx, cy) for cy in range(y, y + height) for cx in range(x, x + width)}


def main():
    native = Image.open(SOURCE).convert("RGBA")
    working = Image.open(OBJECTS).convert("RGBA")
    assert native.size == (192, 168) and working.size == (384, 336)
    bg = native.getpixel((0, 0))
    keyed = native.copy()
    keyed.putdata([(r, g, b, 0 if (r, g, b, a) == bg else a)
                   for r, g, b, a in native.get_flattened_data()])
    assert working.tobytes() == keyed.resize(working.size, Image.Resampling.NEAREST).tobytes()
    visible = {(x, y) for y in range(21) for x in range(24)
               if keyed.crop((x * 8, y * 8, x * 8 + 8, y * 8 + 8)).getchannel("A").getbbox()}
    themes = [("泥土", 1, 1, 7, 1), ("石砖", 9, 1, 15, 1),
              ("苔藓", 1, 8, 7, 8), ("暗岩", 9, 8, 15, 8),
              ("雪地", 1, 15, 7, 15), ("砖土", 9, 15, 15, 15)]
    fragments = {title: rectangle(fx, fy, 2, 2) & visible
                 for title, x, y, fx, fy in themes}
    all_fragments = set().union(*fragments.values())
    terrain = set().union(*(rectangle(x, y, 5, 5) for title, x, y, fx, fy in themes))
    credit = {(x, 19) for x in range(15, 24)}
    categories = [{"key": key, "behavior": behavior, "scene_node": node, "groups": []}
                  for key, behavior, node in CATEGORIES]
    foreground = categories[1]
    assert foreground["key"] == "10_装饰_前后景共用"
    next_id = 5100
    assigned = set()
    theme_records = []

    def add(title, coords, parts):
        nonlocal next_id
        coords = sorted(coords, key=lambda c: (c[1], c[0]))
        assert coords and not set(coords) & (terrain | credit | assigned)
        assert set(coords) <= visible
        records = []
        for x, y in coords:
            alpha = working.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16)).getchannel("A")
            bounds = alpha.getbbox()
            assert bounds is not None
            # Every supplied foreground cell must contain actual transparent base pixels.
            assert alpha.getextrema()[0] == 0
            records.append({"coords": [x, y], "display_name": f"{title} [{x},{y}]",
                            "asset_key": f"adve/foreground/{x}_{y}",
                            "alpha_bounds": [bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1]]})
        patterns = []
        for suffix, cells in parts:
            cells = sorted(cells, key=lambda c: (c[1], c[0]))
            assert cells and set(cells) <= set(coords)
            left = min(x for x, y in cells)
            top = min(y for x, y in cells)
            patterns.append({"name": f"ADVE / 前景装饰 / {title}{suffix}", "cells": [
                {"position": [x - left, y - top], "coords": [x, y]} for x, y in cells]})
        foreground["groups"].append({"id": next_id, "name": f"ADVE / 前景装饰 / {title}",
                                     "texture": TEXTURE, "terrain_rect": None,
                                     "cells": records, "patterns": patterns})
        next_id += 1
        assigned.update(coords)

    expected_counts = {"泥土": 7, "石砖": 3, "苔藓": 8, "暗岩": 2, "雪地": 4, "砖土": 0}
    for title, x, y, fx, fy in themes:
        ring = (rectangle(x - 1, y - 1, 7, 7) - rectangle(x, y, 5, 5)) & visible
        # A left-hand theme's independent 2x2 pebble sample can touch the next
        # theme's geometrical ring; it is a separate object, never that ring.
        ring -= all_fragments | terrain | credit
        assert len(ring) == expected_counts[title]
        segments = [("上沿", {c for c in ring if c[1] == y - 1}),
                    ("左侧", {c for c in ring if c[0] == x - 1 and y <= c[1] <= y + 4}),
                    ("右侧", {c for c in ring if c[0] == x + 5 and y <= c[1] <= y + 4}),
                    ("下挂", {c for c in ring if c[1] == y + 5})]
        segments = [(name, cells) for name, cells in segments if cells]
        assert set().union(*(cells for name, cells in segments)) == ring
        if ring:
            patterns = [("整体", ring)]
            if len(segments) > 1:
                patterns.extend(segments)
            add(title + "外圈", ring, patterns)
        theme_records.append({"theme": title, "terrain_rect": [x, y, 5, 5],
                              "fringe_coords": [list(c) for c in sorted(ring, key=lambda c: (c[1], c[0]))],
                              "fringe_tiles": len(ring),
                              "no_fringe_art_in_source": not bool(ring)})
    fringe_cells = assigned.copy()
    for title, x, y, fx, fy in themes:
        cells = fragments[title]
        assert len(cells) == 4
        add(title + "独立碎块", cells, [("完整", cells)])

    assert len(fringe_cells) == 24 and len(all_fragments) == 24 and len(assigned) == 48
    stats = {"native_tile_px": 8, "working_tile_px": 16, "native_grid": [24, 21],
             "source_count": next_id - 5100, "tile_count": len(assigned),
             "terrain_fringe_cells": len(fringe_cells), "independent_fragment_cells": len(all_fragments),
             "pattern_count": sum(len(g["patterns"]) for g in foreground["groups"]),
             "category_count": len(categories), "nonempty_category_count": 1,
             "all_tiles_have_transparent_background": True,
             "existing_texture_reused_pixel_exactly": True,
             "all_existing_source_ids_preserved": True,
             "category_tile_counts": {c["key"]: sum(len(g["cells"]) for g in c["groups"]) for c in categories}}
    manifest = {"schema_version": 1, "tile_size": 16,
                "source_root": str(SOURCE.parent),
                "original_file_sha256": {SOURCE.name: sha256(SOURCE.read_bytes()).hexdigest()},
                "working_texture_sha256": sha256(OBJECTS.read_bytes()).hexdigest(),
                "decor_background_key_rgba": list(bg), "foreground_scene_node": "80_Foreground_前景装饰",
                "theme_fringe_audit": theme_records, "categories": categories, "stats": stats}
    (PROJECT / "data/adve_foreground_manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    main()
