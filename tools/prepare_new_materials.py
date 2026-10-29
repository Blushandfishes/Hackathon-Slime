"""Prepare the six supplied art packs from their original PNG/Aseprite sources."""
from __future__ import annotations

import argparse
from hashlib import sha256
import json
from pathlib import Path
import shutil

from PIL import Image
from asset_import.aseprite_reader import AsepriteDocument

PROJECT = Path(__file__).resolve().parents[1]
SPEC = PROJECT / "data/new_materials_import_spec.json"
CATEGORIES = {
    "background": ("00_Background_背景墙", "background", "00_"),
    "decoration": ("10_BackDecor_后景装饰", "decoration", "10_"),
    "solid": ("20_Solid_实体地形", "solid", "20_"),
    "oneway": ("30_OneWay_单向平台", "oneway", "30_"),
    "climb": ("32_Climb_梯子", "climb", "32_"),
    "liquid": ("50_Liquids_液体", "liquid", "50_"),
    "hazard": ("60_Hazards_危险物", "hazard", "60_"),
    "interactable": ("70_Interactables_交互标记", "marker", "70_"),
    "foreground": ("80_Foreground_前景装饰", "decoration", "80_"),
}


def res(path: Path) -> str:
    return "res://" + path.relative_to(PROJECT).as_posix()


def digest(path: Path) -> str:
    return sha256(path.read_bytes()).hexdigest()


def alpha_hull(tile: Image.Image) -> list[list[int]]:
    points = set()
    for y in range(16):
        for x in range(16):
            if tile.getpixel((x, y))[3]:
                points.update(((x - 8, y - 8), (x - 7, y - 8), (x - 8, y - 7), (x - 7, y - 7)))
    points = sorted(points)
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for point in points:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], point) <= 0:
            lower.pop()
        lower.append(point)
    for point in reversed(points):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], point) <= 0:
            upper.pop()
        upper.append(point)
    return [list(p) for p in lower[:-1] + upper[:-1]]


def pixel_digest(image: Image.Image) -> str:
    return sha256(bytes(component for pixel in image.convert("RGBA").get_flattened_data()
                        for component in (pixel if pixel[3] else (0, 0, 0, 0)))).hexdigest()


