"""Assign prepared palettes while preserving the complete existing level layout."""
from hashlib import sha256
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
SCENE = ROOT / "scenes/levels/main/main_levels.tscn"
PLAN = ROOT / "docs/new_materials_build.json"


def main():
    plan = json.loads(PLAN.read_text(encoding="utf-8"))
    raw = SCENE.read_bytes()
    if plan["status"] != "passed" or plan["errors"]:
        raise RuntimeError("New palettes have not passed validation")
    if sha256(raw).hexdigest() != plan["scene_sha256"]:
        raise RuntimeError("MainLevels changed since palette preparation; rebuild the plan")
    text = raw.decode("utf-8-sig")
    original = text
    changes = []
    for name, output in plan["outputs"].items():
        block = re.search(r'^\[node name="' + re.escape(name) + r'"[^\r\n]*\]\r?\n(?P<body>.*?)(?=^\[|\Z)', text, re.M | re.S)
        if block is None:
            raise RuntimeError(f"Missing layer: {name}")
        reference = re.search(r'^tile_set = ExtResource\("([^"]+)"\)', block["body"], re.M)
        if reference is None:
            raise RuntimeError(f"Missing palette reference: {name}")
        pattern = re.compile(r'^\[ext_resource type="TileSet"[^\r\n]* id="' + re.escape(reference[1]) + r'"\]', re.M)
        path = ROOT / output["path"].removeprefix("res://")
        header = path.read_text(encoding="utf-8-sig").splitlines()[0]
        uid = re.search(r'uid="([^"]+)"', header)
        uid_field = f' uid="{uid[1]}"' if uid else ""
        replacement = f'[ext_resource type="TileSet"{uid_field} path="{output["path"]}" id="{reference[1]}"]'
        match = pattern.search(text)
        if match is None or not any(path in match[0] for path in (output["original_path"], output["path"])):
            raise RuntimeError(f"Unexpected original palette: {name}")
        changes.append({"layer": name, "before": match[0], "after": replacement})
        text, count = pattern.subn(lambda _: replacement, text)
        assert count == 1
    # Every byte except the explicitly selected TileSet headers must be unchanged.
    normalized = text
    for change in changes:
        normalized = normalized.replace(change["after"], change["before"], 1)
    assert normalized == original
    backup = ROOT / ".godot/new_materials_import"
    backup.mkdir(parents=True, exist_ok=True)
    target = backup / "main_levels.before.tscn"
    if not target.exists():
        target.write_bytes(raw)
    SCENE.write_bytes((b"\xef\xbb\xbf" if raw.startswith(b"\xef\xbb\xbf") else b"") + text.encode("utf-8"))
    report = {"status": "passed", "changed_palette_headers": changes, "all_other_scene_bytes_unchanged": True,
              "scene_sha256_before": sha256(raw).hexdigest(), "scene_sha256_after": sha256(SCENE.read_bytes()).hexdigest()}
    (ROOT / "docs/new_materials_assignment.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Assigned {len(changes)} new palettes; all map cells and other scene data preserved")


if __name__ == "__main__":
    main()
