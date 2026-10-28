"""Audit the organized Godot project without changing resources or import caches."""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
from datetime import datetime, timezone
from hashlib import md5, sha256
import json
from pathlib import Path
import re
import zipfile


PROJECT = Path(__file__).resolve().parents[2]
REPORT = PROJECT / "docs/resource_structure_validation.json"
MANIFEST = PROJECT / "docs/resource_organization_manifest.json"
EXCLUDED = {".git", ".godot", "addons", "docs", "tools", "__pycache__"}
RESOURCE_SUFFIXES = {".tscn", ".tres", ".gd", ".gdshader", ".gdshaderinc"}
BINARY_SUFFIXES = {
    ".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".ico", ".exr",
    ".ogg", ".wav", ".mp3", ".flac", ".ttf", ".otf", ".woff", ".woff2",
    ".ase", ".aseprite", ".psd", ".blend", ".glb", ".bin", ".zip", ".7z",
}
LITERAL = re.compile(r'''"(?P<double>res://(?:[^"\\\r\n]|\\.)*)"|'(?P<single>res://(?:[^'\\\r\n]|\\.)*)' ''', re.X)
GD_COMMENTS = re.compile(r'''("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|\#[^\n]*''')
UID = re.compile(r"uid://[a-z0-9]+")
REQUIRED_DIRECTORIES = (
    "assets/characters/slime/normal", "assets/characters/slime/tnt",
    "assets/animals/mouse", "assets/animals/Snake", "assets/tiles/tilesets",
    "assets/platforms/bubbles", "assets/items/tnt", "assets/vfx/explosions",
    "assets/audio/music", "assets/audio/sfx", "scenes/levels/main",
    "scenes/levels/tests", "scenes/levels/rooms/room_001",
    "scenes/levels/rooms/room_013", "scenes/levels/rooms/room_017",
    "scenes/animals/Snake", "scripts/animals/Snake",
)
LEGACY_PATHS = (
    "assets/slime", "assets/characters/mouse", "assets/stone_scale_snake",
    "assets/adve", "assets/atlases", "assets/cavesofgallet", "assets/jam_scene",
    "assets/shadow_materials", "assets/bubbles", "assets/tnt", "tilesets",
    "scenes/creatures", "scenes/tests", "scripts/creatures",
    "scenes/levels/whitebox_test1.tscn", "scenes/levels/slime_test.tscn",
)


def local(res_path: str) -> Path:
    target = (PROJECT / res_path.removeprefix("res://")).resolve()
    if not target.is_relative_to(PROJECT):
        raise ValueError(f"Resource path escapes the project: {res_path}")
    return target


def relative(path: Path) -> str:
    return path.relative_to(PROJECT).as_posix()


def active_files():
    """Historical backups, addons, tools and generated caches are not runtime sources."""
    for path in PROJECT.rglob("*"):
        if path.is_file() and not any(part in EXCLUDED for part in path.relative_to(PROJECT).parts):
            yield path


def manifest_records(payload):
    if isinstance(payload, list):
        return payload
    if isinstance(payload, dict):
        for key in ("moved_files", "moves", "files"):
            if isinstance(payload.get(key), list):
                return payload[key]
    raise ValueError("Organization manifest must contain a moved_files, moves, or files list")


def serialized_grids(text: str) -> dict[str, str]:
    """Keep node identity so a layer cannot pass by borrowing another layer's grid."""
    result = {}
    for block in re.finditer(r'^\[node (?P<header>[^\n]+)\]\r?\n(?P<body>.*?)(?=^\[|\Z)', text, re.M | re.S):
        name = re.search(r'name="([^"]+)"', block["header"])
        parent = re.search(r'parent="([^"]+)"', block["header"])
        grid = re.search(r'^tile_map_data\s*=\s*(.+)$', block["body"], re.M)
        if name and grid:
            node_path = (parent[1] + "/" if parent else "") + name[1]
            result[node_path] = grid[1].strip()
    return result


def metadata_strings(value, pointer=""):
    if isinstance(value, dict):
        for key, child in value.items():
            if key.startswith("res://"):
                yield pointer + "/<key>", key
            yield from metadata_strings(child, pointer + "/" + key)
    elif isinstance(value, list):
        for index, child in enumerate(value):
            yield from metadata_strings(child, pointer + "/" + str(index))
    elif isinstance(value, str):
        yield pointer, value


