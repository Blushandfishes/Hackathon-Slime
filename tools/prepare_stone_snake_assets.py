"""Copy and describe the supplied stone-scale snake using its original metadata."""
from __future__ import annotations

import argparse
from hashlib import sha256
import json
from pathlib import Path
import shutil

from PIL import Image

from prepare_adve_assets import CATEGORIES

PROJECT = Path(__file__).resolve().parents[1]
DEST = PROJECT / "assets/animals/Snake"
DEFAULT_SOURCE = DEST / "source"


def res(path: Path) -> str:
    return "res://" + path.relative_to(PROJECT).as_posix()


def read_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def visible_equal(a: Image.Image, b: Image.Image) -> bool:
    return a.size == b.size and all(p == q or p[3] == q[3] == 0
        for p, q in zip(a.get_flattened_data(), b.get_flattened_data()))


def copy_preserving_existing(source: Path, target: Path) -> None:
    if source.resolve() == target.resolve():
        return
    if target.exists():
        if target.read_bytes() != source.read_bytes():
            raise FileExistsError(f"Existing asset differs; refusing to overwrite: {target}")
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, target)


def save_preserving_existing(image: Image.Image, target: Path) -> None:
    if target.exists():
        with Image.open(target) as existing:
            existing = existing.convert("RGBA")
            if existing.size != image.size or existing.tobytes() != image.tobytes():
                raise FileExistsError(f"Existing generated image differs; refusing to overwrite: {target}")
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target)


