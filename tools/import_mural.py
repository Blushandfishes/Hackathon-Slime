"""Register a whole-image background mural and create its reusable scene."""
from __future__ import annotations

import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = ROOT / "data/murals_manifest.json"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    parser.add_argument("--id", required=True, help="Stable English identifier, e.g. slime_king")
    parser.add_argument("--title", required=True)
    parser.add_argument("--cells", nargs=2, type=int, default=(6, 6), metavar=("WIDTH", "HEIGHT"))
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z][a-z0-9_]*", args.id) or min(args.cells) < 1:
        parser.error("Use a lowercase English id and positive grid dimensions")
    source = args.image.resolve(strict=True)
    if source.suffix.lower() not in {".png", ".jpg", ".jpeg", ".webp"}:
        parser.error("Use a PNG, JPEG, or WebP image")
    with Image.open(source) as image:
        dimensions = image.size
        alpha_preserved = "A" in image.getbands()
    texture = ROOT / "assets/backgrounds/murals/textures" / (args.id + source.suffix.lower())
    scene = ROOT / "scenes/backgrounds/murals" / (args.id + ".tscn")
    texture.parent.mkdir(parents=True, exist_ok=True)
    scene.parent.mkdir(parents=True, exist_ok=True)
    digest = sha256(source.read_bytes()).hexdigest()
    if texture.exists() and sha256(texture.read_bytes()).hexdigest() != digest:
        raise RuntimeError(f"Existing mural differs; refusing to replace it: {texture}")
    if not texture.exists():
        shutil.copy2(source, texture)
    texture_path = "res://" + texture.relative_to(ROOT).as_posix()
    scene_path = "res://" + scene.relative_to(ROOT).as_posix()
    source_text = (
        '[gd_scene load_steps=3 format=3]\n\n'
        '[ext_resource type="PackedScene" path="res://scenes/backgrounds/murals/mural_base.tscn" id="1_base"]\n'
        f'[ext_resource type="Texture2D" path="{texture_path}" id="2_artwork"]\n\n'
        f'[node name="{args.id}" instance=ExtResource("1_base")]\n'
        'artwork = ExtResource("2_artwork")\n'
        f'footprint_cells = Vector2i({args.cells[0]}, {args.cells[1]})\n'
    )
    if not scene.exists():
        scene.write_text(source_text, encoding="utf-8")
    registry = json.loads(REGISTRY.read_text(encoding="utf-8-sig")) if REGISTRY.exists() else {
        "schema_version": 1, "world_tile_size_px": 8, "category": "background_murals", "murals": []}
    entry = {"id": args.id, "title": args.title, "texture": texture_path, "scene": scene_path,
             "source_file": str(source), "sha256": digest, "source_size_px": list(dimensions),
             "footprint_cells": list(args.cells), "world_size_px": [n * 8 for n in args.cells],
             "preserve_aspect": True, "original_alpha_preserved": alpha_preserved,
             "original_canvas_and_transparent_margins_preserved": True, "collision": False}
    previous = next((m for m in registry["murals"] if m["id"] == args.id), None)
    if previous is not None:
        if previous["sha256"] != digest or previous["footprint_cells"] != list(args.cells):
            raise RuntimeError("This id already describes a different mural or size; choose a new id or edit its scene explicitly")
    else:
        registry["murals"].append(entry)
    REGISTRY.parent.mkdir(parents=True, exist_ok=True)
    REGISTRY.write_text(json.dumps(registry, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(entry, ensure_ascii=False))


if __name__ == "__main__":
    main()
