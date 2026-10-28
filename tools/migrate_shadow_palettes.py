"""Replace the old palette's art and rename both families without touching tile data.

Run after prepare_shadow_assets.py. --apply writes the reviewed migration plan;
without it, this only checks and describes the changes. An unchanged backup is
required so accidental reruns cannot replace later edits.
"""
from __future__ import annotations

import argparse
from hashlib import sha256
import json
from pathlib import Path
import re

PROJECT = Path(__file__).resolve().parents[1]
BACKUP = PROJECT / ".godot/shadow_material_migration_backup"
OUTPUT = "res://assets/tiles/tilesets/library_all/shadow_low_saturation"
REPORT = PROJECT / "data/shadow_palette_migration.json"
SCENE = PROJECT / "scenes/levels/main/main_levels.tscn"
LABEL = re.compile(r'^(resource_name|terrain_set_\d+/terrain_\d+/name) = "(旧素材|新素材) /', re.M)


def digest(data: bytes) -> str:
    return sha256(data).hexdigest()


def local(path: str) -> Path:
    return PROJECT / path.removeprefix("res://")


def change_textures(text: str, mapping: dict[str, str]) -> tuple[str, int]:
    count = 0
    lines = []
    for line in text.splitlines(keepends=True):
        if line.startswith('[ext_resource type="Texture2D"'):
            match = re.search(r'path="([^"]+)"', line)
            if match and match[1] in mapping:
                line = line.replace(f'path="{match[1]}"', f'path="{mapping[match[1]]}"')
                # A new texture has its own UID; keeping the old UID can load old pixels.
                line = re.sub(r' uid="[^"]+"', '', line)
                count += 1
        lines.append(line)
    return ''.join(lines), count


def rename(text: str) -> tuple[str, int]:
    return LABEL.subn(lambda m: m[1] + ' = "' +
                     ("阴影素材" if m[2] == "旧素材" else "低饱和素材") + " /", text)


def normalize(text: str, mapping: dict[str, str]) -> str:
    # This comparison proves every serialized field outside names/texture paths
    # stays identical, including patterns, collision polygons and animation data.
    text, _ = change_textures(text, mapping)
    text, _ = rename(text)
    return text


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    manifest = json.loads((PROJECT / "data/shadow_material_manifest.json").read_text(encoding="utf-8"))
    mapping = manifest["texture_mapping"]
    baseline = json.loads((BACKUP / "baseline.json").read_text(encoding="utf-8"))
    active_paths = re.findall(r'type="TileSet"[^\n]*path="([^"]+)"', SCENE.read_text(encoding="utf-8"))
    if len(active_paths) != 9 or len(set(active_paths)) != 9:
        raise RuntimeError("Expected nine distinct active TileSets")
    planned: dict[Path, str] = {}
    palette_report = []
    for relative, expected_hash in baseline["files"].items():
        path = PROJECT / relative
        original = path.read_bytes()
        if digest(original) != expected_hash or original != (BACKUP / relative).read_bytes():
            raise RuntimeError(f"Palette changed since the migration baseline: {relative}")
        before = original.decode("utf-8")
        after, textures = change_textures(before, mapping)
        after, labels = rename(after)
        if before == after or normalize(before, mapping) != after:
            raise RuntimeError(f"Unexpected serialized change: {relative}")
        if LABEL.search(after):
            raise RuntimeError(f"Old label remains: {relative}")
        for external in re.findall(r'\[ext_resource[^\n]*path="([^"]+)"', after):
            if not local(external).exists():
                raise RuntimeError(f"Missing resource: {external}")
        planned[path] = after
        palette_report.append({"path": "res://" + relative, "texture_references_replaced": textures,
                               "labels_renamed": labels, "before_sha256": expected_hash,
                               "all_other_serialized_fields_unchanged": True})
    assignments = []
    for before in active_paths:
        original_path = local(before)
        after = OUTPUT + "/" + original_path.name
        target = local(after)
        if target.exists():
            raise RuntimeError(f"Active output already exists: {after}")
        content = planned[original_path]
        content = re.sub(r'^(\[gd_resource[^\n]*?) uid="[^"]+"', r'\1', content, count=1, flags=re.M)
        planned[target] = content
        assignments.append({"old_path": before, "new_path": after})
    runtime_changes = []
    for relative in ["scenes/levels/rooms/room_013/room_013_lift.tscn", "scripts/levels/rooms/room_013/room_013_lift.gd"]:
        path = PROJECT / relative
        before = path.read_text(encoding="utf-8")
        after = before
        count = 0
        for old, new in manifest["runtime_textures"].items():
            count += after.count(old)
            after = after.replace(old, new)
        if after != before:
            backed = BACKUP / relative
            backed.parent.mkdir(parents=True, exist_ok=True)
            backed.write_bytes(path.read_bytes())
            planned[path] = after
            runtime_changes.append({"path": "res://" + relative, "textures_replaced": count})
    report = {"status": "applied" if args.apply else "planned", "tile_size": 16,
              "palette_count": len(palette_report), "active_library": OUTPUT,
              "palette_changes": palette_report, "assignments": assignments,
              "runtime_changes": runtime_changes,
              "map_data_written": False, "backup": str(BACKUP)}
    if args.apply:
        for path, content in planned.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8", newline="\n")
        REPORT.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: report[k] for k in ["status", "palette_count", "active_library", "runtime_changes"]}, ensure_ascii=False))


if __name__ == "__main__":
    main()