def main(source: Path = DEFAULT_SOURCE):
    source = source.resolve(strict=True)
    if not source.is_dir():
        raise NotADirectoryError(source)
    DEST.mkdir(parents=True, exist_ok=True)
    originals = DEST / "source"
    originals.mkdir(exist_ok=True)
    if not (originals / ".gdignore").exists():
        (originals / ".gdignore").write_text("", encoding="utf-8")
    original_hashes = {}
    working_hashes = {}
    work_dirs = {"tiles_16", "tiles_32", "tiles_red_16", "tiles_red_32", "sprites", "examples", "animation"}
    for file in sorted(source.rglob("*")):
        if not file.is_file() or file.name == ".gdignore" or file.suffix == ".import":
            continue
        relative = file.relative_to(source)
        copied = originals / relative
        copy_preserving_existing(file, copied)
        assert copied.read_bytes() == file.read_bytes()
        original_hashes[relative.as_posix()] = sha256(file.read_bytes()).hexdigest()
        is_atlas = len(relative.parts) == 1 and relative.stem in {"tiles_atlas_16", "tiles_atlas_32"}
        is_work = relative.parts[0] in work_dirs and file.suffix.lower() in {".png", ".json"}
        if is_atlas or is_work:
            working = DEST / relative
            copy_preserving_existing(file, working)
            assert working.read_bytes() == file.read_bytes()
            working_hashes[relative.as_posix()] = sha256(file.read_bytes()).hexdigest()

    atlas_metadata = read_json(source / "tiles_atlas_16.json")
    atlas = Image.open(DEST / "tiles_atlas_16.png").convert("RGBA")
    assert atlas.size == (96, 48)
    name_to_coords = {name: [spec["x"] // 16, spec["y"] // 16]
                      for name, spec in atlas_metadata["frames"].items()}
    for name, spec in atlas_metadata["frames"].items():
        tile = atlas.crop((spec["x"], spec["y"], spec["x"] + 16, spec["y"] + 16))
        standalone = Image.open(DEST / "tiles_16" / f"{name}.png").convert("RGBA")
        assert visible_equal(tile, standalone)
        enlarged = Image.open(DEST / "tiles_32" / f"{name}.png").convert("RGBA")
        assert visible_equal(standalone.resize((32, 32), Image.Resampling.NEAREST), enlarged)

    red_names = ["head_right", "head_left", "head_up", "head_down"]
    red_atlas = Image.new("RGBA", (64, 16))
    for index, name in enumerate(red_names):
        tile = Image.open(DEST / "tiles_red_16" / f"{name}.png").convert("RGBA")
        assert tile.size == (16, 16)
        red_atlas.paste(tile, (index * 16, 0))
        assert red_atlas.crop((index * 16, 0, index * 16 + 16, 16)).tobytes() == tile.tobytes()
    save_preserving_existing(red_atlas, DEST / "red_heads_16.png")

    categories = [{"key": key, "behavior": behavior, "scene_node": node, "groups": []}
                  for key, behavior, node in CATEGORIES]
    creature = next(category for category in categories if category["key"].startswith("70_"))
    labels = {"head_right": "右向蛇头", "head_left": "左向蛇头", "head_up": "上向蛇头", "head_down": "下向蛇头",
              "tail_left": "左向蛇尾", "tail_right": "右向蛇尾", "tail_up": "上向蛇尾", "tail_down": "下向蛇尾",
              "body_h_a": "横向身体A", "body_h_b": "横向身体B", "body_h_c": "横向身体C",
              "body_v_a": "竖向身体A", "body_v_b": "竖向身体B", "body_v_c": "竖向身体C",
              "corner_nw": "西北转角", "corner_ne": "东北转角", "corner_sw": "西南转角", "corner_se": "东南转角"}

    def records(image, names_coords, red=False):
        result = []
        for name, coords in names_coords.items():
            x, y = coords
            bounds = image.crop((x * 16, y * 16, x * 16 + 16, y * 16 + 16)).getchannel("A").getbbox()
            assert bounds is not None
            result.append({"coords": coords, "display_name": ("红眼" if red else "") + labels[name],
                           "asset_key": f"stone_scale_snake/{'red/' if red else ''}{name}",
                           "behavior": "ground_creature", "alpha_bounds": [bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1]],
                           "ports": atlas_metadata["frames"][name]["ports"]})
        return result

    uncoil16 = read_json(source / "animation/uncoil_16.json")
    patterns = []
    for frame_index, title in [(0, "盘绕拼接"), (11, "直线拼接")]:
        chain = uncoil16["frames"][frame_index]["chainHeadToTail"]
        assert len(chain) == 12 and len({(part["x"], part["y"]) for part in chain}) == 12
        left, top = min(part["x"] for part in chain), min(part["y"] for part in chain)
        patterns.append({"name": "Snake / " + title, "cells": [
            {"position": [part["x"] - left, part["y"] - top], "coords": name_to_coords[part["tile"]]} for part in chain]})
    creature["groups"].append({"id": 6100, "name": "Snake / 青眼拼接模块", "pack_id": "stone_scale_snake",
                                "texture": res(DEST / "tiles_atlas_16.png"), "terrain_rect": None,
                                "cells": records(atlas, name_to_coords), "patterns": patterns})
    red_coords = {name: [index, 0] for index, name in enumerate(red_names)}
    creature["groups"].append({"id": 6101, "name": "Snake / 红眼四向蛇头", "pack_id": "stone_scale_snake",
                                "texture": res(DEST / "red_heads_16.png"), "terrain_rect": None,
                                "cells": records(red_atlas, red_coords, True), "patterns": []})

    animations = []
    frame_checks = 0
    hidden_rgb_frame_differences = 0

    def animation(name, tile_size, fps, loop, specs, hold=True, note=""):
        animations.append({"name": name, "tile_size": tile_size, "fps": fps, "loop": loop,
                           "hold_last_frame": hold, "pivot": [0, 0], "frames": specs, "note": note})

    def sheet_specs(metadata, metadata_file):
        nonlocal frame_checks, hidden_rgb_frame_differences
        texture_path = DEST / "animation" / metadata["image"]
        sheet = Image.open(texture_path).convert("RGBA")
        specs = []
        for frame in metadata["frames"]:
            r = frame["rect"]
            crop = sheet.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
            standalone = Image.open(DEST / "animation" / frame["file"]).convert("RGBA")
            if crop.tobytes() != standalone.tobytes():
                assert visible_equal(crop, standalone), f"Visible animation pixels differ: {metadata_file} / {frame['file']}"
                hidden_rgb_frame_differences += 1
            specs.append({"texture": res(texture_path), "region": [r["x"], r["y"], r["w"], r["h"]],
                          "duration_seconds": frame["durationMs"] / 1000.0})
            frame_checks += 1
        return specs

    derived = []
    for size in [16, 32]:
        uncoil = read_json(source / f"animation/uncoil_{size}.json")
        eye = read_json(source / f"animation/eye_to_red_{size}.json")
        uncoil_specs = sheet_specs(uncoil, f"uncoil_{size}.json")
        eye_specs = sheet_specs(eye, f"eye_to_red_{size}.json")
        animation("uncoil", size, float(uncoil["fps"]), False, uncoil_specs)
        animation("eye_to_red", size, float(eye["fps"]), False, eye_specs)
        for title, spec in [("coiled_idle", uncoil_specs[0]), ("straight_idle", uncoil_specs[-1]), ("red_idle", eye_specs[-1])]:
            animation(title, size, 1.0, True, [{**spec, "duration_seconds": 1.0}])
        if size == 16:
            coiled_red = DEST / "sprites/coiled_red_idle_full_256x80.png"
        else:
            coiled_red = DEST / "sprites/coiled_red_idle_full_512x160.png"
            original = Image.open(DEST / "sprites/coiled_red_idle_full_256x80.png").convert("RGBA")
            save_preserving_existing(original.resize((512, 160), Image.Resampling.NEAREST), coiled_red)
            derived.append({"path": res(coiled_red), "method": "nearest-neighbour 2x", "source": res(DEST / "sprites/coiled_red_idle_full_256x80.png")})
        with Image.open(coiled_red) as image:
            animation("coiled_red_idle", size, 1.0, True, [{"texture": res(coiled_red), "region": [0, 0, image.width, image.height], "duration_seconds": 1.0}])
        heads = read_json(source / f"animation/eye_heads_{size}.json")
        for direction, direction_metadata in heads["directions"].items():
            specs = sheet_specs(direction_metadata, f"eye_heads_{size}.json")
            animation(direction + "_eye_to_red", size, float(heads["fps"]), False, specs)

    assert len(animations) == 20 and frame_checks == 104
    source_manifest = read_json(source / "asset_manifest.json")
    manifest = {"schema_version": 1, "tile_size": 16, "pack_id": "stone_scale_snake", "title": source_manifest["title"].replace("石鳞蛇", "Snake"),
                "source_root": res(source) if source.is_relative_to(PROJECT) else source.as_posix(), "original_source_copy": res(originals), "original_file_sha256": original_hashes,
                "working_file_sha256": working_hashes, "derived_files": derived,
                "all_original_copies_byte_identical": True, "visible_atlas_pixels_match_standalone": True,
                "alpha_zero_hidden_rgb_ignored_for_visible_checks": True,
                "animation_sheet_png_frames_byte_identical": hidden_rgb_frame_differences == 0,
                "animation_sheet_png_frames_visually_identical": True,
                "animation_hidden_rgb_difference_frames": hidden_rgb_frame_differences,
                "categories": categories, "animations": animations,
                "stats": {"original_file_count": len(original_hashes), "original_png_count": sum(name.endswith(".png") for name in original_hashes),
                          "working_original_file_count": len(working_hashes), "static_source_count": 2, "static_tiles": 22,
                          "patterns": 2, "animations": len(animations), "animation_frame_pixels_checked": frame_checks,
                          "uncoil_frames": 12, "uncoil_fps": 10, "eye_frames": 8, "eye_fps": 12.5,
                          "available_tile_sizes": [16, 32], "logical_body_width_16": 12}}
    target = PROJECT / "data/snake_manifest.json"
    target.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(manifest["stats"], ensure_ascii=False))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE,
                        help="Source pack directory; defaults to the bundled source copy. Existing assets are never overwritten.")
    main(parser.parse_args().source)
