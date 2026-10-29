"""Assign the verified four-initial-frame palette, preserving all painted cells."""
from hashlib import sha256
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
scene = ROOT / "scenes/levels/main/main_levels.tscn"
plan = json.loads((ROOT / "docs/room004_mouse_palette_plan.json").read_text(encoding="utf-8"))
raw = scene.read_bytes()
assert plan["status"] == "passed"
assert sha256(raw).hexdigest() == plan["scene_sha256"], "Scene changed after palette preparation"
text, count = re.subn(
    r'^\[ext_resource type="TileSet"[^\r\n]* id="animals_palette"\]',
    '[ext_resource type="TileSet" path="res://assets/tiles/tilesets/library_all/room004_mouse/40_animals_动物.tres" id="animals_palette"]',
    raw.decode("utf-8"), flags=re.M,
)
assert count == 1
scene.write_bytes(text.encode("utf-8"))
print("Assigned mouse four-initial-frame palette; all scene cell data preserved")
