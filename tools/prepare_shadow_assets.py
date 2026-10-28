"""Prepare the supplied shadow palette without changing atlas layouts or TileSets.

The original TileSet metadata supplies each asset's exact rectangle. This avoids
guessing a recolor or confusing identical-looking door parts. Original source
PNGs, alpha values, animation strips, and all 16px coordinates are retained.
"""
from __future__ import annotations

import argparse
from collections import defaultdict
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil

from PIL import Image, ImageChops

PROJECT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = Path(r"C:\Users\24569\Desktop\黑客松Jam\分类")
OUTPUT = PROJECT / "assets/tiles/shadow_materials"
MANIFEST = PROJECT / "data/shadow_material_manifest.json"


def res(path: Path) -> str:
    return "res://" + path.relative_to(PROJECT).as_posix()


def digest(path: Path) -> str:
    return sha256(path.read_bytes()).hexdigest()


def rgba(path: Path) -> Image.Image:
    with Image.open(path) as opened:
        return opened.convert("RGBA")


def original_rectangles() -> dict[str, dict[tuple[int, int], tuple[str, tuple[int, int]]]]:
    """Read all original category palettes and reject inconsistent provenance."""
    textures: dict[str, dict[tuple[int, int], tuple[str, tuple[int, int]]]] = defaultdict(dict)
    for palette in sorted((PROJECT / "assets/tiles/tilesets").glob("*.tres")):
        text = palette.read_text(encoding="utf-8")
        external = {identifier: path for path, identifier in re.findall(
            r'\[ext_resource type="Texture2D"[^\n]*path="([^"]+)"[^\n]*id="([^"]+)"\]', text)}
        for block in re.finditer(
                r'\[sub_resource type="TileSetAtlasSource"[^\n]*\]\n(.*?)(?=\n\[|\Z)', text, re.S):
            body = block.group(1)
            texture_id = re.search(r'^texture = ExtResource\("([^"]+)"\)', body, re.M)
            if texture_id is None:
                continue
            texture = external[texture_id.group(1)]
            for x, y, key in re.findall(r'^(\d+):(\d+)/0/custom_data_0 = "([^"]+)"', body, re.M):
                size_match = re.search(
                    r'^' + re.escape(f"{x}:{y}") + r'/size_in_atlas = Vector2i\((\d+), (\d+)\)', body, re.M)
                size = tuple(map(int, size_match.groups())) if size_match else (1, 1)
                cell = (int(x), int(y))
                entry = (key, size)
                previous = textures[texture].get(cell)
                if previous is not None and previous != entry:
                    raise RuntimeError(f"Inconsistent original asset rectangle: {texture} / {cell}")
                textures[texture][cell] = entry
    return dict(textures)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    supplied = parser.parse_args().source.resolve()
    files = sorted(supplied.rglob("*.png"))
    if not files:
        raise RuntimeError(f"No shadow PNGs found: {supplied}")
    by_key: dict[str, list[Path]] = defaultdict(list)
    by_name: dict[str, list[Path]] = defaultdict(list)
    images = []
    source_root = OUTPUT / "source"
    atlas_root = OUTPUT / "atlases"
    source_root.mkdir(parents=True, exist_ok=True)
    atlas_root.mkdir(parents=True, exist_ok=True)
    (source_root / ".gdignore").write_text("", encoding="utf-8")
    for path in files:
        relative = path.relative_to(supplied)
        if len(relative.parts) < 4:
            raise RuntimeError(f"Unexpected category/pack/group layout: {relative}")
        key = "/".join(relative.parts[1:])[:-4]
        by_key[key].append(path)
        by_name[path.name].append(path)
        image = rgba(path)
        if image.width % 16 or image.height % 16:
            raise RuntimeError(f"Shadow art must align to 16px: {relative}")
        copied = source_root / relative
        copied.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, copied)
        if copied.read_bytes() != path.read_bytes():
            raise RuntimeError(f"Original-file copy differs: {relative}")
        images.append({"source_file": relative.as_posix(), "asset_key": key,
                       "source_copy": res(copied), "sha256": digest(path),
                       "size_px": list(image.size)})
    # Category duplicates must represent the same shadow art before sharing an atlas.
    for key, candidates in by_key.items():
        if len({(rgba(path).size, rgba(path).tobytes()) for path in candidates}) != 1:
            raise RuntimeError(f"Category copies have different pixels: {key}")

    mapping = {}
    textures = []
    region_checks = 0
    covered_keys = set()
    for old_texture, rectangles in sorted(original_rectangles().items()):
        original_path = PROJECT / old_texture.removeprefix("res://")
        original = rgba(original_path)
        destination = atlas_root / original_path.name
        if destination.name in {Path(v.removeprefix("res://")).name for v in mapping.values()}:
            raise RuntimeError(f"Output texture name collision: {destination.name}")
        records = []
        if original_path.name.startswith("animated_") or "/custom_liquids/" in old_texture:
            candidates = by_name[original_path.name]
            if len(candidates) != 1:
                raise RuntimeError(f"Ambiguous animation source: {old_texture}")
            replacement_path = candidates[0]
            rebuilt = rgba(replacement_path)
            if rebuilt.size != original.size:
                raise RuntimeError(f"Animation dimensions changed: {old_texture}")
            records.append({"source_file": replacement_path.relative_to(supplied).as_posix(),
                            "position_px": [0, 0], "size_px": list(rebuilt.size)})
            covered_keys.add("/".join(replacement_path.relative_to(supplied).parts[1:])[:-4])
            region_checks += 1
        else:
            rebuilt = Image.new("RGBA", original.size, (0, 0, 0, 0))
            coverage = Image.new("L", original.size, 0)
            for (x, y), (key, size_cells) in sorted(rectangles.items()):
                candidates = by_key.get(key, [])
                if not candidates:
                    raise RuntimeError(f"No supplied replacement for original asset: {key}")
                replacement_path = candidates[0]
                image = rgba(replacement_path)
                expected = (size_cells[0] * 16, size_cells[1] * 16)
                if image.size != expected:
                    raise RuntimeError(f"Asset dimensions changed: {key}: {image.size} vs {expected}")
                box = (x * 16, y * 16, x * 16 + image.width, y * 16 + image.height)
                if box[2] > original.width or box[3] > original.height:
                    raise RuntimeError(f"Asset exceeds original atlas: {old_texture} / {key}")
                pack, local = key.split("/", 1)
                native = rgba(PROJECT / "assets/tiles" / pack / "native" / f"{local}.png")
                if original.crop(box).tobytes() != native.tobytes():
                    raise RuntimeError(f"Original keyed rectangle does not match native pixels: {key}")
                rebuilt.paste(image, box[:2])
                coverage.paste(255, box)
                records.append({"asset_key": key, "source_file": replacement_path.relative_to(supplied).as_posix(),
                                "position_px": list(box[:2]), "size_px": list(image.size)})
                covered_keys.add(key)
                region_checks += 1
            uncovered_art = ImageChops.multiply(original.getchannel("A"), ImageChops.invert(coverage))
            if uncovered_art.getbbox() is not None:
                raise RuntimeError(f"Original visible pixels lack a supplied keyed region: {old_texture}")
        rebuilt.save(destination)
        saved = rgba(destination)
        if saved.size != original.size:
            raise RuntimeError(f"Atlas canvas dimensions changed: {old_texture}")
        for record in records:
            image = rgba(supplied / record["source_file"])
            x, y = record["position_px"]
            restored = saved.crop((x, y, x + image.width, y + image.height))
            if restored.tobytes() != image.tobytes():
                raise RuntimeError(f"Saved atlas pixels differ from supplied art: {record['source_file']}")
        mapping[old_texture] = res(destination)
        textures.append({"old_texture": old_texture, "new_texture": res(destination),
                         "size_px": list(saved.size), "sha256": digest(destination),
                         "regions": records, "all_region_pixels_identical": True})
    missing = sorted(set(by_key) - covered_keys)
    if missing:
        raise RuntimeError(f"Supplied unique art missing from rebuilt textures: {missing}")

    runtime_textures = {}
    for key in ["vol2/gadgets/lever_on", "vol2/gadgets/lever_off",
                "vol2/moving_platform/metal_left", "vol2/moving_platform/metal_mid",
                "vol2/moving_platform/metal_right"]:
        runtime_path = OUTPUT / "runtime" / (key.rsplit("/", 1)[1] + ".png")
        runtime_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(by_key[key][0], runtime_path)
        pack, local = key.split("/", 1)
        runtime_textures[f"res://assets/tiles/{pack}/native/{local}.png"] = res(runtime_path)
        if rgba(runtime_path).size != (16, 16) or runtime_path.read_bytes() != by_key[key][0].read_bytes():
            raise RuntimeError(f"Runtime sprite copy or native size differs: {key}")
    manifest = {
        "schema_version": 1, "source_root": str(supplied), "tile_size": 16,
        "prefix": "阴影素材 / ", "texture_mapping": mapping,
        "texture_replacements": mapping, "textures": textures,
        "runtime_textures": runtime_textures,
        "images": images,
        "stats": {"png_count": len(files), "unique_asset_count": len(by_key),
                  "texture_count": len(textures), "pixel_verified_regions": region_checks,
                  "original_byte_identical_copies": len(images),
                  "all_original_art_covered": True, "all_supplied_art_in_atlases": True,
                  "all_atlas_dimensions_preserved": True, "all_region_pixels_identical": True},
    }
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(manifest["stats"], ensure_ascii=False))


if __name__ == "__main__":
    main()
