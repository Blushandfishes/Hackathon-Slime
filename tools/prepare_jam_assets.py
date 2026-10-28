"""Import the supplied Jam art losslessly and arrange 16px atlas sources."""
from __future__ import annotations

from collections import Counter, defaultdict
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil

from PIL import Image

PROJECT = Path(__file__).resolve().parents[1]
SUPPLIED = Path(r"C:\Users\24569\Desktop\黑客松Jam\场景素材")
SOURCE_ROOT = PROJECT / "assets/tiles/jam_scene/source"
ATLAS_ROOT = PROJECT / "assets/tiles/jam_scene/atlases"
MANIFEST = PROJECT / "data/jam_scene_manifest.json"
BEHAVIORS = {
    "00": "background", "10": "decoration", "20": "solid", "30": "oneway",
    "40": "climb", "50": "liquid", "60": "hazard", "70": "marker",
}


def res(path: Path) -> str:
    return "res://" + path.relative_to(PROJECT).as_posix()


def image_group(path: Path) -> tuple[str, str, str]:
    relative = path.relative_to(SUPPLIED / "分类")
    category, pack = relative.parts[:2]
    group = "/".join(relative.parts[2:-1]) or "tiles"
    if group == "terrain":
        group += "/" + path.stem.split("_", 1)[0]
    return category, pack, group


def main() -> None:
    paths = sorted(SUPPLIED.rglob("*.png"), key=lambda p: p.as_posix())
    if not paths:
        raise RuntimeError("No PNG art found in the supplied folder")
    groups: dict[tuple[str, str, str], list[Path]] = defaultdict(list)
    SOURCE_ROOT.mkdir(parents=True, exist_ok=True)
    ATLAS_ROOT.mkdir(parents=True, exist_ok=True)
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    # Keep original files for provenance without importing each twice.
    (SOURCE_ROOT / ".gdignore").write_text("", encoding="utf-8")
    for path in paths:
        groups[image_group(path)].append(path)
        copied = SOURCE_ROOT / path.relative_to(SUPPLIED)
        copied.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, copied)
        if copied.read_bytes() != path.read_bytes():
            raise RuntimeError(f"Original-file copy differs: {path}")

    categories = []
    for category in sorted({key[0] for key in groups}):
        categories.append({
            "key": category,
            "tileset_path": f"res://assets/tiles/tilesets/jam_scene/{category}.tres",
            "behavior": BEHAVIORS[category[:2]],
        })
    sources, pictures = [], []
    counts: Counter[str] = Counter()
    for source_id, ((category, pack, group), files) in enumerate(sorted(groups.items())):
        rectangles = []
        x = y = row_height = 0
        for path in files:
            with Image.open(path) as opened:
                rgba = opened.convert("RGBA")
            width, height = rgba.size
            if width % 16 or height % 16:
                raise RuntimeError(f"Image does not align to 16px: {path}")
            cw, ch = width // 16, height // 16
            if cw > 8:
                raise RuntimeError(f"Image too wide for eight-column atlas: {path}")
            if x + cw > 8:
                x, y, row_height = 0, y + row_height, 0
            rectangles.append((path, rgba, x, y, cw, ch))
            x += cw
            row_height = max(row_height, ch)
        atlas = Image.new("RGBA", (128, (y + row_height) * 16), (0, 0, 0, 0))
        group_slug = group.replace("动画条带", "animations").replace("整张动画图", "sheets")
        group_slug = re.sub(r"[^A-Za-z0-9_]+", "_", group_slug).strip("_") or "tiles"
        atlas_path = ATLAS_ROOT / f"{category[:2]}_{pack}_{group_slug}_{source_id:03d}.png"
        record = {"id": source_id, "category": category, "pack": pack, "group": group,
                  "name": f"{pack} / {group}", "texture": res(atlas_path),
                  "tiles": [], "patterns": [], "animations": []}
        for path, rgba, ox, oy, cw, ch in rectangles:
            atlas.paste(rgba, (ox * 16, oy * 16))
            asset_key = path.relative_to(SUPPLIED).as_posix()
            is_strip = "动画条带" in path.parts
            is_liquid_sheet = "整张动画图" in path.parts
            pattern_cells = []
            for cy in range(ch):
                for cx in range(cw):
                    cell = rgba.crop((cx * 16, cy * 16, (cx + 1) * 16, (cy + 1) * 16))
                    bounds = cell.getchannel("A").getbbox()
                    if bounds is None:
                        # Transparent parts do not need entries in the paint palette.
                        continue
                    bx, by, ex, ey = bounds
                    record["tiles"].append({
                        "coords": [ox + cx, oy + cy], "asset_key": asset_key,
                        "display_name": path.stem + (f" [{cx},{cy}]" if cw * ch > 1 else ""),
                        "asset_name": path.stem, "part": [cx, cy], "size_cells": [cw, ch],
                        "alpha_bounds": [bx, by, ex - bx, ey - by],
                    })
                    pattern_cells.append({"position": [cx, cy], "atlas_coords": [ox + cx, oy + cy]})
                    counts[category] += 1
            if is_strip or is_liquid_sheet:
                record["animations"].append({
                    "kind": "custom_liquid" if is_liquid_sheet else "strip",
                    "name": path.stem, "origin": [ox, oy], "size_cells": [cw, ch],
                    "frames": 4 if is_liquid_sheet else cw,
                    "fps": 4 if "surface" in path.stem or is_liquid_sheet else 8,
                })
            elif cw * ch > 1:
                record["patterns"].append({"name": path.stem, "cells": pattern_cells})
            pictures.append({"source_file": asset_key, "original_copy": res(SOURCE_ROOT / path.relative_to(SUPPLIED)),
                             "sha256": sha256(path.read_bytes()).hexdigest(), "size_px": list(rgba.size),
                             "source_id": source_id, "atlas_origin": [ox, oy], "atlas": res(atlas_path)})
        atlas.save(atlas_path)
        # Verify packed pixels before the engine imports them.
        with Image.open(atlas_path) as packed:
            for path, rgba, ox, oy, cw, ch in rectangles:
                restored = packed.crop((ox * 16, oy * 16, (ox + cw) * 16, (oy + ch) * 16))
                if restored.tobytes() != rgba.tobytes():
                    raise RuntimeError(f"Atlas pixels differ from original: {path}")
        sources.append(record)

    manifest = {"schema_version": 1, "source_root": str(SUPPLIED), "tile_size": 16,
                "categories": categories, "sources": sources, "pictures": pictures,
                "stats": {"png_count": len(paths), "atlas_count": len(sources),
                          "static_tile_count": sum(counts.values()), "tiles_by_category": dict(counts),
                          "large_object_patterns": sum(len(s["patterns"]) for s in sources),
                          "animation_images": sum(len(s["animations"]) for s in sources)},
                "all_original_copies_byte_identical": True, "all_atlas_pixels_identical": True}
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(manifest["stats"], ensure_ascii=False))


if __name__ == "__main__":
    main()