def deduplicate_ruin(pack: dict, sheets: dict, categories: dict) -> dict:
    """Pack unique art once and reuse original TileSet IDs for existing art."""
    path, image = sheets["main"]
    existing = {tuple(item["original_coords"]): item for item in pack.get("reuse_existing", [])}
    records = [(kind, group) for kind, category in categories.items() for group in category["groups"]
               if group["pack_id"] == pack["id"]]
    records.sort(key=lambda item: item[1]["id"])
    novel, owned, references, kept = {}, {}, {}, {}
    source_cells, all_hashes, existing_reused = 0, set(), 0
    reuse_patterns = {}
    for kind, group in records:
        kept[group["id"]] = []
        for cell in group["cells"]:
            source_cells += 1
            x, y = cell["coords"]
            tile = image.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16))
            fingerprint = pixel_digest(tile)
            all_hashes.add(fingerprint)
            old = existing.get((x, y))
            if old:
                assert old["pixel_sha256"] == fingerprint, (x, y)
                ref_image = Image.open(PROJECT / old["texture_path"].removeprefix("res://")).convert("RGBA")
                rx, ry, rw, rh = old["texture_region"]
                assert (rw, rh) == (16, 16) and pixel_digest(ref_image.crop((rx, ry, rx + rw, ry + rh))) == fingerprint
                category = old["category"]
                reference = {"source_id": old["source_id"], "coords": old["atlas_coords"],
                             "alternative": old.get("alternative_id", 0), "category": category}
                existing_reused += 1
                reuse_patterns[(category, old["source_id"], tuple(old["atlas_coords"]))] = {
                    "pack_id": pack["id"], "name": pack["label"] + " / 复用 / " + old["source_name"] + f" [{x},{y}]",
                    "cells": [{"position": [0, 0], **reference}]}
            else:
                if fingerprint not in novel:
                    novel[fingerprint] = {"image": tile, "coords": [len(novel) % 16, len(novel) // 16]}
                owner_key = (kind, fingerprint)
                if owner_key not in owned:
                    made = dict(cell)
                    made["original_coords"] = [x, y]
                    made["coords"] = novel[fingerprint]["coords"]
                    kept[group["id"]].append(made)
                    owned[owner_key] = {"source_id": group["id"], "coords": made["coords"], "alternative": 0, "category": kind}
                reference = owned[owner_key]
            references[(x, y)] = reference
    for kind, group in records:
        for pattern in group["patterns"]:
            cells = []
            for cell in pattern["cells"]:
                reference = references[tuple(cell["coords"])]
                assert reference["category"] == kind, pattern["name"]
                cells.append({"position": cell["position"], **reference})
            categories[kind].setdefault("alias_patterns", []).append({"name": pattern["name"], "pack_id": pack["id"], "cells": cells})
        group["cells"] = kept[group["id"]]
        group["patterns"] = []
        # Packed coordinates are no longer a rectangular author terrain layout.
        # Complete stamp patterns above retain the original layout without guessing peering roles.
        group["terrain_rect"] = None
    for (kind, _, _), pattern in reuse_patterns.items():
        categories[kind].setdefault("alias_patterns", []).append(pattern)
    for category in categories.values():
        category["groups"] = [g for g in category["groups"] if g["cells"]]
    packed = Image.new("RGBA", (256, ((len(novel) + 15) // 16) * 16))
    for item in novel.values():
        x, y = item["coords"]
        packed.paste(item["image"], (x * 16, y * 16))
        assert pixel_digest(packed.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16))) == pixel_digest(item["image"])
    packed.save(path)
    return {"art_cells_before": source_cells, "unique_pixel_tiles_before": len(all_hashes),
            "within_pack_duplicate_cells": source_cells - len(all_hashes), "existing_cells_reused": existing_reused,
            "existing_unique_pixel_tiles_reused": len(all_hashes) - len(novel), "new_unique_pixel_tiles": len(novel),
            "new_category_tile_definitions": sum(len(cells) for cells in kept.values()), "packed_size_px": list(packed.size),
            "existing_reference_patterns": len(reuse_patterns), "runtime_sha256": digest(path),
            "reused_references": pack.get("reuse_existing", [])}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, help="Supplied folder; omit to rebuild using bundled originals")
    args = parser.parse_args()
    spec = json.loads(SPEC.read_text(encoding="utf-8"))
    categories = {kind: {"key": key, "behavior": behavior, "scene_prefix": prefix, "groups": []}
                  for kind, (key, behavior, prefix) in CATEGORIES.items()}
    packs, documents = [], {}
    for pack in spec["packs"]:
        original_root = PROJECT / pack["source_root"]
        original_root.mkdir(parents=True, exist_ok=True)
        (original_root / ".gdignore").touch()
        hashes = {}
        for original in pack["source_files"]:
            target = original_root / original["bundled"]
            target.parent.mkdir(parents=True, exist_ok=True)
            if args.source:
                supplied = args.source / original["supplied"]
                if target.exists() and target.read_bytes() != supplied.read_bytes():
                    raise RuntimeError(f"Refusing to replace a different bundled original: {target}")
                if not target.exists():
                    shutil.copy2(supplied, target)
                assert digest(supplied) == digest(target)
            if not target.is_file():
                raise FileNotFoundError(target)
            hashes[original["bundled"]] = digest(target)
        sheets = {}
        sheet_records = []
        for sheet in pack["sheets"]:
            source = original_root / sheet["source"]
            if source.suffix.lower() == ".aseprite":
                if str(source) not in documents:
                    documents[str(source)] = AsepriteDocument(source)
                doc = documents[str(source)]
                image = doc.layer_image(sheet.get("frame", 0), sheet.get("layer", 0))
                if image is None:
                    raise RuntimeError(f"Missing Aseprite layer: {source}")
            else:
                image = Image.open(source).convert("RGBA")
            if sheet.get("crop"):
                x, y, w, h = sheet["crop"]
                image = image.crop((x, y, x + w, y + h))
            image = image.convert("RGBA")
            for x, y, w, h in sheet.get("clear_rects", []):
                image.paste((0, 0, 0, 0), (x, y, x + w, y + h))
            if sheet.get("remove_alpha_values"):
                removed = set(sheet["remove_alpha_values"])
                image.putdata([(0, 0, 0, 0) if pixel[3] in removed else pixel for pixel in image.get_flattened_data()])
            native = int(sheet["native_tile_px"])
            assert native in (8, 16)
            original_size = image.size
            scale = 16 // native
            image = image.resize((image.width * scale, image.height * scale), Image.Resampling.NEAREST)
            padded = Image.new("RGBA", (((image.width + 15) // 16) * 16, ((image.height + 15) // 16) * 16))
            padded.paste(image, (0, 0))
            target = PROJECT / sheet["output"]
            target.parent.mkdir(parents=True, exist_ok=True)
            padded.save(target)
            # Check pixels directly; transparent RGB must survive source extraction too.
            check = Image.open(target).convert("RGBA")
            assert check.tobytes() == padded.tobytes()
            assert check.crop((0, 0, image.width, image.height)).resize(original_size, Image.Resampling.NEAREST).tobytes() == image.resize(original_size, Image.Resampling.NEAREST).tobytes()
            sheets[sheet["key"]] = (target, check)
            sheet_records.append({"key": sheet["key"], "texture": res(target), "native_tile_px": native,
                                  "size_px": list(check.size), "sha256": digest(target), "recipe": sheet})
        classified = {key: set() for key in sheets}
        pack_groups = []
        for group in pack["groups"]:
            target, image = sheets[group["sheet"]]
            coords = sorted(set(map(tuple, group["coords"])), key=lambda c: (c[1], c[0]))
            cells = []
            for x, y in coords:
                assert 0 <= x < image.width // 16 and 0 <= y < image.height // 16
                alpha = image.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16)).getchannel("A").getbbox()
                assert alpha is not None, (pack["id"], group["name"], x, y)
                record = {"coords": [x, y], "display_name": f"{group['name']} [{x},{y}]",
                          "asset_key": f"{pack['id']}/{group['sheet']}/{x}_{y}",
                          "alpha_bounds": [alpha[0], alpha[1], alpha[2] - alpha[0], alpha[3] - alpha[1]]}
                polygon = group.get("collision_polygons_by_coord", {}).get(f"{x},{y}")
                if not polygon and group.get("collision_mode") == "alpha_convex":
                    polygon = alpha_hull(image.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16)))
                if polygon:
                    record["collision_polygon"] = polygon
                cells.append(record)
            patterns = []
            for pattern in group.get("patterns", []):
                points = sorted(set(map(tuple, pattern["coords"])), key=lambda c: (c[1], c[0]))
                assert points and set(points) <= set(coords), (group["name"], pattern["name"])
                left, top = min(p[0] for p in points), min(p[1] for p in points)
                name = pattern["name"]
                if not name.startswith(pack["label"] + " /"):
                    name = pack["label"] + " / " + name
                patterns.append({"name": name, "cells": [{"position": [x - left, y - top], "coords": [x, y]} for x, y in points]})
            name = group["name"]
            if not name.startswith(pack["label"] + " /"):
                name = pack["label"] + " / " + name
            made = {"id": group["id"], "name": name, "pack_id": pack["id"], "texture": res(target),
                    "terrain_rect": group.get("terrain_rect"), "cells": cells, "patterns": patterns}
            categories[group["category"]]["groups"].append(made)
            pack_groups.append({"source_id": group["id"], "name": name, "category": group["category"], "tile_count": len(cells), "pattern_count": len(patterns)})
            classified[group["sheet"]].update(coords)
        coverage = []
        for sheet in pack["sheets"]:
            _, image = sheets[sheet["key"]]
            visible = {(x, y) for y in range(image.height // 16) for x in range(image.width // 16)
                       if image.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16)).getchannel("A").getbbox()}
            excluded = set(map(tuple, sheet.get("excluded_cells", [])))
            missing = visible - classified[sheet["key"]] - excluded
            assert not missing, (pack["id"], sheet["key"], sorted(missing))
            coverage.append({"sheet": sheet["key"], "visible_cells": len(visible), "classified_cells": len(classified[sheet["key"]]), "excluded_cells": len(visible & excluded), "unclassified_cells": []})
        deduplication = None
        if pack.get("deduplicate"):
            deduplication = deduplicate_ruin(pack, sheets, categories)
            sheet_records[0]["sha256"] = deduplication["runtime_sha256"]
            sheet_records[0]["size_px"] = deduplication["packed_size_px"]
            sheet_records[0]["recipe"]["deduplicated_packing"] = True
            remaining = {g["id"]: g for c in categories.values() for g in c["groups"] if g["pack_id"] == pack["id"]}
            pack_groups = [{**item, "tile_count": len(remaining[item["source_id"]]["cells"]), "pattern_count": 0}
                           for item in pack_groups if item["source_id"] in remaining]
        packs.append({"id": pack["id"], "label": pack["label"], "source_root": res(original_root), "original_file_sha256": hashes,
                      "sheets": sheet_records, "groups": pack_groups, "coverage_before_deduplication": coverage,
                      "deduplication": deduplication, "notes": pack.get("notes", [])})
    made_categories = [c for c in categories.values() if c["groups"]]
    result = {"schema_version": 1, "tile_size": 16, "packs": packs, "categories": made_categories,
              "stats": {"packs": len(packs), "source_groups": sum(len(c["groups"]) for c in made_categories),
                        "classified_tiles": sum(len(g["cells"]) for c in made_categories for g in c["groups"]),
                        "patterns": sum(len(g["patterns"]) for c in made_categories for g in c["groups"]) + sum(len(c.get("alias_patterns", [])) for c in made_categories), "categories": len(made_categories)}}
    (PROJECT / "data/new_materials_manifest.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result["stats"], ensure_ascii=False))


if __name__ == "__main__":
    main()