def hash_records(value):
    if isinstance(value, dict):
        for key in ("source_copy", "original_copy", "new_texture"):
            if key in value and "sha256" in value:
                yield value[key], value["sha256"]
                break
        for child in value.values():
            yield from hash_records(child)
    elif isinstance(value, list):
        for child in value:
            yield from hash_records(child)


def validate() -> dict:
    errors: list[dict] = []
    warnings: list[dict] = []
    counts: Counter = Counter()
    skipped: Counter = Counter()
    edges: set[tuple[str, str]] = set()
    uids: dict[str, list[str]] = defaultdict(list)
    grid_preservation: list[dict] = []

    def issue(kind: str, path: str, detail: str, *, warning=False):
        (warnings if warning else errors).append({"kind": kind, "path": path, "detail": detail})

    files = sorted(active_files())
    for path in files:
        suffix = path.suffix.lower()
        name = relative(path)
        if suffix in RESOURCE_SUFFIXES or path.name == "project.godot":
            text = path.read_text(encoding="utf-8-sig")
            counts["runtime_text_files"] += 1
            if suffix == ".gd":
                text = GD_COMMENTS.sub(lambda match: match[1] or "", text)
            for match in LITERAL.finditer(text):
                target = (match["double"] or match["single"]).replace(r'\"', '"').replace(r"\'", "'")
                if any(mark in target for mark in ("%", "*", "?", "{", "}")):
                    skipped["format_or_glob_literals"] += 1
                    continue
                if target == "res://" or target.endswith("/"):
                    skipped["directory_or_dynamic_prefix_literals"] += 1
                    continue
                if target.startswith("res://.godot/"):
                    skipped["generated_cache_literals"] += 1
                    continue
                try:
                    destination = local(target)
                except ValueError as exc:
                    issue("invalid_resource_path", name, str(exc))
                    continue
                counts["literal_resource_references"] += 1
                if not destination.exists():
                    line = text.count("\n", 0, match.start()) + 1
                    issue("missing_runtime_reference", name, f"Line {line}: {target}")
                elif destination.is_dir():
                    skipped["existing_directory_literals"] += 1
                else:
                    edges.add((name, relative(destination)))
            if suffix in {".tscn", ".tres"}:
                counts["native_resources"] += 1
                # Only the resource header owns a UID; ext_resource UIDs are references.
                header_uid = re.search(r'^\[gd_(?:scene|resource)[^\n]* uid="(uid://[a-z0-9]+)"', text)
                if header_uid:
                    uids[header_uid[1]].append(name)
                if re.search(r'^\[gd_resource[^\n]*type="TileSet"', text):
                    counts["tilesets"] += 1
                    if not name.startswith("assets/tiles/tilesets/"):
                        issue("misplaced_tileset", name, "TileSet resources belong in assets/tiles/tilesets/")
        elif suffix == ".import":
            counts["import_sidecars"] += 1
            text = path.read_text(encoding="utf-8-sig")
            expected_source = "res://" + name.removesuffix(".import")
            source = re.search(r'^source_file="([^"]+)"', text, re.M)
            if source is None or source[1] != expected_source:
                issue("import_source_mismatch", name, f"Expected source_file={expected_source}; found {source[1] if source else 'none'}")
            if not path.with_suffix("").is_file():
                issue("orphan_import_sidecar", name, "The source asset is missing")
            expected_stem = path.with_suffix("").name + "-" + md5(expected_source.encode("utf-8")).hexdigest()
            remaps = re.findall(r'"(res://\.godot/imported/[^"\r\n]+)"', text)
            if not remaps:
                # Keep importers with intentional skip settings valid.
                skipped["imports_without_cache_remap"] += 1
            for remap in set(remaps):
                if not Path(remap).name.startswith(expected_stem + "."):
                    issue("stale_import_cache_hash", name, f"Expected {expected_stem}.*; found {remap}")
                elif not local(remap).is_file():
                    counts["regeneratable_import_caches_missing"] += 1
            imported_uid = re.search(r'^uid="(uid://[a-z0-9]+)"', text, re.M)
            if imported_uid:
                uids[imported_uid[1]].append(name.removesuffix(".import"))
        elif suffix == ".uid":
            counts["uid_sidecars"] += 1
            content = path.read_text(encoding="utf-8-sig").strip()
            if UID.fullmatch(content) is None:
                issue("invalid_uid_sidecar", name, "Expected one uid:// identifier")
            else:
                uids[content].append(name.removesuffix(".uid"))
            if not path.with_suffix("").is_file():
                issue("orphan_uid_sidecar", name, "The owning script or shader is missing")

    for uid, owners in uids.items():
        if len(set(owners)) > 1:
            issue("duplicate_resource_uid", uid, ", ".join(sorted(set(owners))))
    counts["unique_resource_uids"] = len(uids)
    counts["resource_graph_edges"] = len(edges)
    counts["resource_graph_nodes"] = len({item for edge in edges for item in edge})

    for directory in REQUIRED_DIRECTORIES:
        if not (PROJECT / directory).is_dir():
            issue("missing_standard_directory", directory, "Expected organized resource directory")
    for old in LEGACY_PATHS:
        if (PROJECT / old).exists():
            issue("legacy_path_remaining", old, "The old resource location still exists")
    characters = PROJECT / "assets/characters"
    if characters.is_dir():
        for child in characters.iterdir():
            if child.is_dir() and child.name != "slime":
                issue("non_slime_character", relative(child), "Only slime resources belong in characters/")
    levels = PROJECT / "scenes/levels"
    if levels.is_dir():
        for path in levels.glob("*.tscn"):
            issue("uncategorized_level", relative(path), "Use main/, tests/, or rooms/")
    main = PROJECT / "scenes/levels/main/main_levels.tscn"
    if not main.is_file():
        issue("missing_main_scene", relative(main), "The renamed main scene is missing")
    else:
        main_text = main.read_text(encoding="utf-8-sig")
        root_node = re.search(r'^\[node name="([^"]+)"[^\n]*\]', main_text, re.M)
        if root_node is None or root_node[1] != "MainLevels":
            issue("main_scene_root_name", relative(main), "Expected root node MainLevels")
        project_text = (PROJECT / "project.godot").read_text(encoding="utf-8-sig")
        if 'run/main_scene="res://scenes/levels/main/main_levels.tscn"' not in project_text:
            issue("default_scene_not_updated", "project.godot", "Default scene must point to main/main_levels.tscn")

    # Manifests feed the preparation tools, so their retained files need valid
    # paths and hashes even when the game does not load those files directly.
    source_folders = {
        "adve_manifest.json": "assets/tiles/adve/source",
        "adve_foreground_manifest.json": "assets/tiles/adve/source",
        "caves_vines_manifest.json": "assets/tiles/cavesofgallet/source",
        "cavesofgallet_manifest.json": "assets/tiles/cavesofgallet/source",
        "cavesofgallet_v2_manifest.json": "assets/tiles/cavesofgallet/v2/source",
    }
    for metadata in sorted((PROJECT / "data").glob("*.json")):
        name = relative(metadata)
        try:
            payload = json.loads(metadata.read_text(encoding="utf-8-sig"))
            counts["data_manifests_checked"] += 1
            for pointer, value in metadata_strings(payload):
                if value.startswith("res://"):
                    counts["metadata_resource_paths_checked"] += 1
                    if not local(value).exists():
                        issue("missing_metadata_resource", name, f"{pointer}: {value}")
            original = payload.get("original_file_sha256", {})
            source_folder = payload.get("original_source_copy", source_folders.get(metadata.name))
            if source_folder and original:
                source = local(str(source_folder))
                for filename, expected in original.items():
                    target = source / filename
                    # Graksyn's preparation tool keeps the sheet and frame table
                    # in the working pack root while source/ holds its PNG frames.
                    if metadata.name == "blue_water_bubble_manifest.json" and filename in {"spritesheet.png", "frames.json"}:
                        target = source.parent / filename
                    counts["source_inventory_hashes_checked"] += 1
                    if not target.is_file() or sha256(target.read_bytes()).hexdigest() != expected:
                        issue("source_inventory_hash_mismatch", name, filename)
                working = payload.get("working_file_sha256", {})
                for filename, expected in working.items():
                    target = source.parent / filename
                    counts["working_inventory_hashes_checked"] += 1
                    if not target.is_file() or sha256(target.read_bytes()).hexdigest() != expected:
                        issue("working_inventory_hash_mismatch", name, filename)
                stats = payload.get("stats", {})
                expected_stats = {
                    "original_file_count": len(original),
                    "original_png_count": sum(key.lower().endswith(".png") for key in original),
                    "working_original_file_count": len(working),
                }
                for key, expected in expected_stats.items():
                    if key in stats and stats[key] != expected:
                        issue("source_inventory_stat_mismatch", name, f"{key}: expected {expected}, found {stats[key]}")
            for resource_path, expected in hash_records(payload):
                target = local(resource_path)
                counts["metadata_source_or_atlas_hashes_checked"] += 1
                if not target.is_file() or sha256(target.read_bytes()).hexdigest() != expected:
                    issue("metadata_asset_hash_mismatch", name, resource_path)
        except (OSError, ValueError, TypeError) as exc:
            issue("metadata_validation_error", name, str(exc))

    if MANIFEST.is_file():
        try:
            organization = json.loads(MANIFEST.read_text(encoding="utf-8-sig"))
            records = manifest_records(organization)
            for record in records:
                destination = next((record.get(k) for k in ("new_path", "destination", "to", "path") if record.get(k)), None)
                expected_hash = next((record.get(k) for k in ("original_sha256", "sha256", "before_sha256") if record.get(k)), None)
                if not destination or not expected_hash:
                    issue("invalid_manifest_record", relative(MANIFEST), "Move record needs a destination and original sha256")
                    continue
                target = local(str(destination))
                if not target.is_file():
                    issue("moved_file_missing", str(destination), "Manifest destination is missing")
                elif target.suffix.lower() in BINARY_SUFFIXES or target.suffix.lower() == ".uid":
                    counts["preserved_binary_or_uid_hashes_checked"] += 1
                    if sha256(target.read_bytes()).hexdigest() != expected_hash:
                        issue("moved_file_content_changed", str(destination), "Binary or UID hash differs from the original")
                else:
                    skipped["manifest_text_files_with_rewritten_paths"] += 1
            backup = organization.get("backup") if isinstance(organization, dict) else None
            if backup and local(backup).is_file():
                with zipfile.ZipFile(local(backup)) as archive:
                    for record in records:
                        before_path, after_path = record.get("old_path"), record.get("new_path")
                        if not before_path or not after_path or not str(after_path).endswith(".tscn"):
                            continue
                        before = archive.read(before_path).decode("utf-8-sig")
                        after = local(after_path).read_text(encoding="utf-8-sig")
                        old_grids, new_grids = serialized_grids(before), serialized_grids(after)
                        old_rooms = re.findall(r'^map_rooms\s*=\s*(.+)$', before, re.M)
                        new_rooms = re.findall(r'^map_rooms\s*=\s*(.+)$', after, re.M)
                        if not old_grids and not new_grids:
                            continue
                        preserved = old_grids == new_grids and old_rooms == new_rooms
                        grid_preservation.append({"scene": after_path, "layers": len(new_grids), "tile_map_data_and_room_grid_identical": preserved})
                        counts["map_grid_scenes_checked"] += 1
                        counts["map_grid_layers_checked"] += len(new_grids)
                        if not preserved:
                            issue("map_grid_changed", after_path, "Serialized TileMap data or room grid differs from the pre-organization ZIP")
            elif backup:
                issue("migration_backup_missing", str(backup), "The optional ZIP baseline for map preservation is unavailable", warning=True)
        except (OSError, ValueError, TypeError, KeyError, zipfile.BadZipFile) as exc:
            issue("manifest_error", relative(MANIFEST), str(exc))
    else:
        issue("organization_manifest_missing", relative(MANIFEST), "Original binary hashes could not be checked", warning=True)

    if counts["regeneratable_import_caches_missing"]:
        issue("missing_generated_import_cache", ".godot/imported", f"{counts['regeneratable_import_caches_missing']} cache files can be regenerated by Godot", warning=True)
    return {
        "status": "passed" if not errors else "failed",
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "project": str(PROJECT), "counts": dict(sorted(counts.items())),
        "skipped_intentional_literals": dict(sorted(skipped.items())),
        "scope": "Runtime resource literals, TileSet placement, import sidecars, UID ownership, folder structure, metadata inventories, original binary hashes and ZIP-baseline map grids; history and tools excluded",
        "grid_preservation": grid_preservation,
        "errors": errors, "warnings": warnings,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, default=REPORT)
    args = parser.parse_args()
    report = validate()
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], "errors": len(report["errors"]), "warnings": len(report["warnings"]), "report": str(args.report)}, ensure_ascii=False))
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
