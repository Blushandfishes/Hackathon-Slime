"""Assign both four-phase brushes without changing any painted cell data."""
from hashlib import sha256
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
scene = ROOT / "scenes/levels/main/main_levels.tscn"
plan = json.loads((ROOT / "docs/mouse_phase_select_plan.json").read_text(encoding="utf-8"))
raw = scene.read_bytes()
assert plan["status"] == "passed" and not plan["errors"]
assert sha256(raw).hexdigest() == plan["scene_sha256"], "Scene changed after brush preparation"
text, count = re.subn(
    r'^\[ext_resource type="TileSet"[^\r\n]* id="animals_palette"\]',
    '[ext_resource type="TileSet" path="res://assets/tiles/tilesets/library_all/mouse_phase_select/40_animals_动物.tres" id="animals_palette"]',
    raw.decode("utf-8"), flags=re.M,
)
assert count == 1
scene.write_bytes(text.encode("utf-8"))
print("Assigned four-phase mouse brushes; every painted map cell preserved")
